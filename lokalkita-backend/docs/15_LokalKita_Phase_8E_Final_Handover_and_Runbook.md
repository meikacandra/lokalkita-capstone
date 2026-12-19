# LokalKita — Phase 8E: Final Documentation, Handover & Capstone Runbook (`15`)

**Status:** **`COMPLETE`**  
**Versi Rilis:** `v1.0.0+1` (`id.lokalkita.lokal_kita`)  
**Tanggal Finalisasi:** 2026-12-19 (WIB)  
**Repositori GitHub:** `https://github.com/meikacandra/lokalkita-capstone` (branch `master`)  
**Production Cloud API:** `https://lokalkita-capstone-production.up.railway.app/api/v1`  
**Preserved Demo Baseline Tag:** `mobile-demo-v1.0.0` (`2cea7ea`)

---

## 1. Arsitektur Final Sistem LokalKita

```mermaid
flowchart LR
    A["Flutter Android Customer App\n(id.lokalkita.lokal_kita v1.0.0+1)\nHTTPS-Only Release APK"] -->|HTTPS REST API\nJWT Bearer Auth| B["Custom Node.js 22 + Express 5 API\nRailway (Singapore, Railpack)\nTRUST_PROXY=1, Helmet, Rate Limit"]
    A -->|Public HTTPS Read-Only CDN\nWebP 1024x1024| C["Supabase Storage\nBucket: lokalkita-catalog\n(RLS ON, 0 Write/List Policies)"]
    A -->|Click-to-Chat\nwa.me HTTPS| D["WhatsApp Android\n(Konsumen kirim manual)"]
    B -->|TLSv1.3 Verified Pool\nRole: lokalkita_app\nCustom CA cert| E["Supabase PostgreSQL 17.12\n(ap-southeast-1, Singapore)\n4 Core Tables + schema_migrations"]
```

### Prinsip Keamanan & Pemisahan Tanggung Jawab
- **Flutter tidak pernah mengakses PostgreSQL secara langsung** dan tidak menyimpan kredensial database, `JWT_SECRET`, maupun `service_role` key.
- **Custom JWT Auth + RBAC:** Registrasi publik selalu menghasilkan role `CUSTOMER` tanpa auto-login; akun `ADMIN` dibuat secara internal melalui seed terisolasi.
- **Server-Side Cart Validation:** `POST /api/v1/cart/validate` bersifat read-only, memvalidasi harga & ketersediaan terbaru langsung dari PostgreSQL sebelum membuka draf WhatsApp Click-to-Chat, serta menangani `409 PRICE_CHANGED` dan `409 PRODUCT_UNAVAILABLE`.
- **Android Release Hardening:** `allowBackup="false"`, tanpa `usesCleartextTraffic` pada manifest rilis, token disimpan di `flutter_secure_storage`, dan ditandatangani dengan keystore rilis RSA 2048-bit (`APK Signature Scheme v2`).

---

## 2. Dokumentasi Cloud Hosting: Railway & Batasan Trial

