import { isConfiguredValue, sanitizeErrorMessage } from './config/db_env.js';
import { withDbClient } from './config/db_client.js';

const REQUIRED_TABLES = [
  'schema_migrations',
  'users',
  'umkm',
  'categories',
  'products',
];

const FORBIDDEN_TABLES = [
  'orders',
  'order_items',
  'payments',
  'shipments',
  'inventory',
  'sellers',
  'carts',
  'cart_items',
];

const EXPECTED_STATUSES = [
  'READY_STOCK',
  'LIMITED_STOCK',
  'PRE_ORDER',
  'OUT_OF_STOCK',
];

const results = [];

async function runCheck(name, fn) {
  try {
    const detail = await fn();
    results.push({ name, status: 'PASS', detail: detail || 'OK' });
    console.log(`[PASS] ${name}${detail ? ` — ${detail}` : ''}`);
  } catch (err) {
    const msg = sanitizeErrorMessage(err);
    results.push({ name, status: 'FAIL', detail: msg });
    console.error(`[FAIL] ${name} — ${msg}`);
  }
}

async function expectSqlError(client, sql, params, expectedCodes, label) {
  await client.query('SAVEPOINT sp_neg_test');
  try {
    await client.query(sql, params);
    await client.query('ROLLBACK TO SAVEPOINT sp_neg_test');
    throw new Error(`Query "${label}" seharusnya ditolak database tetapi malah berhasil.`);
  } catch (err) {
    await client.query('ROLLBACK TO SAVEPOINT sp_neg_test');
    if (err.code && expectedCodes.includes(err.code)) {
      return err.code;
    }
    throw err;
  }
}

async function testDataApiIsolation() {
  const projectUrl = process.env.SUPABASE_PROJECT_URL?.trim();
  const anonKey = process.env.SUPABASE_ANON_KEY?.trim();

  if (!isConfiguredValue(projectUrl) || !isConfiguredValue(anonKey)) {
    console.log(
      '[INFO] Data API automated probe dilewati (SUPABASE_PROJECT_URL / SUPABASE_ANON_KEY belum diisi — verifikasi manual di dashboard Supabase diperlukan).'
    );
    return;
  }

  await runCheck('Supabase Data API direct access blocked (anon key)', async () => {
    const base = projectUrl.replace(/\/+$/, '');
    const response = await fetch(`${base}/rest/v1/users?select=id`, {
      method: 'GET',
      headers: {
        apikey: anonKey,
        Authorization: `Bearer ${anonKey}`,
      },
    });

    if (response.status === 200) {
      throw new Error(
        'Data API mengembalikan HTTP 200 untuk /rest/v1/users! Nonaktifkan Data API atau perketat hak akses segera.'
      );
    }
    return `HTTP ${response.status} (akses langsung ditolak)`;
  });
}

