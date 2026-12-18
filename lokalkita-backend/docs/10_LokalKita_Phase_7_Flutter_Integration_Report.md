# LokalKita — Phase 7 Implementation Report: Flutter Online Integration

- **Phase:** Phase 7 — Flutter Online Integration (`7A`, `7B`, `7C`, `7D`)
- **Status:** `COMPLETE`
- **Workspace Root:** `D:\metroinstitutstudent\proyekandroidlokalkita`
- **Backend Directory:** `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend`
- **Git Branch & Preserved Checkpoints:**
  - Branch: `master`
  - Mobile Demo Baseline Tag: `mobile-demo-v1.0.0` (`2cea7ea`) — preserved untouched
  - Phase 2: `56a04f6` | Phase 3: `3ec7906` | Phase 4: `2343b32` | Phase 5: `2e86d59` | Phase 6: `f992354`

---

## 1. Executive Summary

Phase 7 mengintegrasikan seluruh 7 layar Customer Mobile Flutter dengan 22 endpoint REST API backend LokalKita (Node.js ESM + Express 5 + PostgreSQL Supabase) secara bertahap (`7A` → `7B` → `7C` → `7D`) tanpa membangun ulang UI yang sudah ada dan tanpa merusak Demo Mode:

- **Demo Mode tetap dipertahankan** sebagai mode default (`APP_MODE=demo`) dan seluruh 28 widget test Demo Mode lulus tanpa regresi.
- **Online Mode (`APP_MODE=online`)** kini terhubung penuh ke REST API untuk registrasi konsumen, login konsumen (menolak `ADMIN`), pemulihan sesi via `GET /api/v1/auth/me` + `flutter_secure_storage`, Beranda dinamis, Katalog dengan pencarian & filter sisi server + paginasi, Detail Produk, Profil UMKM, validasi keranjang sisi server (`POST /api/v1/cart/validate`) dengan dialog konfirmasi `409 PRICE_CHANGED`, serta draf pesanan WhatsApp Click-to-Chat kanonik dari data terverifikasi server.
- **Verifikasi End-to-End Live** terhadap server Express nyata dan Supabase PostgreSQL (`lokalkita_app`, TLSv1.3) lulus seluruh 12 skenario dengan pembersihan otomatis terverifikasi.
- **Online Mode Debug APK** berhasil dibangun dengan `GRADLE_USER_HOME=D:\.gradle` dan terpasang pada perangkat Android fisik `YT4P89TOBEMNLVUW` dengan `adb reverse tcp:3000 tcp:3000`.

---

## 2. Preflight Baseline & Dependencies

### Verified Baseline Before Edits
- Git working tree bersih pada `f992354`; tag `mobile-demo-v1.0.0` utuh.
- `analysis_options.yaml` diperbarui untuk mengecualikan `lokalkita-backend/**` dan `.local_backups/**` agar `flutter analyze` cepat (~3–4 detik) dan tidak memindai `node_modules/`.
- Baseline pra-Phase 7: `flutter analyze` 0 issues, `flutter test` 28/28 PASS.

### Added Flutter Dependencies (`pubspec.yaml` & `pubspec.lock`)
| Package | Constraint | Resolved Version | Purpose |
|---|---|---|---|
| `http` | `^1.2.2` | `1.7.0` | HTTP client ringan untuk REST API `/api/v1` |
| `flutter_secure_storage` | `^9.2.2` | `9.2.4` | Penyimpanan terenkripsi JWT access token di Android Keystore |

Tidak ada SDK pihak ketiga di luar ruang lingkup (tanpa Supabase SDK, Firebase, Bloc, Riverpod, atau GetX).

---

## 3. Architecture & Runtime Mode Design

- **`AppConfig` (`lib/core/config/app_config.dart`)**:
  - Membaca `--dart-define=APP_MODE=demo|online` (default `demo`) dan `--dart-define=API_BASE_URL=...` (default `http://10.0.2.2:3000/api/v1`).
  - Normalisasi URL otomatis: memastikan trailing `/api/v1` tidak terduplikasi dan menolak skema non-`http`/`https`.
