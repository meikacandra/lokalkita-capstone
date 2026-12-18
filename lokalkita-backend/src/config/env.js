import { z } from 'zod';
import {
  isConfiguredValue,
  loadDbConfig,
} from '../../database/config/db_env.js';
import { parseExpiresInToSeconds } from '../utils/jwt.js';

const WEAK_JWT_SECRETS = new Set([
  'secret',
  'jwt_secret',
  'jwt-secret',
  'changeme',
  'change-me',
  'password',
  '123456',
  '12345678',
  'lokalkita',
  'lokalkita-secret',
  'supersecret',
  'test-secret',
]);

const runtimeEnvSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  HOST: z.string().trim().min(1).default('0.0.0.0'),
  PORT: z.coerce
    .number()
    .int('PORT harus berupa bilangan bulat.')
    .min(1, 'PORT minimal 1.')
    .max(65535, 'PORT maksimal 65535.')
    .default(3000),
  CORS_ORIGINS: z.string().optional().default(''),
  RATE_LIMIT_WINDOW_MS: z.coerce
    .number()
    .int()
    .min(1000)
    .max(3600000)
    .default(15 * 60 * 1000),
  RATE_LIMIT_MAX: z.coerce
    .number()
    .int()
    .min(1)
    .max(10000)
    .default(100),
  AUTH_RATE_LIMIT_MAX: z.coerce
    .number()
    .int()
    .min(1)
    .max(1000)
    .default(15),
  BCRYPT_ROUNDS: z.coerce
    .number()
    .int()
    .min(10)
    .max(14)
    .default(12),
  TRUST_PROXY: z.coerce
    .number()
    .int('TRUST_PROXY harus berupa bilangan bulat jumlah proxy hop (0..5).')
    .min(0, 'TRUST_PROXY minimal 0.')
    .max(5, 'TRUST_PROXY maksimal 5.')
    .optional(),
  DB_POOL_MAX: z.coerce
    .number()
    .int('DB_POOL_MAX harus berupa bilangan bulat.')
    .min(1, 'DB_POOL_MAX minimal 1.')
    .max(20, 'DB_POOL_MAX maksimal 20.')
    .default(10),
  JWT_EXPIRES_IN: z.string().trim().min(1).default('24h'),
  JWT_ISSUER: z.string().trim().min(1).default('lokalkita-api'),
  JWT_AUDIENCE: z.string().trim().min(1).default('lokalkita-clients'),
});

/**
 * Parses comma-separated browser origins into a strict allowlist.
 * Rejects wildcard "*" to prevent unrestricted browser CORS.
 */
export function parseCorsOrigins(rawValue) {
  if (!rawValue || typeof rawValue !== 'string') {
    return [];
  }

  const entries = rawValue
    .split(',')
    .map((item) => item.trim())
    .filter((item) => item.length > 0);

  const allowlist = [];
  for (const entry of entries) {
    if (entry === '*') {
      throw new Error(
        'Konfigurasi CORS_ORIGINS tidak boleh memakai wildcard "*". Cantumkan origin eksplisit.'
      );
    }
    let parsed;
    try {
      parsed = new URL(entry);
    } catch {
      throw new Error(
        'Konfigurasi CORS_ORIGINS mengandung format URL origin yang tidak valid.'
      );
    }
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
      throw new Error(
        'Konfigurasi CORS_ORIGINS hanya mengizinkan protokol http:// atau https://.'
      );
    }
    allowlist.push(parsed.origin);
  }

  return Array.from(new Set(allowlist));
}

/**
 * Validates that JWT_SECRET has at least 256 bits (32 UTF-8 bytes) and is not a weak/placeholder value.
 * Never reveals the secret in error messages.
 */
export function validateJwtSecret(rawSecret) {
  if (!isConfiguredValue(rawSecret)) {
    throw new Error(
      'Environment variable JWT_SECRET belum dikonfigurasi di lokalkita-backend/.env.'
    );
  }

  const trimmed = rawSecret.trim();
  if (WEAK_JWT_SECRETS.has(trimmed.toLowerCase())) {
    throw new Error(
      'Environment variable JWT_SECRET menggunakan nilai default yang lemah. Buat secret acak kriptografis minimal 32 byte.'
    );
  }

  if (Buffer.byteLength(trimmed, 'utf8') < 32) {
    throw new Error(
      'Environment variable JWT_SECRET harus memiliki panjang minimal 32 byte (256 bit).'
    );
  }

  return trimmed;
}

