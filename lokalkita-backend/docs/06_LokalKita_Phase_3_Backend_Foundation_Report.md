# LokalKita — Phase 3 Express Backend Foundation Report

**Tanggal:** 18 Desember 2026  
**Status Aktual Phase 3:** **`COMPLETE`**  
**Kesiapan Menuju Phase 4 (Authentication & Authorization):** **SIAP** *(setelah pengisian `JWT_SECRET` di `lokalkita-backend/.env` lokal untuk Phase 4)*

---

## 1. Actual Implementation Status

**`COMPLETE`.** Fondasi server custom backend **Express.js (ESM)** telah dibangun di `lokalkita-backend/src/`, terhubung ke PostgreSQL Supabase melalui shared runtime pool dengan role terbatas **`lokalkita_app`** dan **TLSv1.3 (`authorized=true`, custom CA `prod-ca-2021.crt`)**, diverifikasi melalui **17 automated tests (`17 PASS, 0 FAIL`)**, diverifikasi melalui HTTP nyata pada `http://localhost:3000/api/v1/health` dan `http://localhost:3000/api/v1/ready`, serta lolos regresi database Phase 2 (`12 PASS, 0 FAIL`) tanpa mengubah satu pun file Flutter atau Android.

---

## 2. Files Created and Modified

### File Baru (`14` file)
| Path Relatif | Peran |
|---|---|
| `lokalkita-backend/src/config/env.js` | Validasi konfigurasi runtime berbasis Zod (reuses `database/config/db_env.js`, allowlist CORS anti-wildcard, tanpa mewajibkan `MIGRATION_DATABASE_URL` atau `JWT_SECRET` di Phase 3) |
| `lokalkita-backend/src/config/database.js` | Shared `pg.Pool` untuk role runtime (`DATABASE_URL`, `TLS strict`, pool max 10, timeout terukur, `checkDatabaseReadiness`, `closeDatabasePool`) |
| `lokalkita-backend/src/utils/app_error.js` | Kelas `AppError` terstruktur (`statusCode`, `code`, `message`, `details`) |
| `lokalkita-backend/src/utils/api_response.js` | Helper amplop respons standar (`sendSuccess`, `sendPaginated`, `sendError`) |
| `lokalkita-backend/src/middlewares/validate.js` | Middleware validasi Zod reusable (`body`, `query`, `params`) dengan pemetaan `VALIDATION_ERROR` |
| `lokalkita-backend/src/middlewares/not_found.js` | Handler 404 JSON (`NOT_FOUND`) |
| `lokalkita-backend/src/middlewares/error_handler.js` | Error handler terpusat (`INVALID_JSON`, `PAYLOAD_TOO_LARGE`, `VALIDATION_ERROR`, `AppError`, `INTERNAL_ERROR` tersanitasi tanpa stack trace/SQL/secret) |
| `lokalkita-backend/src/modules/health/health.controller.js` | Controller `GET /health` & `GET /ready` dengan injeksi dependensi `checkReadiness` |
| `lokalkita-backend/src/modules/health/health.routes.js` | Router modul health (`/health`, `/ready`) |
| `lokalkita-backend/src/routes/index.js` | Router root `/api/v1` |
| `lokalkita-backend/src/app.js` | Factory Express `createApp(...)` mandiri (importable oleh Supertest tanpa listen, Helmet, restricted CORS, rate limiter, JSON limit `100kb`) |
| `lokalkita-backend/src/server.js` | Entry point startup HTTP, inisialisasi runtime pool, dan *graceful shutdown* terikat waktu (`SIGINT`/`SIGTERM`) |
| `lokalkita-backend/tests/foundation.test.js` | 17 automated tests (15 unit/mocked + 2 live Supabase runtime DB integration) |
| `lokalkita-backend/docs/06_LokalKita_Phase_3_Backend_Foundation_Report.md` | Laporan implementasi faktual ini |

### File Dimodifikasi (`3` file)
| Path Relatif | Ringkasan Perubahan |
|---|---|
| `lokalkita-backend/package.json` | Menambahkan dependency Phase 3 + `supertest` (dev) serta script `dev`, `start`, `test` (seluruh 7 script Phase 2 dipertahankan) |
| `lokalkita-backend/package-lock.json` | Diperbarui otomatis oleh `npm install` |
| `lokalkita-backend/.env.example` | Menambahkan placeholder `HOST`, `RATE_LIMIT_WINDOW_MS`, `RATE_LIMIT_MAX` (tanpa secret) |

*File yang dipastikan tidak tersentuh:* seluruh `lib/`, `test/`, `android/`, `pubspec.*`, `database/migrations/001`–`007`, `database/seeds/*`, dokumen Phase 0–2, dan tag `mobile-demo-v1.0.0`.

---

## 3. Installed Dependencies and Versions

Runtime: **Node.js `v22.20.0`** (LTS, ESM) · **npm `10.9.3`** · **`npm audit`: `0 vulnerabilities`**.