- **`ApiClient` (`lib/core/network/api_client.dart`) & `ApiException` (`lib/core/network/api_exception.dart`)**:
  - Timeout 15 detik, encoding query parameter aman via `Uri.replace`, header `Authorization: Bearer <token>` hanya saat `requiresAuth: true`.
  - Pemisahan semantik error jelas: `401` (`TOKEN_EXPIRED` / `TOKEN_INVALID` / `UNAUTHORIZED`) memicu callback sesi kedaluwarsa terpusat, sedangkan `403` (`FORBIDDEN` / `ADMIN_ROLE_NOT_ALLOWED`) tidak salah melogout sesi aktif.
  - Tidak pernah mencatat token, header `Authorization`, atau kata sandi.
- **`AppServices` (`lib/core/services/app_services.dart`)**:
  - Service locator ringan (mendukung injeksi `MockClient` dan `InMemoryTokenStorage` pada pengujian otomatis).
- **`WibDateFormatter` (`lib/core/utils/wib_date_formatter.dart`)**:
  - Konversi eksplisit ISO-8601 UTC → WIB (`UTC+7`) terlepas dari zona waktu perangkat.

---

## 4. Subphase Implementation Details

### Phase 7A — Authentication & Session Management
- **Register (`RegisterScreen` + `AuthRepository.register`)**:
  - Memanggil `POST /api/v1/auth/register` tanpa mengirim field `role` (ditetapkan `CUSTOMER` oleh server).
  - Menambahkan validasi batas panjang kata sandi `<= 72` UTF-8 bytes di `RegisterFormValidator` sesuai batasan `bcrypt`.
  - Setelah `201 Created`, tidak melakukan auto-login; mengarahkan pengguna ke layar Masuk (`/login`) dengan notifikasi sukses.
  - Menangani `409 EMAIL_ALREADY_EXISTS`, `400 VALIDATION_ERROR`, dan `429 RATE_LIMITED`.
- **Login (`LoginScreen` + `SessionController.login`)**:
  - Memanggil `POST /api/v1/auth/login`, menolak akun `ADMIN` secara eksplisit (`ADMIN_ROLE_NOT_ALLOWED`) tanpa menyimpan token ke penyimpanan aman.
  - Menyimpan JWT di `SecureTokenStorage`, menetapkan scope keranjang per akun (`online:<userId>`), lalu membuka `ConsumerMainScreen`.
- **Session Restoration (`SessionGateScreen` + `SessionController.restoreSession`)**:
  - Pada startup Online Mode (`/session-gate`), memeriksa token tersimpan melalui `GET /api/v1/auth/me`.
  - Token valid → langsung masuk ke `ConsumerMainScreen`; token hilang/401/403 → arahkan ke `/login`; kegagalan jaringan/5xx → pertahankan token dan tampilkan opsi **Coba Lagi** tanpa logout paksa.
- **Logout & Account Isolation**:
  - `SessionController.logout()` menghapus token aman, mengosongkan `CartStore`, mereset scope akun, dan mereset stack navigasi ke `/login`.
  - Menukar akun konsumen otomatis membersihkan keranjang milik akun sebelumnya.

### Phase 7B — Dynamic Homepage, Catalog, Search, Categories & Districts
- **Model Updates**:
  - `Product`: mendukung UUID, `unit`, `categoryId`, `imageUrl`, `merchantLogoUrl`, `availabilityUpdatedAt`, `copyWith`, `fromApiJson`, serta 4 status kanonik (`READY_STOCK` → `Tersedia`, `LIMITED_STOCK` → `Stok Terbatas`, `PRE_ORDER` → `Pre-order`, `OUT_OF_STOCK` → `Habis`) plus fallback aman `unknown` (`isOrderable` bernilai `false` untuk `outOfStock` & `unknown`).
  - `MerchantContact`: mendukung `logoUrl`, `activeProductCount`, dan `fromApiJson`.