/**
 * Loads and validates runtime configuration for Express.
 * Uses DATABASE_URL (restricted runtime role) and NEVER requires
 * MIGRATION_DATABASE_URL, SEED_ADMIN_EMAIL, or SEED_ADMIN_PASSWORD.
 */
export function loadRuntimeEnv({ requireDatabase = true, requireJwt = true } = {}) {
  const parsed = runtimeEnvSchema.safeParse({
    NODE_ENV: process.env.NODE_ENV || undefined,
    HOST: process.env.HOST || undefined,
    PORT: process.env.PORT || undefined,
    CORS_ORIGINS: process.env.CORS_ORIGINS || '',
    RATE_LIMIT_WINDOW_MS: process.env.RATE_LIMIT_WINDOW_MS || undefined,
    RATE_LIMIT_MAX: process.env.RATE_LIMIT_MAX || undefined,
    AUTH_RATE_LIMIT_MAX: process.env.AUTH_RATE_LIMIT_MAX || undefined,
    BCRYPT_ROUNDS: process.env.BCRYPT_ROUNDS || undefined,
    TRUST_PROXY:
      process.env.TRUST_PROXY !== undefined && process.env.TRUST_PROXY.trim() !== ''
        ? process.env.TRUST_PROXY.trim()
        : undefined,
    DB_POOL_MAX: process.env.DB_POOL_MAX || undefined,
    JWT_EXPIRES_IN: process.env.JWT_EXPIRES_IN || undefined,
    JWT_ISSUER: process.env.JWT_ISSUER || undefined,
    JWT_AUDIENCE: process.env.JWT_AUDIENCE || undefined,
  });

  if (!parsed.success) {
    const invalidFields = Array.from(
      new Set(parsed.error.issues.map((issue) => issue.path.join('.') || 'ENV'))
    );
    throw new Error(
      `Konfigurasi environment runtime tidak valid pada variabel: ${invalidFields.join(', ')}.`
    );
  }

  const corsOrigins = parseCorsOrigins(parsed.data.CORS_ORIGINS);
  const database = requireDatabase ? loadDbConfig({ role: 'runtime' }) : null;
  const jwtExpiresInSeconds = parseExpiresInToSeconds(parsed.data.JWT_EXPIRES_IN);

  let validatedJwtSecret = null;
  if (requireJwt) {
    validatedJwtSecret = validateJwtSecret(process.env.JWT_SECRET);
  } else if (isConfiguredValue(process.env.JWT_SECRET)) {
    validatedJwtSecret = validateJwtSecret(process.env.JWT_SECRET);
  }

  const trustProxy =
    parsed.data.TRUST_PROXY !== undefined
      ? parsed.data.TRUST_PROXY
      : parsed.data.NODE_ENV === 'production'
        ? 1
        : 0;
  const skipHealthRateLimit = parsed.data.NODE_ENV === 'production';

  return Object.freeze({
    nodeEnv: parsed.data.NODE_ENV,
    host: parsed.data.HOST,
    port: parsed.data.PORT,
    trustProxy,
    dbPoolMax: parsed.data.DB_POOL_MAX,
    skipHealthRateLimit,
    corsOrigins,
    bcryptRounds: parsed.data.BCRYPT_ROUNDS,
    rateLimit: Object.freeze({
      windowMs: parsed.data.RATE_LIMIT_WINDOW_MS,
      max: parsed.data.RATE_LIMIT_MAX,
    }),
    authRateLimit: Object.freeze({
      windowMs: parsed.data.RATE_LIMIT_WINDOW_MS,
      max: parsed.data.AUTH_RATE_LIMIT_MAX,
    }),
    jwt: Object.freeze({
      configured: Boolean(validatedJwtSecret),
      secret: validatedJwtSecret,
      expiresIn: parsed.data.JWT_EXPIRES_IN,
      expiresInSeconds: jwtExpiresInSeconds,
      issuer: parsed.data.JWT_ISSUER,
      audience: parsed.data.JWT_AUDIENCE,
    }),
    database,
  });
}
