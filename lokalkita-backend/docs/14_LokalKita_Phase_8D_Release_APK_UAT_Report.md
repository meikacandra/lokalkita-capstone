# LokalKita — Phase 8D: Release APK Build, Signing & Physical Device UAT Report (`14`)

**Status:** **`COMPLETE`**  
**Tanggal Build & Verifikasi:** 2026-12-19 (WIB) / 2026-12-18–19 (UTC)  
**Branch / Release Source Commit:** `master` @ **`ba19cdd`** (`chore(android): configure secure release signing via key.properties`)  
**Parent Image Checkpoint:** `60f059c` (`feat(catalog): integrate optimized product imagery`)  
**Deployed Backend Commit:** `7194632` (Railway — `https://lokalkita-capstone-production.up.railway.app/api/v1`)  
**Baseline Tag:** `mobile-demo-v1.0.0` (`2cea7ea`, terjaga)

---

## 1. Release Signing Keystore & Keamanan Kredensial Lokal (`PASS`)

| Parameter | Nilai Terverifikasi |
|---|---|
| **Keystore Location** | `C:\Users\ASUS\lokalkita-keystore\lokalkita-release.jks` *(di luar repositori Git)* |
| **Keystore Size / Format** | `2,862` bytes (`PKCS12`) |
| **Key Alias** | `lokalkita-release` |
| **Algorithm & Key Size** | `RSA` (`2048`-bit), signature `SHA384withRSA` |
| **Validity** | `10,000` hari (`2026-12-19` s.d. `2054-05-06`) |
| **Certificate DN (Owner)** | `CN=LokalKita Capstone, OU=Mobile Engineering, O=LokalKita Capstone, L=Padang, ST=Sumatera Barat, C=ID` |
| **Certificate SHA-256 Fingerprint** | `60:1A:52:36:81:79:6A:EC:CB:AB:C3:03:12:EF:9A:D8:A0:E0:BD:50:79:76:37:FE:64:EE:60:BD:DA:E2:4F:EB` |
| **Signing Config File** | `android/key.properties` *(terverifikasi di-ignore oleh `android/.gitignore` dan root `.gitignore`)* |
| **Password Security** | 32 karakter acak URL-safe (`192`-bit entropi), tidak pernah dicetak ke terminal, log, chat, maupun laporan |
| **NTFS Access Control (`icacls`)** | Inheritance dihapus; akses dibatasi hanya untuk user `ASUS:(F)` dan `SYSTEM:(F)` pada folder keystore, file `.jks`, dan `android/key.properties` |
| **Gradle Enforcement** | `android/app/build.gradle.kts` mewajibkan `android/key.properties` pada build `Release` dan menolak fallback ke `debug` signing |

### Prosedur Backup Offline / Terenkripsi Keystore (Wajib Dilakukan Pemilik Proyek)
1. Salin `C:\Users\ASUS\lokalkita-keystore\lokalkita-release.jks` dan `D:\metroinstitutstudent\proyekandroidlokalkita\android\key.properties` ke arsip terenkripsi (mis. `7-Zip` AES-256 dengan passphrase master terpisah) atau password manager terenkripsi milik pemilik proyek.
2. Simpan salinan arsip terenkripsi tersebut di minimal **dua media offline/terpisah** (mis. flashdisk terenkripsi pribadi + vault pribadi non-publik).
3. **Jangan pernah** mengunggah `.jks`, `key.properties`, atau password signing ke GitHub, email tidak terenkripsi, grup chat, atau repositori publik.

---

## 2. Final Production Release APK Build & Verifikasi Artefak (`PASS`)

### Perintah Build Aktual
```powershell
$env:GRADLE_USER_HOME = 'D:\.gradle'
flutter build apk --release --dart-define=APP_MODE=online --dart-define=API_BASE_URL=https://lokalkita-capstone-production.up.railway.app/api/v1
```

### Metadata & Verifikasi Artefak Release APK

