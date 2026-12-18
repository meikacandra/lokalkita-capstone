import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import dotenv from 'dotenv';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
export const BACKEND_ROOT = path.resolve(__dirname, '..', '..');
export const ENV_FILE_PATH = path.join(BACKEND_ROOT, '.env');

dotenv.config({ path: ENV_FILE_PATH, quiet: true });

const PLACEHOLDER_PATTERN = /<[^>]+>|replace-with-/i;

const TRACKED_ENV_NAMES = [
  'NODE_ENV',
  'HOST',
  'PORT',
  'TRUST_PROXY',
  'DB_POOL_MAX',
  'MIGRATION_DATABASE_URL',
  'DATABASE_URL',
  'DATABASE_CA_PATH',
  'DATABASE_CA_CERT',
  'JWT_SECRET',
  'JWT_EXPIRES_IN',
  'SEED_ADMIN_EMAIL',
  'SEED_ADMIN_PASSWORD',
  'CORS_ORIGINS',
  'SUPABASE_PROJECT_URL',
  'SUPABASE_ANON_KEY',
];

export function isConfiguredValue(raw) {
  if (typeof raw !== 'string') {
    return false;
  }
  const trimmed = raw.trim();
  return trimmed.length > 0 && !PLACEHOLDER_PATTERN.test(trimmed);
}

/**
 * Reports only whether expected environment variable names are configured or missing.
 * Never returns or logs actual secret values.
 */
export function getEnvStatusReport() {
  const configured = [];
  const missing = [];
  for (const name of TRACKED_ENV_NAMES) {
    if (isConfiguredValue(process.env[name])) {
      configured.push(name);
    } else {
      missing.push(name);
    }
  }
  return {
    envFileExists: fs.existsSync(ENV_FILE_PATH),
    configured,
    missing,
  };
}

function loadTlsOptions(connectionUrl) {
  let parsedUrl;
  try {
    parsedUrl = new URL(connectionUrl);
  } catch {
    throw new Error(
      'Format connection string PostgreSQL tidak valid. Periksa protokol postgresql:// di file .env lokal.'
    );
  }

  if (parsedUrl.protocol !== 'postgresql:' && parsedUrl.protocol !== 'postgres:') {
    throw new Error(
      'Connection string database harus menggunakan protokol postgresql:// atau postgres://.'
    );
  }

  const sslMode = (parsedUrl.searchParams.get('sslmode') || '').toLowerCase();
  const isLocalHost =
    parsedUrl.hostname === 'localhost' ||
    parsedUrl.hostname === '127.0.0.1' ||
    parsedUrl.hostname === '::1';

  if (sslMode === 'disable' && !isLocalHost) {
    throw new Error(
      'Koneksi tanpa TLS (sslmode=disable) dilarang untuk host database jarak jauh. Aktifkan TLS dan gunakan sertifikat CA tepercaya.'
    );
  }

  if (isLocalHost && sslMode === 'disable') {
    return false;
  }

  const rawCaCert = process.env.DATABASE_CA_CERT?.trim() || '';
  if (isConfiguredValue(rawCaCert)) {
    let caContent = rawCaCert.replace(/\\n/g, '\n');
    if (!/BEGIN CERTIFICATE/.test(caContent)) {
      const decoded = Buffer.from(rawCaCert, 'base64').toString('utf8');
      if (/BEGIN CERTIFICATE/.test(decoded)) {
        caContent = decoded;
      }
    }
    if (/PRIVATE KEY/i.test(caContent)) {
      throw new Error(
        'DATABASE_CA_CERT tidak boleh berisi private key; gunakan hanya public CA certificate.'
      );
    }
    if (!/BEGIN CERTIFICATE/.test(caContent)) {
      throw new Error(
        'DATABASE_CA_CERT tidak berisi sertifikat PEM yang valid (BEGIN CERTIFICATE).'
      );
    }

    return {
      ca: caContent,
      rejectUnauthorized: true,
    };
  }

  const rawCaPath = process.env.DATABASE_CA_PATH?.trim() || '';
  if (isConfiguredValue(rawCaPath)) {
    const resolvedCaPath = path.isAbsolute(rawCaPath)
      ? rawCaPath
      : path.resolve(BACKEND_ROOT, rawCaPath);

    if (!fs.existsSync(resolvedCaPath)) {
      throw new Error(
        `File sertifikat CA tidak ditemukan pada DATABASE_CA_PATH (${rawCaPath}).`
      );
    }

    const caContent = fs.readFileSync(resolvedCaPath, 'utf8');
    if (/PRIVATE KEY/i.test(caContent)) {
      throw new Error(
        'DATABASE_CA_PATH tidak boleh menunjuk ke file yang berisi private key; gunakan hanya public CA certificate.'
      );
    }
    if (!/BEGIN CERTIFICATE/.test(caContent)) {
      throw new Error(
        'File pada DATABASE_CA_PATH tidak berisi sertifikat PEM yang valid (BEGIN CERTIFICATE).'
      );
    }

    return {
      ca: caContent,
      rejectUnauthorized: true,
    };
  }

  // Strict TLS verification using Node/OS trusted root CA store by default.
  return {
    rejectUnauthorized: true,
  };
}

/**
 * Strips query parameters that can conflict with explicit pg ssl options
 * while preserving the core connection credentials safely in memory only.
 */
function stripConflictingSslParams(connectionUrl) {
  const parsed = new URL(connectionUrl);
  parsed.searchParams.delete('sslmode');
  parsed.searchParams.delete('sslrootcert');
  return parsed.toString();
}

/**
 * Loads validated database connection config for either "migration" or "runtime" role.
 * Does not require Express-specific variables such as JWT_SECRET.
 */
export function loadDbConfig({ role = 'migration' } = {}) {
  const envVarName = role === 'runtime' ? 'DATABASE_URL' : 'MIGRATION_DATABASE_URL';
  const rawUrl = process.env[envVarName];

  if (!isConfiguredValue(rawUrl)) {
    throw new Error(
      `Environment variable ${envVarName} belum dikonfigurasi di lokalkita-backend/.env.`
    );
  }

  const trimmedUrl = rawUrl.trim();
  const ssl = loadTlsOptions(trimmedUrl);
  const connectionString = ssl === false ? trimmedUrl : stripConflictingSslParams(trimmedUrl);

  return {
    role,
    envVarName,
    nodeEnv: (process.env.NODE_ENV || 'development').trim().toLowerCase(),
    connectionString,
    ssl,
    hasCustomCa: Boolean(ssl && typeof ssl === 'object' && ssl.ca),
  };
}

/**
 * Sanitizes error messages so connection URIs or credentials are never printed.
 */
export function sanitizeErrorMessage(err) {
  const raw = err instanceof Error ? err.message : String(err);
  return raw
    .replace(/postgres(?:ql)?:\/\/[^\s'"]+/gi, '[REDACTED_DATABASE_URL]')
    .replace(/password\s*=\s*[^\s&'"]+/gi, 'password=[REDACTED]');
}