| Parameter | Konfigurasi Produksi Terverifikasi |
|---|---|
| **Hosting Provider** | **Railway** *(menggantikan Render atas persetujuan eksplisit karena kendala verifikasi kartu di Render)* |
| **Project / Service** | `loving-adaptation` / `lokalkita-capstone` |
| **Source Repo & Branch** | `meikacandra/lokalkita-capstone` (`master`, deployed commit `7194632`) |
| **Root Directory** | `/lokalkita-backend` |
| **Builder & Runtime** | Railpack — Node.js `22.20.0` |
| **Build / Start Command** | `npm ci` / `npm start` |
| **Region & Replicas** | Southeast Asia (`Singapore`) — `1` replica |
| **Serverless (App Sleeping)** | **Enabled** (container tidur otomatis setelah 5–10 menit idle untuk menghemat kredit) |
| **Healthcheck Path** | `/api/v1/health` *(dikecualikan dari global rate limit pada `NODE_ENV=production`)* |
| **Public HTTPS Base URL** | `https://lokalkita-capstone-production.up.railway.app/api/v1` |
| **TLS & Proxy** | Let's Encrypt `TLSv1.3`, HTTP `301` → HTTPS, `TRUST_PROXY=1`, proteksi anti-spoofing Edge Proxy terverifikasi |
| **Environment Variables (Cloud)** | `NODE_ENV=production`, `TRUST_PROXY=1`, `DB_POOL_MAX=10`, `DATABASE_CA_PATH=./certs/prod-ca-2021.crt`, `DATABASE_URL` (`lokalkita_app`), `JWT_SECRET` (khusus produksi), `JWT_EXPIRES_IN=24h` |
| **Excluded from Cloud Runtime** | `MIGRATION_DATABASE_URL`, `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD` tidak disimpan di Railway runtime |

### Batasan Aktual Railway Trial & Kelayakan Pasca-Trial
- **Biaya Saat Ini:** **`$0` (tanpa upgrade berbayar)** menggunakan akun Railway Trial terverifikasi.
- **Kredit Trial:** Trial Railway menyediakan kredit terbatas (`$5` atau durasi 30 hari, mana yang tercapai lebih dulu). Fitur **Serverless (App Sleeping)** diaktifkan sehingga penggunaan idle sangat minimal, namun permintaan pertama setelah tidur akan mengalami cold-start singkat (~2–5 detik).
- **Kelayakan Pasca-Trial (Post-Trial Free Plan):** Setelah masa/kredit Trial berakhir, kelanjutan hosting tanpa biaya bergantung pada ketentuan **Railway Free Plan** yang berlaku (umumnya kredit bulanan kecil dengan batas resource & sleep otomatis, atau mengharuskan verifikasi akun/metode pembayaran untuk skala lebih besar).
- **Rencana Kontingensi Tanpa Lock-In:** Backend LokalKita menggunakan Node.js + Express standar tanpa dependensi proprietary Railway (`lokalkita-backend/render.yaml` juga tersedia). Jika masa Trial habis setelah evaluasi Capstone, backend dapat dipindahkan ke penyedia PaaS Node.js lain (mis. Koyeb, Fly.io, Render, atau VPS kampus) hanya dengan menyalin `DATABASE_URL` (`lokalkita_app`) + `JWT_SECRET` tanpa perubahan kode, atau dijalankan lokal untuk demo offline/USB.

---

## 3. Dokumentasi Supabase PostgreSQL & Storage

### A. Managed PostgreSQL (`17.12`, Region `ap-southeast-1` Singapore)
- **Skema & Migrasi:** `7` migrasi SQL berversi (`001`–`007`) tercatat di `schema_migrations`:
  - `users` (UUID PK, email normalized lowercase unique, bcrypt hash, role `CUSTOMER`/`ADMIN`)
  - `umkm` (UUID PK, WhatsApp E.164 `10–15` digit tanpa `+`/`08`, kecamatan tanpa prefiks `Kec.`)
  - `categories` (UUID PK, `is_active` guard)
  - `products` (UUID PK, integer Rupiah price, `unit`, 4 status canonical `READY_STOCK`/`LIMITED_STOCK`/`PRE_ORDER`/`OUT_OF_STOCK`, pemisahan `updated_at` vs `availability_updated_at`, FK `ON DELETE RESTRICT`)
- **Keamanan Database:**
  - Koneksi runtime memakai role terbatas **`lokalkita_app`** (`SELECT`/`INSERT`/`UPDATE` pada tabel bisnis saja; `DROP`/`TRUNCATE`/`ALTER`/`DELETE` dan akses `schema_migrations` ditolak `42501`).
  - TLS ketat (`TLSv1.3`, `rejectUnauthorized: true`, custom CA `lokalkita-backend/certs/prod-ca-2021.crt`).
  - RLS aktif pada seluruh 5 tabel; seluruh hak akses `anon`, `authenticated`, dan `PUBLIC` dicabut (`0` privilege, `0` policy permisif).
