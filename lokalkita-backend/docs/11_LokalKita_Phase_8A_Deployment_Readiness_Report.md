# LokalKita — Phase 8A Report: Deployment Readiness and Security Audit

- **Subphase:** Phase 8A — Deployment Readiness and Security
- **Actual Status:** `COMPLETE` *(Phase 8B – 8E berstatus `NOT STARTED` / menunggu Authorization Gate eksternal)*
- **Workspace Root:** `D:\metroinstitutstudent\proyekandroidlokalkita`
- **Backend Directory:** `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend`
- **Initial Verified Baseline:** Branch `master` @ `129306b` (`docs(phase-7.5): mark physical device UAT complete across all 20 flows`), Tag `mobile-demo-v1.0.0` @ `04e0b3e` (`2cea7ea`), `0` remotes, working tree clean, `149` tracked files, repo size `482.50 KiB`.

---

## 1. Deployment Readiness & Linux Compatibility Audit Findings

### Files Inspected
- Repository & ignore rules: `.gitignore`, `git log --all`, `git ls-files`, `git status --ignored`.
- Backend runtime & DB: `lokalkita-backend/package.json`, `package-lock.json`, `.env.example`, `src/server.js`, `src/app.js`, `src/config/env.js`, `src/config/database.js`, `src/routes/index.js`, `src/middlewares/error_handler.js`, `src/modules/auth/auth.routes.js`, `database/config/db_env.js`, `certs/prod-ca-2021.crt`, `tests/foundation.test.js`, serta seluruh 50 file `.js` backend.
- Flutter & Android: `lib/core/config/app_config.dart`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/debug/AndroidManifest.xml`, `android/app/src/debug/res/xml/network_security_config.xml`.

### Audit Results
1. **Linux Portability & Case-Sensitivity:** Seluruh 50 file JavaScript backend dipindai secara statis — `0` path absolut Windows (`C:\`/`D:\`), `0` backslash pada import, `0` ketidakcocokan huruf besar-kecil nama file, dan `BACKEND_ROOT` diselesaikan secara portabel via `fileURLToPath(import.meta.url)`.
2. **Native Dependency (`bcrypt@^6.0.0`):** `bcrypt` v6 menyediakan prebuilt N-API binaries untuk Linux x64 pada Node.js 22 LTS. *(Catatan jujur: eksekusi aktual pada lingkungan Linux belum dijalankan secara lokal karena host adalah Windows; akan diverifikasi empiris saat build Render pada Phase 8B.)*
3. **Critical Render Proxy & Health-Check Findings (Resolved in Phase 8A):**
   - **Reverse Proxy (`trust proxy`):** Sebelumnya `app.js` belum mengatur `trust proxy`. Di balik reverse proxy Render (1 hop), `express-rate-limit` memerlukan `app.set('trust proxy', 1)` agar rate limiting bekerja per IP klien nyata tanpa mempercayai header `X-Forwarded-For` palsu (`trust proxy = true` dilarang).
   - **Render Health-Check Rate-Limit Exemption:** Sebelumnya `globalLimiter` (`100` req / 15 menit) turut membatasi `/api/v1/health`. Health probe periodik Render (~5 detik = 180 req / 15 menit) akan memicu `HTTP 429` dan restart palsu. Diperbaiki dengan mengecualikan `/api/v1/health` dari `globalLimiter` saat `NODE_ENV=production` (tanpa melemahkan tes eksisting).
4. **TLS CA Portability:** `lokalkita-backend/certs/prod-ca-2021.crt` (`1,367` bytes, sertifikat CA publik Supabase tanpa private key) sudah terlacak Git dan dimuat relatif terhadap `BACKEND_ROOT`. Dukungan opsional `DATABASE_CA_CERT` (inline PEM/base64) ditambahkan di `db_env.js` dengan penolakan ketat terhadap `PRIVATE KEY` dan penegakan `rejectUnauthorized: true`.
5. **Android Release Readiness Preview (untuk Phase 8D):** `android/app/build.gradle.kts` saat ini masih menggunakan `signingConfigs.getByName("debug")` untuk `release` — akan ditangani secara aman pada Phase 8D (Authorization Gate 3). Manifest produksi sudah HTTPS-only dan memiliki `android:allowBackup="false"`.

---

## 2. Files Changed in Phase 8A

| File | Perubahan & Tujuan |
|---|---|
| `lokalkita-backend/src/config/env.js` | Menambahkan validasi `TRUST_PROXY` (`0..5`, default `1` di `production` & `0` lokal), `DB_POOL_MAX` (`1..20`, default `10`), dan `skipHealthRateLimit` (`true` di `production`). |
| `lokalkita-backend/src/app.js` | Menerapkan `app.set('trust proxy', trustProxy > 0 ? trustProxy : false)` dan `skip: (req) => skipHealthRateLimit && req.path === '/health'` pada `globalLimiter`. |
| `lokalkita-backend/src/config/database.js` | Mendukung opsi `max` pool dari `DB_POOL_MAX` sambil mempertahankan `role === 'runtime'`, timeout, dan strict TLS. |
| `lokalkita-backend/src/server.js` | Meneruskan `trustProxy`, `skipHealthRateLimit`, dan `dbPoolMax`, serta mencatat ringkasan startup bebas-rahasia. |
| `lokalkita-backend/database/config/db_env.js` | Menambahkan dukungan opsional `DATABASE_CA_CERT` (PEM/base64, menolak private key, selalu `rejectUnauthorized: true`). |
| `lokalkita-backend/.env.example` | Memisahkan secara jelas variabel runtime produksi, migrasi/admin, pengujian opsional, dan menambahkan komentar aman tanpa rahasia. |
| `render.yaml` | Konfigurasi referensi Render Web Service bebas-rahasia (`rootDir: lokalkita-backend`, `region: singapore`, `plan: free`, `autoDeploy: false`, `sync: false` untuk rahasia, tanpa database baru). |
| `lokalkita-backend/tests/deployment_readiness.test.js` | 4 tes otomatis baru memverifikasi default produksi, penolakan `TRUST_PROXY` tidak valid, validasi `DATABASE_CA_CERT`, serta isolasi rate limit `/health` vs `/ready` di balik 1 proxy hop. |
| `lokalkita-backend/docs/11_LokalKita_Phase_8A_Deployment_Readiness_Report.md` | Laporan kesiapan deployment Phase 8A ini. |

---

## 3. Environment Variable Classification (Redacted)

### A. Production Runtime Configuration (Render Web Service — Wajib/Direkomendasikan)
| Variable | Secret? | Production Value / Format | Keterangan |
|---|---|---|---|
| `NODE_VERSION` | Tidak | `22.20.0` | Pin runtime Node.js 22 LTS di Render |
| `NODE_ENV` | Tidak | `production` | Mengaktifkan mode produksi, `TRUST_PROXY=1`, dan exemption `/health` |
| `HOST` | Tidak | `0.0.0.0` | Wajib untuk port binding container Render |
| `PORT` | Tidak | *(diisi otomatis oleh Render)* | Umumnya `10000` di Render |
| `TRUST_PROXY` | Tidak | `1` | Jumlah hop reverse proxy Render (jangan set `true`) |
| `DB_POOL_MAX` | Tidak | `10` | Ukuran maksimum `pg.Pool` runtime |
| `DATABASE_URL` | **YA** | `postgresql://lokalkita_app.<project_ref>:[REDACTED]@<supabase_pooler_host>:5432/postgres` | Role runtime terbatas `lokalkita_app` via Supavisor Session Pooler |
| `DATABASE_CA_PATH` | Tidak | `./certs/prod-ca-2021.crt` | Sertifikat CA publik Supabase (atau gunakan `DATABASE_CA_CERT` opsional) |
| `JWT_SECRET` | **YA** | `[REDACTED — 64-hex random >=256-bit khusus produksi]` | Wajib berbeda dari secret lokal development |
| `JWT_EXPIRES_IN` | Tidak | `24h` | Masa berlaku JWT HS256 |
| `CORS_ORIGINS` | Tidak | *(kosong untuk Android-only; atau origin `https://...` eksplisit di masa depan)* | Tanpa wildcard `*`; Flutter Android native tidak memerlukan browser CORS |
| `RATE_LIMIT_WINDOW_MS` | Tidak | `900000` | Jendela 15 menit |
| `RATE_LIMIT_MAX` | Tidak | `100` | Batas global per IP (kecuali `/api/v1/health`) |
| `AUTH_RATE_LIMIT_MAX` | Tidak | `15` | Batas khusus `/auth/register` & `/auth/login` |
| `BCRYPT_ROUNDS` | Tidak | `12` | Cost factor hashing password |

