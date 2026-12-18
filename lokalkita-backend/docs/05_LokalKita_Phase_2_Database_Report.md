# LokalKita — Phase 2 Database Implementation Report

**Tanggal:** 18 Desember 2026  
**Status Aktual Phase 2:** **`COMPLETE (Terverifikasi pada Supabase PostgreSQL 17.12)`**  
**Kesiapan Menuju Phase 3:** **SIAP** *(dengan 2 catatan operasional non-blocking: rotasi password migrasi karena sempat tertulis di chat dan konfirmasi akhir penonaktifan Data API di dashboard Supabase)*

---

## 1. Ringkasan Eksekusi & Verifikasi

Seluruh implementasi infrastruktur database **Phase 2** telah selesai dieksekusi dan diverifikasi langsung terhadap proyek development khusus Supabase (**`lokalkita-dev`**, PostgreSQL `17.12`, schema `public` kosong sebelum migrasi):

- **Toolchain Terverifikasi:** Node.js `v22.20.0` (LTS, ESM) · npm `10.9.3`.
- **Koneksi TLS Ketat (`rejectUnauthorized: true`):** Terverifikasi aktif menggunakan **`TLSv1.3` (`authorized=true`)** dengan sertifikat CA publik resmi Supabase (`lokalkita-backend/certs/prod-ca-2021.crt`, diverifikasi tanpa *private key*).
- **Migrasi SQL Berversi (`001`–`007`):** Seluruh 7 file migrasi berhasil diterapkan dalam transaksi, tercatat di `public.schema_migrations` dengan checksum SHA-256 dan advisory lock, serta teruji **idempoten** pada eksekusi ulang (`7` diterapkan baru → `0` diterapkan baru, `7` dilewati).
- **Ekstensi Pencarian:** `pg_trgm` aktif otomatis pada migrasi `006`, membentuk indeks GIN trigram untuk `products.name` dan `umkm.name`.
- **Seed & Admin Provisioning:** Data simulasi tersanitasi (`5` kategori, `4` UMKM fiktif, `6` produk mencakup 4/4 status ketersediaan) dan `1` akun `ADMIN` internal (hash `bcrypt` cost 12) berhasil dibuat dan teruji **idempoten** tanpa menimpa data/password eksisting.
- **Pemisahan Role Runtime (`lokalkita_app`):** Role PostgreSQL terbatas (`LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS`) berhasil dibuat, terhubung via Session Pooler dengan `DATABASE_URL` terpisah, dan terverifikasi hanya dapat `SELECT/INSERT/UPDATE` pada 4 tabel bisnis (`DROP`, `TRUNCATE`, `ALTER`, `DELETE`, serta akses `schema_migrations` seluruhnya ditolak dengan kode `42501`).
- **Isolasi Data API (Defense-in-Depth):** Seluruh privilege pada `users`, `umkm`, `categories`, `products`, dan `schema_migrations` dicabut dari `PUBLIC`, `anon`, dan `authenticated` (`0` privilege), RLS aktif pada kelima tabel dengan `0` policy untuk `public`/`anon`/`authenticated`, dan probe HTTP tanpa autentikasi ke `/rest/v1/users` mengembalikan `HTTP 401`.
- **Verifikasi Otomatis (`db:verify`):** **`12 PASS, 0 FAIL`**.

---

## 2. Daftar File yang Dibuat *(Tidak ada file Flutter, Android, Gradle, atau dokumen Phase 0–1C yang diubah)*

