# LokalKita — Laporan Phase 4: Authentication & Authorization

- **Tanggal:** 18 Desember 2026
- **Fase:** Phase 4 — Authentication & Authorization
- **Status Aktual:** **`COMPLETE`** *(Seluruh implementasi autentikasi, RBAC, konfigurasi `JWT_SECRET` lokal, 17 live HTTP checks terhadap `src/server.js` + Supabase, 32 automated backend tests, 12 database verification checks, dan audit keamanan lulus 100%)*
- **Kesiapan Memasuki Phase 5:** **SIAP** *(Setelah otorisasi eksplisit pengguna untuk memulai Phase 5)*
- **Baseline Git Terjaga:**
  - Mobile Demo Tag: `mobile-demo-v1.0.0` (`2cea7ea`) — utuh
  - Phase 2 Checkpoint: `56a04f6` — utuh
  - Phase 3 Checkpoint: `3ec7906` — utuh

---

## 1. Ringkasan Eksekutif

Phase 4 telah selesai diimplementasikan dan diverifikasi secara menyeluruh terhadap server Express aktual (`src/server.js`) dan PostgreSQL 17.12 di Supabase melalui role runtime least-privilege `lokalkita_app`:

- **Konfigurasi `JWT_SECRET` Lokal:** Dikonfigurasi secara aman pada `lokalkita-backend/.env` dengan 32 cryptographically random bytes (64 karakter hex / 256-bit entropi), `JWT_EXPIRES_IN=24h` tetap dipertahankan, seluruh variabel `.env` lain tidak diubah, dan `.env` terkonfirmasi masuk `.gitignore`.
- **Registrasi Konsumen:** `POST /api/v1/auth/register` terverifikasi live (`201 Created`) dengan normalisasi email (trim + lowercase), hashing `bcrypt` cost 12 di database, penetapan server-side `role='CUSTOMER'`, tanpa `accessToken`, penolakan duplikat (`409 EMAIL_ALREADY_EXISTS`), dan penolakan injeksi `role: 'ADMIN'` (`403 ROLE_ASSIGNMENT_FORBIDDEN`).
- **Login Konsumen & Administrator:** `POST /api/v1/auth/login` terverifikasi live (`200 OK`) untuk konsumen sintetis maupun akun `ADMIN` internal, menerbitkan JWT `HS256` dengan TTL `86400s` (`24h`), `iss=lokalkita-api`, `aud=lokalkita-clients`, tanpa `passwordHash`, dan menolak kredensial salah/email tak dikenal secara generik (`401 INVALID_CREDENTIALS`).
- **Profil Pengguna & Verifikasi JWT:** `GET /api/v1/auth/me` terverifikasi live (`200 OK`) untuk kedua role, menolak header hilang/token dimodifikasi (`401 UNAUTHORIZED`) dan token kedaluwarsa (`401 TOKEN_EXPIRED`), serta selalu mengambil status `is_active` dan `role` otoritatif dari PostgreSQL.
- **RBAC & Pencegahan Privilege Escalation:** Terverifikasi live menggunakan JWT sungguhan + Supabase runtime pool (`CUSTOMER->CUSTOMER=200`, `CUSTOMER->ADMIN=403`, `ADMIN->ADMIN=200`, `ADMIN->CUSTOMER=403`, serta token dengan klaim `role: 'ADMIN'` palsu milik `CUSTOMER` tetap ditolak `403 FORBIDDEN` karena role diverifikasi dari DB).
- **Pembersihan Akun Sintetis:** Seluruh akun uji sintetis (`phase4.live.*@example.com`, role `CUSTOMER`) telah dibersihkan secara terisolasi tanpa menyentuh akun `ADMIN` atau data demo (`activeAdmins=1`, `remainingSynthetic=0`, `categories=5`, `umkm=4`, `products=6`).

---

## 2. Verifikasi Preflight & Konfigurasi Environment

