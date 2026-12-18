import bcrypt from 'bcrypt';
import { isConfiguredValue, sanitizeErrorMessage } from '../config/db_env.js';
import { withDbClient } from '../config/db_client.js';

const EMAIL_REGEX = /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/;
const BCRYPT_COST = 12;

async function main() {
  console.log('=== LokalKita Internal ADMIN Provisioning ===');

  const rawEmail = process.env.SEED_ADMIN_EMAIL;
  const rawPassword = process.env.SEED_ADMIN_PASSWORD;

  const missing = [];
  if (!isConfiguredValue(rawEmail)) {
    missing.push('SEED_ADMIN_EMAIL');
  }
  if (!isConfiguredValue(rawPassword)) {
    missing.push('SEED_ADMIN_PASSWORD');
  }

  if (missing.length > 0) {
    console.log(
      `[SKIP] Provisioning ADMIN dilewati karena konfigurasi lokal belum diisi: ${missing.join(', ')}.`
    );
    return;
  }

  const normalizedEmail = rawEmail.trim().toLowerCase();
  if (!EMAIL_REGEX.test(normalizedEmail) || normalizedEmail.length > 255) {
    throw new Error('Format SEED_ADMIN_EMAIL tidak valid.');
  }

  const password = rawPassword;
  if (password.length < 8) {
    throw new Error('SEED_ADMIN_PASSWORD minimal harus 8 karakter.');
  }
  if (Buffer.byteLength(password, 'utf8') > 72) {
    throw new Error(
      'SEED_ADMIN_PASSWORD melebihi batas maksimum 72 byte UTF-8 untuk bcrypt.'
    );
  }

  await withDbClient({ role: 'migration' }, async (client) => {
    const existingRes = await client.query(
      'SELECT id, role, is_active FROM public.users WHERE email = $1',
      [normalizedEmail]
    );

    if (existingRes.rowCount > 0) {
      const existing = existingRes.rows[0];
      if (existing.role !== 'ADMIN') {
        throw new Error(
          'Penolakan keamanan: email tersebut sudah terdaftar sebagai CUSTOMER dan tidak boleh dipromosikan secara diam-diam menjadi ADMIN.'
        );
      }
      console.log(
        '[SKIP] Akun ADMIN internal untuk SEED_ADMIN_EMAIL sudah tersedia. Kata sandi lama tidak ditimpa.'
      );
      return;
    }

    const passwordHash = await bcrypt.hash(password, BCRYPT_COST);

    await client.query(
      `
      INSERT INTO public.users (full_name, email, password_hash, role, is_active)
      VALUES ($1, $2, $3, 'ADMIN', TRUE)
      `,
      ['Admin Internal LokalKita', normalizedEmail, passwordHash]
    );

    console.log('[OK] Akun ADMIN internal berhasil dibuat secara aman (hash bcrypt tersimpan).');
  });
}

main().catch((err) => {
  console.error(`\n[GAGAL] ${sanitizeErrorMessage(err)}`);
  process.exitCode = 1;
});
