import pg from 'pg';
import { loadDbConfig } from './db_env.js';

const { Client } = pg;

/**
 * Creates a single TLS-verified pg.Client for Phase 2 migration/verification tasks.
 */
export async function createDbClient({ role = 'migration', connectionTimeoutMillis = 10000 } = {}) {
  const config = loadDbConfig({ role });
  const client = new Client({
    connectionString: config.connectionString,
    ssl: config.ssl,
    connectionTimeoutMillis,
    statement_timeout: 30000,
    application_name: `lokalkita-phase2-${role}`,
  });

  await client.connect();
  return { client, config };
}

/**
 * Executes a callback with a managed pg.Client and always closes the connection.
 */
export async function withDbClient(options, callback) {
  const { client, config } = await createDbClient(options);
  try {
    return await callback(client, config);
  } finally {
    await client.end().catch(() => {});
  }
}