- **Network Image Handling (`ProductImageBox`)**:
  - Menampilkan `Image.network` saat `imageUrl` valid dengan loading placeholder dan fallback aman saat error/kosong; mempertahankan `imageAsset` untuk Demo Mode.
- **Dynamic Home (`HomeTab`)**:
  - Memuat `GET /api/v1/home` (kecamatan populer, UMKM pilihan, kategori aktif, produk pilihan) dengan pull-to-refresh dan state error + Coba Lagi.
  - Pencarian dan pemilihan kategori pada Beranda meneruskan `search` atau `categoryId` ke `CatalogTab`.
- **Dynamic Paginated Catalog (`CatalogTab`)**:
  - Memuat `GET /api/v1/categories`, `GET /api/v1/districts`, dan `GET /api/v1/products` dengan kombinasi `search` (debounce 350ms), `district` (11 kecamatan resmi Padang tanpa prefiks `Kec.`), `categoryId` (UUID), serta paginasi (`page`, `limit`, tombol **Muat Lebih Banyak**).
  - Request sequence guard mencegah respons permintaan lama menimpa hasil pencarian/filter terbaru.

### Phase 7C — Dynamic Product Detail & UMKM Profile
- **`ProductDetailScreen`**:
  - Dalam Online Mode memuat detail terbaru via `GET /api/v1/products/:id` (menampilkan `unit`, status ketersediaan 4-status, timestamp WIB, deskripsi, dan ringkasan UMKM).
  - Menangani state loading, error jaringan, `404` (produk tidak ditemukan/nonaktif), dan menonaktifkan aksi tambah untuk `OUT_OF_STOCK` / `unknown`.
- **`MerchantProfileScreen`**:
  - Memuat `GET /api/v1/umkm/:id` dan `GET /api/v1/umkm/:id/products` (paginasi), menampilkan cerita usaha, alamat, kecamatan, logo/inisial, serta katalog produk UMKM menggunakan `ProductCard`.
  - Tombol **Chat WhatsApp** menggunakan `WhatsAppOrderLauncher.openGeneralChat` dengan nomor WhatsApp otoritatif dari server (`directPhoneNumber`) dan pesan jelas bila kontak kosong.

### Phase 7D — Local Cart, Server-Side Cart Validation & Verified WhatsApp Flow
- **`CartStore` Guards**:
  - Batas kuantitas lokal selaras kontrak server: maks `99` unit per produk (`maxQuantityPerItem = 99`) dan maks `50` item unik per UMKM (`maxItemsPerMerchant = 50`).
  - Menolak penambahan produk non-orderable (`OUT_OF_STOCK` / `unknown`).
  - Menyediakan `groupByMerchantId`, `groupSignature` (deteksi mutasi keranjang selama request berlangsung), dan `updateItemPrices`.
- **`CartValidationService` & `CartTab` Online Flow**:
  - Mengetuk **Pesan via WhatsApp** pada satu grup UMKM memanggil `POST /api/v1/cart/validate` dengan `{ merchantId, items: [{ productId, quantity, displayedUnitPrice }] }` (tidak pernah mengirim total lokal sebagai nilai otoritatif).
  - **Duplicate-tap guard** per UMKM mencegah pengiriman ganda bersamaan.
  - **Stale-snapshot guard** menolak pembukaan WhatsApp bila pengguna memodifikasi keranjang selama validasi berlangsung.
  - **`409 PRICE_CHANGED` Confirmation Dialog**:
    - Menampilkan produk yang berubah, harga lama vs harga baru, dan subtotal baru dari server.
    - Menekan **Batal** menghentikan proses tanpa mengubah keranjang dan tanpa membuka WhatsApp.
    - Menekan **Lanjutkan dengan Harga Baru** memperbarui harga item lokal, melakukan validasi ulang eksplisit ke server, lalu membuka WhatsApp setelah respons `200 OK`.
  - **`409 PRODUCT_UNAVAILABLE` / `MERCHANT_UNAVAILABLE` / `400` / Network Error**:
    - Menampilkan pesan error yang jelas (termasuk nama produk terdampak bila tersedia) dan memblokir pembukaan WhatsApp.
