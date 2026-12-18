# LokalKita — Phase 7.5 Report: Physical Device UAT & Integration Verification

- **Phase:** Phase 7.5 — Physical Device UAT & Integration Verification
- **Actual Status:** `PARTIAL` *(5 alur UI inti terverifikasi langsung pada perangkat fisik; sisa alur UI dihentikan untuk tidak mengganggu aktivitas panggilan/WhatsApp aktif di HP pengguna — lingkungan backend & `adb reverse` tetap siap untuk UAT manual interaktif)*
- **Workspace Root:** `D:\metroinstitutstudent\proyekandroidlokalkita`
- **Backend Directory:** `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend`
- **Verified Baseline Checkpoint:** `eec2a63` (`feat(phase-7): integrate Flutter customer app with verified LokalKita REST API`)
- **Preserved Tag:** `mobile-demo-v1.0.0` (`04e0b3e` / `2cea7ea`)

---

## 1. Environment, Connectivity & APK Configuration

| Komponen | Hasil Verifikasi Aktual |
|---|---|
| **Backend Express Lokal** | Berjalan aktif via `npm --prefix lokalkita-backend start` pada `http://localhost:3000/api/v1` (mode `development`, `TLS strict=true`, runtime role `lokalkita_app`, `JWT HS256`, `expiresIn=24h`) |
| **Health Check** | `GET http://127.0.0.1:3000/api/v1/health` → **HTTP 200** (`{"success":true,"data":{"status":"ok","service":"lokalkita-api",...}}`) |
| **Readiness Check (Supabase)** | `GET http://127.0.0.1:3000/api/v1/ready` → **HTTP 200** (`{"success":true,"data":{"status":"ready","dependencies":{"database":"up"},...}}`) |
| **Perangkat Android Fisik** | `YT4P89TOBEMNLVUW` (`model: 2602DPT53G`, `product: chagall_global`, status `device`, layar `1268x2756`) |
| **ADB Port Forwarding** | `adb reverse tcp:3000 tcp:3000` → **AKTIF** (`UsbFfs tcp:3000 tcp:3000`) |
| **APK Online Mode Terpasang** | `id.lokalkita.lokal_kita`, `versionName=1.0.0` (`versionCode=1`, `minSdk=24`, `targetSdk=36`), `lastUpdateTime=2026-12-19 01:24:39`, ukuran `190,601,955` bytes (`build/app/outputs/flutter-apk/app-debug.apk`), dibangun dengan `--dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1`. Tidak diperlukan rebuild. |
| **Pembersihan Data Sintetis UAT** | Akun uji sintetis `CUSTOMER` (`phase75*@example.com`) telah dibersihkan via koneksi migrasi terisolasi; integritas DB baseline utuh (`active_admins=1`, `remaining_synth_users=0`, `categories=5`, `umkm=4`, `products=6`). |

---

## 2. Physical-Device UI Verification Matrix

> **Catatan Kejujuran Pengujian:** Tabel di bawah memisahkan secara tegas alur yang **benar-benar diamati langsung pada UI perangkat fisik `2602DPT53G`** (diverifikasi melalui hierarki UI aktual dan tangkapan layar perangkat) dari alur yang **belum diverifikasi secara interaktif pada layar HP** (meskipun sudah lulus pada 45 automated Flutter tests dan 12 live HTTP integration checks di Phase 7).

### A. Verified Live on Physical Device UI (`2602DPT53G`)
| # | Alur Pengguna | Status di Perangkat Fisik | Bukti Observasi Aktual |
|---|---|---|---|
| 1 | **Application launch (Online Mode)** | **VERIFIED** | Setelah `pm clear`, peluncuran `MainActivity` masuk `SessionGateScreen` → otomatis diarahkan ke layar `Masuk Konsumen` (memastikan `APP_MODE=online` aktif, bukan Demo Mode). |
| 2 | **Customer registration & form validation** | **VERIFIED** | Validasi lokal ketidakcocokan kata sandi tampil tepat di bawah field (`Konfirmasi kata sandi tidak cocok.`). Pengisian valid memanggil `POST /api/v1/auth/register` (`201 Created`), tidak auto-login, dan kembali ke `Masuk Konsumen`. |
| 3 | **Customer login** | **VERIFIED** | Login dengan akun konsumen sintetis memanggil `POST /api/v1/auth/login`, menyimpan JWT di Android Keystore (`flutter_secure_storage`), dan membuka tab `Beranda`. |
| 4 | **Dynamic homepage (`GET /api/v1/home`)** | **VERIFIED** | Data live Supabase tampil tanpa overflow pada `1268x2756`: header `LokalKita` + `Keluar`, banner hero + kolom pencarian, kartu `Wilayah Populer` (`2 produk · 1 UMKM aktif`), kartu `Profil UMKM` (`Dapur Uni Rani · Kec. Pauh · 2 produk`), 5 kategori dinamis, dan grid 2 kolom `Produk UMKM Pilihan`. |
| 5 | **Product availability rendering (4 status)** | **VERIFIED (on Home grid)** | Seluruh 6 produk seed tampil dengan ke-4 badge ketersediaan (`Tersedia`, `Stok Terbatas`, `Pre-order`, `Habis`); tombol tambah cepat pada `Keripik Sanjai Balado Crisp` (`Habis`) berstatus `enabled=false` (`Stok habis`). |