| Paket | Kategori | Versi (`package-lock.json`) | Catatan |
|---|---|---|---|
| `express` | runtime | `5.3.0` | Web framework REST API |
| `zod` | runtime | `4.6.7` | Validasi env & request schema |
| `helmet` | runtime | `9.0.0` | HTTP security headers |
| `cors` | runtime | `2.8.6` | Allowlist CORS browser terbatas |
| `express-rate-limit` | runtime | `8.7.6` | Rate limiting global `/api/v1` (named export `rateLimit`) |
| `pg` | runtime *(Phase 2)* | `8.23.1` | Shared runtime `pg.Pool` |
| `dotenv` | runtime *(Phase 2)* | `18.0.10` | Loader `.env` lokal |
| `bcrypt` | runtime *(Phase 2)* | `6.0.0` | Tetap terpasang untuk admin provisioning & Phase 4 |
| `supertest` | devDependency | `7.3.2` | Pengujian HTTP Express bersama Node Test Runner |

---

## 4. Backend Architecture

Modular monolith sederhana di `lokalkita-backend/src/`:
- **`app.js` terpisah dari `server.js`:** `createApp(...)` tidak memanggil `listen()`, sehingga seluruh test middleware/endpoint dapat mengimpor app langsung dengan dependency injection (`checkReadiness`).
- **Pemisahan Kredensial:** Runtime pool hanya menerima `config.database` dengan `role: 'runtime'` (`DATABASE_URL` → `lokalkita_app`), terisolasi total dari `MIGRATION_DATABASE_URL`.
- **Alur Middleware:** `x-powered-by` disabled → `helmet()` → restricted `cors()` (allow native requests tanpa `Origin`, allowlist eksplisit untuk browser) → global `rateLimit` pada `/api/v1` → `express.json({ limit: '100kb' })` → `/api/v1` router → `notFoundMiddleware` (`404`) → `errorHandlerMiddleware`.

---

## 5. Configuration Validation Results

- Validasi runtime env (`src/config/env.js`) terverifikasi sukses:
  - Terkonfigurasi di `.env` lokal: `NODE_ENV`, `PORT`, `DATABASE_URL`, `DATABASE_CA_PATH`, `JWT_EXPIRES_IN`, `CORS_ORIGINS` (1 allowlist origin).
  - Belum diisi (non-blocking untuk Phase 3): `JWT_SECRET` (disiapkan untuk Phase 4), `SUPABASE_PROJECT_URL`, `SUPABASE_ANON_KEY`.
  - `parseCorsOrigins` terverifikasi menolak wildcard `"*"` dan URL origin tidak valid.
  - Startup server tidak memerlukan `MIGRATION_DATABASE_URL`, `SEED_ADMIN_EMAIL`, atau `SEED_ADMIN_PASSWORD`.

---

## 6. Runtime Database Connectivity