- **Canonical Verified WhatsApp Click-to-Chat (`WhatsAppOrderLauncher.openVerifiedOrderDraft`)**:
  - Membangun tautan `https://wa.me/<verifiedWhatsappNumber>?text=<encoded>` sepenuhnya dari respons terverifikasi server (`merchant.name`, `items[].name`, `quantity`, `unit`, `unitPrice`, `lineSubtotal`, `merchantSubtotal`) menggunakan template kanonik Bahasa Indonesia Phase 0.5.
  - Tidak mengirim pesan secara otomatis (konsumen menekan Kirim sendiri di WhatsApp) dan mempertahankan isi keranjang setelah kembali dari WhatsApp.

---

## 5. Android Connectivity & Security Configuration

- `android/app/src/main/AndroidManifest.xml`:
  - Menambahkan `android:allowBackup="false"` untuk keamanan Android Keystore (`flutter_secure_storage`).
  - **Tidak** mengaktifkan cleartext HTTP pada manifest utama/release (tetap HTTPS-only).
- `android/app/src/debug/res/xml/network_security_config.xml` & `android/app/src/debug/AndroidManifest.xml`:
  - Cleartext HTTP diizinkan **hanya pada build debug** dan **hanya untuk host lokal** (`127.0.0.1`, `localhost`, `10.0.2.2`), dengan `base-config cleartextTrafficPermitted="false"`.
- **ADB Reverse Port Forwarding**:
  - Terkonfigurasi dan terverifikasi pada perangkat `YT4P89TOBEMNLVUW`: `UsbFfs tcp:3000 tcp:3000`.

---

## 6. Verification & Test Results

### A. Flutter Static Analysis & Automated Test Suite
| Check | Command | Result | Details |
|---|---|---|---|
| Static Analysis | `flutter analyze` | **PASS (0 issues)** | 3.6s clean (`lokalkita-backend/**` excluded) |
| Full Flutter Suite | `flutter test` | **PASS (45 / 45)** | 28 Demo Mode baseline + 7 Phase 7A + 4 Phase 7B + 2 Phase 7C + 4 Phase 7D |

Breakdown of new Phase 7 test files:
- `test/phase7a_auth_test.dart` (7 tests): URL normalization, WIB formatter, 72-byte bcrypt password limit, `ApiClient` 401/403 separation, online register without auto-login, login + ADMIN rejection, session restore + account cart isolation.
- `test/phase7b_discovery_test.dart` (4 tests): `Product.fromApiJson` 4 statuses + `unknown`, `MerchantContact.fromApiJson`, dynamic `HomeTab` -> `CatalogTab` search & category handoff, paginated `CatalogTab` server-side filters + stale-response protection.
- `test/phase7c_detail_profile_test.dart` (2 tests): dynamic `ProductDetailScreen` (`GET /products/:id`, WIB timestamp, 404/OOS handling) & dynamic `MerchantProfileScreen` (`GET /umkm/:id`, `GET /umkm/:id/products`, live `Chat WhatsApp`).
- `test/phase7d_cart_validation_test.dart` (4 tests): `CartStore` limits (99/item, 50/UMKM, non-orderable guard), canonical verified WhatsApp URI/text formatting, `PRICE_CHANGED` cancel vs accept + revalidation + cart preservation, `PRODUCT_UNAVAILABLE` / network error / duplicate-tap / stale-mutation guards.

### B. Live End-to-End Flutter-to-Backend Integration Verification
Dieksekusi langsung menggunakan kelas Dart Flutter nyata (`ApiClient`, `AuthRepository`, `SessionController`, `DiscoveryRepository`, `CartValidationService`, `CartStore`, `WhatsAppOrderLauncher`) terhadap server Express lokal nyata (`node src/server.js`) yang terhubung ke PostgreSQL Supabase (`lokalkita_app`, TLSv1.3):