| Item Verifikasi | Hasil Terverifikasi |
|---|---|
| **Output File Path** | `D:\metroinstitutstudent\proyekandroidlokalkita\build\app\outputs\flutter-apk\LokalKita-v1.0.0-production-release.apk` |
| **Source Commit** | `ba19cdd` (working tree bersih saat build) |
| **APK File Size** | `53,080,522` bytes (`50.62 MiB`) |
| **APK SHA-256 Checksum** | `B175605FCADFA635222CA8C1D0FF71309C1CEBA60B51D76EBED4B96F36F5C670` |
| **Application ID / Package** | `id.lokalkita.lokal_kita` |
| **Application Label** | `LokalKita` |
| **Version Name / Code** | `1.0.0` / `1` (`1.0.0+1`) |
| **Android Compatibility** | `minSdkVersion=24` (Android 7.0+), `targetSdkVersion=36`, `compileSdkVersion=36` |
| **Manifest Security Flags** | `allowBackup=false`, `android.permission.INTERNET`, tanpa `debuggable`, tanpa `usesCleartextTraffic`, tanpa `networkSecurityConfig` (HTTPS-only) |
| **apksigner Result** | **`Verifies`** — APK Signature Scheme v2: `true`, Signers: `1` |
| **Signer SHA-256 Digest** | `601a523681796aeccbabc30312ef9ad8a0e0bd50797637fe64ee60bddae24feb` *(identik 100% dengan keystore rilis; bukan debug key)* |
| **Bundled Product Assets** | `6/6` file WebP terverifikasi di `assets/flutter_assets/assets/images/products/` dengan ukuran byte identik |
| **Git Ignore Check** | Terverifikasi di-ignore oleh `.gitignore` (`/build/` dan `*.apk`) |
| **Debug Artifact Preserved** | `build\app\outputs\flutter-apk\app-debug.apk` (`190,601,955` bytes) tetap utuh |

---

## 3. Verifikasi Instalasi pada Perangkat Fisik (`PASS`)

- **Perangkat Terotorisasi:** Serial `YT4P89TOBEMNLVUW` | Model `2602DPT53G` (`chagall_global`)
- **Lingkungan Produksi Murni (Cloud-Only):**
  - `adb reverse --list`: **KOSONG** (tidak ada terowongan USB lokal)
  - Port lokal `3000`: **TIDAK AKTIF** (tidak ada Express server lokal)
  - Seluruh permintaan API aplikasi langsung menuju `https://lokalkita-capstone-production.up.railway.app/api/v1` dan gambar dimuat langsung dari Supabase Storage HTTPS (`lokalkita-catalog/products/*.webp`).
- **Instalasi:** APK disalin ke `/sdcard/Download/LokalKita-v1.0.0-production-release.apk` (verifikasi `sha256sum` identik `b175605f...`) dan dipasang langsung di perangkat oleh pemilik perangkat karena kebijakan HyperOS `Install via USB`.
- **Verifikasi `dumpsys package id.lokalkita.lokal_kita`:**
  - `versionCode=1 minSdk=24 targetSdk=36`, `versionName=1.0.0`
  - `signatures=PackageSignatures{... version:2}`
  - `pkgFlags=[ HAS_CODE ALLOW_CLEAR_USER_DATA ]` (**tanpa `DEBUGGABLE`**)

---

## 4. Hasil UAT Fungsional Perangkat Fisik — 20/20 Alur (`PASS`)

Seluruh 20 alur UAT Phase 7.5 diulang langsung melalui UI nyata pada `YT4P89TOBEMNLVUW` terhadap backend produksi Railway HTTPS:

| # | Skenario UAT Fungsional | Hasil | Bukti Verifikasi Aktual |
|---|---|---|---|
| 1 | Application launch | **PASS** | Rilis APK terbuka bersih ke layar `Masuk Konsumen` (`7.3s` cold launch) |
| 2 | Customer registration | **PASS** | Registrasi akun sintetis via UI → `201 Created` di Railway → redirect ke `Masuk Konsumen` (tanpa auto-login) |
| 3 | Login | **PASS** | Login via UI berhasil memperoleh JWT HS256 dari Railway & membuka Beranda |
| 4 | Dynamic homepage | **PASS** | Menampilkan banner, Wilayah Populer (`Kecamatan Pauh`), spotlight `Dapur Uni Rani`, 5 kategori, dan `Produk UMKM Pilihan` dinamis |
| 5 | Product catalog | **PASS** | Menampilkan seluruh `6` produk aktif produksi dari Railway |
| 6 | Product search | **PASS** | Pencarian `"uni rani"` menyaring tepat ke Brownies & Bolu `Dapur Uni Rani` |
| 7 | Category & district filtering | **PASS** | Filter `Padang Barat` + `Minuman` menyaring tepat ke `Kopi Susu Gula Aren Minang` |
| 8 | Combined filters & Reset | **PASS** | `Pauh` + `Minuman` menampilkan `Produk tidak ditemukan`; `Reset` memulihkan ke-6 produk |
| 9 | Product details | **PASS** | Detail Brownies, Totebag (`Pre-order`), dan Keripik Sanjai (`Habis`) menampilkan harga, satuan (`/ kotak`, `/ pcs`, `/ bungkus`), dan timestamp WIB |
| 10 | UMKM profiles | **PASS** | Profil `Dapur Uni Rani` menampilkan alamat, nomor fiktif, `Chat WhatsApp`, `Cerita Usaha`, dan `Katalog Dapur Uni Rani (2 produk)` |
| 11 | Product availability | **PASS** | `READY_STOCK`, `LIMITED_STOCK`, & `PRE_ORDER` mengaktifkan `Tambah ke Keranjang`; `OUT_OF_STOCK` (Keripik Sanjai) tetap dapat dilihat dengan tombol tambah nonaktif |
| 12 | Shopping cart | **PASS** | Penambahan 2 Brownies + 1 Bolu + 2 Kopi menampilkan badge `5` pada ikon Keranjang |
| 13 | Quantity adjustment | **PASS** | Pengurangan Brownies dari 2 → 1 memperbarui subtotal `Dapur Uni Rani` secara real-time (`Rp125.000` → `Rp80.000`) |
| 14 | Merchant grouping & subtotals | **PASS** | 2 kelompok UMKM terpisah: `Dapur Uni Rani` (`Rp125.000` → `Rp80.000`) & `Kopi Ranah Minang` (`Rp44.000`) |
| 15 | Server-side cart validation | **PASS** | `Pesan via WhatsApp` memanggil `POST https://lokalkita-capstone-production.up.railway.app/api/v1/cart/validate` secara live |
| 16 | `PRICE_CHANGED` dialog + Cancel & Revalidate | **PASS** | Harga produk uji naik `Rp20.000 → Rp25.000` memunculkan dialog `Harga Produk Diperbarui` (`Rp40.000 → Rp50.000`); `Batal` mempertahankan `Rp40.000` & memblokir WA; `Setujui Harga Terbaru` memvalidasi ulang (`200 OK`) & membuka draf WhatsApp (`com.whatsapp.Conversation`, tidak dikirim) lalu mempertahankan keranjang `Rp50.000` saat kembali |
| 17 | Unavailable product handling | **PASS** | Produk uji `OUT_OF_STOCK` menghasilkan `409 PRODUCT_UNAVAILABLE`, aplikasi tetap di foreground & memblokir WhatsApp |
| 18 | Session restoration | **PASS** | Setelah `am force-stop id.lokalkita.lokal_kita` + relaunch, `flutter_secure_storage` memulihkan sesi langsung ke Beranda |
| 19 | Logout & back-stack protection | **PASS** | `Keluar` menghapus sesi & kembali ke `Masuk Konsumen`; tombol Back Android tidak membuka kembali Beranda |
| 20 | Account cart isolation | **PASS** | Login akun konsumen kedua (`Customer B`) menampilkan `Keranjang masih kosong` tanpa kebocoran item dari `Customer A` |

