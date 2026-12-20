# LokalKita — Aplikasi Konsumen Android & Custom REST Backend

LokalKita adalah aplikasi katalog digital UMKM Kota Padang dengan fitur penemuan produk lokal, keranjang belanja per UMKM, validasi harga & ketersediaan sisi server, serta pemesanan melalui WhatsApp Click-to-Chat.

- **Production Cloud API (Railway — Singapore):** `https://lokalkita-capstone-production.up.railway.app/api/v1`
- **Database & Catalog Imagery:** PostgreSQL 17.12 & Supabase Storage (`lokalkita-catalog`, public-read HTTPS WebP)
- **Android Package:** `id.lokalkita.lokal_kita` (`v1.0.1+2`, minSdk 24 / Android 7.0+)

## Struktur Proyek

- `/` — Aplikasi Flutter Android Konsumen (`lib/`, `android/`, `assets/images/products/`, `test/`)
- `lokalkita-backend/` — Custom REST API (Node.js 22 ESM + Express 5 + PostgreSQL Supabase via `pg`)
- `docs/` — Laporan rilis pasca-peluncuran (`LOKALKITA_V1_0_1_POST_RELEASE_AND_UX_UPDATE_REPORT.md`)
- `lokalkita-backend/docs/` — Dokumentasi arsitektur, kontrak API, laporan verifikasi, dan Capstone Runbook (`00` – `15`)
- `lokalkita-backend/postman/` — Koleksi Postman lengkap untuk 22 endpoint MVP

---

## Prasyarat Lokal

- Flutter SDK & Android SDK (`adb`, Build-Tools)
- Node.js LTS (`>= 20`, diuji pada `v22.20.0`) & npm
- File konfigurasi lokal `lokalkita-backend/.env` (lihat `lokalkita-backend/.env.example`; jangan pernah commit `.env`)
- Pada Windows dengan ruang disk `C:` terbatas, arahkan cache Gradle ke `D:\.gradle`:
  ```powershell
  $env:GRADLE_USER_HOME = 'D:\.gradle'
  ```

---

## 1. Menjalankan Backend Lokal

```powershell
cd lokalkita-backend
npm ci
npm start
```

Verifikasi kesiapan server (default `http://127.0.0.1:3000`, atau produksi Railway):
- `GET /api/v1/health`
- `GET /api/v1/ready`

---

## 2. Menjalankan & Mem-build Aplikasi Flutter

Aplikasi mendukung mode runtime melalui `--dart-define`:

### A. Production Online Mode (Cloud Railway HTTPS — Tanpa Server Lokal)
```powershell
flutter run --dart-define=APP_MODE=online --dart-define=API_BASE_URL=https://lokalkita-capstone-production.up.railway.app/api/v1
```

### B. Demo Mode (Default — Offline / Data Contoh + Aset WebP Lokal)
```powershell
flutter run
# atau eksplisit:
flutter run --dart-define=APP_MODE=demo
```

### C. Local Online Mode — Android Emulator / Perangkat Fisik
- **Emulator Android (`10.0.2.2`):**
  ```powershell
  flutter run --dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
  ```
- **Perangkat Fisik via USB (`adb reverse tcp:3000 tcp:3000`):**
  ```powershell
  adb reverse tcp:3000 tcp:3000
  flutter run --dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1
  ```

### D. Build Production Signed Release APK
Membutuhkan `android/key.properties` lokal yang menunjuk ke release keystore di luar repositori Git (debug signing dilarang untuk build release):
```powershell
$env:GRADLE_USER_HOME = 'D:\.gradle'
flutter build apk --release --dart-define=APP_MODE=online --dart-define=API_BASE_URL=https://lokalkita-capstone-production.up.railway.app/api/v1
```
Output: `build/app/outputs/flutter-apk/app-release.apk` (APK tidak di-commit ke Git).

> **Catatan Keamanan Jaringan:** Cleartext HTTP pada Android hanya diizinkan pada build **debug** secara terbatas untuk host lokal (`127.0.0.1`, `localhost`, `10.0.2.2`) melalui `android/app/src/debug/res/xml/network_security_config.xml`. Build release mewajibkan HTTPS (`allowBackup="false"`).

---

## 3. Pengujian & Verifikasi

```powershell
# Flutter static analysis & unit/widget tests
flutter analyze
flutter test

# Backend automated tests, database verification & security audit
npm --prefix lokalkita-backend test
npm --prefix lokalkita-backend run db:verify
npm --prefix lokalkita-backend audit
```

---

## 4. Dokumentasi Handover & Demo Runbook

Lihat panduan lengkap arsitektur produksi, konfigurasi Railway & Supabase, prosedur backup keystore, serta skenario presentasi sidang Capstone pada:
- `lokalkita-backend/docs/14_LokalKita_Phase_8D_Release_APK_UAT_Report.md`
- `lokalkita-backend/docs/15_LokalKita_Phase_8E_Final_Handover_and_Runbook.md`