- Verifikasi preflight (`npm --prefix lokalkita-backend run db:check:runtime`) dan live integration test (`tests/foundation.test.js` #16–#17):
  - **PostgreSQL:** `17.12` (Supabase Session Pooler).
  - **Role aktif:** `lokalkita_app` (bukan `postgres` / superuser).
  - **TLS:** `TLSv1.3 (authorized=true)` menggunakan CA tepercaya `certs/prod-ca-2021.crt` (`rejectUnauthorized: true`).
  - **Akses tabel bisnis:** `SELECT` berhasil pada `categories` (>=5), `umkm` (>=4), `products` (>=6), dan `users` (>=1).

---

## 7. Actual Health Endpoint Result

- **Request:** `GET http://localhost:3000/api/v1/health` (server lokal nyata)
- **HTTP Status:** `200 OK`
- **Headers Terverifikasi:** `x-powered-by: null` (dihapus), `x-content-type-options: nosniff`
- **Actual Body:**
  ```json
  {"success":true,"data":{"status":"ok","service":"lokalkita-api","timestamp":"2026-12-18T15:50:50.770Z"}}
  ```

---

## 8. Actual Readiness Endpoint Result

- **Request:** `GET http://localhost:3000/api/v1/ready` (server lokal nyata menuju Supabase `lokalkita_app`)
- **HTTP Status:** `200 OK`
- **Actual Body:**
  ```json
  {"success":true,"data":{"status":"ready","dependencies":{"database":"up"},"timestamp":"2026-12-18T15:50:51.737Z"}}
  ```
- **Failure Path (Teruji pada Automated Test #4):** Mengembalikan `503 Service Unavailable` dengan `{ "success": false, "error": { "code": "SERVICE_UNAVAILABLE", "message": "Layanan sementara tidak siap menerima permintaan.", "details": [] } }` tanpa membocorkan connection string/hostname/error DB.

---

## 9. Security Middleware Verification

Terverifikasi otomatis pada `tests/foundation.test.js`:
- **Helmet & Header Hardening:** `x-powered-by` tidak dikirim; `x-content-type-options: nosniff` dan `content-security-policy` hadir.
- **Restricted CORS:** Origin di allowlist (`http://localhost:5173`) mendapat `Access-Control-Allow-Origin`; origin tak diizinkan (`https://untrusted.example.com`) tidak mendapat header CORS; permintaan native tanpa header `Origin` (Flutter/Postman) tetap berjalan `200`.
- **Body Limit & Malformed JSON:** Payload `> 100kb` ditolak `413 PAYLOAD_TOO_LARGE`; JSON rusak ditolak `400 INVALID_JSON`.
- **Rate Limiting:** Permintaan berlebih ditolak `429 RATE_LIMITED` dalam amplop JSON standar.
- **Error Sanitization:** Error tak terduga mengembalikan `500 INTERNAL_ERROR` tanpa stack trace, query SQL, atau token/secret.

---

## 10. Automated Test Results

- **Command:** `npm --prefix lokalkita-backend test` (`node --test tests/*.test.js`)
- **Hasil:** **`17 PASS, 0 FAIL`** (`2 suites`, `0 skipped`, `0 warnings`, durasi `2,00 detik`):
  - **Suite 1 — Unit & Mocked Dependency Tests:** `15/15 PASS` (`/health` 200 & saat DB down, `/ready` 200 & 503 tersanitasi, `404`, `400 INVALID_JSON`, `413 PAYLOAD_TOO_LARGE`, Helmet & no `x-powered-by`, CORS allow/deny/no-Origin, `429 RATE_LIMITED`, `500` tersanitasi, middleware `validateRequest` Zod, `parseCorsOrigins`).
  - **Suite 2 — Live Runtime Database Integration (`lokalkita_app`):** `2/2 PASS` (`GET /api/v1/ready` `200` terhadap Supabase nyata, verifikasi `current_user = lokalkita_app` & akses baca 4 tabel bisnis).

---

## 11. Live Integration & Regression Verification

- **Server Lokal Nyata (`node src/server.js`):** Berhasil listen pada `http://localhost:3000/api/v1`, mengonfirmasi `DATABASE_URL` + `TLS strict=true`, merespons `200` pada `/health` dan `/ready` tanpa mencetak secret apa pun, serta berhenti bersih saat `SIGTERM` (`SERVER_STOPPED_CLEANLY=true`).
- **Regresi Phase 2 (`npm --prefix lokalkita-backend run db:verify`):** **`12 PASS, 0 FAIL`** (skrip migrasi, seed, constraint, runtime role, dan RLS seluruhnya tetap utuh).

---

## 12. Available npm Commands (`lokalkita-backend/`)

| Command | Fungsi |
|---|---|
| `npm run dev` | Menjalankan server Express dalam mode development dengan `node --watch` |
| `npm start` | Menjalankan server Express produksi (`node src/server.js`) |
| `npm test` | Menjalankan seluruh automated tests (`node --test tests/*.test.js`) |
| `npm run db:check` | Cek koneksi & TLS PostgreSQL menggunakan `MIGRATION_DATABASE_URL` |
| `npm run db:check:runtime` | Cek koneksi & TLS PostgreSQL menggunakan `DATABASE_URL` (`lokalkita_app`) |
| `npm run db:migrate` | Menjalankan migrasi SQL berversi (`001`–`007`) secara transaksional |
| `npm run db:provision:runtime` | Membuat/menyinkronkan role runtime terbatas `lokalkita_app` |
| `npm run db:seed` | Mengisi data simulasi tersanitasi (idempoten, diblokir di production) |
| `npm run db:seed:admin` | Provisioning akun `ADMIN` internal dari `.env` lokal |
| `npm run db:verify` | Menjalankan 12 pemeriksaan verifikasi skema, constraint, & keamanan DB |

---

## 13. Git Checkpoint

- Dibuat pada root repository tunggal (`D:\metroinstitutstudent\proyekandroidlokalkita`, tanpa push ke remote).
- `.env` dan `node_modules/` tetap ter-ignore; `0` secret/kredensial/data pribadi di staged diff; tag `mobile-demo-v1.0.0` dan commit Phase 2 (`56a04f6`) tetap utuh.

---

## 14. Remaining Issues

- **Persiapan Phase 4 (`JWT_SECRET`):** Variabel `JWT_SECRET` di `lokalkita-backend/.env` masih kosong (memang tidak dibutuhkan pada Phase 3, tetapi wajib diisi dengan string acak kuat >= 32 karakter sebelum memulai Phase 4 Authentication).
- **Kebersihan Operasional dari Phase 2:** Pengingat non-blocking untuk merotasi password `postgres` pada `MIGRATION_DATABASE_URL` dan memastikan toggle Data API nonaktif di dashboard Supabase.

---

## 15. Readiness for Phase 4

**SIAP MEMASUKI PHASE 4 (Authentication & Authorization).** Fondasi Express, runtime pool terbatas, TLS ketat, middleware keamanan, validasi Zod, amplop respons standar, `/health`, `/ready`, dan automated test suite (`17/17`) seluruhnya lulus dan terverifikasi.