- **Dataset Demonstrasi Produksi Terverifikasi:** `5` kategori aktif, `4` UMKM fiktif Kota Padang, `6` produk aktif (mencakup seluruh 4 status stok), dan `1` akun `ADMIN` internal.

### B. Supabase Storage & Provenance Foto Produk
- **Bucket:** `lokalkita-catalog` (`public = true`, limit `524,288` B / `512 KB`, allowed MIME: `image/webp`, `image/jpeg`, `image/png`).
- **Keamanan Storage:** RLS aktif pada `storage.buckets` dan `storage.objects`, `0` policy permisif (`policies: []`), anonymous `list` dan `upload` ditolak (**HTTP 400**).
- **Inventaris 6 Gambar Produk (`1024×1024` WebP, EXIF dihapus, terverifikasi HTTP 200 & byte-identical dengan `assets/images/products/`):**
  1. `brownies-cokelat-panggang.webp` (`178.0 KB`) — Brownies Cokelat Panggang (`READY_STOCK`)
  2. `bolu-pisang-raja-lembut.webp` (`144.5 KB`) — Bolu Pisang Raja Lembut (`LIMITED_STOCK`)
  3. `kopi-susu-gula-aren-minang.webp` (`78.6 KB`) — Kopi Susu Gula Aren Minang (`READY_STOCK`)
  4. `keripik-sanjai-balado-crisp.webp` (`100.3 KB`) — Keripik Sanjai Balado Crisp (`OUT_OF_STOCK`)
  5. `totebag-tenun-songket.webp` (`95.3 KB`) — Totebag Tenun Songket (`PRE_ORDER`)
  6. `rendang-daging-sapi-250g.webp` (`222.9 KB`) — Rendang Daging Sapi 250g (`READY_STOCK`)
- **Transparansi Provenance:** Keenam foto disediakan oleh pemilik proyek sebagai **foto produk demonstrasi ilustratif** untuk kebutuhan akademik Capstone (bukan dokumentasi asli UMKM fiktif; catatan label kecil pada foto ilustratif Totebag & botol Kopi Susu didokumentasikan secara jujur pada laporan `13A`). Avatar inisial UMKM (`UR`, `KR`, `UE`, `RM`) dan 5 ikon kategori tetap dipertahankan.

---

## 4. Panduan Setup Pengembang (Mobile & Backend)

### A. Backend Lokal (`lokalkita-backend/`)
1. Salin `lokalkita-backend/.env.example` menjadi `lokalkita-backend/.env` dan isi kredensial lokal (`DATABASE_URL`, `MIGRATION_DATABASE_URL`, `JWT_SECRET`, `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD`). Jangan pernah commit `.env`.
2. Instal dependensi & verifikasi database:
   ```powershell
   npm --prefix lokalkita-backend ci
   npm --prefix lokalkita-backend run db:verify
   npm --prefix lokalkita-backend test
   ```
3. Jalankan server lokal (opsional jika tidak memakai cloud Railway):
   ```powershell
   npm --prefix lokalkita-backend start
   ```

### B. Aplikasi Flutter Android (Root Workspace)
1. **Demo Mode Offline (Data Contoh + 4 Foto Lokal):**
   ```powershell
   flutter run --dart-define=APP_MODE=demo
   ```
2. **Production Online Mode (Langsung ke Cloud Railway HTTPS):**
   ```powershell
   flutter run --dart-define=APP_MODE=online --dart-define=API_BASE_URL=https://lokalkita-capstone-production.up.railway.app/api/v1
   ```
3. **Local Online Mode (USB + `adb reverse tcp:3000 tcp:3000`):**
   ```powershell
   flutter run --dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1
   ```
