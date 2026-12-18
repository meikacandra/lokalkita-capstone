import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { sanitizeErrorMessage } from './config/db_env.js';
import { withDbClient } from './config/db_client.js';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const MIGRATIONS_DIR = path.join(__dirname, 'migrations');
const ADVISORY_LOCK_KEY = 'lokalkita_schema_migrations_lock';

function computeSha256(content) {
  // Normalize CRLF -> LF so checksums remain consistent across Windows and Linux.
  const normalized = content.replace(/\r\n/g, '\n');
  return crypto.createHash('sha256').update(normalized, 'utf8').digest('hex');
}

function listMigrationFiles() {
  if (!fs.existsSync(MIGRATIONS_DIR)) {
    throw new Error(`Direktori migrasi tidak ditemukan: ${MIGRATIONS_DIR}`);
  }

  return fs
    .readdirSync(MIGRATIONS_DIR)
    .filter((file) => /^\d{3}_.+\.sql$/.test(file))
    .sort((a, b) => a.localeCompare(b));
}

async function ensureSchemaMigrationsTable(client) {
  await client.query(`
    CREATE TABLE IF NOT EXISTS public.schema_migrations (
      version VARCHAR(100) PRIMARY KEY,
      checksum VARCHAR(64) NOT NULL,
      applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    );
  `);
}

async function main() {
  const migrationFiles = listMigrationFiles();
  if (migrationFiles.length === 0) {
    console.log('Tidak ada file migrasi untuk dijalankan.');
    return;
  }

  console.log(`=== LokalKita Migration Runner (${migrationFiles.length} file) ===`);

  await withDbClient({ role: 'migration' }, async (client) => {
    let lockAcquired = false;
    try {
      const lockRes = await client.query(
        'SELECT pg_try_advisory_lock(hashtext($1)) AS acquired',
        [ADVISORY_LOCK_KEY]
      );
      lockAcquired = Boolean(lockRes.rows[0]?.acquired);
      if (!lockAcquired) {
        throw new Error(
          'Proses migrasi lain sedang berjalan (advisory lock aktif). Coba lagi setelah selesai.'
        );
      }

      await ensureSchemaMigrationsTable(client);

      const appliedRes = await client.query(
        'SELECT version, checksum, applied_at FROM public.schema_migrations ORDER BY version ASC'
      );
      const appliedMap = new Map(appliedRes.rows.map((row) => [row.version, row]));

      let appliedCount = 0;
      let skippedCount = 0;

      for (const fileName of migrationFiles) {
        const version = fileName.replace(/\.sql$/, '');
        const fullPath = path.join(MIGRATIONS_DIR, fileName);
        const sql = fs.readFileSync(fullPath, 'utf8');
        const checksum = computeSha256(sql);

        const existing = appliedMap.get(version);
        if (existing) {
          if (existing.checksum !== checksum) {
            throw new Error(
              `Checksum mismatch terdeteksi pada migrasi yang sudah diterapkan: ${version}. Jangan mengubah file migrasi lama; buat file migrasi baru.`
            );
          }
          console.log(`[SKIP]  ${version} (sudah diterapkan)`);
          skippedCount += 1;
          continue;
        }

        console.log(`[APPLY] ${version} ...`);
        try {
          await client.query('BEGIN');
          await client.query(sql);
          await client.query(
            'INSERT INTO public.schema_migrations (version, checksum) VALUES ($1, $2)',
            [version, checksum]
          );
          await client.query('COMMIT');
          console.log(`[OK]    ${version}`);
          appliedCount += 1;
        } catch (err) {
          await client.query('ROLLBACK').catch(() => {});
          throw new Error(`Migrasi ${version} gagal dan telah di-rollback: ${sanitizeErrorMessage(err)}`);
        }
      }

      console.log(
        `\nSelesai. Diterapkan baru: ${appliedCount}, dilewati (sudah ada): ${skippedCount}.`
      );
    } finally {
      if (lockAcquired) {
        await client
          .query('SELECT pg_advisory_unlock(hashtext($1))', [ADVISORY_LOCK_KEY])
          .catch(() => {});
      }
    }
  });
}

main().catch((err) => {
  console.error(`\n[GAGAL] ${sanitizeErrorMessage(err)}`);
  process.exitCode = 1;
});
