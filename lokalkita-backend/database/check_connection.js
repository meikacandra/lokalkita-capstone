import { getEnvStatusReport, sanitizeErrorMessage } from './config/db_env.js';
import { withDbClient } from './config/db_client.js';

const ALLOWED_PUBLIC_TABLES = new Set([
  'schema_migrations',
  'users',
  'umkm',
  'categories',
  'products',
]);

function parseRoleArg() {
  const roleArg = process.argv.find((arg) => arg.startsWith('--role='));
  if (!roleArg) {
    return 'migration';
  }
  const value = roleArg.split('=')[1]?.trim().toLowerCase();
  if (value !== 'migration' && value !== 'runtime') {
    throw new Error('Argumen --role harus bernilai "migration" atau "runtime".');
  }
  return value;
}

async function main() {
  const role = parseRoleArg();
  const envStatus = getEnvStatusReport();

  console.log(`=== LokalKita Database Connectivity Check (${role}) ===`);
  console.log(`File .env tersedia      : ${envStatus.envFileExists ? 'Ya' : 'Tidak'}`);
  console.log(`Env terkonfigurasi      : ${envStatus.configured.join(', ') || '(belum ada)'}`);
  console.log(`Env belum diisi         : ${envStatus.missing.join(', ') || '(tidak ada)'}`);

  await withDbClient({ role }, async (client, config) => {
    const infoRes = await client.query(`
      SELECT
        version() AS pg_version,
        current_database() AS database_name,
        current_user AS db_role,
        current_schema() AS active_schema,
        gen_random_uuid()::text AS sample_uuid
    `);

    const sslRes = await client.query(`
      SELECT ssl, version AS tls_version, cipher
      FROM pg_stat_ssl
      WHERE pid = pg_backend_pid()
    `);

    const tablesRes = await client.query(`
      SELECT table_name
      FROM information_schema.tables
      WHERE table_schema = 'public'
        AND table_type = 'BASE TABLE'
      ORDER BY table_name ASC
    `);

    const trgmRes = await client.query(`
      SELECT extname, nspname AS schema_name
      FROM pg_extension e
      JOIN pg_namespace n ON n.oid = e.extnamespace
      WHERE extname = 'pg_trgm'
    `);

    const row = infoRes.rows[0];
    const sslRow = sslRes.rows[0] || { ssl: false, tls_version: null, cipher: null };
    const tlsStream = client.connection?.stream;
    const clientTlsEncrypted = Boolean(tlsStream?.encrypted);
    const clientTlsAuthorized = Boolean(tlsStream?.authorized);
    const clientTlsProtocol =
      typeof tlsStream?.getProtocol === 'function' ? tlsStream.getProtocol() : null;
    const publicTables = tablesRes.rows.map((r) => r.table_name);
    const unexpectedTables = publicTables.filter((t) => !ALLOWED_PUBLIC_TABLES.has(t));

    console.log('\n--- Hasil Verifikasi Koneksi ---');
    console.log(`Sumber konfigurasi      : ${config.envVarName}`);
    console.log(`Database                : ${row.database_name}`);
    console.log(`Role aktif              : ${row.db_role}`);
    console.log(`Schema aktif            : ${row.active_schema}`);
    console.log(`PostgreSQL              : ${row.pg_version.split(',')[0]}`);
    console.log(
      `Client TLS (ke server)  : ${clientTlsEncrypted ? `AKTIF (${clientTlsProtocol || 'TLS'}, authorized=${clientTlsAuthorized})` : 'TIDAK AKTIF'} | Custom CA: ${config.hasCustomCa ? 'Ya' : 'System Root CA'}`
    );
    console.log(
      `Backend pg_stat_ssl     : ${sslRow.ssl ? `AKTIF (${sslRow.tls_version || 'TLS'})` : 'Terminated di pooler (Supavisor)'}`
    );
    console.log(`gen_random_uuid()       : OK (${row.sample_uuid.length} char UUID)`);
    console.log(
      `Ekstensi pg_trgm        : ${trgmRes.rowCount > 0 ? `Terpasang (schema: ${trgmRes.rows[0].schema_name})` : 'Belum terpasang'}`
    );
    console.log(`Tabel di schema public  : ${publicTables.length > 0 ? publicTables.join(', ') : '(kosong)'}`);

    if (config.ssl !== false && (!clientTlsEncrypted || !clientTlsAuthorized)) {
      throw new Error('Koneksi client ke database tidak terenkripsi TLS atau sertifikat tidak terverifikasi.');
    }

    if (unexpectedTables.length > 0) {
      console.error(
        `\n[PERINGATAN KEAMANAN] Ditemukan tabel tak dikenal di schema public: ${unexpectedTables.join(', ')}`
      );
      console.error(
        'Hentikan migrasi! Pastikan connection string mengarah ke database development khusus lokalkita-dev.'
      );
      process.exitCode = 2;
      return;
    }

    console.log('\nStatus: Koneksi database development terverifikasi aman.');
  });
}

main().catch((err) => {
  console.error(`\n[GAGAL] ${sanitizeErrorMessage(err)}`);
  process.exitCode = 1;
});
