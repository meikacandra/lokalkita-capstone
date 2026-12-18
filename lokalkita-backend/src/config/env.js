import { z } from 'zod';
import {
  isConfiguredValue,
  loadDbConfig,
} from '../../database/config/db_env.js';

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
  JWT_EXPIRES_IN: z.string().trim().min(1).default('24h'),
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
 * Loads and validates runtime configuration for Express.
 * Intentionally uses DATABASE_URL (restricted runtime role) and NEVER requires
 * MIGRATION_DATABASE_URL, SEED_ADMIN_EMAIL, SEED_ADMIN_PASSWORD, or Phase 4 JWT_SECRET.
 */
export function loadRuntimeEnv({ requireDatabase = true, requireJwt = false } = {}) {
  const parsed = runtimeEnvSchema.safeParse({
    NODE_ENV: process.env.NODE_ENV || undefined,
    HOST: process.env.HOST || undefined,
    PORT: process.env.PORT || undefined,
    CORS_ORIGINS: process.env.CORS_ORIGINS || '',
    RATE_LIMIT_WINDOW_MS: process.env.RATE_LIMIT_WINDOW_MS || undefined,
    RATE_LIMIT_MAX: process.env.RATE_LIMIT_MAX || undefined,
    JWT_EXPIRES_IN: process.env.JWT_EXPIRES_IN || undefined,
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

  const jwtSecretConfigured = isConfiguredValue(process.env.JWT_SECRET);
  if (requireJwt && !jwtSecretConfigured) {
    throw new Error(
      'Environment variable JWT_SECRET belum dikonfigurasi untuk operasi autentikasi.'
    );
  }

  return Object.freeze({
    nodeEnv: parsed.data.NODE_ENV,
    host: parsed.data.HOST,
    port: parsed.data.PORT,
    corsOrigins,
    rateLimit: Object.freeze({
      windowMs: parsed.data.RATE_LIMIT_WINDOW_MS,
      max: parsed.data.RATE_LIMIT_MAX,
    }),
    jwt: Object.freeze({
      configured: jwtSecretConfigured,
      secret: jwtSecretConfigured ? process.env.JWT_SECRET.trim() : null,
      expiresIn: parsed.data.JWT_EXPIRES_IN,
    }),
    database,
  });
}