| Pemeriksaan | Hasil | Keterangan |
|---|---|---|
| Node.js & npm | **TERVERIFIKASI** | `Node v22.20.0`, `npm 10.9.3` |
| Git baseline & tag | **TERVERIFIKASI** | Branch `master`, tag `mobile-demo-v1.0.0` utuh |
| `JWT_SECRET` di `.env` lokal | **TERKONFIGURASI & VALID** | 32 random bytes (64 karakter hex / 256-bit entropi), validasi `loadRuntimeEnv` lulus, nilai tidak pernah dicetak |
| `JWT_EXPIRES_IN` | **TERKONFIGURASI** | `24h` (`86400` detik) |
| Runtime DB (`DATABASE_URL`) | **TERVERIFIKASI LIVE** | `current_user=lokalkita_app`, `TLSv1.3`, `authorized=true`, custom CA aktif |
| `.gitignore` untuk `.env` | **TERVERIFIKASI** | `.gitignore:61:**/.env` mengabaikan `lokalkita-backend/.env` |
| Ketergantungan runtime pada kredensial migrasi/seed | **TIDAK ADA** | `src/server.js` dan `createDatabasePool` secara ketat hanya menerima `DATABASE_URL` (`role: 'runtime'`) |

---

## 3. Dependency yang Ditambahkan & Audit Keamanan

| Paket | Versi Terpasang | Kategori | Catatan |
|---|---|---|---|
| `jsonwebtoken` | `9.0.3` | `dependencies` | Penandatanganan & verifikasi JWT `HS256` eksplisit |

Dependency Phase 2 & Phase 3 dipertahankan tanpa perubahan merusak (`express@5.3.0`, `pg@8.23.1`, `bcrypt@6.0.0`, `zod@4.6.7`, `helmet@9.0.0`, `cors@2.8.6`, `express-rate-limit@8.7.6`, `dotenv@18.0.10`, `supertest@7.3.2`).

- **`npm --prefix lokalkita-backend audit`:** `found 0 vulnerabilities`.
- **Lockfile:** `lokalkita-backend/package-lock.json` diperbarui secara konsisten.

---

## 4. Daftar File yang Dibuat & Dimodifikasi

### File Baru
1. `lokalkita-backend/src/utils/jwt.js` — Helper `signAccessToken`, `verifyAccessToken`, dan `parseExpiresInToSeconds` (HS256 eksplisit, `issuer: 'lokalkita-api'`, `audience: 'lokalkita-clients'`, validasi UUID `sub`, tanpa `jwt.decode`).
2. `lokalkita-backend/src/middlewares/authenticate.js` — Middleware Bearer JWT yang memverifikasi tanda tangan/kedaluwarsa token dan membaca `is_active` serta `role` otoritatif dari PostgreSQL (`public.users`); gangguan DB diteruskan ke centralized error handler (`500`).
3. `lokalkita-backend/src/middlewares/authorize.js` — Middleware RBAC `authorizeRoles(...allowedRoles)` yang hanya mengizinkan role sistem `CUSTOMER` dan `ADMIN`, mengembalikan `401` bila belum terautentikasi dan `403 FORBIDDEN` bila tidak berwenang.
4. `lokalkita-backend/src/modules/auth/auth.validation.js` — Schema Zod `.strict()` untuk register & login, normalisasi email (trim + lowercase), proteksi panjang password `bcrypt` <= 72 UTF-8 byte tanpa trim password, serta middleware `rejectPublicRoleInjection`.
5. `lokalkita-backend/src/modules/auth/auth.service.js` — Registrasi konsumen (`role='CUSTOMER'`, `23505` -> `409`), login dengan mitigasi timing attack (dummy `bcrypt.compare`), pemblokiran akun nonaktif (`401 ACCOUNT_INACTIVE`), dan serialisasi payload tanpa `password_hash`.
6. `lokalkita-backend/src/modules/auth/auth.controller.js` — Handler Express `register`, `login`, dan `getMe`.
7. `lokalkita-backend/src/modules/auth/auth.routes.js` — Routing `/api/v1/auth` dengan dedicated auth rate limiter pada `/register` dan `/login`, serta proteksi `authenticate` pada `/me`.
8. `lokalkita-backend/tests/auth.test.js` — 15 automated tests autentikasi, validasi, edge cases keamanan, dan RBAC.
9. `lokalkita-backend/docs/07_LokalKita_Phase_4_Authentication_Report.md` — Laporan Phase 4 ini.

