# LokalKita — Phase 8C Report: HTTPS API & Cloud Integration Verification

- **Subphase:** Phase 8C — HTTPS API & Cloud Integration Verification
- **Actual Status:** **`COMPLETE`**
- **Production Cloud Host:** Railway (`loving-adaptation` / `lokalkita-capstone`, Region: Southeast Asia / Singapore, Commit `7194632`)
- **Production API Base URL:** `https://lokalkita-capstone-production.up.railway.app/api/v1`

---

## 1. HTTPS, TLS, Proxy Anti-Spoofing & Operational Latency

- **DNS & TLS:** Resolves IPv4 (`153.52.255.20`), **`TLSv1.3`** (`TLS_AES_256_GCM_SHA384`), sertifikat `Let's Encrypt` valid untuk `*.up.railway.app` (`authorized: true`), redirect otomatis `HTTP 301 → HTTPS`.
- **Railway Forwarded-Header Anti-Spoofing (Empirically Verified):** Dua request berurutan dengan header `X-Forwarded-For` palsu yang berbeda (`198.51.100.11` dan `203.0.113.22`) mencatat `ratelimit remaining` menurun berurutan pada bucket yang sama (`99 → 98`, `sameBucket=true`), membuktikan Railway Edge Proxy menimpa `X-Forwarded-For` klien dan memblokir spoofing IP.
- **Controlled Cloud Latency Measurements (`0%` failure rate):**
  | Endpoint | Observed Latency |
  |---|---|
  | `GET /api/v1/health` (initial / warm) | `428 ms` / `240 ms` |
  | `GET /api/v1/ready` (Supabase `ap-southeast-1` query) | `155–223 ms` |
  | `POST /api/v1/auth/register` (bcrypt 12) | `330 ms` |
  | `POST /api/v1/auth/login` (bcrypt 12) | `371 ms` |
  | `GET /api/v1/auth/me` | `49 ms` |
  | `GET /api/v1/home` | `122 ms` |
  | `GET /api/v1/products` (catalog) | `120 ms` |
  | `GET /api/v1/products/:id` | `37 ms` |
  | `POST /api/v1/cart/validate` | `73 ms` |
- **Cold-Start & Timeout Assessment:** Timeout klien Flutter (`15 detik` di `AppConfig`) memberikan margin besar terhadap latensi warm cloud (< 0.5 detik) maupun cold-start Serverless Railway (setelah 5–10 menit idle outbound). Disarankan melakukan satu request pemanasan `GET /api/v1/health` 1 menit sebelum demo Capstone.

---

## 2. All 22 Approved REST API Endpoints Verification Matrix (22 / 22 PASS)

| # | Method | Endpoint | Auth | Scenario | Expected | Actual | Latency | Result |
|---|---|---|---|---|---|---|---|---|
| 1 | `GET` | `/api/v1/health` | Public | Health check (exempt from prod rate limit) | 200 | 200 | 555 ms | **PASS** |
| 2 | `GET` | `/api/v1/ready` | Public | Live Supabase runtime pool readiness | 200 | 200 | 223 ms | **PASS** |
| 3 | `POST` | `/api/v1/auth/register` | Public | Register synthetic `CUSTOMER` (no token, no hash) + `409` dup + `403` ADMIN injection | 201 | 201 | 330 ms | **PASS** |
| 4 | `POST` | `/api/v1/auth/login` | Public | Login `CUSTOMER` + `ADMIN` + `401` wrong password | 200 | 200 | 371 ms | **PASS** |
| 5 | `GET` | `/api/v1/auth/me` | JWT | Current user profile + `401` missing/invalid/expired JWT | 200 | 200 | 49 ms | **PASS** |
| 6 | `GET` | `/api/v1/home` | JWT | Dynamic homepage aggregation | 200 | 200 | 122 ms | **PASS** |
| 7 | `GET` | `/api/v1/categories` | JWT | 5 active demonstration categories | 200 | 200 | 133 ms | **PASS** |
| 8 | `GET` | `/api/v1/districts` | JWT | 11 official Padang districts | 200 | 200 | 152 ms | **PASS** |
| 9 | `GET` | `/api/v1/products` | JWT | Catalog list + combined `district` & `categoryId` filter | 200 | 200 | 120 ms | **PASS** |
| 10 | `GET` | `/api/v1/products/:id` | JWT | Product detail + `400` bad UUID + `404` nonexistent | 200 | 200 | 37 ms | **PASS** |
| 11 | `GET` | `/api/v1/umkm` | JWT | Active UMKM list (4) | 200 | 200 | 50 ms | **PASS** |
| 12 | `GET` | `/api/v1/umkm/:id` | JWT | UMKM profile detail + `404` nonexistent | 200 | 200 | 73 ms | **PASS** |
| 13 | `GET` | `/api/v1/umkm/:id/products` | JWT | Merchant-scoped active products | 200 | 200 | 173 ms | **PASS** |
| 14 | `POST` | `/api/v1/cart/validate` | JWT | `200 OK` + `409 PRICE_CHANGED` + `409 PRODUCT_UNAVAILABLE` | 200 | 200 | 73 ms | **PASS** |
| 15 | `GET` | `/api/v1/admin/umkm` | `ADMIN` | List UMKM + `403` for `CUSTOMER` | 200 | 200 | 133 ms | **PASS** |
| 16 | `POST` | `/api/v1/admin/umkm` | `ADMIN` | Create isolated synthetic UMKM | 201 | 201 | 171 ms | **PASS** |
| 17 | `PATCH` | `/api/v1/admin/umkm/:id` | `ADMIN` | Update synthetic UMKM | 200 | 200 | 132 ms | **PASS** |
| 18 | `GET` | `/api/v1/admin/umkm/:id` | `ADMIN` | Fetch synthetic UMKM by ID | 200 | 200 | 94 ms | **PASS** |
| 19 | `GET` | `/api/v1/admin/products` | `ADMIN` | List products + `403` for `CUSTOMER` | 200 | 200 | 91 ms | **PASS** |
| 20 | `POST` | `/api/v1/admin/products` | `ADMIN` | Create isolated synthetic product | 201 | 201 | 84 ms | **PASS** |
| 21 | `PATCH` | `/api/v1/admin/products/:id` | `ADMIN` | Update synthetic product price/status | 200 | 200 | 83 ms | **PASS** |
| 22 | `GET` | `/api/v1/admin/products/:id` | `ADMIN` | Fetch synthetic product by ID | 200 | 200 | 77 ms | **PASS** |