async function main() {
  console.log('=== LokalKita Phase 2 Database Verification Suite ===\n');

  await withDbClient({ role: 'migration' }, async (client, config) => {
    await runCheck('TLS encryption & CA verification active on migration connection', async () => {
      const tlsStream = client.connection?.stream;
      const clientEncrypted = Boolean(tlsStream?.encrypted);
      const clientAuthorized = Boolean(tlsStream?.authorized);
      const protocol =
        typeof tlsStream?.getProtocol === 'function' ? tlsStream.getProtocol() : 'TLS';
      if (config.ssl !== false && (!clientEncrypted || !clientAuthorized)) {
        throw new Error('Koneksi client PostgreSQL tidak terenkripsi TLS atau sertifikat tidak sah.');
      }
      return clientEncrypted
        ? `${protocol} (authorized=${clientAuthorized}, customCA=${config.hasCustomCa})`
        : 'localhost non-TLS';
    });

    await runCheck('Required tables exist & excluded tables absent', async () => {
      const res = await client.query(`
        SELECT table_name
        FROM information_schema.tables
        WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
      `);
      const existing = new Set(res.rows.map((r) => r.table_name));
      const missing = REQUIRED_TABLES.filter((t) => !existing.has(t));
      const forbidden = FORBIDDEN_TABLES.filter((t) => existing.has(t));
      if (missing.length > 0) {
        throw new Error(`Tabel wajib belum ada: ${missing.join(', ')}`);
      }
      if (forbidden.length > 0) {
        throw new Error(`Tabel terlarang ditemukan: ${forbidden.join(', ')}`);
      }
      return REQUIRED_TABLES.join(', ');
    });

    await runCheck('schema_migrations records applied versions', async () => {
      const res = await client.query(
        'SELECT version FROM public.schema_migrations ORDER BY version ASC'
      );
      if (res.rowCount < 7) {
        throw new Error(`Diharapkan minimal 7 migrasi, ditemukan ${res.rowCount}.`);
      }
      return `${res.rowCount} migrasi tercatat`;
    });

    await runCheck('UUID primary keys on all 4 core business tables', async () => {
      const res = await client.query(`
        SELECT table_name, data_type
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND column_name = 'id'
          AND table_name IN ('users', 'umkm', 'categories', 'products')
      `);
      const nonUuid = res.rows.filter((r) => r.data_type !== 'uuid');
      if (res.rowCount !== 4 || nonUuid.length > 0) {
        throw new Error('Tidak semua tabel inti memakai primary key UUID.');
      }
      return 'users, umkm, categories, products = uuid';
    });

    await runCheck('Foreign keys & ON DELETE RESTRICT on products', async () => {
      const res = await client.query(`
        SELECT rc.constraint_name, rc.delete_rule, rc.update_rule
        FROM information_schema.referential_constraints rc
        WHERE rc.constraint_schema = 'public'
          AND rc.constraint_name IN ('fk_products_umkm', 'fk_products_category')
      `);
      if (res.rowCount !== 2) {
        throw new Error('Foreign key fk_products_umkm / fk_products_category tidak lengkap.');
      }
      const bad = res.rows.filter(
        (r) => r.delete_rule !== 'RESTRICT' || r.update_rule !== 'RESTRICT'
      );
      if (bad.length > 0) {
        throw new Error('Aturan ON DELETE / ON UPDATE harus RESTRICT.');
      }
      return 'fk_products_umkm & fk_products_category = RESTRICT';
    });

    // Controlled transactional negative & behavioral tests (always ROLLED BACK)
    await client.query('BEGIN');
    try {
      const fakeHash = '$2b$12$abcdefghijklmnopqrstuuABCDEFGHIJKLMNOPQRSTUVWXYZ01234';

      await runCheck('Unique & normalized email + invalid role rejected (users)', async () => {
        await client.query(
          `INSERT INTO public.users (full_name, email, password_hash, role)
           VALUES ('Uji Satu', 'uji.phase2@example.test', $1, 'CUSTOMER')`,
          [fakeHash]
        );
        await expectSqlError(
          client,
          `INSERT INTO public.users (full_name, email, password_hash, role)
           VALUES ('Uji Duplikat', 'uji.phase2@example.test', $1, 'CUSTOMER')`,
          [fakeHash],
          ['23505'],
          'duplicate email'
        );
        await expectSqlError(
          client,
          `INSERT INTO public.users (full_name, email, password_hash, role)
           VALUES ('Uji Uppercase', 'Uji.Upper@Example.Test', $1, 'CUSTOMER')`,
          [fakeHash],
          ['23514'],
          'non-normalized email'
        );
        await expectSqlError(
          client,
          `INSERT INTO public.users (full_name, email, password_hash, role)
           VALUES ('Uji Seller', 'seller@example.test', $1, 'SELLER')`,
          [fakeHash],
          ['23514'],
          'invalid role SELLER'
        );
        return '23505 duplicate + 23514 uppercase + 23514 role SELLER ditolak';
      });

      await runCheck('WhatsApp E.164 (10..15 digits) & district constraints (umkm)', async () => {
        await expectSqlError(
          client,
          `INSERT INTO public.umkm (name, story, district, address, whatsapp_number)
           VALUES ('UMKM Panjang', 'Cerita uji', 'Pauh', 'Jl. Uji No. 1 Padang', '6281234567890123')`,
          [],
          ['22001', '23514'],
          'WhatsApp 16 digits (>15 E.164 max)'
        );
        await expectSqlError(
          client,
          `INSERT INTO public.umkm (name, story, district, address, whatsapp_number)
           VALUES ('UMKM Pendek', 'Cerita uji', 'Pauh', 'Jl. Uji No. 1 Padang', '628120001')`,
          [],
          ['23514'],
          'WhatsApp 9 digits (<10 min)'
        );
        await expectSqlError(
          client,
          `INSERT INTO public.umkm (name, story, district, address, whatsapp_number)
           VALUES ('UMKM Lokal 08', 'Cerita uji', 'Pauh', 'Jl. Uji No. 1 Padang', '081200000001')`,
          [],
          ['23514'],
          'WhatsApp unnormalized 08 prefix'
        );
        await expectSqlError(
          client,
          `INSERT INTO public.umkm (name, story, district, address, whatsapp_number)
           VALUES ('UMKM Plus', 'Cerita uji', 'Pauh', 'Jl. Uji No. 1 Padang', '+6281200000099')`,
          [],
          ['23514'],
          'WhatsApp with plus sign'
        );
        await expectSqlError(
          client,
          `INSERT INTO public.umkm (name, story, district, address, whatsapp_number)
           VALUES ('UMKM Prefix', 'Cerita uji', 'Kec. Pauh', 'Jl. Uji No. 1 Padang', '6281200000099')`,
          [],
          ['23514'],
          'district with Kec. prefix'
        );
        return 'WA >15 digit (22001), <10 digit, 08, +, dan prefiks Kec. (23514) ditolak';
      });

      await runCheck('Price, availability, FK RESTRICT, & timestamp separation (products)', async () => {
        const uRes = await client.query(
          `INSERT INTO public.umkm (name, story, district, address, whatsapp_number)
           VALUES ('UMKM Uji Transaksi', 'Cerita uji transaksi', 'Pauh', 'Jl. Uji No. 99 Padang', '6281200000099')
           RETURNING id`
        );
        const cRes = await client.query(
          `INSERT INTO public.categories (name) VALUES ('Kategori Uji Phase2') RETURNING id`
        );
        const umkmId = uRes.rows[0].id;
        const catId = cRes.rows[0].id;

        await expectSqlError(
          client,
          `INSERT INTO public.products (umkm_id, category_id, name, description, price)
           VALUES ($1, $2, 'Produk Harga Nol', 'Deskripsi', 0)`,
          [umkmId, catId],
          ['23514'],
          'price = 0'
        );
        await expectSqlError(
          client,
          `INSERT INTO public.products (umkm_id, category_id, name, description, price)
           VALUES ($1, $2, 'Produk Harga Ekstrem', 'Deskripsi', 100000001)`,
          [umkmId, catId],
          ['23514'],
          'price > 100000000'
        );
        await expectSqlError(
          client,
          `INSERT INTO public.products (umkm_id, category_id, name, description, price, availability_status)
           VALUES ($1, $2, 'Produk Status Salah', 'Deskripsi', 15000, 'AVAILABLE')`,
          [umkmId, catId],
          ['23514'],
          'invalid availability_status'
        );

        const pRes = await client.query(
          `INSERT INTO public.products (
             umkm_id, category_id, name, description, price, unit, availability_status,
             availability_updated_at, updated_at
           )
           VALUES (
             $1, $2, 'Produk Uji Waktu', 'Deskripsi awal', 25000, 'kotak', 'READY_STOCK',
             '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'
           )
           RETURNING id, availability_updated_at, updated_at`,
          [umkmId, catId]
        );
        const prodId = pRes.rows[0].id;
        const initialAvailTs = pRes.rows[0].availability_updated_at.toISOString();

        // 1. Edit description only -> updated_at changes, availability_updated_at MUST stay identical
        const editDescRes = await client.query(
          `UPDATE public.products SET description = 'Deskripsi revisi' WHERE id = $1
           RETURNING availability_updated_at, updated_at`,
          [prodId]
        );
        if (editDescRes.rows[0].availability_updated_at.toISOString() !== initialAvailTs) {
          throw new Error('availability_updated_at ikut berubah saat hanya description diedit.');
        }
        if (editDescRes.rows[0].updated_at.toISOString() === initialAvailTs) {
          throw new Error('updated_at tidak berubah saat description diedit.');
        }

        // 2. Change availability_status -> availability_updated_at MUST update
        const editStatusRes = await client.query(
          `UPDATE public.products SET availability_status = 'LIMITED_STOCK' WHERE id = $1
           RETURNING availability_updated_at`,
          [prodId]
        );
        if (editStatusRes.rows[0].availability_updated_at.toISOString() === initialAvailTs) {
          throw new Error('availability_updated_at tidak berubah saat availability_status diubah.');
        }

        // 3. ON DELETE RESTRICT on umkm with linked product
        await expectSqlError(
          client,
          'DELETE FROM public.umkm WHERE id = $1',
          [umkmId],
          ['23503'],
          'delete umkm with existing product'
        );

        return 'price/status check, pemisahan timestamp, & ON DELETE RESTRICT lolos';
      });
    } finally {
      await client.query('ROLLBACK');
    }

    await runCheck('Demonstration seed records & all 4 availability statuses present', async () => {
      const counts = await client.query(`
        SELECT
          (SELECT COUNT(*)::int FROM public.categories WHERE is_active = TRUE) AS categories_count,
          (SELECT COUNT(*)::int FROM public.umkm WHERE is_active = TRUE) AS umkm_count,
          (SELECT COUNT(*)::int FROM public.products WHERE is_active = TRUE) AS products_count
      `);
      const statuses = await client.query(`
        SELECT DISTINCT availability_status
        FROM public.products
        WHERE is_active = TRUE
      `);
      const presentStatuses = new Set(statuses.rows.map((r) => r.availability_status));
      const missingStatuses = EXPECTED_STATUSES.filter((s) => !presentStatuses.has(s));
      const c = counts.rows[0];

      if (c.categories_count < 5 || c.umkm_count < 4 || c.products_count < 6) {
        throw new Error(
          `Seed belum lengkap (categories=${c.categories_count}, umkm=${c.umkm_count}, products=${c.products_count}).`
        );
      }
      if (missingStatuses.length > 0) {
        throw new Error(`Status ketersediaan belum terwakili di seed: ${missingStatuses.join(', ')}`);
      }
      return `categories=${c.categories_count}, umkm=${c.umkm_count}, products=${c.products_count} (4/4 status)`;
    });

    await runCheck('anon/authenticated/PUBLIC privileges revoked & RLS enabled', async () => {
      const privRes = await client.query(`
        SELECT r.rolname, t.tbl
        FROM unnest(ARRAY['anon', 'authenticated']) AS r(rolname)
        CROSS JOIN unnest(ARRAY['users', 'umkm', 'categories', 'products', 'schema_migrations']) AS t(tbl)
        WHERE EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r.rolname)
          AND (
            has_table_privilege(r.rolname, format('public.%I', t.tbl), 'SELECT')
            OR has_table_privilege(r.rolname, format('public.%I', t.tbl), 'INSERT')
            OR has_table_privilege(r.rolname, format('public.%I', t.tbl), 'UPDATE')
            OR has_table_privilege(r.rolname, format('public.%I', t.tbl), 'DELETE')
          )
      `);
      if (privRes.rowCount > 0) {
        throw new Error(
          `Role Data API masih memiliki privilege tabel: ${privRes.rows.map((r) => `${r.rolname}:${r.tbl}`).join(', ')}`
        );
      }

      const rlsRes = await client.query(`
        SELECT c.relname, c.relrowsecurity
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
          AND c.relname IN ('users', 'umkm', 'categories', 'products', 'schema_migrations')
      `);
      const noRls = rlsRes.rows.filter((r) => !r.relrowsecurity);
      if (noRls.length > 0) {
        throw new Error(`RLS belum aktif pada: ${noRls.map((r) => r.relname).join(', ')}`);
      }

      const polRes = await client.query(`
        SELECT tablename, policyname, roles
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename IN ('users', 'umkm', 'categories', 'products', 'schema_migrations')
          AND (roles && ARRAY['public', 'anon', 'authenticated']::name[])
      `);
      if (polRes.rowCount > 0) {
        throw new Error('Ditemukan RLS policy permisif untuk public/anon/authenticated.');
      }

      return '0 privilege & 0 policy untuk anon/authenticated; RLS aktif pada 5 tabel';
    });

    await runCheck('Internal ADMIN user provisioned', async () => {
      const res = await client.query(
        "SELECT COUNT(*)::int AS admin_count FROM public.users WHERE role = 'ADMIN' AND is_active = TRUE"
      );
      const count = res.rows[0].admin_count;
      if (count < 1) {
        throw new Error(
          'Belum ada akun ADMIN aktif. Isi SEED_ADMIN_EMAIL & SEED_ADMIN_PASSWORD di .env lalu jalankan npm run db:seed:admin.'
        );
      }
      return `${count} akun ADMIN aktif ditemukan`;
    });
  });

  // Runtime least-privilege role verification (if DATABASE_URL is configured)
  if (isConfiguredValue(process.env.DATABASE_URL)) {
    await withDbClient({ role: 'runtime' }, async (runtimeClient) => {
      await runCheck('Runtime role least-privilege enforcement (DATABASE_URL)', async () => {
        const whoRes = await runtimeClient.query(
          'SELECT current_user AS db_role, rolsuper, rolbypassrls FROM pg_roles WHERE rolname = current_user'
        );
        const roleInfo = whoRes.rows[0];
        if (roleInfo.rolsuper) {
          throw new Error(
            `DATABASE_URL masih menggunakan superuser (${roleInfo.db_role}), bukan restricted runtime role.`
          );
        }

        // Verify read works
        await runtimeClient.query('SELECT COUNT(*) FROM public.products');

        // Verify destructive DDL/TRUNCATE is rejected
        await runtimeClient.query('BEGIN');
        try {
          await expectSqlError(
            runtimeClient,
            'DROP TABLE public.products',
            [],
            ['42501'],
            'runtime DROP TABLE'
          );
          await expectSqlError(
            runtimeClient,
            'TRUNCATE TABLE public.products',
            [],
            ['42501'],
            'runtime TRUNCATE TABLE'
          );
          await expectSqlError(
            runtimeClient,
            'ALTER TABLE public.products ADD COLUMN unauthorized_col TEXT',
            [],
            ['42501'],
            'runtime ALTER TABLE'
          );
          await expectSqlError(
            runtimeClient,
            'DELETE FROM public.products WHERE FALSE',
            [],
            ['42501'],
            'runtime DELETE'
          );
          await expectSqlError(
            runtimeClient,
            'SELECT COUNT(*) FROM public.schema_migrations',
            [],
            ['42501'],
            'runtime SELECT schema_migrations'
          );
        } finally {
          await runtimeClient.query('ROLLBACK');
        }

        return `role=${roleInfo.db_role} (SELECT ok; DROP/TRUNCATE/ALTER/DELETE/schema_migrations ditolak 42501)`;
      });
    });
  } else {
    console.log('[INFO] Verifikasi runtime role dilewati (DATABASE_URL belum dikonfigurasi).');
  }

  await testDataApiIsolation();

  const passed = results.filter((r) => r.status === 'PASS').length;
  const failed = results.filter((r) => r.status === 'FAIL').length;

  console.log(`\n=== Ringkasan Verifikasi: ${passed} PASS, ${failed} FAIL ===`);
  if (failed > 0) {
    process.exitCode = 1;
  }
}

main().catch((err) => {
  console.error(`\n[GAGAL] ${sanitizeErrorMessage(err)}`);
  process.exitCode = 1;
});