4. **Build Production Signed Release APK:**
   Pastikan `android/key.properties` dan `C:\Users\ASUS\lokalkita-keystore\lokalkita-release.jks` tersedia secara lokal, lalu jalankan:
   ```powershell
   $env:GRADLE_USER_HOME = 'D:\.gradle'
   flutter build apk --release --dart-define=APP_MODE=online --dart-define=API_BASE_URL=https://lokalkita-capstone-production.up.railway.app/api/v1
   ```
   Output: `build/app/outputs/flutter-apk/app-release.apk` (disalin & diverifikasi sebagai `LokalKita-v1.0.0-production-release.apk`).

---

## 5. Panduan Android Release Signing & Backup Aman

- **Lokasi Keystore Lokal:** `C:\Users\ASUS\lokalkita-keystore\lokalkita-release.jks` (Alias: `lokalkita-release`, RSA 2048-bit, berlaku hingga 6 Mei 2054).
- **Konfigurasi Lokal:** `android/key.properties` (di-ignore Git & dibatasi ACL NTFS `ASUS` + `SYSTEM` saja).
- **SHA-256 Certificate Fingerprint:** `60:1A:52:36:81:79:6A:EC:CB:AB:C3:03:12:EF:9A:D8:A0:E0:BD:50:79:76:37:FE:64:EE:60:BD:DA:E2:4F:EB`.
- **Backup Wajib:** Buat arsip terenkripsi (AES-256) berisi `.jks` dan `key.properties`, simpan di dua media offline terpisah milik pemilik proyek, dan jangan pernah mengunggah ke GitHub atau chat.

---

## 6. Capstone Demonstration Runbook (Panduan Presentasi Sidang & Demo Day)

### A. Instalasi & Verifikasi `scrcpy` (Windows — Resmi Genymobile)
```powershell
# 1. Periksa winget & instalasi resmi scrcpy
winget --version
winget install --exact --id Genymobile.scrcpy

# 2. Buka terminal PowerShell baru, lalu verifikasi PATH & versi
scrcpy --version
```
*(Terverifikasi terpasang pada laptop presentasi: `scrcpy 5.0.1` dengan `SDL 3.4.18` & decoding hardware `direct3d11 / d3d11va`.)*

### B. Prosedur Koneksi Perangkat & Otorisasi USB Debugging
1. Sambungkan HP Android **`2602DPT53G`** (`YT4P89TOBEMNLVUW`) ke laptop menggunakan kabel USB data yang stabil.
2. Pada HP, pastikan **Opsi Pengembang → Debugging USB (USB Debugging)** aktif dan pilih **Izinkan / Selalu izinkan dari komputer ini** jika dialog RSA fingerprint muncul.
3. **Khusus Xiaomi / HyperOS (untuk kontrol mouse & keyboard dari laptop):** aktifkan **Setelan → Setelan Tambahan → Opsi Pengembang → Debugging USB (Setelan keamanan) / USB debugging (Security settings)**. *(Jika opsi ini tidak diaktifkan, video mirroring tetap berjalan normal dan navigasi tetap bisa dilakukan dengan menyentuh layar HP secara langsung.)*
4. Verifikasi perangkat & pastikan tidak ada ketergantungan backend lokal:
   ```powershell
   C:\Android\platform-tools\adb.exe devices -l
   C:\Android\platform-tools\adb.exe -s YT4P89TOBEMNLVUW reverse --list
   ```
   Pastikan `YT4P89TOBEMNLVUW` berstatus `device` dan daftar `reverse` kosong.

### C. Perintah Peluncuran `scrcpy` (Mirroring Layar HP ke Laptop)
```powershell
$env:ADB = 'C:\Android\platform-tools\adb.exe'
scrcpy -s YT4P89TOBEMNLVUW --window-title "LokalKita Demo Day (2602DPT53G)" --stay-awake
```
- Opsi tampilan proyektor yang lebih ringan (opsional): tambahkan `--max-size 1280`
- Opsi mirror-only tanpa injeksi input (jika kendali langsung di layar HP): tambahkan `--no-control`