### File Dimodifikasi
1. `lokalkita-backend/package.json` & `lokalkita-backend/package-lock.json` — Penambahan `jsonwebtoken@^9.0.3`.
2. `lokalkita-backend/.env.example` — Penambahan `AUTH_RATE_LIMIT_MAX=15` dan `BCRYPT_ROUNDS=12`.
3. `lokalkita-backend/src/config/env.js` — Validasi `JWT_SECRET` (>= 32 UTF-8 byte, tolak placeholder/weak default), `BCRYPT_ROUNDS`, `AUTH_RATE_LIMIT_MAX`, `JWT_ISSUER`, `JWT_AUDIENCE`, dan `JWT_EXPIRES_IN`.
4. `lokalkita-backend/src/routes/index.js` — Pemasangan `/api/v1/auth`.
5. `lokalkita-backend/src/app.js` — Injeksi `jwtConfig`, `bcryptRounds`, dan `authRateLimitConfig` ke router.
6. `lokalkita-backend/src/server.js` — Startup runtime mewajibkan `loadRuntimeEnv({ requireDatabase: true, requireJwt: true })`.

### File yang Terkonfirmasi TIDAK Diubah
- Seluruh source code Flutter (`lib/`, `test/`, `pubspec.yaml`) dan konfigurasi Android/Gradle (`android/`).
- Seluruh migrasi SQL Phase 2 (`database/migrations/001`–`007`).
- Seluruh dokumen sebelumnya (`00_` sampai `06_`).
- File `-daet` dan tag Git `mobile-demo-v1.0.0`.

---

## 5. Hasil Live HTTP Verification (`Task M`) — **17 PASS, 0 FAIL**

Pengujian dijalankan langsung terhadap proses server aktual `node src/server.js` (`127.0.0.1:3194`) yang terhubung ke PostgreSQL Supabase menggunakan `DATABASE_URL` (`lokalkita_app`, `TLSv1.3`, `authorized=true`):

