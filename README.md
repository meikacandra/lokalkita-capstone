# LokalKita — Aplikasi Konsumen Android & Custom REST Backend

LokalKita adalah aplikasi katalog digital UMKM Kota Padang dengan fitur penemuan produk lokal, keranjang belanja per UMKM, validasi harga & ketersediaan sisi server, serta pemesanan melalui WhatsApp Click-to-Chat.

## Struktur Proyek

- `/` — Aplikasi Flutter Android Konsumen (`lib/`, `android/`, `test/`)
- `lokalkita-backend/` — Custom REST API (Node.js ESM + Express 5 + PostgreSQL Supabase via `pg`)
- `lokalkita-backend/docs/` — Dokumentasi arsitektur, kontrak API, dan laporan implementasi (Phase 0 – Phase 7)

---

## Prasyarat Lokal

- Flutter SDK & Android SDK (`adb`)
- Node.js LTS (`>= 20`) & npm
- File konfigurasi lokal `lokalkita-backend/.env` (lihat `lokalkita-backend/.env.example`; jangan pernah commit `.env`)
- Pada Windows dengan ruang disk `C:` terbatas, arahkan cache Gradle ke `D:\.gradle`:
  ```powershell
  $env:GRADLE_USER_HOME = 'D:\.gradle'
  ```

---

## 1. Menjalankan Backend Lokal

```powershell
cd lokalkita-backend
npm start
```

Verifikasi kesiapan server (default `http://127.0.0.1:3000`):
- `GET http://127.0.0.1:3000/api/v1/health`
- `GET http://127.0.0.1:3000/api/v1/ready`

---

## 2. Menjalankan Aplikasi Flutter

Aplikasi mendukung dua mode runtime melalui `--dart-define`:

### A. Demo Mode (Default — Offline / Data Contoh)
```powershell
flutter run
# atau eksplisit:
flutter run --dart-define=APP_MODE=demo
```

### B. Online Mode — Android Emulator
Gunakan `10.0.2.2` agar emulator mengakses backend host Windows:
```powershell
flutter run --dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

### C. Online Mode — Perangkat Android Fisik (USB Debugging + ADB Reverse)
1. Jalankan backend lokal di port `3000`.
2. Aktifkan port forwarding USB:
   ```powershell
   adb reverse tcp:3000 tcp:3000
   adb reverse --list
   ```
3. Jalankan aplikasi dalam Online Mode mengarah ke `127.0.0.1`:
   ```powershell
   flutter run --dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1
   ```

### D. Build APK Debug Online Mode
```powershell
$env:GRADLE_USER_HOME = 'D:\.gradle'
flutter build apk --debug --dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1
```
Output APK: `build/app/outputs/flutter-apk/app-debug.apk`

> **Catatan Keamanan Jaringan:** Cleartext HTTP pada Android hanya diizinkan pada build **debug** secara terbatas untuk host lokal (`127.0.0.1`, `localhost`, `10.0.2.2`) melalui `android/app/src/debug/res/xml/network_security_config.xml`. Build release tetap mewajibkan HTTPS.

---

## 3. Pengujian & Verifikasi

### Flutter (Static Analysis & Widget/Unit Tests)
```powershell
flutter analyze
flutter test
```

### Backend & Database Verification
```powershell
npm --prefix lokalkita-backend test
npm --prefix lokalkita-backend run db:verify
```