| Path Relatif | Peran |
|---|---|
| `lokalkita-backend/package.json` | Konfigurasi ESM (`"type": "module"`) & 7 npm scripts database |
| `lokalkita-backend/package-lock.json` | Lockfile versi dependency terpasang |
| `lokalkita-backend/.env.example` | Template environment variable (placeholder saja, tanpa secret) |
| `lokalkita-backend/.env` | Kredensial lokal *(ter-ignore Git via `**/.env`, tidak di-commit)* |
| `lokalkita-backend/certs/prod-ca-2021.crt` | Sertifikat CA publik resmi Supabase untuk verifikasi TLS ketat *(tanpa private key)* |
| `lokalkita-backend/database/config/db_env.js` | Loader env aman, validator TLS (`rejectUnauthorized: true`), sanitasi error |
| `lokalkita-backend/database/config/db_client.js` | Helper `pg.Client` dengan timeout & penutupan koneksi aman |
| `lokalkita-backend/database/check_connection.js` | Verifikasi koneksi, TLS client socket (`TLSv1.3`), versi PG, UUID, dan tabel eksisting |
| `lokalkita-backend/database/run_migrations.js` | Runner migrasi berversi (advisory lock, transaksi + rollback per file, verifikasi SHA-256) |
| `lokalkita-backend/database/migrations/001_create_migration_helpers.sql` | Fungsi trigger `set_updated_at()` |
| `lokalkita-backend/database/migrations/002_create_users_table.sql` | Tabel `users` (`UUID`, email lowercase unik, role `CUSTOMER`/`ADMIN`) |
| `lokalkita-backend/database/migrations/003_create_umkm_table.sql` | Tabel `umkm` (11 kecamatan Padang tanpa `Kec.`, regex WA E.164 `^62[0-9]{8,13}$`, `VARCHAR(15)`) |
| `lokalkita-backend/database/migrations/004_create_categories_table.sql` | Tabel `categories` (unique case-insensitive `lower(btrim(name))`) |
| `lokalkita-backend/database/migrations/005_create_products_table.sql` | Tabel `products` (FK `RESTRICT`, `INTEGER` harga `1..100000000`, `unit`, 4 status, trigger pemisah `availability_updated_at`) |
| `lokalkita-backend/database/migrations/006_optional_search_trgm_indexes.sql` | Indeks GIN `pg_trgm` pada `lower(products.name)` dan `lower(umkm.name)` |
| `lokalkita-backend/database/migrations/007_security_grants_and_api_hardening.sql` | `REVOKE ALL` dari `PUBLIC`/`anon`/`authenticated`, aktifkan RLS, dan grants ke `lokalkita_app` |
| `lokalkita-backend/database/security/setup_runtime_role.sql` | Template SQL manual pembuatan role `lokalkita_app` |
| `lokalkita-backend/database/security/provision_runtime_role.js` | Script terkontrol pembuatan role `lokalkita_app` & sinkronisasi `DATABASE_URL` lokal |
| `lokalkita-backend/database/seeds/seed_demo_data.js` | Seed idempoten 5 kategori, 4 UMKM fiktif, 6 produk (4 status ketersediaan) |
| `lokalkita-backend/database/seeds/seed_admin.js` | Provisioning akun `ADMIN` internal (`bcrypt` cost 12, tolak promosi `CUSTOMER`, tidak timpa sandi lama) |
| `lokalkita-backend/database/verify_database.js` | Suite verifikasi 12 pemeriksaan otomatis (transaksi rollback aman) |
| `lokalkita-backend/docs/05_LokalKita_Phase_2_Database_Report.md` | Laporan implementasi faktual ini |

---

## 3. Dependency Terpasang (`package-lock.json`)

| Paket | Versi Terpasang | Tujuan |
|---|---|---|
| `pg` | `8.23.1` | Driver PostgreSQL native & parameterized SQL |
| `dotenv` | `18.0.10` | Loader `.env` lokal |
| `bcrypt` | `6.0.0` | Password hashing untuk provisioning akun `ADMIN` internal |

`npm install`: `added 18 packages, found 0 vulnerabilities` (Express dan dependency Phase 3 belum dipasang).

---

## 4. Perintah Aktual yang Berhasil Dijalankan & Hasilnya

| Perintah | Hasil |
|---|---|
| `npm --prefix lokalkita-backend run db:check` | **LULUS** — PostgreSQL `17.12`, `TLSv1.3 (authorized=true)`, `Custom CA: Ya`, `gen_random_uuid()` OK |
| `npm --prefix lokalkita-backend run db:migrate` *(2×)* | **LULUS** — Run 1: `7` diterapkan baru (`001`–`007`); Run 2: `0` baru, `7` dilewati (idempoten) |
| `npm --prefix lokalkita-backend run db:seed` *(2×)* | **LULUS** — Run 1: `+5` categories, `+4` umkm, `+6` products; Run 2: `+0/+0/+0` (idempoten) |
| `npm --prefix lokalkita-backend run db:seed:admin` *(2×)* | **LULUS** — Run 1: akun `ADMIN` internal dibuat (`bcrypt`); Run 2: `[SKIP]` (sandi lama tidak ditimpa) |
| `node lokalkita-backend/database/security/provision_runtime_role.js` | **LULUS** — Role `lokalkita_app` dibuat (`NOBYPASSRLS`) & `DATABASE_URL` ditulis lokal ke `.env` |
| `npm --prefix lokalkita-backend run db:check:runtime` | **LULUS** — Terhubung sebagai `lokalkita_app` via `TLSv1.3 (authorized=true)` |
| `npm --prefix lokalkita-backend run db:verify` | **LULUS** — **`12 PASS, 0 FAIL`** |

