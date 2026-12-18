# LokalKita — Phase 8B Report: GitHub & Railway Cloud Deployment

- **Subphase:** Phase 8B — GitHub Repository Integration & Cloud Deployment
- **Actual Status:** **`COMPLETE`**
- **Hosting Provider Change (Authorized):** Render digantikan secara resmi oleh **Railway** (akun Trial terverifikasi tanpa upgrade berbayar) karena kendala verifikasi kartu pembayaran di Render.
- **Workspace Root:** `D:\metroinstitutstudent\proyekandroidlokalkita`
- **Backend Directory:** `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend`

---

## 1. GitHub Repository Integration Verification

| Item | Verified Actual Value |
|---|---|
| **Repository URL** | `https://github.com/meikacandra/lokalkita-capstone` |
| **Owner** | `meikacandra` |
| **Visibility** | `public` *(sesuai konfirmasi eksplisit pengguna: `"saya mau public aja"`)* |
| **Default Branch & HEAD** | `master` @ `7194632bcf0ad3bae1fc90e82c2c590f23c3675c` (`7194632`) |
| **Preserved Tag** | `mobile-demo-v1.0.0` (annotated tag object `04e0b3e` → target commit `2cea7ea`) |
| **Published Tree Check** | `229` entries: Flutter (`lib/`), Backend (`lokalkita-backend/src/`), Docs (`lokalkita-backend/docs/`), Public CA (`lokalkita-backend/certs/prod-ca-2021.crt`) — **`0` sensitive files** (`.env`, `*.jks`, `*.keystore`, `key.properties`, `*.apk`, `node_modules/`, `build/`, `.local_backups/` tidak terpublikasi). |

---

## 2. Railway Cloud Deployment Configuration & Evidence

| Parameter | Actual Verified Configuration |
|---|---|
| **Provider & Plan** | Railway — Trial Account (`\$0` upgrade berbayar; kredit trial `\$5` / 30 hari, batas pasca-trial sesuai ketentuan Free Plan) |
| **Project / Service** | `loving-adaptation` / `lokalkita-capstone` |
| **Source Repository & Branch** | `meikacandra/lokalkita-capstone` — branch `master` (deployed commit `7194632`) |
| **Root Directory** | `/lokalkita-backend` |
| **Builder & Runtime** | Railpack — Node.js `22.20.0` |
| **Build / Start Command** | `npm ci` / `npm start` |
| **Region & Replicas** | Southeast Asia (`Singapore`) — `1` replica |
| **Serverless (App Sleeping)** | Enabled (tidur otomatis setelah 5–10 menit tidak ada trafik keluar, bangun otomatis saat request masuk) |
| **Healthcheck Path** | `/api/v1/health` |
| **Public HTTPS URL** | `https://lokalkita-capstone-production.up.railway.app` |
| **Production API Base URL** | `https://lokalkita-capstone-production.up.railway.app/api/v1` |
| **Database Connectivity** | External Supabase PostgreSQL (`ap-southeast-1`, Singapore) via Supavisor Session Pooler (`port 5432`) menggunakan role runtime terbatas `lokalkita_app` & strict TLS (`DATABASE_CA_PATH=./certs/prod-ca-2021.crt`, `rejectUnauthorized: true`). Tidak ada database baru yang dibuat. |
| **Secrets Protection** | `DATABASE_URL` dan `JWT_SECRET` (khusus produksi, terpisah dari lokal) dimasukkan melalui Railway Variables terenkripsi; tidak ada `MIGRATION_DATABASE_URL`, `SEED_ADMIN_EMAIL`, maupun `SEED_ADMIN_PASSWORD` di cloud runtime. |

---

## 3. Live Cloud Infrastructure & Security Verification

Dieksekusi langsung terhadap `https://lokalkita-capstone-production.up.railway.app`:

| Check | Result | Actual Evidence |
|---|---|---|
| **DNS Resolution** | **PASS** | Resolves to IPv4 `153.52.255.20` |
| **TLS Certificate & Protocol** | **PASS** | `authorized: true`, **`TLSv1.3`**, `TLS_AES_256_GCM_SHA384`, `subjectCN: *.up.railway.app`, Issuer: `Let's Encrypt` (`YE2`), valid `Nov 26 2026 – Feb 24 2027` |
| **HTTP → HTTPS Enforcement** | **PASS** | `http://lokalkita-capstone-production.up.railway.app/api/v1/health` → `HTTP 301` → `https://.../api/v1/health` |
| **`GET /api/v1/health`** | **PASS** | `HTTP 200` (`428 ms` awal, `240 ms` warm), `{"success":true,"data":{"status":"ok","service":"lokalkita-api",...}}`, bebas kebocoran konfigurasi |
| **`GET /api/v1/ready`** | **PASS** | `HTTP 200` (`155 ms`), `{"success":true,"data":{"status":"ready","dependencies":{"database":"up"},...}}` (memverifikasi koneksi live Railway Singapore → Supabase `ap-southeast-1` via `lokalkita_app` & strict TLS) |
| **HTTP Security Headers** | **PASS** | `x-powered-by: null`, `x-content-type-options: nosniff`, `x-frame-options: SAMEORIGIN`, `strict-transport-security: max-age=31536000; includeSubDomains` |
| **CORS Policy** | **PASS** | Untrusted `Origin: https://untrusted.example.com` → `access-control-allow-origin: null` |
| **Rate Limit & Proxy Exemption** | **PASS** | `/api/v1/health` dikecualikan dari global limiter (`NODE_ENV=production`); rute non-health mengembalikan header `ratelimit: limit=100, remaining=98, reset=900` tanpa error `ERR_ERL_*` di balik Railway Edge Proxy (`trustProxy=1`) |

---

## 4. Infrastructure Cost & Known Limitations

- **Actual Cost:** **`\$0` biaya berbayar** (menggunakan Railway Trial credit `\$5`/30 hari + Supabase Free tier + GitHub Free).
- **Known Limitations:**
  - Railway Serverless (App Sleeping) menidurkan container setelah 5–10 menit idle outbound; request pertama sesudahnya mengalami cold-start singkat.
  - Kredit Railway Trial berbatas 30 hari / `\$5`; setelah habis bergantung pada ketentuan Free Plan Railway saat itu.
  - Penyimpanan container bersifat ephemeral (aman karena state persisten sepenuhnya di Supabase PostgreSQL).

---

## 5. Phase 8B Completion Decision

Seluruh kriteria wajib Phase 8B (publikasi GitHub terverifikasi, deployment Railway berhasil, URL HTTPS valid dengan TLSv1.3, `/health` & `/ready` 200 terhadap Supabase runtime role `lokalkita_app`, tanpa layanan berbayar, tanpa kebocoran rahasia) **terpenuhi seluruhnya**. Status Phase 8B: **`COMPLETE`**. Lanjut ke **Phase 8C — HTTPS API & Cloud Integration Verification**.