### D. Kontrol Mouse & Keyboard pada Jendela `scrcpy`
- **Klik kiri / tahan & geser:** Tap / scroll layar aplikasi.
- **Scroll wheel mouse:** Menggulir Katalog, Beranda, Detail Produk, atau Keranjang.
- **Klik kanan atau `Alt + B`:** Tombol **Back** Android.
- **`Alt + H`:** Tombol **Home** Android.
- **`Alt + S`:** App Switcher (Recent Apps).
- **`Ctrl + C` / `Ctrl + V`:** Salin & tempel teks (berguna saat mengetik email demo).
- **Mengetik di keyboard laptop:** Langsung mengisi kolom input Flutter yang sedang fokus.

### E. Troubleshooting Screen Mirroring
- **`adb shell` atau `scrcpy` macet setelah USB idle/sleep:** Jalankan `C:\Android\platform-tools\adb.exe -s YT4P89TOBEMNLVUW reconnect`, tunggu 2 detik, lalu jalankan ulang `scrcpy`.
- **Konflik versi ADB (`adb server version mismatch`):** Selalu set `$env:ADB = 'C:\Android\platform-tools\adb.exe'` sebelum menjalankan `scrcpy`.
- **Klik mouse / ketikan keyboard tidak merespons (`SecurityException: INJECT_EVENTS` pada Xiaomi HyperOS):** Aktifkan **Debugging USB (Setelan keamanan)** di Opsi Pengembang, **atau** biarkan mirroring aktif (`--no-control`) dan operasikan aplikasi langsung dari layar HP.
- **Layar hitam saat mirroring dimulai:** Buka kunci layar HP (`PIN`/sidik jari) — Android menyembunyikan layar kunci/konten terlindungi saat perangkat terkunci.
- **Kabel longgar / disconnect saat presentasi:** Gunakan port USB laptop yang tidak longgar, hindari menggerakkan kabel saat demo, dan tetap aktifkan `--stay-awake`.

### F. Persiapan Cloud 5 Menit Sebelum Demo (Railway Warm-Up & Credit Check)
1. **Bangunkan Railway Serverless (Warm-up Ping):** Karena App Sleeping aktif, permintaan pertama setelah tidur mengalami cold-start ~5 detik (`5,499 ms` terukur), lalu respons hangat ~`100–530 ms`. Jalankan:
   ```powershell
   Invoke-RestMethod https://lokalkita-capstone-production.up.railway.app/api/v1/health
   Invoke-RestMethod https://lokalkita-capstone-production.up.railway.app/api/v1/ready
   ```
   Pastikan keduanya mengembalikan `success: true` dan `database: "up"`.
2. **Periksa Sisa Kredit & Masa Aktif Railway Trial:** Buka Railway Dashboard → proyek **`loving-adaptation`** → **Usage / Billing** untuk memastikan sisa hari Trial & saldo kredit `$5` mencukupi untuk hari presentasi *(jangan upgrade ke paket berbayar)*.
3. Pastikan HP Android (`LokalKita v1.0.0`) terhubung ke internet (Wi-Fi / hotspot stabil) dan WhatsApp terpasang.
4. Siapkan Postman Collection (`lokalkita-backend/postman/LokalKita_API_Collection.postman_collection.json`) bila penguji ingin melihat uji endpoint Admin atau skenario `PRICE_CHANGED`.