| # | Skenario Live HTTP | Hasil | Detail Terverifikasi |
|---|---|---|---|
| 1 | Runtime env & `JWT_SECRET` validation | **PASS** | `configured=true`, panjang >= 32 byte, `expiresIn=24h`, `DATABASE_URL` |
| 2 | Live runtime DB role & TLS | **PASS** | `current_user=lokalkita_app`, `TLSv1.3`, `authorized=true` |
| 3 | `GET /api/v1/ready` | **PASS** | `HTTP 200`, `status: "ready"` |
| 4 | `GET /api/v1/health` | **PASS** | `HTTP 200`, `status: "ok"` |
| 5 | `POST /api/v1/auth/register` (akun sintetis) | **PASS** | `HTTP 201`, email dinormalisasi lowercase, `role: "CUSTOMER"`, tanpa `accessToken`, tanpa `passwordHash` |
| 6 | Verifikasi `password_hash` di PostgreSQL | **PASS** | Tersimpan sebagai bcrypt hash (`$2b$12$`), bukan plaintext |
| 7 | Duplikat email registrasi (case-insensitive) | **PASS** | `HTTP 409 EMAIL_ALREADY_EXISTS` |
| 8 | Injeksi `role: "ADMIN"` pada registrasi publik | **PASS** | `HTTP 403 ROLE_ASSIGNMENT_FORBIDDEN` |
| 9 | Login kredensial salah & email tidak terdaftar | **PASS** | Keduanya mengembalikan `HTTP 401 INVALID_CREDENTIALS` generik |
| 10 | `POST /api/v1/auth/login` (`CUSTOMER`) | **PASS** | `HTTP 200`, `tokenType: "Bearer"`, `role: "CUSTOMER"`, tanpa `passwordHash` |
| 11 | Verifikasi signature & klaim `exp` JWT | **PASS** | `HS256` valid, `ttl=86400s`, `iss=lokalkita-api`, `aud=lokalkita-clients` |
| 12 | `GET /api/v1/auth/me` (`CUSTOMER`) & guard JWT | **PASS** | Tanpa token `401`, token dimodifikasi `401`, token expired `401 TOKEN_EXPIRED`, token valid `200` |
| 13 | `POST /api/v1/auth/login` (`ADMIN` internal) | **PASS** | `HTTP 200`, `tokenType: "Bearer"`, `role: "ADMIN"`, tanpa `passwordHash` |
| 14 | `GET /api/v1/auth/me` (`ADMIN` internal) | **PASS** | `HTTP 200`, `role: "ADMIN"`, tanpa `passwordHash` |
| 15 | Live RBAC & pencegahan privilege escalation | **PASS** | `CUSTOMER->CUSTOMER=200`, `CUSTOMER->ADMIN=403`, `ADMIN->ADMIN=200`, `ADMIN->CUSTOMER=403`, token klaim `ADMIN` palsu milik `CUSTOMER` -> `403` |
| 16 | Pembersihan akun uji sintetis | **PASS** | Hanya baris sintetis `phase4.live.*@example.com` (`role='CUSTOMER'`) yang dihapus |
| 17 | Integritas DB pasca-pembersihan | **PASS** | `activeAdmins=1`, `remainingSynthetic=0`, `categories=5`, `umkm=4`, `products=6` |

---

## 6. Hasil Automated Tests, Regresi, & Keamanan (`Task N`)

| Pemeriksaan | Hasil | Rincian |
|---|---|---|
| `npm --prefix lokalkita-backend test` | **32 PASS, 0 FAIL** | 5 suites: 15 tes auth/RBAC (`tests/auth.test.js`) + 15 tes fondasi Phase 3 + 2 tes integrasi Supabase live (`tests/foundation.test.js`) |
| `npm --prefix lokalkita-backend run db:verify` | **12 PASS, 0 FAIL** | TLSv1.3, 7 migrasi, 4 tabel inti, constraint, seed, RLS/grants, internal ADMIN, dan least-privilege `lokalkita_app` |
| `npm --prefix lokalkita-backend audit` | **0 vulnerabilities** | Tidak ada kerentanan pada seluruh dependency terpasang |
| Inspeksi `git diff` & tag | **BERSIH** | 0 perubahan pada Flutter/Android/Gradle/migrasi SQL/dokumen lama; tag `mobile-demo-v1.0.0` utuh |
| Secret & privacy scan | **BERSIH (0 leak)** | Tidak ada `JWT_SECRET`, password, token, connection string asli, atau nomor pribadi pada file tracked/staged |

---

## 7. Blocker Tersisa & Catatan Operasional

- **Blocker Phase 4:** **Tidak ada** — seluruh acceptance criteria kritis Phase 4 telah terverifikasi lulus.
- **Catatan Operasional (Non-Blocker):**
  - Tetap disarankan merotasi password akun migrasi `postgres` (`MIGRATION_DATABASE_URL`) di Dashboard Supabase yang pernah tertempel saat troubleshooting Phase 2 (tidak memengaruhi runtime role `lokalkita_app` yang menggunakan kredensial acak terpisah).
  - Verifikasi penonaktifan Supabase Data API di Dashboard Supabase tetap menjadi pengecekan manual konsol.
- **Kesiapan Phase 5:** **SIAP** untuk dilanjutkan ke Phase 5 (Admin CRUD & Product Discovery) setelah instruksi eksplisit dari pengguna.