### B. Unverified Interactively on Physical Device UI *(Dihentikan untuk tidak mengganggu aktivitas panggilan/WhatsApp aktif di HP pengguna)*
Alur berikut **belum diverifikasi melalui interaksi langsung di layar HP** (perlu dijalankan secara manual oleh pengguna menggunakan panduan pada Bagian 4):
- Product catalog (`Katalog` tab), product search (`uni rani`), category filter (`Minuman`), district filter (`Padang Barat`, `Pauh`), combined filters + empty state + `Reset`.
- Product detail screen (`GET /products/:id`, timestamp WIB, produk `OUT_OF_STOCK` detail non-orderable).
- UMKM profile screen (`GET /umkm/:id`, `GET /umkm/:id/products`, `Chat WhatsApp`).
- Shopping cart (`Keranjang`), quantity adjustment, merchant grouping, subtotal calculation (`Rp125.000` → `Rp80.000` & `Rp44.000`).
- Server-side cart validation (`POST /api/v1/cart/validate`), dialog konfirmasi `409 PRICE_CHANGED` (Batal vs Lanjutkan + revalidasi), dan `409 PRODUCT_UNAVAILABLE` di UI HP.
- WhatsApp Click-to-Chat handoff & cart preservation di HP (hanya menggunakan nomor uji berizin; **jangan** membuka chat ke nomor fiktif seed).
- Session restoration setelah tutup paksa aplikasi & buka kembali.
- Logout (`Keluar`), proteksi tombol Back Android, serta isolasi keranjang antar dua akun konsumen.

---

## 3. Discovered Defects & Corrections

- **Blocking / Functional Defects Found:** **Tidak ada** (`0` defect fungsional ditemukan pada seluruh alur yang diverifikasi di perangkat fisik).
- **Code Changes Applied in Phase 7.5:** **Tidak ada** perubahan kode aplikasi Flutter maupun backend; dua perubahan newline lokal tak disengaja pada `test/phase7a_auth_test.dart` dan `test/phase7d_cart_validation_test.dart` telah dikembalikan ke kondisi bersih `eec2a63`.
- **Minor Non-Blocking Visual Observation:** Pada kartu `Wilayah Populer` di Beranda, teks `Kecamatan Padang Utara` terpotong rapi dengan elipsis (`Kecamatan Padang ...`) oleh `TextOverflow.ellipsis` sehingga tidak menyebabkan overflow layout.

---

## 4. Concise Manual Physical-Device UAT Checklist (For User)

Pastikan backend lokal berjalan (`npm --prefix lokalkita-backend start`) dan USB debugging + `adb reverse tcp:3000 tcp:3000` aktif, lalu buka **LokalKita** di HP:

1. **Daftar & Masuk:** Tekan **Daftar** → daftarkan akun konsumen uji baru → pastikan kembali ke layar **Masuk** (tidak auto-login) → masuk dengan akun tersebut.
2. **Beranda & Katalog:** Cek Beranda → pindah ke tab **Katalog** → cari `uni rani` (pastikan hanya Brownies & Bolu) → tekan **Reset** → pilih `Padang Barat` + `Minuman` (Kopi Susu tampil) → ubah ke `Pauh` + `Minuman` (`Produk tidak ditemukan`) → tekan **Reset**.
3. **Detail Produk & Profil UMKM:** Buka **Brownies Cokelat Panggang** (cek harga, status, waktu `WIB`) → tekan **Profil UMKM** (cek `Dapur Uni Rani`, cerita usaha, daftar produk) → tekan Back → tambah `2` Brownies ke keranjang. Cek detail **Keripik Sanjai Balado Crisp** (`Habis`, tombol tambah nonaktif).
4. **Keranjang & Pengelompokan:** Tambahkan `1` Bolu & `2` Kopi Susu → buka tab **Keranjang** → pastikan badge `5`, subtotal `Dapur Uni Rani` = `Rp125.000`, `Kopi Ranah Minang` = `Rp44.000` → kurangi Brownies jadi `1` (`Rp80.000`, Kopi tetap `Rp44.000`). *(Catatan keamanan: jangan tekan `Pesan via WhatsApp` pada UMKM seed fiktif.)*
5. **Validasi Server (`PRICE_CHANGED` / `PRODUCT_UNAVAILABLE`):** Jika ingin menguji langsung di HP, buat produk uji sementara via endpoint Admin (menggunakan nomor uji berizin milik sendiri), ubah harga/status via Admin, lalu tekan **Pesan via WhatsApp** untuk memverifikasi dialog `Harga Produk Diperbarui` (uji **Batal** & **Lanjutkan** tanpa menekan **Kirim** di WhatsApp) serta keutuhan keranjang setelah kembali.
6. **Session Restoration & Logout Isolation:** Tutup paksa aplikasi dari Recent Apps → buka lagi LokalKita (harus langsung masuk ke Beranda tanpa login ulang) → tekan **Keluar** (harus kembali ke layar Masuk dan tombol Back tidak membuka Beranda) → masuk dengan akun konsumen kedua dan pastikan **Keranjang masih kosong**.

---

## 5. Remaining Blockers & Phase 8 Readiness

- **Remaining Blockers:** Verifikasi manual interaktif di layar perangkat fisik untuk alur Katalog/Filter, Detail/Profil, Keranjang/Validasi Server, Session Restoration, dan Logout/Isolasi Akun (Bagian 2B di atas).
- **Readiness for Phase 8:** **Conditional — Siap menuju Phase 8 segera setelah sisa checklist UAT manual pada perangkat fisik di atas dikonfirmasi lulus** oleh pengguna (seluruh automated tests Flutter 45/45, live Flutter-to-Backend E2E 12/12, backend 51/51, DB verify 12/12, dan 5 alur inti perangkat fisik sudah lulus tanpa defect).