1. `GET /api/v1/health` & `GET /api/v1/ready` → **PASS** (`200 OK`)
2. `POST /api/v1/auth/register` konsumen sintetis terisolasi → **PASS** (`201`, role `CUSTOMER`, tanpa auto-login token)
3. Registrasi duplikat email → **PASS** (`409 EMAIL_ALREADY_EXISTS`)
4. Login kredensial salah → **PASS** (`401 INVALID_CREDENTIALS`)
5. Login akun internal `ADMIN` via aplikasi Mobile Konsumen → **PASS** (ditolak `ADMIN_ROLE_NOT_ALLOWED`, tidak menyimpan token)
6. Login konsumen sintetis + pemulihan sesi `GET /api/v1/auth/me` → **PASS**
7. Discovery dinamis (`GET /home`, `GET /categories` = 5, `GET /districts` = 11, `GET /products` search/district/categoryId/pagination) → **PASS**
8. Detail produk (`GET /products/:id`, timestamp WIB) & Profil UMKM (`GET /umkm/:id`, `GET /umkm/:id/products`) → **PASS**
9. Validasi keranjang sisi server (`POST /cart/validate`) untuk item `READY_STOCK` + `PRE_ORDER` + pembentukan URI & draf WhatsApp kanonik (tanpa mengirim pesan nyata) → **PASS** (`200 OK`, subtotal `Rp70.000`)
10. Simulasi perubahan harga via `PATCH /api/v1/admin/products/:id` → `409 PRICE_CHANGED` terdeteksi, harga lokal diperbarui, validasi ulang → **PASS** (`200 OK`, subtotal `Rp80.000`)
11. Validasi produk `OUT_OF_STOCK` → **PASS** (`409 PRODUCT_UNAVAILABLE`)
12. `SessionController.logout()` menghapus token & keranjang lokal → **PASS**
13. **Pembersihan Terisolasi & Integritas Database**: seluruh data sintetis dihapus dan kondisi baseline terkonfirmasi utuh (`active_admins=1`, `remaining_synth_users=0`, `categories=5`, `umkm=4`, `products=6`).

### C. Backend & Database Regression Verification
| Check | Command | Result |
|---|---|---|
| Backend Automated Suite | `npm --prefix lokalkita-backend test` | **PASS (51 / 51 tests, 14 suites, 0 fail)** |
| Database Verification Suite | `npm --prefix lokalkita-backend run db:verify` | **PASS (12 / 12 checks, 0 fail)** |

### D. Online Mode Debug APK & Physical Device Status
- **Build Command:** `$env:GRADLE_USER_HOME = 'D:\.gradle'; flutter build apk --debug --dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1`
- **Build Result:** **PASS** (`build/app/outputs/flutter-apk/app-debug.apk`, `190,601,955` bytes)
- **Note:** Gradle secara otomatis mengunduh Android SDK Platform 35 yang dibutuhkan `flutter_secure_storage`.
- **Physical Device Installation (`YT4P89TOBEMNLVUW`):**
  - `adb install -r build\app\outputs\flutter-apk\app-debug.apk` → **PASS (`Success`)**
  - `adb reverse tcp:3000 tcp:3000` → **ACTIVE (`UsbFfs tcp:3000 tcp:3000`)**
  - **Manual Interactive UI Walkthrough on Physical Device:** **Belum dilakukan secara interaktif oleh pengguna** (pengguna dapat langsung menjalankan `npm start` di `lokalkita-backend` lalu membuka aplikasi LokalKita yang sudah terpasang pada perangkat `YT4P89TOBEMNLVUW` untuk mencoba seluruh layar secara langsung).

---

## 7. Security Verification