### B. Database Migration & Administration Only *(TIDAK dipasang di Render Runtime)*
- `MIGRATION_DATABASE_URL`, `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD` — hanya digunakan lokal oleh skrip `db:migrate` / `db:seed:admin`. Terverifikasi tidak dibutuhkan oleh `src/server.js`.

### C. Optional Automated Verification Only
- `SUPABASE_PROJECT_URL`, `SUPABASE_ANON_KEY` — opsional hanya untuk probe Data API pada `verify_database.js`.

### D. Public Flutter Application Configuration (`--dart-define`)
- `APP_MODE=demo|online`, `API_BASE_URL=https://<actual-render-host>/api/v1` — konfigurasi publik, tanpa rahasia database maupun JWT secret.

---

## 4. Supabase PostgreSQL Cloud Connectivity Decision

- **Keputusan:** Mempertahankan database PostgreSQL Supabase existing (`ap-southeast-1`, Singapore) dan koneksi **Supavisor Session Pooler (`*.pooler.supabase.com:5432`)** dengan role terbatas **`lokalkita_app`**.
- **Alasan Teknis:**
  - Koneksi Direct Supabase bersifat IPv6-only pada paket gratis, sedangkan outbound Render menggunakan IPv4. Supavisor Session Pooler port `5432` kompatibel penuh dengan IPv4, mendukung transaksi PostgreSQL, `statement_timeout`, dan `pg.Pool` tanpa batasan prepared statement dari transaction mode (`6543`).
  - Region database (`ap-southeast-1` / Singapore) sejajar dengan region Render **`singapore`**, meminimalkan latensi antar-layanan.
  - Strict TLS (`rejectUnauthorized: true`) tetap ditegakkan dengan CA publik `./certs/prod-ca-2021.crt` (tanpa pernah menggunakan `rejectUnauthorized: false` atau `NODE_TLS_REJECT_UNAUTHORIZED=0`).

