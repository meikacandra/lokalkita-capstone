# LokalKita — Phase 7.5 Report: Physical Device UAT & Integration Verification

- **Phase:** Phase 7.5 — Physical Device UAT & Integration Verification
- **Actual Status:** `COMPLETE` *(Seluruh 20 alur pengguna terverifikasi langsung pada UI perangkat fisik `YT4P89TOBEMNLVUW` / `2602DPT53G` terhadap backend Express lokal + PostgreSQL Supabase dengan 0 defect fungsional)*
- **Workspace Root:** `D:\metroinstitutstudent\proyekandroidlokalkita`
- **Backend Directory:** `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend`
- **Verified Baseline Checkpoint:** `eec2a63` (`feat(phase-7): integrate Flutter customer app with verified LokalKita REST API`)
- **Preserved Tag:** `mobile-demo-v1.0.0` (`04e0b3e` / `2cea7ea`)

---

## 1. Environment, Connectivity & APK Configuration

| Komponen | Hasil Verifikasi Aktual |
|---|---|
| **Backend Express Lokal** | Berjalan aktif via `npm --prefix lokalkita-backend start` pada `http://localhost:3000/api/v1` (mode `development`, `TLS strict=true`, runtime role `lokalkita_app`, `JWT HS256`, `expiresIn=24h`) |
| **Health Check** | `GET http://127.0.0.1:3000/api/v1/health` → **HTTP 200** (`status: "ok"`, `service: "lokalkita-api"`) |
| **Readiness Check (Supabase)** | `GET http://127.0.0.1:3000/api/v1/ready` → **HTTP 200** (`status: "ready"`, `dependencies.database: "up"`) |
| **Perangkat Android Fisik** | `YT4P89TOBEMNLVUW` (`model: 2602DPT53G`, `product: chagall_global`, status `device`, layar `1268x2756`) |
| **ADB Port Forwarding** | `adb reverse tcp:3000 tcp:3000` → **AKTIF** (`UsbFfs tcp:3000 tcp:3000`) |
| **APK Online Mode Terpasang** | `id.lokalkita.lokal_kita`, `versionName=1.0.0` (`versionCode=1`, `minSdk=24`, `targetSdk=36`), `lastUpdateTime=2026-12-19 01:24:39`, ukuran `190,601,955` bytes (`build/app/outputs/flutter-apk/app-debug.apk`), dibangun dengan `--dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1`. Tidak diperlukan rebuild. |
| **Pembersihan Data Sintetis UAT** | Seluruh produk uji, UMKM uji, dan akun konsumen uji sintetis (`phase75*`, `uat75*`) telah dibersihkan via koneksi migrasi terisolasi; integritas DB baseline utuh (`active_admins=1`, `remaining_synth_users=0`, `categories=5`, `umkm=4`, `products=6`). |

---

## 2. Complete Physical-Device UI Verification Matrix (20 / 20 Verified)

Seluruh alur di bawah ini dieksekusi langsung pada UI aplikasi `id.lokalkita.lokal_kita` di perangkat fisik `2602DPT53G` (`YT4P89TOBEMNLVUW`) dan dikonfirmasi melalui hierarki UI (`uiautomator`) serta inspeksi visual screenshot aktual:

| # | Alur Pengguna | Status di Perangkat Fisik | Bukti Observasi Aktual |
|---|---|---|---|
| 1 | **Application launch** | **PASS** | Setelah `pm clear`, launch masuk `SessionGateScreen` → otomatis ke layar `Masuk Konsumen` (Online Mode). |
| 2 | **Customer registration** | **PASS** | Validasi ketidakcocokan kata sandi tampil tepat di bawah field; pendaftaran valid (`POST /api/v1/auth/register` `201`) kembali ke `Masuk Konsumen` tanpa auto-login. |
| 3 | **Login** | **PASS** | Login konsumen via `POST /api/v1/auth/login` menyimpan JWT di Android Keystore (`flutter_secure_storage`) dan membuka `Beranda`. Juga terverifikasi SnackBar jaringan saat tunnel terputus (`Tidak dapat terhubung ke server LokalKita...`). |
| 4 | **Dynamic homepage** | **PASS** | `GET /api/v1/home` tampil rapi tanpa overflow: hero banner, `Wilayah Populer` (termasuk agregasi live dinamis saat produk sintetis aktif), `Profil UMKM` (`Dapur Uni Rani`), 5 kategori, dan grid `Produk UMKM Pilihan`. |
| 5 | **Product catalog** | **PASS** | Tab `Katalog` memuat produk live dari `GET /api/v1/products`, dropdown `Semua Kecamatan` & `Semua Kategori`, serta tombol `Reset`. |
| 6 | **Product search** | **PASS** | Pencarian `uni rani` menampilkan hanya `Brownies Cokelat Panggang` & `Bolu Pisang Raja Lembut` (`Kopi Susu` tersaring keluar), dan `Reset` memulihkan daftar penuh. |
| 7 | **Category & district filtering** | **PASS** | Filter dropdown `Padang Barat` dan kategori `Minuman` memuat daftar resmi dari server tanpa prefiks `Kec.` pada parameter query. |
| 8 | **Combined filters & empty state** | **PASS** | Kombinasi `Padang Barat` + `Minuman` menampilkan `Kopi Susu Gula Aren Minang`; `Pauh` + `Minuman` menampilkan `Produk tidak ditemukan`; tombol `Reset` memulihkan semua produk. |
| 9 | **Product details** | **PASS** | Detail `Brownies Cokelat Panggang` (`GET /api/v1/products/:id`) menampilkan kategori, `Kec. Pauh, Padang`, `Rp45.000 / kotak`, status `Tersedia`, `Diperbarui: ... WIB`, deskripsi, kartu `Dapur Uni Rani`, pemilih jumlah, dan `Tambah ke Keranjang`. |
| 10 | **UMKM profiles** | **PASS** | `Profil UMKM` dari Detail Brownies memuat `GET /api/v1/umkm/:id` & `GET /api/v1/umkm/:id/products` (`Dapur Uni Rani`, alamat, kontak, `Chat WhatsApp`, `Cerita Usaha`, dan katalog 2 produk); tombol Back kembali ke Detail Brownies. |
| 11 | **Product availability** | **PASS** | Seluruh 4 status tampil (`Tersedia`, `Stok Terbatas`, `Pre-order`, `Habis`). Detail `Keripik Sanjai Balado Crisp` (`Habis`) tetap bisa dibuka dengan tombol aksi nonaktif (`enabled=false`). |
| 12 | **Shopping cart** | **PASS** | Penambahan 2 Brownies + 1 Bolu + 2 Kopi Susu menampilkan badge `5` pada tab `Keranjang` dan seluruh item lengkap pada layar `Keranjang Belanja`. |
| 13 | **Merchant grouping** | **PASS** | Item terkelompok terpisah per UMKM (`Dapur Uni Rani` — `2 produk`, `Kopi Ranah Minang` — `1 produk`). |
| 14 | **Subtotal calculation** | **PASS** | Subtotal terhitung akurat per UMKM (`Dapur Uni Rani`: `Rp125.000`, `Kopi Ranah Minang`: `Rp44.000`). |
| 15 | **Quantity adjustment & Hapus** | **PASS** | Menekan `-` pada Brownies menurunkan jumlah menjadi `1` (tombol `-` otomatis nonaktif), badge menjadi `4`, subtotal `Dapur Uni Rani` menjadi `Rp80.000` sementara `Kopi Ranah Minang` tetap `Rp44.000`; `Hapus` semua item menampilkan `Keranjang masih kosong`. |
| 16 | **Server-side cart validation** | **PASS** | Menggunakan UMKM & produk sintetis sementara (nomor uji berizin milik pengguna; **tidak pernah** membuka chat ke nomor fiktif seed), tombol `Pesan via WhatsApp` memanggil `POST /api/v1/cart/validate` secara otoritatif. |
| 17 | **Unavailable product handling** | **PASS** | Setelah Admin mengubah produk sintetis ke `OUT_OF_STOCK`, menekan `Pesan via WhatsApp` menampilkan SnackBar merah `"Satu atau lebih produk di keranjang tidak tersedia untuk dipesan. (UAT Paket ...)"` dan memblokir pembukaan WhatsApp. |
| 18 | **Price-change confirmation & revalidation + WhatsApp handoff** | **PASS** | Setelah Admin mengubah harga `Rp20.000 → Rp25.000`, muncul dialog `Harga Produk Diperbarui` (`Sebelumnya: Rp20.000`, `Terbaru: Rp25.000 (x2 = Rp50.000)`, `Subtotal sebelumnya: Rp40.000`, `Subtotal terbaru: Rp50.000`). Menekan **Batal** mempertahankan `Rp40.000` dan memblokir WhatsApp. Menekan **Setujui Harga Terbaru** memperbarui keranjang ke `Rp50.000`, memvalidasi ulang (`200 OK`), meluncurkan `com.whatsapp` (tanpa menekan Kirim), dan saat kembali ke LokalKita isi keranjang tetap utuh (`Rp50.000`, badge `2`). *(Catatan observasi jujur: saat `com.whatsapp` terbuka, layar panggilan VoIP aktif di HP sempat menutupi tampilan kotak teks draf di dalam WhatsApp; isi pesan kanonik & URL encoding sendiri telah terverifikasi pada automated Phase 7D tests dan live E2E integration tests.)* |
| 19 | **Session restoration** | **PASS** | Setelah `am force-stop` (tanpa `pm clear`) dan buka ulang aplikasi, `SessionGateScreen` memulihkan JWT dari Android Keystore melalui `GET /api/v1/auth/me` dan langsung masuk ke `Beranda`. |
| 20 | **Logout & account isolation** | **PASS** | Menambahkan item di akun A lalu menekan `Keluar` kembali ke `Masuk Konsumen`, menekan Back Android tidak membuka `Beranda`, dan login menggunakan akun konsumen kedua (B) menampilkan `Keranjang masih kosong`. |