### G. Alur Demo Presentasi 5–7 Menit (Production Online Mode)
1. **Autentikasi Nyata (~1 menit):** Buka `LokalKita` → tunjukkan validasi form → daftarkan akun konsumen demo (diarahkan ke Login tanpa auto-login) → masuk dengan akun tersebut.
2. **Beranda & Penemuan Lokal (~1 menit):** Tunjukkan Beranda dinamis (Wilayah Populer `Kecamatan Pauh`, spotlight `Dapur Uni Rani`, 5 kategori, dan `Produk UMKM Pilihan` dengan foto produk HTTPS dari Supabase Storage).
3. **Katalog, Pencarian & Filter (~1 menit):** Buka tab Katalog (6 produk lengkap dengan 4 status stok) → cari `"uni rani"` → kombinasikan filter `Padang Barat` + `Minuman` → tekan `Reset`.
4. **Detail Produk & Profil UMKM (~1 menit):** Buka `Brownies Cokelat Panggang` (harga/unit, timestamp WIB, foto produk) → buka `Profil UMKM` `Dapur Uni Rani` (avatar inisial `UR`, cerita usaha, katalog toko) → kembali ke Detail dan tambah 2 Brownies. Tunjukkan `Totebag Tenun Songket` (`Pre-order`) dan `Keripik Sanjai Balado Crisp` (`Habis`, tombol nonaktif).
5. **Keranjang Multi-UMKM, Validasi Server & WhatsApp Click-to-Chat (~1.5 menit):** Tambah 1 Bolu & 2 Kopi → buka Keranjang (badge `5`, 2 kelompok UMKM: `Dapur Uni Rani Rp125.000` & `Kopi Ranah Minang Rp44.000`) → ubah jumlah untuk melihat subtotal dinamis → tekan `Pesan via WhatsApp` untuk menunjukkan validasi server `POST /api/v1/cart/validate` dan draf pesan WhatsApp siap kirim (**berhenti sebelum menekan Kirim**).
6. **Persistensi Sesi & Keamanan Logout (~30 detik):** Tutup aplikasi & buka kembali (sesi pulih otomatis via `flutter_secure_storage`) → tekan `Keluar` (sesi & keranjang dibersihkan, tombol Back tidak kembali ke Beranda).

### H. Prosedur Kontingensi Offline Demo Mode (Tanpa Menimpa APK Produksi)
- **Status Artefak Saat Ini:**
  - `build/app/outputs/flutter-apk/LokalKita-v1.0.0-production-release.apk` adalah build **Production Online Mode** (`APP_MODE=online` → Railway HTTPS). **Jangan pernah menimpa atau mengubah mode APK ini.**
  - `build/app/outputs/flutter-apk/app-debug.apk` yang ada saat ini berasal dari build Local Online Mode Phase 7.5 (`http://127.0.0.1:3000/api/v1`), **bukan** APK offline Demo Mode.
  - Sumber kode Demo Mode (`SampleProducts`) beserta `4` foto produk WebP lokal (`assets/images/products/*.webp`) tetap terjaga dan lulus `45/45` pengujian.
- **Cara Paling Aman Menjalankan Fallback Offline Jika Internet Kampus Mati Total:**
  1. **Pilihan Utama (Direkomendasikan — tanpa menyentuh HP produksi):** Jalankan Demo Mode secara langsung pada **HP cadangan atau Android Emulator** di laptop:
     ```powershell
     flutter run --dart-define=APP_MODE=demo
     ```
  2. **Pilihan Alternatif (Menyiapkan APK Fallback Terpisah sebelum Demo Day):** Bangun APK debug Demo Mode ke nama file terpisah agar tidak menimpa `LokalKita-v1.0.0-production-release.apk`:
     ```powershell
     $env:GRADLE_USER_HOME = 'D:\.gradle'
     flutter build apk --debug --dart-define=APP_MODE=demo
     Copy-Item build\app\outputs\flutter-apk\app-debug.apk build\app\outputs\flutter-apk\LokalKita-v1.0.0-demo-offline-debug.apk
     ```
     *(Catatan: Karena Application ID sama `id.lokalkita.lokal_kita`, pasang APK fallback ini di perangkat cadangan/emulator agar tidak perlu menghapus APK rilis produksi dari HP utama `2602DPT53G`.)*