- Tidak ada `JWT_SECRET`, access token, kata sandi, connection string PostgreSQL, kunci privat, atau nomor telepon pribadi dalam file yang dilacak Git maupun output pengujian.
- File `.env` tetap di-ignore oleh Git dan tidak dimodifikasi.
- Tidak ada kredensial database atau akses PostgreSQL langsung dari Flutter.
- Cleartext HTTP dibatasi ketat pada build debug untuk `127.0.0.1`, `localhost`, dan `10.0.2.2`.
- `android:allowBackup="false"` aktif pada `AndroidManifest.xml` utama.
- Migrasi SQL existing dan role runtime least-privilege `lokalkita_app` tidak berubah.

---

## 8. File Inventory (Phase 7)

### Created Files
- `lib/core/config/app_config.dart`
- `lib/core/network/api_client.dart`
- `lib/core/network/api_exception.dart`
- `lib/core/services/app_services.dart`
- `lib/core/storage/secure_token_storage.dart`
- `lib/core/utils/wib_date_formatter.dart`
- `lib/features/auth/data/auth_repository.dart`
- `lib/features/auth/models/auth_models.dart`
- `lib/features/auth/presentation/session_gate_screen.dart`
- `lib/features/auth/state/session_controller.dart`
- `lib/features/cart/models/cart_validation_models.dart`
- `lib/features/cart/services/cart_validation_service.dart`
- `lib/features/catalog/data/discovery_repository.dart`
- `lib/features/catalog/models/discovery_models.dart`
- `lib/features/catalog/widgets/product_image_box.dart`
- `android/app/src/debug/res/xml/network_security_config.xml`
- `test/phase7a_auth_test.dart`
- `test/phase7b_discovery_test.dart`
- `test/phase7c_detail_profile_test.dart`
- `test/phase7d_cart_validation_test.dart`
- `lokalkita-backend/docs/10_LokalKita_Phase_7_Flutter_Integration_Report.md`

### Modified Files
- `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `README.md`
- `android/app/src/main/AndroidManifest.xml`, `android/app/src/debug/AndroidManifest.xml`
- `lib/app.dart`, `lib/core/routes/app_routes.dart`, `lib/core/theme/app_colors.dart`
- `lib/features/auth/presentation/login_screen.dart`, `lib/features/auth/presentation/register_screen.dart`, `lib/features/auth/state/demo_session.dart`, `lib/features/auth/validators/register_form_validator.dart`
- `lib/features/cart/services/whatsapp_order_launcher.dart`, `lib/features/cart/state/cart_store.dart`
- `lib/features/catalog/data/sample_merchants.dart`, `lib/features/catalog/models/product.dart`, `lib/features/catalog/presentation/merchant_profile_screen.dart`, `lib/features/catalog/presentation/product_detail_screen.dart`, `lib/features/catalog/state/catalog_filter_controller.dart`, `lib/features/catalog/widgets/product_card.dart`
- `lib/features/consumer/presentation/consumer_main_screen.dart`, `lib/features/consumer/presentation/tabs/cart_tab.dart`, `lib/features/consumer/presentation/tabs/catalog_tab.dart`, `lib/features/consumer/presentation/tabs/home_tab.dart`

---

## 9. Known Limitations & Next Phase Readiness (Phase 8)

- **Manual UI Walkthrough di HP Fisik:** APK debug Online Mode sudah terpasang di `YT4P89TOBEMNLVUW` dengan `adb reverse`, namun uji ketuk manual di layar HP dan pembukaan aplikasi WhatsApp nyata tetap perlu dicoba oleh pengguna saat backend lokal aktif.
- **Gambar Produk/Logo Online:** Seed demo saat ini menggunakan `image_url = null` / `logo_url = null` sehingga `ProductImageBox` menampilkan placeholder aman; unggah gambar opsional ke Supabase Storage dapat dilakukan pada Phase 8.
- **Deployment & Release Build:** Integrasi produksi HTTPS, signing APK release, dan verifikasi akhir masuk ke ruang lingkup **Phase 8** (belum dimulai).