---

## 3. Discovered Defects & Corrections

- **Blocking / Functional Defects Found:** **Tidak ada** (`0` defect fungsional).
- **Code Changes Required in Phase 7.5:** **Tidak ada** perubahan kode sumber Flutter, Android, maupun backend (hanya pembaruan laporan UAT ini).
- **Minor Non-Blocking Observations:**
  1. Pada kartu `Wilayah Populer` di Beranda, nama kecamatan panjang (`Kecamatan Padang Utara`) terpotong rapi dengan elipsis (`Kecamatan Padang ...`) tanpa overflow.
  2. Jika kabel USB mengalami re-enumerate pada pengembangan lokal, `adb reverse tcp:3000 tcp:3000` perlu dijalankan ulang (terkonfirmasi memunculkan SnackBar error koneksi jaringan dengan jelas di layar Login).

---

## 4. Test & Verification Summary

- **Physical Device UAT (`2602DPT53G`):** **20 / 20 alur LULUS** (`0` gagal, `0` defect fungsional).
- **WhatsApp Safety:** Tidak ada chat WhatsApp yang dibuka ke kontak seed fiktif; tidak ada pesan yang dikirim otomatis; tidak ada nomor pribadi yang ditulis ke repositori atau laporan.
- **Database Cleanup & Integrity:** Terverifikasi utuh (`active_admins=1`, `remaining_synth_users=0`, `categories=5`, `umkm=4`, `products=6`).
- **Existing Automated Regression Baselines (Tidak berubah karena 0 perubahan kode):** `flutter analyze` (0 isu), `flutter test` (45/45 lulus), live Flutter-to-Backend E2E (12/12 lulus), backend `npm test` (51/51 lulus), `db:verify` (12/12 lulus).

---

## 5. Remaining Blockers & Phase 8 Readiness

- **Remaining Blockers:** **Tidak ada.**
- **Readiness for Phase 8:** **READY** — Seluruh lapisan backend (Phase 2–6), integrasi Flutter Online Mode (Phase 7), pengujian otomatis & live HTTP, serta UAT interaktif langsung pada perangkat Android fisik (Phase 7.5) telah lulus sepenuhnya. Aplikasi siap memasuki **Phase 8** (persiapan deployment produksi HTTPS & final release).