---

## 5. Proposed Render Web Service Configuration

- **Service Type:** Web Service (`Node.js`)
- **Repository Root Directory:** `lokalkita-backend`
- **Region:** `singapore`
- **Plan:** `free` *(catatan keterbatasan: spin-down otomatis setelah 15 menit tidak aktif dengan cold start ~30–60 detik; kuota 750 jam instance/bulan per workspace; penyimpanan ephemeral; tanpa SSH shell)*
- **Runtime:** Node.js `22.20.0` (`engines.node: ">=22.0.0"`)
- **Build Command:** `npm ci`
- **Start Command:** `npm start`
- **Health Check Path:** `/api/v1/health` *(terpisah dari `GET /api/v1/ready` untuk kesiapan DB)*
- **Auto-Deploy:** `false` *(manual deploy terkendali sampai disetujui berbeda)*
- **Render Managed DB / Disk / Workers:** **Tidak ada** (`0` layanan berbayar).

---

## 6. Security & Git Exposure Audit Findings

- **Dependency Audit (`npm --prefix lokalkita-backend audit`):** **`found 0 vulnerabilities`**.
- **Application Security Controls Verified:**
  - `helmet()` aktif, `x-powered-by` dimatikan, JSON body limit `100kb`, error handler terpusat bebas stack trace/SQL.
  - Parameterized SQL di seluruh modul; JWT HS256 dengan `issuer`/`audience`/`exp`; bcrypt cost 12; RBAC `CUSTOMER`/`ADMIN`; `password_hash` tidak pernah dikembalikan.
  - CORS allowlist ketat (menolak `*`); native Android client tanpa `Origin` tetap berfungsi; `trust proxy` dibatasi tepat `1` hop.
- **Full Repository & Git History Secret Scan (149 tracked files + seluruh commit `2cea7ea..129306b`):**
  - `0` kebocoran variabel `.env` nyata (`DATABASE_URL`, `MIGRATION_DATABASE_URL`, `JWT_SECRET`, `SEED_ADMIN_*`).
  - `0` private key, `0` real JWT, `0` nomor telepon pribadi, `0` Supabase project ref.
  - `0` file sensitif terlacak (`.env`, `.jks`, `.keystore`, `key.properties`, `.apk`, `.local_backups/` seluruhnya di-ignore `.gitignore`).
  - 2 kecocokan pola URL dummy di `tests/foundation.test.js` dan `tests/cart.test.js` terverifikasi sebagai string fixture sintetis untuk uji redaksi error.

---

## 7. Verification & Regression Test Results

| Pengujian | Hasil | Rincian |
|---|---|---|
| **Local Production Simulation** (`NODE_ENV=production`, tanpa migration/seed env) | **PASS** | Startup bersih (`TLS strict=true`, `trustProxy=1`, tanpa bocor rahasia); `/health` bebas `429` (7x 200); `/ready` = `200` (live Supabase); `/auth/me` tanpa token = `401`; JSON rusak = `400`; rute tak dikenal = `404`; rate limit = `429` per IP di balik `X-Forwarded-For`. |
| **Backend Automated Tests** (`npm --prefix lokalkita-backend test`) | **PASS — 55 / 55** | 15 suites, 0 gagal (51 baseline + 4 tes baru Phase 8A). |
| **Database Verification** (`npm --prefix lokalkita-backend run db:verify`) | **PASS — 12 / 12** | `TLSv1.3`, `authorized=true`, `lokalkita_app` least-privilege utuh. |
| **Dependency Audit** (`npm --prefix lokalkita-backend audit`) | **PASS — 0 vulnerabilities** | Seluruh dependensi produksi & dev bersih. |
| **Flutter Static Analysis** (`flutter analyze`) | **PASS — 0 issues** | Tidak ada file Flutter diubah di Phase 8A. |
| **Flutter Automated Tests** (`flutter test`) | **PASS — 45 / 45** | 28 Demo Mode + 17 Phase 7A–7D lulus. |

---

## 8. Remaining Limitations & Next Action

- **Limitations:** Eksekusi aktual di container Linux Render (termasuk kompilasi/load prebuilt binary `bcrypt` v6 dan konektivitas outbound IPv4 dari Render Singapore ke Supavisor `ap-southeast-1`) baru dapat diverifikasi secara empiris pada **Phase 8B**.
- **Next Authorized Action:** Berhenti di **Authorization Gate 1 — GitHub Publication** untuk meminta persetujuan eksplisit sebelum membuat/menghubungkan repositori GitHub privat dan melakukan `git push`.