---

## 3. Flutter Production Online Mode Configuration & 12 Live Cloud Scenarios

### Compile-Time Configuration (`AppConfig`)
Menggunakan mekanisme `--dart-define` existing di `lib/core/config/app_config.dart` tanpa mengubah arsitektur maupun merusak Demo Mode:
- **Demo Mode (default):** `APP_MODE=demo`
- **Local Online Mode:** `--dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1` (atau `10.0.2.2`)
- **Production Online Mode (Cloud HTTPS):**
  `--dart-define=APP_MODE=online --dart-define=API_BASE_URL=https://lokalkita-capstone-production.up.railway.app/api/v1`
- Tanpa `localhost`, tanpa `10.0.2.2`, tanpa `adb reverse`, tanpa rahasia DB/JWT di dalam aplikasi Flutter, dengan normalisasi `/api/v1` bebas duplikasi.

### 12 Live Flutter-to-Cloud Scenarios (`ApiClient`, `AuthRepository`, `SessionController`, `DiscoveryRepository`, `CartValidationService`, `CartStore`, `WhatsAppOrderLauncher`)
Dieksekusi langsung menggunakan kelas Dart Flutter nyata terhadap `https://lokalkita-capstone-production.up.railway.app/api/v1` **tanpa server Express lokal** (`6 detik`, **12 / 12 PASS**):
1. `GET /health` & `GET /ready` → **PASS**
2. `AuthRepository.register` (konsumen sintetis, tanpa auto-login) → **PASS**
3. Duplikat registrasi `409 EMAIL_ALREADY_EXISTS` → **PASS**
4. Password salah `401 INVALID_CREDENTIALS` → **PASS**
5. Penolakan akun internal `ADMIN` pada Mobile Customer (`ADMIN_ROLE_NOT_ALLOWED`, tanpa menyimpan token) → **PASS**
6. `SessionController.login` + pemulihan sesi `GET /auth/me` → **PASS**
7. Dynamic Discovery (`GET /home`, 5 kategori, 11 kecamatan, pencarian `uni rani`, filter gabungan `Padang Barat` + `Minuman`, paginasi halaman 1 & 2) → **PASS**
8. Detail produk (`unit`, konversi `WibDateFormatter` ke `WIB`) + Profil UMKM (`story`, `address`, katalog produk UMKM) → **PASS**
9. Validasi keranjang (`READY_STOCK` + `PRE_ORDER`) + pembentukan URI & draf WhatsApp kanonik (tanpa mengirim pesan nyata) → **PASS**
10. Perubahan harga live via Admin API → `409 PRICE_CHANGED` + `parsePriceChangedConflict` + pembaruan harga lokal + validasi ulang `200 OK` → **PASS**
11. Produk `OUT_OF_STOCK` → `409 PRODUCT_UNAVAILABLE` → **PASS**
12. `SessionController.logout()` menghapus token & keranjang lokal → **PASS**

### Isolated Cleanup & Regression Confirmation
- Seluruh data uji sintetis Phase 8C dibersihkan terisolasi dan integritas baseline database terkonfirmasi utuh (`active_admins=1`, `remaining_synth_users=0`, `categories=5`, `umkm=4`, `products=6`).
- Tidak ada perubahan kode sumber Flutter maupun backend pada Phase 8C; baseline regresi pada commit `7194632` tetap berlaku penuh (`flutter analyze`: 0 isu, `flutter test`: 45/45 termasuk 28 Demo Mode, backend `npm test`: 55/55, `db:verify`: 12/12).

---

## 4. Phase 8C Completion Decision

Seluruh kriteria wajib Phase 8C (HTTPS TLSv1.3 valid, `/health` & `/ready` 200, 22/22 endpoint API lulus, uji keamanan negatif & anti-spoofing lulus, 12/12 skenario live Flutter-to-Cloud lulus tanpa server lokal, Demo Mode terjaga) **terpenuhi seluruhnya**. Status Phase 8C: **`COMPLETE`**. Lanjut ke **Phase 8D — Android Release Readiness & Signing Configuration**.