---

## 7. Verified Handover Package & Inventaris Dokumentasi

### A. Artefak Rilis & Repositori
- **Signed Production Release APK (Lokal, tidak di-commit ke Git):**
  - Path: `build/app/outputs/flutter-apk/LokalKita-v1.0.0-production-release.apk`
  - Ukuran: `53,080,522` bytes (`50.62 MiB`)
  - SHA-256: `B175605FCADFA635222CA8C1D0FF71309C1CEBA60B51D76EBED4B96F36F5C670`
  - Source Commit: `ba19cdd` | `apksigner` v2: **`Verifies`**
- **Postman Collection:** `lokalkita-backend/postman/LokalKita_API_Collection.postman_collection.json` (seluruh 22 endpoint MVP)
- **SQL Migrations:** `lokalkita-backend/database/migrations/001` – `007` + `database/security/setup_runtime_role.sql`

### B. Indeks Dokumentasi Lengkap (`lokalkita-backend/docs/`)
- `00_LokalKita_Existing_Flutter_Audit.md` & `00A_LokalKita_Phase_0_5_Stabilization_Report.md`
- `01_LokalKita_Backend_Knowledge_Base.md`
- `02_LokalKita_Database_Specification.md`
- `03_LokalKita_API_Contract.md` (22 endpoint MVP)
- `04_LokalKita_Backend_Master_Prompt.md`
- `05` – `10A`: Laporan implementasi Phase 2 hingga Phase 7.5
- `11_LokalKita_Phase_8A_Deployment_Readiness_Report.md`
- `12_LokalKita_Phase_8B_Cloud_Deployment_Report.md` (GitHub & Railway)
- `13_LokalKita_Phase_8C_Cloud_Integration_Report.md` (22/22 HTTPS API + 12/12 Cloud Integration)
- `13A_LokalKita_Pre_Release_Product_Image_Integration_Report.md` (Supabase Storage + 6 WebP)
- `14_LokalKita_Phase_8D_Release_APK_UAT_Report.md` (Signing + Release APK + 20/20 Physical UAT)
- `15_LokalKita_Phase_8E_Final_Handover_and_Runbook.md` *(dokumen ini)*

---

## 8. Ringkasan Verifikasi Regresi Final

Seluruh pengujian akhir diverifikasi lulus tanpa error atau kerentanan:
- **Flutter Static Analysis (`flutter analyze`):** `0 issues`
- **Flutter Automated Tests (`flutter test`):** `45/45 PASS`
- **Backend Automated Tests (`npm --prefix lokalkita-backend test`):** `55/55 PASS` (`15/15` suite)
- **Database Verification (`npm --prefix lokalkita-backend run db:verify`):** `12/12 PASS` (`TLSv1.3`, `lokalkita_app`)
- **Backend Dependency Audit (`npm --prefix lokalkita-backend audit`):** `0 vulnerabilities`
- **Live Cloud API (`GET /health` & `GET /ready`):** `HTTP 200` (Railway Singapore → Supabase `ap-southeast-1`)
- **Physical Device Release UAT (`YT4P89TOBEMNLVUW` / `2602DPT53G`):** `20/20` alur fungsional `PASS`, `6/6` foto produk HTTPS + fallback 404 `PASS`, `0` crash logcat
- **Secret Scan:** `0` kebocoran kredensial, token, password, kunci privat, atau nomor pribadi pada repositori Git

---

## 9. Gerbang Otorisasi Terakhir (**Authorization Gate 4**)

Semua pekerjaan lokal **Phase 8A – 8E** telah selesai dan diverifikasi (`COMPLETE`).  
Publikasi ke remote GitHub (`git push origin master` & push tag rilis `v1.0.0-capstone-release`) serta distribusi APK rilis **ditahan di Authorization Gate 4** hingga mendapat persetujuan eksplisit dari pemilik proyek.