---

## 5. Hasil UAT Visual Foto Produk & Stabilitas Rilis (`PASS`)

Inspeksi visual langsung dilakukan terhadap screenshot resolusi asli yang diambil dari perangkat `YT4P89TOBEMNLVUW`:

| # | Kriteria Visual & Rilis | Hasil | Bukti Verifikasi Aktual |
|---|---|---|---|
| 1 | 6/6 foto produk produksi tampil dari Supabase Storage HTTPS | **PASS** | Seluruh 6 foto (Brownies, Bolu, Kopi Susu, Keripik Sanjai, Totebag, Rendang) tampil tajam pada Beranda & Katalog via HTTPS CDN |
| 2 | Komposisi gambar pada kartu produk | **PASS** | Framing simetris 1:1 dalam sudut membulat; tidak ada teks/badge bertumpuk |
| 3 | Komposisi gambar pada Detail Produk | **PASS** | Diperiksa visual pada Brownies, Totebag, dan Keripik Sanjai; resolusi tajam & proporsional |
| 4 | Komposisi gambar pada daftar produk Profil UMKM | **PASS** | Diperiksa visual pada `Katalog Dapur Uni Rani` (Brownies & Bolu) |
| 5 | Kecepatan muat gambar | **PASS** | Keenam gambar termuat utuh < 2–3 detik melalui Wi-Fi perangkat tanpa spinner macet |
| 6 | Perilaku fallback gambar rusak/404 | **PASS** | Produk uji sintetis dengan URL HTTPS 404 menampilkan placeholder `Foto Produk` abu-hijau rapi tanpa error/crash pada Detail & Beranda |
| 7 | Bebas distorsi atau crop tidak pantas | **PASS** | Tidak ditemukan stretch, pixelation, atau pemotongan subjek utama |
| 8 | Avatar inisial UMKM tetap terjaga | **PASS** | Inisial `UR` (`Dapur Uni Rani`) & `UE` (`Sanjai & Kriya Uni Eli`) tetap utuh; 5 ikon kategori Beranda tidak berubah |
| 9 | Ke-4 gambar produk Demo Mode offline | **VERIFIED (BUNDLE + TESTS)** | `LokalKita-v1.0.0-production-release.apk` dikompilasi dalam `APP_MODE=online` (menyembunyikan entri Demo Mode sesuai desain). Seluruh 6 aset lokal WebP (termasuk 4 aset `SampleProducts`) terverifikasi terbundel utuh dalam APK (`assets/flutter_assets/assets/images/products/*.webp`) dan rendering Demo Mode offline lolos `45/45` widget test Flutter |
| 10 | Stabilitas & `logcat` crash check | **PASS** | `LOGCAT_PART1_CRASHES=0`, `LOGCAT_PART2_CRASHES=0` (0 `FATAL EXCEPTION`, 0 unhandled Flutter exception) |
| 11 | Pembersihan data uji DB | **PASS** | `CLEANUP_VERIFIED`: `active_admins=1`, `remaining_synth_users=0`, `categories=5`, `umkm=4`, `products=6` (seluruh 6 produk demo & `imageUrl` tetap utuh) |

---

## 6. Verifikasi Regresi & Keputusan Penyelesaian Phase 8D

- `flutter analyze` (commit `ba19cdd`): **0 issues**
- `flutter test` (commit `ba19cdd`): **45/45 PASS**
- Live Railway `GET /api/v1/health` & `GET /api/v1/ready`: **HTTP 200**
- Backend automated tests (`npm test`): **55/55 PASS**
- Database verification (`db:verify`): **12/12 PASS**

Seluruh kriteria wajib **Phase 8D** telah terverifikasi secara nyata tanpa cacat fungsional maupun visual. Status Phase 8D: **`COMPLETE`**. Dilanjutkan secara otomatis ke **Phase 8E — Final Documentation & Handover**.