---

## 5. Rincian 12 Pemeriksaan `db:verify` (`12 PASS, 0 FAIL`)

1. **TLS & CA Verification:** `TLSv1.3 (authorized=true, customCA=true)`.
2. **Required & Excluded Tables:** Ada: `schema_migrations, users, umkm, categories, products`; Tidak ada: `orders`, `payments`, `shipments`, `inventory`, `sellers`, `carts`, `cart_items`.
3. **Migration History:** `7` versi tercatat di `public.schema_migrations`.
4. **UUID Primary Keys:** `users`, `umkm`, `categories`, `products` seluruhnya bertipe `uuid`.
5. **Foreign Keys:** `fk_products_umkm` & `fk_products_category` bertipe `ON DELETE RESTRICT ON UPDATE RESTRICT`.
6. **Users Constraints:** Email duplikat ditolak (`23505`), email huruf kapital ditolak (`23514`), role `'SELLER'` ditolak (`23514`).
7. **UMKM Constraints (E.164 & Padang Districts):** Nomor WA 16 digit ditolak (`22001`), <10 digit, awalan `08`, tanda `+`, dan prefiks `Kec.` ditolak (`23514`).
8. **Products Constraints & Timestamp Separation:** Harga `0` dan `100000001` ditolak (`23514`), status `'AVAILABLE'` ditolak (`23514`), `DELETE umkm` dengan produk ditolak (`23503`), edit `description` memperbarui `updated_at` tanpa mengubah `availability_updated_at`, sedangkan perubahan `availability_status` memperbarui `availability_updated_at`.
9. **Seed Data:** `categories = 5`, `umkm = 4`, `products = 6` mencakup 4/4 status (`READY_STOCK`, `LIMITED_STOCK`, `PRE_ORDER`, `OUT_OF_STOCK`).
10. **Data API Role Hardening (DB Layer):** `0` privilege & `0` policy untuk `anon`/`authenticated`; RLS aktif pada 5 tabel (`users`, `umkm`, `categories`, `products`, `schema_migrations`).
11. **Internal ADMIN Provisioned:** `1` akun `ADMIN` aktif tersedia (tanpa mencetak email/hash).
12. **Runtime Role Least Privilege (`lokalkita_app`):** `SELECT` berhasil; `DROP`, `TRUNCATE`, `ALTER`, `DELETE`, dan `SELECT schema_migrations` seluruhnya ditolak dengan kode `42501`.

---

## 6. Status Isolasi Data API & Catatan Keamanan Lanjutan

- **Terverifikasi di Database:** `PUBLIC`, `anon`, dan `authenticated` memiliki `0` privilege dan `0` RLS policy pada kelima tabel; probe HTTP tanpa autentikasi ke `/rest/v1/users` mengembalikan `HTTP 401`.
- **Verifikasi Dashboard Manual (Disarankan):** Pastikan tombol **Data API** pada **Supabase Dashboard → Project Settings → Data API** sudah dinonaktifkan (atau `public` dihapus dari *Exposed Schemas*) sebagai isolasi lapisan terluar.
- **Rotasi Password Migrasi (Tindakan Keamanan Wajib dari Pemilik):** Karena password akun `postgres` (`MIGRATION_DATABASE_URL`) sempat terkirim di chat saat troubleshooting, **segera lakukan Reset database password** di **Supabase Dashboard → Project Settings → Database** dan perbarui `MIGRATION_DATABASE_URL` secara lokal di `lokalkita-backend/.env` (role runtime `lokalkita_app` memakai password acak 32 karakter tersendiri yang dibuat lokal dan tidak pernah tampil di chat/log).

---

## 7. Status Git Checkpoint & Kesiapan Phase 3

- **Perlindungan Baseline:** Tag lokal `mobile-demo-v1.0.0` (`2cea7ea`) dan seluruh file Flutter/Android tidak tersentuh.
- **Kebersihan Staging:** `.env` dan `node_modules/` terkonfirmasi diabaikan `.gitignore`; seluruh file staged bebas secret, password, connection string, dan data pribadi.
- **Kesiapan Phase 3 (Express Backend Foundation):** **SIAP** setelah pemilik melakukan rotasi password migrasi di dashboard Supabase (non-blocking terhadap skema & runtime role yang sudah berjalan).
