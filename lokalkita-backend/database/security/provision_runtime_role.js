import crypto from 'node:crypto';
import fs from 'node:fs';
import {
  ENV_FILE_PATH,
  isConfiguredValue,
  loadDbConfig,
  sanitizeErrorMessage,
} from '../config/db_env.js';
import { withDbClient } from '../config/db_client.js';

const RUNTIME_ROLE = 'lokalkita_app';

function generateAlphanumericPassword(length = 32) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  const bytes = crypto.randomBytes(length);
  let out = '';
  for (let i = 0; i < length; i += 1) {
    out += chars[bytes[i] % chars.length];
  }
  return out;
}

function buildRuntimeUrl(migrationUrl, runtimePassword) {
  const parsed = new URL(migrationUrl);
  const dotIdx = parsed.username.indexOf('.');
  const projectSuffix = dotIdx >= 0 ? parsed.username.slice(dotIdx) : '';
  parsed.username = `${RUNTIME_ROLE}${projectSuffix}`;
  parsed.password = runtimePassword;
  return parsed.toString();
}

function upsertDatabaseUrlInLocalEnv(runtimeUrl) {
  const lines = fs.readFileSync(ENV_FILE_PATH, 'utf8').split(/\r?\n/);
  let found = false;
  const updated = lines.map((line) => {
    if (/^\s*DATABASE_URL\s*=/.test(line)) {
      found = true;
      return `DATABASE_URL=${runtimeUrl}`;
    }
    return line;
  });
  if (!found) {
    updated.push(`DATABASE_URL=${runtimeUrl}`);
  }
  fs.writeFileSync(ENV_FILE_PATH, updated.join('\n'), 'utf8');
}

async function main() {
  console.log('=== LokalKita Least-Privilege Runtime Role Provisioning ===');

  const migrationConfig = loadDbConfig({ role: 'migration' });
  const runtimeUrlAlreadySet = isConfiguredValue(process.env.DATABASE_URL);

  await withDbClient({ role: 'migration' }, async (client) => {
    const roleCheck = await client.query(
      'SELECT rolname FROM pg_roles WHERE rolname = $1',
      [RUNTIME_ROLE]
    );

    let generatedPassword = null;

    if (roleCheck.rowCount === 0) {
      generatedPassword = generateAlphanumericPassword(32);
      // Password is strictly alphanumeric [A-Za-z0-9] generated locally via crypto.randomBytes
      await client.query(`
        CREATE ROLE ${RUNTIME_ROLE}
          LOGIN
          NOSUPERUSER
          NOCREATEDB
          NOCREATEROLE
          NOINHERIT
          NOREPLICATION
          NOBYPASSRLS
          PASSWORD '${generatedPassword}'
      `);
      console.log(`[OK] Role ${RUNTIME_ROLE} berhasil dibuat (least privilege, NOBYPASSRLS).`);
    } else if (!runtimeUrlAlreadySet) {
      generatedPassword = generateAlphanumericPassword(32);
      await client.query(`ALTER ROLE ${RUNTIME_ROLE} WITH PASSWORD '${generatedPassword}'`);
      console.log(`[OK] Role ${RUNTIME_ROLE} sudah ada; kredensial runtime lokal disinkronkan.`);
    } else {
      console.log(`[SKIP] Role ${RUNTIME_ROLE} dan DATABASE_URL lokal sudah tersedia.`);
    }

    // Always ensure exact least-privilege grants & RLS policies are applied
    await client.query(`REVOKE CREATE ON SCHEMA public FROM ${RUNTIME_ROLE}`);
    await client.query(`GRANT USAGE ON SCHEMA public TO ${RUNTIME_ROLE}`);
    await client.query(`REVOKE ALL ON TABLE public.schema_migrations FROM ${RUNTIME_ROLE}`);
    await client.query(
      `REVOKE ALL ON TABLE public.users, public.umkm, public.categories, public.products FROM ${RUNTIME_ROLE}`
    );
    await client.query(
      `GRANT SELECT, INSERT, UPDATE ON TABLE public.users, public.umkm, public.categories, public.products TO ${RUNTIME_ROLE}`
    );

    for (const table of ['users', 'umkm', 'categories', 'products']) {
      await client.query(`DROP POLICY IF EXISTS ${RUNTIME_ROLE}_${table}_access ON public.${table}`);
      await client.query(`
        CREATE POLICY ${RUNTIME_ROLE}_${table}_access ON public.${table}
          FOR ALL TO ${RUNTIME_ROLE} USING (TRUE) WITH CHECK (TRUE)
      `);
    }
    console.log('[OK] Hak akses SELECT, INSERT, UPDATE (tanpa DELETE/DDL/TRUNCATE) & RLS policy diterapkan.');

    if (generatedPassword !== null) {
      const runtimeUrl = buildRuntimeUrl(migrationConfig.connectionString, generatedPassword);
      upsertDatabaseUrlInLocalEnv(runtimeUrl);
      console.log('[OK] DATABASE_URL diperbarui secara lokal di lokalkita-backend/.env (tidak dicetak).');
    }
  });
}

main().catch((err) => {
  console.error(`\n[GAGAL] ${sanitizeErrorMessage(err)}`);
  process.exitCode = 1;
});
