import pg from 'pg';
import { sanitizeErrorMessage } from '../../database/config/db_env.js';

const { Pool } = pg;

/**
 * Creates a shared pg.Pool bound exclusively to the restricted runtime DATABASE_URL
 * with strict TLS verification preserved from Phase 2.
 */
export function createDatabasePool(dbConfig, { max = 10 } = {}) {
  if (!dbConfig || dbConfig.role !== 'runtime') {
    throw new Error(
      'Runtime pool wajib menggunakan konfigurasi role "runtime" (DATABASE_URL).'
    );
  }

  const pool = new Pool({
    connectionString: dbConfig.connectionString,
    ssl: dbConfig.ssl,
    max,
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: 10000,
    statement_timeout: 15000,
    application_name: 'lokalkita-api-runtime',
  });

  pool.on('error', (err) => {
    console.error(`[DB_POOL_ERROR] ${sanitizeErrorMessage(err)}`);
  });

  return pool;
}

/**
 * Lightweight, read-only database readiness check with bounded timeout.
 */
export async function checkDatabaseReadiness(pool, { timeoutMs = 3000 } = {}) {
  if (!pool) {
    return false;
  }

  let timer = null;
  const timeoutPromise = new Promise((_, reject) => {
    timer = setTimeout(() => {
      reject(new Error('Database readiness check timed out.'));
    }, timeoutMs);
    if (typeof timer.unref === 'function') {
      timer.unref();
    }
  });

  try {
    await Promise.race([pool.query('SELECT 1 AS ok'), timeoutPromise]);
    return true;
  } catch (err) {
    console.error(`[DB_READINESS_FAIL] ${sanitizeErrorMessage(err)}`);
    return false;
  } finally {
    if (timer) {
      clearTimeout(timer);
    }
  }
}

export async function closeDatabasePool(pool) {
  if (!pool) {
    return;
  }
  await pool.end();
}
