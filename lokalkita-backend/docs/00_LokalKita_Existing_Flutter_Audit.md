# LokalKita — Audit Kode Flutter Existing (Phase 0)

**Versi Dokumen:** 1.0  
**Tanggal Audit:** 18 Desember 2026  
**Ruang Lingkup:** Audit read-only terhadap proyek Flutter Android yang sudah berjalan sebagai dasar penyusunan *Database Specification* dan *API Contract* (Phase 1). Tidak ada kode Flutter yang diubah, tidak ada dependency baru yang dipasang, dan tidak ada kode backend yang diimplementasikan pada tahap ini.

---

## 1. Ringkasan Eksekutif

Proyek Flutter Android **LokalKita** sudah memiliki **7 layar konsumen lengkap** (Daftar, Masuk, Beranda, Katalog, Detail Produk, Profil UMKM, dan Keranjang per UMKM dengan WhatsApp Click to Chat), **26 file sumber Dart** di `lib/`, dan **28 widget test** di `test/widget_test.dart`. Secara UI dan alur lokal, baseline sangat bersih, modular di lapisan presentasi, dan sudah lolos `flutter analyze` (0 isu), `flutter test` (28/28), serta pengujian end-to-end pada perangkat Android fisik.

Namun, seluruh data, autentikasi, pencarian/filter, dan keranjang saat ini masih **100% lokal di memori** tanpa lapisan abstraksi *repository/service* maupun HTTP client. Audit langsung terhadap kode sumber menemukan **12 perbedaan/celah teknis penting** terhadap [01_LokalKita_Backend_Knowledge_Base.md](01_LokalKita_Backend_Knowledge_Base.md) serta **7 risiko keamanan/operasional** yang harus ditangani sebelum dan selama integrasi backend — termasuk sanitasi nomor WhatsApp uji yang masih tersimpan di kode contoh, belum adanya inisialisasi Git baseline, dan belum adanya izin `INTERNET` di `AndroidManifest.xml` utama untuk build rilis.

---

## 2. Struktur Direktori Aktual & Lingkungan Build

### 2.1 Peta Direktori Workspace

Berbeda dari ilustrasi direktori sejajar pada Knowledge Base §12, struktur workspace aktual menempatkan proyek Flutter dan Backend dalam satu workspace VS Code yang sama dengan pemisahan logis:

| Komponen | Path Aktual | Status Saat Audit |
|---|---|---|
| Workspace Root & Proyek Flutter | `D:\metroinstitutstudent\proyekandroidlokalkita` | Aktif, sudah build & teruji di Android |
| Direktori Proyek Backend | `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend` | Belum diinisialisasi (hanya berisi `docs/` dan 1 file kosong 0 byte `-daet`) |
| Backend Knowledge Base | `...\lokalkita-backend\docs\01_LokalKita_Backend_Knowledge_Base.md` | Tersedia (242 baris) |
| Laporan Audit Ini | `...\lokalkita-backend\docs\00_LokalKita_Existing_Flutter_Audit.md` | Output Phase 0 |

*Catatan:* Direktori hasil build dan cache (`build/`, `.dart_tool/`, `.gradle/`, `node_modules/`, `.idea/`) dikecualikan dari audit.

### 2.2 Toolchain & Konfigurasi Android Stabil

| Parameter | Nilai Aktual (Terverifikasi dari Kode & CLI) | Sumber |
|---|---|---|
| Nama paket Flutter | `lokal_kita` (`version: 1.0.0+1`, `publish_to: 'none'`) | `pubspec.yaml` |
| Flutter SDK | `3.47.4` (channel `stable`, rev `9584c6713b`) | `flutter --version`, `.metadata` |
| Dart SDK | `3.13.3` (`sdk: ^3.13.3`) | `flutter --version`, `pubspec.yaml` |
| Android `applicationId` / `namespace` | `id.lokalkita.lokal_kita` | `android/app/build.gradle.kts` |
| Label Aplikasi Android | `LokalKita` | `android/app/src/main/AndroidManifest.xml` |
| Gradle Wrapper | `9.3.1` (`gradle-9.3.1-all.zip`, `GRADLE_USER_HOME`) | `android/gradle/wrapper/gradle-wrapper.properties` |
| Android Gradle Plugin (AGP) | `9.1.0` | `android/settings.gradle.kts` |
| Kotlin Android Plugin | `2.4.0` (JVM target `17`) | `android/settings.gradle.kts`, `android/app/build.gradle.kts` |
| Java Compatibility | `JavaVersion.VERSION_17` | `android/app/build.gradle.kts` |
| SDK Versions | `compileSdk`, `minSdk`, `targetSdk` mengikuti default `flutter.*` | `android/app/build.gradle.kts` |
| Workaround Build Lintas Drive | `kotlin.incremental=false` (`GRADLE_USER_HOME=D:\.gradle`) | `android/gradle.properties` |
| Konfigurasi Gradle Lain | `android.newDsl=false`, `android.builtInKotlin=false`, `-Xmx8G` | `android/gradle.properties` |
| Android Manifest `<queries>` | `ACTION_PROCESS_TEXT` (`text/plain`) dan `ACTION_VIEW` (`scheme="https"`) | `android/app/src/main/AndroidManifest.xml` |
| Izin `INTERNET` | **Hanya ada** di `debug/` dan `profile/` manifest; **belum ada** di `main/AndroidManifest.xml` | `android/app/src/*/AndroidManifest.xml` |
| Version Control (Git) | **Belum diinisialisasi** (`.git` tidak ditemukan di root Flutter maupun `lokalkita-backend`) | Pemeriksaan filesystem |

> **Aturan pemeliharaan:** Konfigurasi `GRADLE_USER_HOME=D:\.gradle` dan `kotlin.incremental=false` di `android/gradle.properties` wajib dipertahankan agar build Windows lintas drive (`C:` SDK/Pub Cache vs `D:` proyek) tetap stabil.

---

## 3. Inventaris File Sumber Flutter

### 3.1 Ringkasan File (`lib/` — 26 File Dart, `test/` — 1 File)

| Layer / Fitur | Path Relatif | Baris | Peran & Ketergantungan Data |
|---|---|---:|---|
| Entry Point | `lib/main.dart` | 11 | Inisialisasi binding, `SystemUiOverlayStyle`, menjalankan `LokalKitaApp` |
| App Root | `lib/app.dart` | 21 | `MaterialApp`, tema `AppTheme.light`, `initialRoute: AppRoutes.register` |
| Core — Routes | `lib/core/routes/app_routes.dart` | 47 | 5 rute (`/register`, `/login`, `/home`, `/product-detail`, `/merchant-profile`) |
| Core — Theme | `lib/core/theme/app_colors.dart` | 49 | Palet warna merek, status stok (3 status), dan warna placeholder foto |
| Core — Theme | `lib/core/theme/app_theme.dart` | 101 | Tema Material 3, input, tombol, divider, snackbar |
| Core — Widgets | `lib/core/widgets/lokal_kita_banner.dart` | 182 | Banner & wordmark vektor `CustomPaint` (huruf "i" atap Rumah Gadang) |
| Core — Widgets | `lib/core/widgets/consumer_app_header.dart` | 69 | Header konsumen dengan `LokalKitaWordmark` dan tombol `Keluar` |
| Core — Widgets | `lib/core/widgets/lokal_kita_text_field.dart` | 91 | Input form berlabel reusable |
| Auth — UI | `lib/features/auth/presentation/register_screen.dart` | 314 | Layar 01 Daftar; validasi lokal saja, belum memanggil API |
| Auth — UI | `lib/features/auth/presentation/login_screen.dart` | 243 | Layar 02 Masuk; memulai `DemoSession` dan reset stack ke `/home` |
| Auth — State | `lib/features/auth/state/demo_session.dart` | 24 | Sesi statis di memori (`isActive`, `email`); `clear()` juga menghapus `CartStore` |
| Auth — Validation | `lib/features/auth/validators/register_form_validator.dart` | 50 | Validasi nama (>=2), email (regex), sandi (>=8), konfirmasi |
| Auth — Validation | `lib/features/auth/validators/login_form_validator.dart` | 15 | Validasi email (reuse) & sandi (wajib tidak kosong) |
| Consumer Shell | `lib/features/consumer/presentation/consumer_main_screen.dart` | 261 | `IndexedStack` 3 tab (`Beranda`, `Katalog`, `Keranjang`), badge unit, SnackBar Mode Demo |
| Consumer Tab | `lib/features/consumer/presentation/tabs/home_tab.dart` | 629 | Layar 03 Beranda; search, 2 kartu highlight hardcoded, 5 kategori hardcoded, grid produk |
| Consumer Tab | `lib/features/consumer/presentation/tabs/catalog_tab.dart` | 515 | Layar 04 Katalog; filter in-memory (search + kecamatan + kategori), reset, empty state |
| Consumer Tab | `lib/features/consumer/presentation/tabs/cart_tab.dart` | 512 | Layar 07 Keranjang; grup per UMKM, +/-/Hapus, subtotal, tombol `Pesan via WhatsApp` |
| Catalog — Model | `lib/features/catalog/models/product.dart` | 61 | Enum `ProductStockStatus` (3 nilai), model `Product`, formatter `formatRupiah` |
| Catalog — Data | `lib/features/catalog/data/sample_products.dart` | 85 | 4 produk contoh statis + `findById` & `findByMerchantId` |
| Catalog — Data | `lib/features/catalog/data/sample_merchants.dart` | 90 | Model `MerchantContact` + 3 UMKM contoh statis + `findById` & `whatsappNumberOf` |
| Catalog — State | `lib/features/catalog/state/catalog_filter_controller.dart` | 66 | `ChangeNotifier` pengendali `query`, `district`, `category` lintas Beranda ↔ Katalog |
| Catalog — Widget | `lib/features/catalog/widgets/product_card.dart` | 247 | Kartu produk reusable (`onTap`, opsional `showAddButton` / `onAddToCart`) |
| Catalog — UI | `lib/features/catalog/presentation/product_detail_screen.dart` | 654 | Layar 05 Detail Produk; query langsung ke `SampleProducts.findById` |
| Catalog — UI | `lib/features/catalog/presentation/merchant_profile_screen.dart` | 522 | Layar 06 Profil UMKM; query langsung ke `SampleMerchants` & `SampleProducts` |
| Cart — State | `lib/features/cart/state/cart_store.dart` | 151 | Singleton `ChangeNotifier` di memori (`CartItem`, `MerchantCartGroup`, `CartStore.instance`) |
| Cart — Service | `lib/features/cart/services/whatsapp_order_launcher.dart` | 195 | Normalisasi nomor, pembentuk draf pesanan/chat umum, pembuka `https://wa.me/...` |
| Tests | `test/widget_test.dart` | 1502 | 8 grup, 28 widget tests menyeluruh |

### 3.2 Audit Dependency & Aset (`pubspec.yaml` & `pubspec.lock`)

| Kategori | Paket | Constraint (`pubspec.yaml`) | Versi Terpasang (`pubspec.lock`) | Catatan Audit |
|---|---|---|---|---|
| Direct Main | `flutter` | `sdk: flutter` | `0.0.0` (SDK 3.47.4) | Inti UI |
| Direct Main | `cupertino_icons` | `^1.0.8` | `1.0.9` | Template default |
| Direct Main | `url_launcher` | `^6.3.1` | `6.3.3` | Pembuka `https://wa.me/...` eksternal |
| Direct Dev | `flutter_test` | `sdk: flutter` | `0.0.0` | Widget testing |
| Direct Dev | `flutter_lints` | `^6.0.0` | `6.0.0` | Aturan lint standar (`analysis_options.yaml`) |

**Temuan Dependency & Aset:**
- **Belum ada HTTP client** (`http` atau `dio`) dan **belum ada penyimpanan token aman** (`flutter_secure_storage`) di `pubspec.yaml`. Penambahannya dilakukan nanti pada **Phase 5** setelah API Contract disepakati.
- **Tidak ada aset gambar/font kustom** yang didaftarkan di `pubspec.yaml`; logo **LokalKita** dirender secara vektor via `CustomPaint` dan foto produk masih berupa placeholder warna + ikon (`Image.asset` siap hanya jika `imageAsset != null`, bukan `Image.network`).

---

## 4. Audit Mendalam Model Data, State, dan Perilaku Aktual

### 4.1 Model `Product` & `ProductStockStatus` (`lib/features/catalog/models/product.dart`)

| Field Dart | Tipe | Wajib | Catatan Aktual |
|---|---|---|---|
| `id` | `String` | Ya | Format slug contoh (`prod-...`); kompatibel dengan UUID string dari API |
| `name` | `String` | Ya | Nama produk |
| `price` | `int` | Ya | Harga integer Rupiah (diformat via `Product.formatRupiah`, mis. `Rp45.000`) |
| `merchantId` | `String` | Ya | Relasi ke `MerchantContact.id` (`umkm-...`) |
| `merchantName` | `String` | Ya | Denormalisasi nama UMKM untuk kartu, pencarian, dan grup keranjang |
| `merchantInitials` | `String` | Ya | 2 huruf inisial (dipakai di ringkasan UMKM pada Detail Produk) |
| `district` | `String` | Ya | Nama kecamatan polos tanpa awalan (`Pauh`, `Padang Barat`, `Padang Utara`) |
| `category` | `String` | Ya | Nama kategori teks (`Kue & Roti`, `Minuman`, `Oleh-oleh`) |
| `stockStatus` | `ProductStockStatus` | Ya | Enum 3 nilai: `available` (`Tersedia`), `limited` (`Stok Terbatas`), `outOfStock` (`Habis`) |
| `updatedAt` | `String` | Ya | String sudah terformat lokal WIB (contoh: `'7 Des 2026, 08:00 WIB'`), **bukan `DateTime`** |
| `description` | `String` | Ya | Deskripsi panjang (info ukuran/kemasan masih tertulis bebas di sini, belum field `unit`) |
| `placeholderColor` | `Color` | Ya | Properti UI lokal (seharusnya di-derive di layer presentasi saat integrasi API) |
| `imageAsset` | `String?` | Opsional | Saat ini `null` pada semua produk; hanya mendukung `Image.asset`, belum `imageUrl` (`Image.network`) |

**Field yang belum ada di model `Product`:**
- `unit` / satuan (mis. `kotak`, `botol`, `bungkus`) — **tidak ada** di kode Flutter.
- `isActive` — **tidak ada** di kode Flutter (penting saat validasi cart atau filter data server).
- `categoryId` — saat ini hanya menyimpan `category` string, belum ID referensi kategori.
- `fromJson` / `toJson` — belum ada serialisasi JSON.

### 4.2 Model `MerchantContact` (`lib/features/catalog/data/sample_merchants.dart`)

| Field Dart | Tipe | Wajib | Catatan Aktual |
|---|---|---|---|
| `id` | `String` | Ya | Format slug contoh (`umkm-...`) |
| `name` | `String` | Ya | Nama usaha UMKM |
| `initials` | `String` | Ya | Inisial avatar saat tidak ada logo |
| `district` | `String` | Ya | Nama kecamatan polos (`Pauh`, `Padang Barat`, `Padang Utara`) |
| `address` | `String` | Ya | Alamat lengkap jalan + kecamatan + Kota Padang |
| `story` | `String` | Ya | Teks narasi bagian `Cerita Usaha` |
| `whatsappNumber` | `String` | Ya | Format digit internasional tanpa `+`; diformat di UI via getter `formattedWhatsapp` |

**Field yang belum ada di model `MerchantContact`:**
- `logoUrl` (`String?`) — UI Profil UMKM hanya merender kotak hijau dengan `merchant.initials`, belum mendukung gambar logo URL.
- `isActive` (`bool`) — belum ada.
- `fromJson` — belum ada.

### 4.3 Inventaris Data Contoh Aktual (Disanitasi)

**Produk (`SampleProducts.items` — 4 item):**

| ID | Nama Produk | Harga (IDR) | `merchantId` | Kecamatan | Kategori | Status Stok | `updatedAt` |
|---|---|---:|---|---|---|---|---|
| `prod-brownies-uni-rani` | Brownies Cokelat Panggang | `45000` | `umkm-dapur-uni-rani` | `Pauh` | `Kue & Roti` | `available` (`Tersedia`) | `7 Des 2026, 08:00 WIB` |
| `prod-bolu-pisang-uni-rani` | Bolu Pisang Raja Lembut | `35000` | `umkm-dapur-uni-rani` | `Pauh` | `Kue & Roti` | `limited` (`Stok Terbatas`) | `7 Des 2026, 09:15 WIB` |
| `prod-kopi-susu-gula-aren` | Kopi Susu Gula Aren Minang | `22000` | `umkm-kopi-ranah-minang` | `Padang Barat` | `Minuman` | `available` (`Tersedia`) | `7 Des 2026, 10:00 WIB` |
| `prod-keripik-sanjai-balado` | Keripik Sanjai Balado Crisp | `28000` | `umkm-sanjai-kriya-uni-eli` | `Padang Utara` | `Oleh-oleh` | `outOfStock` (`Habis`) | `7 Des 2026, 11:00 WIB` |

**UMKM (`SampleMerchants.items` — 3 item):**

| ID | Nama UMKM | Inisial | Kecamatan | Status Kontak WhatsApp di Kode |
|---|---|---|---|---|
| `umkm-dapur-uni-rani` | Dapur Uni Rani | `UR` | `Pauh` | **[REDACTED — nomor uji aktif pribadi terpasang di kode lokal; wajib disanitasi sebelum commit]** |
| `umkm-kopi-ranah-minang` | Kopi Ranah Minang | `KR` | `Padang Barat` | **[REDACTED — nomor uji aktif pribadi terpasang di kode lokal; wajib disanitasi sebelum commit]** |
| `umkm-sanjai-kriya-uni-eli` | Sanjai & Kriya Uni Eli | `UE` | `Padang Utara` | Nomor placeholder (`62812-xxxx-xxx3` pola dummy) |

### 4.4 State Management, Validasi, Navigasi, dan WhatsApp Service

1. **Autentikasi & Sesi (`DemoSession`, `RegisterScreen`, `LoginScreen`):**
   - `initialRoute` saat ini adalah `/register` (bukan `/login`).
   - `RegisterScreen._handleSubmit()` hanya memvalidasi form lokal lalu menampilkan SnackBar `"Form valid. Pendaftaran belum terhubung ke server."` tanpa berpindah halaman.
   - `LoginScreen._handleSubmit()` menerima email berformat valid dan sandi apa pun yang tidak kosong, memanggil `DemoSession.start(email: ...)`, lalu `pushNamedAndRemoveUntil(AppRoutes.home, (_) => false)`.
   - `DemoSession` hanya menyimpan `_isActive` dan `_email` di memori. Tidak ada penyimpanan `accessToken`, `userId`, `fullName`, `role`, maupun persistensi sesi antar restart aplikasi.
   - Tombol `Keluar` di `ConsumerMainScreen`, `ProductDetailScreen`, dan `MerchantProfileScreen` konsisten memanggil `DemoSession.clear()` (yang turut membersihkan `CartStore.instance.clear()`) lalu reset stack navigasi ke `/login`.
   - Validasi lokal: `fullName` >= 2 karakter (setelah `trim`), `email` mengikuti regex `^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$`, `password` register >= 8 karakter (tanpa batas maksimum), `password` login non-empty.

2. **Beranda & Katalog (`HomeTab`, `CatalogTab`, `CatalogFilterController`):**
   - `ConsumerMainScreen` mempertahankan posisi gulir dan state ketiga tab dengan `IndexedStack` serta membagikan satu `CatalogFilterController`.
   - `HomeTab` memiliki **3 nilai hardcoded** yang terikat pada data contoh:
     - Daftar 5 tile kategori statis (`Makanan`, `Kue & Roti`, `Minuman`, `Oleh-oleh`, `Kerajinan`). Karena `SampleProducts` hanya memiliki 3 kategori (`Kue & Roti`, `Minuman`, `Oleh-oleh`), memilih `Makanan` atau `Kerajinan` menghasilkan layar kosong `Produk tidak ditemukan` di Katalog.
     - Kartu `Wilayah Populer` hardcoded memanggil `onDistrictSelected('Pauh')`.
     - Kartu `Profil UMKM` hardcoded membuka `AppRoutes.merchantProfile` dengan argumen `'umkm-dapur-uni-rani'`.
   - `CatalogTab` menyusun opsi dropdown Kecamatan dan Kategori secara dinamis dari `widget.products` (ditambah nilai terpilih saat ini agar dropdown tidak crash jika preset dari Beranda belum ada di daftar produk), lalu menyaring di memori berdasarkan `name` atau `merchantName` (case-insensitive, trimmed), `district`, dan `category`.
   - `ProductDetailScreen` dan `MerchantProfileScreen` memanggil `SampleProducts.findById`, `SampleMerchants.findById`, dan `SampleProducts.findByMerchantId` secara langsung di dalam `build`/getter tanpa *async loading*, *error state*, atau *retry*.

3. **Keranjang (`CartStore`, `CartTab`) & WhatsApp (`WhatsAppOrderLauncher`):**
   - `CartStore.instance` menyimpan `Map<String, CartItem>` berdasarkan `product.id` dengan metode `addItem` (menolak `outOfStock` dan `quantity <= 0`), `incrementQuantity`, `decrementQuantity` (berhenti di `1`), `removeItem`, dan `clear`.
   - Pengelompokan dilakukan via getter `groupedByMerchant` berdasarkan `item.product.merchantId` dengan mempertahankan urutan UMKM pertama kali ditambahkan.
   - Tidak ada batas maksimum kuantitas pada `CartStore`, `ProductDetailScreen`, maupun `CartTab`.
   - `WhatsAppOrderLauncher`:
     - Mendukung dependency injection khusus test (`setTestOverrides` / `resetTestOverrides`) untuk `launcher` dan `phoneResolver`.
     - `normalizePhoneNumber` menghapus karakter non-digit, mengubah awalan `0` menjadi `62`, dan menolak panjang `< 8` digit.
     - Membentuk URL `https://wa.me/<phone>?text=<Uri.encodeComponent(message)>` (URL-encoded tepat sekali) dan membuka via `launchUrl(uri, mode: LaunchMode.externalApplication)`.
     - **Draf pesanan aktual (`buildOrderDraft`):**
       ```text
       Halo <merchantName>, saya ingin memesan produk berikut dari LokalKita:
       - <productName> x<quantity> (<formattedSubtotal>)
       Perkiraan subtotal: <groupFormattedSubtotal>
       Mohon informasi ketersediaan dan konfirmasi pesanan. Terima kasih.
       ```
     - **Pesan chat umum aktual (`buildGeneralChatMessage`):**
       ```text
       Halo <merchantName>, saya ingin bertanya tentang produk UMKM Anda di LokalKita.
       ```
     - Keranjang **tidak dihapus** saat/setelah membuka WhatsApp (sesuai aturan sistem).

---

## 5. Perbandingan & Konflik Kode Flutter Aktual vs Backend Knowledge Base

Tabel berikut merangkum seluruh perbedaan antara kode Flutter aktual dan [01_LokalKita_Backend_Knowledge_Base.md](01_LokalKita_Backend_Knowledge_Base.md) agar dapat diselesaikan secara eksplisit pada **Phase 1 (Database Specification & API Contract)** tanpa mengubah konsep secara diam-diam:

| # | Area | Kode Flutter Aktual | Backend Knowledge Base | Dampak & Rekomendasi Penyelesaian |
|---|---|---|---|---|
| 1 | **Status Ketersediaan (Availability)** | 3 nilai enum: `available` (`Tersedia`), `limited` (`Stok Terbatas`), `outOfStock` (`Habis`). **Belum ada `preOrder`.** | 4 status (§3, §6.3): `READY_STOCK`, `LIMITED_STOCK`, `PRE_ORDER`, `OUT_OF_STOCK`. Label UI di dokumen berbahasa Inggris (`Ready Stock`, dst.). | Backend wajib mendukung **4 enum** (`READY_STOCK`, `LIMITED_STOCK`, `PRE_ORDER`, `OUT_OF_STOCK`). Flutter menambah `preOrder` pada Phase 5. Sepakati bahasa label UI (tetap konsisten Indonesia: `Tersedia`, `Stok Terbatas`, `Pre-order`, `Habis` atau sesuai desain). |
| 2 | **Atribut Satuan (`unit`)** | **Tidak ada** di model `Product`. Informasi kemasan hanya tertulis bebas di `description`. | §6.1 & §6.4 menyebut satuan perlu dikonfirmasi dari kode Flutter dan dicantumkan di template WA. | Konfirmasi untuk Phase 1: jadikan `unit` opsional/nullable di DB & API (mis. `VARCHAR(50) NULL`) atau tetapkan apakah akan ditambahkan sebagai field terstruktur. |
| 3 | **Template Draf Pesan WhatsApp** | Memakai format: `"Halo <Nama UMKM>, saya ingin memesan produk berikut dari LokalKita: ... - <Produk> x<Qty> (<Subtotal>) ... Perkiraan subtotal: ... Mohon informasi ketersediaan dan konfirmasi pesanan. Terima kasih."` | §6.4 mengusulkan: `"Halo Kak, saya menemukan produk Kakak melalui LokalKita dan ingin memesan: [daftar produk, jumlah, satuan, harga, subtotal]. Mohon konfirmasi ketersediaan dan informasi pembayarannya. Terima kasih."` | Pilih satu template kanonik pada API Contract Phase 1. Jika validasi dilakukan di server (`POST /api/v1/cart/validate`), server dapat mengembalikan data tervalidasi + teks/URL atau Flutter menyusun dari respons tervalidasi dengan format yang disepakati. |
| 4 | **Format `availability_updated_at`** | `Product.updatedAt` bertipe `String` terformat langsung (`'7 Des 2026, 08:00 WIB'`). | §6.3 & §9: timestamp server dengan zona waktu konsisten (`TIMESTAMPTZ`), ditampilkan sebagai WIB di UI. | API wajib mengirim ISO-8601 UTC (`availability_updated_at`), dan Flutter menambahkan helper formatter ke tampilan WIB (tetap mendukung fallback string untuk mode demo). |
| 5 | **Gambar Produk & Logo UMKM** | `Product.imageAsset` (aset lokal `Image.asset`) + `placeholderColor`; `MerchantContact` tidak punya `logoUrl` (hanya `initials`). | §6.1, §8, §9: `image_url` dan `logo_url` berupa URL persisten (HTTP/HTTPS). | API mengirim `image_url` & `logo_url` (`String?`, nullable). Pada Phase 5, Flutter mengganti/memperluas renderer ke `Image.network` dengan fallback placeholder/inisial saat `null` atau gagal muat. |
| 6 | **Format ID Entitas** | `String` slug (`prod-...`, `umkm-...`) di seluruh model, store, dan argumen rute. | §9: tipe ID ditentukan setelah audit Flutter (jangan memaksa UUID/integer tanpa mapping). | Karena Flutter sudah mengetik semua ID sebagai `String`, **UUID string (`UUID`) di PostgreSQL** sangat cocok dan aman (tidak mudah ditebak, tanpa konversi tipe di Flutter). Pastikan `HomeTab` tidak lagi hardcode ID `'umkm-dapur-uni-rani'` pada mode online. |
| 7 | **Format Nama Kecamatan (`district`)** | Nilai data polos (`Pauh`, `Padang Barat`, `Padang Utara`), sedangkan UI menambahkan prefiks `'Kec. $district, Padang'` / `'Kec. $district, Kota Padang'`. | §6.1 & §9: daftar kecamatan baku Kota Padang. | Simpan nama kecamatan **tanpa prefiks `Kec.`** di database (daftar baku 11 kecamatan Kota Padang) agar UI tidak menampilkan `"Kec. Kec. Pauh"`. |
| 8 | **Kategori Beranda vs Data Produk** | `HomeTab` hardcode 5 kategori (`Makanan`, `Kue & Roti`, `Minuman`, `Oleh-oleh`, `Kerajinan`), sementara `SampleProducts` hanya memakai 3 kategori. | §7 (F10), §9: tabel `categories` di DB, di-fetch via `GET /api/v1/categories`. | Seed awal tabel `categories` sebaiknya memuat minimal 5 kategori baku tersebut (`Makanan`, `Kue & Roti`, `Minuman`, `Oleh-oleh`, `Kerajinan`) dan Beranda/Katalog mengambil daftar kategori dari API saat online. |
| 9 | **Validasi Server pada Keranjang & WA** | `CartTab` memanggil `WhatsAppOrderLauncher.openOrderDraft` langsung dari state memori lokal tanpa memeriksa harga/stok/status aktif ke server. | §6.4: server memvalidasi ulang ID UMKM, daftar produk, quantity, harga terakhir dilihat, stok (`OUT_OF_STOCK` ditolak), dan keaktifan UMKM/produk sebelum redirect WA. | Implementasikan endpoint `POST /api/v1/cart/validate` pada backend dan sisipkan langkah validasi + dialog konfirmasi perubahan harga/stok pada Flutter (Phase 6) sebelum membuka `wa.me`. |
| 10 | **Pemisahan Mode Demo vs Mode Online** | Hanya ada Mode Demo (`DemoSession`). Tidak ada konfigurasi `BASE_URL` atau repository abstrak. | §11 & §12: mode demo dan online harus eksplisit; error login/jaringan online tidak boleh fallback diam-diam ke data contoh. | Siapkan konfigurasi eksplisit (mis. `--dart-define=API_BASE_URL=...` & `--dart-define=USE_DEMO_MODE=...`) serta interface repository pada Phase 5. |
| 11 | **Rute Awal & Alur Registrasi** | `initialRoute: AppRoutes.register`; submit Register hanya menampilkan SnackBar lokal. | §5 & §10: `POST /api/v1/auth/register` selalu membuat role `CUSTOMER`; autentikasi memakai JWT. | Tetapkan perilaku setelah register berhasil pada Phase 1 (otomatis login dengan token, atau redirect ke `/login` dengan notifikasi sukses) serta pertimbangkan apakah `initialRoute` tetap `/register` atau `/login` (memperhatikan dampak ke tes baseline). |
| 12 | **CTA "Gabung sebagai Mitra UMKM"** | Belum ada di layar Flutter mana pun. | §3 & §6.1: usulan komponen homepage/footer menuju WA admin (bukan fitur ke-14), status belum final. | Tidak dimasukkan ke scope backend wajib kecuali disepakati eksplisit pada Phase 1. |
| 13 | **Struktur Direktori Workspace** | `lokalkita-backend` berada **di dalam** `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend`. | §12 menggambarkannya sejajar di bawah `D:\metroinstitutstudent\`. | Pertahankan lokasi aktual tanpa memindahkan folder; jaga pemisahan logis lewat `.gitignore`, `analysis_options.yaml`, dan script terpisah. |

---

## 6. Audit Baseline Pengujian (`test/widget_test.dart`)

File `test/widget_test.dart` (1.502 baris) berisi **8 grup pengujian** dengan total **28 widget test** yang sudah diverifikasi **lulus seluruhnya (`28/28`)** bersama `flutter analyze` (`No issues found!`) pada baseline sebelum Phase 0:

| Grup Pengujian | Jumlah Test | Cakupan Utama |
|---|---:|---|
| `Layar Daftar Akun Konsumen` | 5 | Elemen UI, validasi kosong, format email/sandi/konfirmasi, toggle mata independen, SnackBar form valid |
| `Layar Masuk Konsumen dan Navigasi Daftar <-> Masuk` | 3 | Navigasi dua arah tanpa tumpukan rute, validasi form Masuk, toggle mata |
| `Halaman Utama Konsumen, Navigasi Bawah, dan Katalog Awal` | 3 | Login demo + pemberitahuan, alur 3 tab + logout bersihkan sesi & stack, responsivitas layar `320×480` |
| `Pencarian dan Filter Katalog` | 4 | Search case-insensitive + trim, filter gabungan kecamatan/kategori, empty state + Reset, responsivitas `320×480` |
| `Detail Produk dan Aksi Tambah ke Keranjang` | 3 | Routing berdasarkan ID, pertahanan filter saat kembali, akumulasi jumlah (`2 + 1 = 3`), produk Habis nonaktif |
| `Keranjang Belanja per UMKM` | 4 | Grup per UMKM, subtotal & badge, kurangi/hapus item & grup, layar `320×480`, pembentukan URI `wa.me` & draf akurat, penanganan nomor kosong/gagal launch |
| `Profil UMKM` | 3 | Detail → Profil → katalog UMKM → tambah Bolu → kembali ke Detail, Chat WA umum & fallback nomor kosong, produk Habis nonaktif |
| `Beranda Lengkap (Pencarian, Kategori, dan Produk UMKM Pilihan)` | 3 | Search dari Beranda ke Katalog + kembali dari Detail, filter kategori dari Beranda, quick-add & detail dari Produk UMKM Pilihan di `320×480` |

**Catatan Keterikatan Tes untuk Integrasi Phase 5–6:**
- Tes saat ini mem-pump `LokalKitaApp()` secara langsung dan mengasumsikan `initialRoute` adalah `/register`, mode demo aktif secara default saat login, serta menguji nomor/data dari `SampleMerchants` dan `SampleProducts`.
- Agar **28 tes baseline tetap lulus** saat integrasi backend, `LokalKitaApp` sebaiknya menerima dependency/mode opsional (default mode demo atau injectable repository pada widget test) sambil menambahkan suite tes terpisah untuk lapisan HTTP/online repository.

---

## 7. Temuan Keamanan, Privasi, & Risiko Teknis

| Tingkat | Temuan | Lokasi / Bukti | Tindakan yang Direkomendasikan |
|---|---|---|---|
| **Kritis** | **Nomor WhatsApp uji pribadi masih tercantum di kode sumber & tes** | `lib/features/catalog/data/sample_merchants.dart` & `test/widget_test.dart` | **Sanitasi segera** kembali ke nomor placeholder (mis. `6281200000001` / `6281200000002`) sebelum `git init` / commit pertama agar nomor pribadi tidak pernah masuk riwayat Git atau APK publik. |
| **Tinggi** | **Belum ada Git repository & backup baseline** | `D:\metroinstitutstudent\proyekandroidlokalkita` & `lokalkita-backend` (tidak ada `.git`) | Inisialisasi Git setelah sanitasi nomor pribadi, tambahkan aturan ignore untuk backend (`lokalkita-backend/node_modules/`, `lokalkita-backend/.env`), lalu buat commit/tag baseline (mis. `v0.1.0-flutter-demo-baseline`) dan salinan aman APK demo. |
| **Tinggi** | **Izin `INTERNET` belum ada di `main/AndroidManifest.xml`** | `android/app/src/main/AndroidManifest.xml` (hanya ada di `debug/` dan `profile/`) | Tambahkan `<uses-permission android:name="android.permission.INTERNET" />` pada Phase 5 sebelum membangun APK release/online. |
| **Sedang** | **Koeksistensi Flutter & Backend dalam satu folder root** | `.gitignore`, `analysis_options.yaml`, dan file kosong 0 byte `lokalkita-backend/-daet` | Saat Phase 2 (inisialisasi backend), pastikan `lokalkita-backend/.gitignore` mengabaikan `node_modules/` dan `.env`, perbarui `analysis_options.yaml` untuk meng-exclude `lokalkita-backend/**`, serta bersihkan file kosong `-daet` bila tidak diperlukan. |
| **Sedang** | **Belum ada abstraksi Repository/Service di Flutter** | `ProductDetailScreen`, `MerchantProfileScreen`, `HomeTab`, `CatalogTab`, `WhatsAppOrderLauncher` memanggil data statis langsung | Perkenalkan lapisan repository/service pada Phase 5 tanpa merusak 7 layar maupun UI existing. |
| **Sedang** | **Batas panjang kata sandi & keamanan bcrypt** | `RegisterFormValidator.validatePassword` hanya mengecek `length >= 8`, tanpa batas maksimum | Tetapkan batas panjang sandi (maks. 72 byte UTF-8) di backend validator dan samakan di Flutter pada Phase 3/5 agar tidak terjadi *bcrypt silent truncation*. |
| **Rendah** | **Konfigurasi signing release masih memakai debug key** | `android/app/build.gradle.kts` (`buildTypes.release`) | Pertahankan untuk debug demo; gunakan keystore release dan endpoint HTTPS murni (tanpa cleartext traffic di release) saat distribusi produksi. |

---

## 8. Rekomendasi Mapping Data Awal untuk Phase 1 (Database & API Contract)

Rekomendasi berikut menjadi jembatan langsung dari model Flutter aktual menuju spesifikasi database PostgreSQL dan kontrak REST API `/api/v1`:

### 8.1 Mapping Entitas & Field

| Entitas DB (PostgreSQL) | Field JSON API (usulan `snake_case`) | Mapping Field Flutter Existing | Catatan Penyesuaian |
|---|---|---|---|
| `users` | `id` (UUID), `full_name`, `email`, `role` (`CUSTOMER` \| `ADMIN`), `created_at` | `DemoSession.email` (diperluas menjadi `AuthUser` + `accessToken`) | Jangan pernah mengirim `password_hash` |
| `umkm` | `id` (UUID), `name`, `initials` (opsional/derived), `district`, `address`, `story`, `whatsapp_number`, `logo_url`, `is_active` | `MerchantContact` | Simpan `district` tanpa awalan `"Kec."`; `whatsapp_number` digit `62...` tanpa `+` |
| `categories` | `id` (UUID), `name` | `Product.category` & kategori `HomeTab` | Seed minimal 5 kategori: `Makanan`, `Kue & Roti`, `Minuman`, `Oleh-oleh`, `Kerajinan` |
| `products` | `id` (UUID), `umkm_id`, `umkm_name`, `umkm_initials`, `district`, `category_id`, `category_name`, `name`, `description`, `price` (int), `unit` (nullable), `image_url`, `availability_status`, `availability_updated_at` (ISO-8601), `is_active` | `Product` | Enum `READY_STOCK` / `LIMITED_STOCK` / `PRE_ORDER` / `OUT_OF_STOCK` |
| Validasi Cart (`POST /cart/validate`) | Request: `{ umkm_id, items: [{ product_id, quantity, expected_price }] }`<br>Response: `{ valid, umkm, items, subtotal, price_changed, unavailable_items, whatsapp_number, draft_message }` | `CartStore` + `MerchantCartGroup` + `WhatsAppOrderLauncher` | Server menghitung ulang subtotal dari harga DB dan memblokir `OUT_OF_STOCK` / nonaktif |

### 8.2 Keputusan Terbuka yang Perlu Dikonfirmasi Sebelum Phase 1 Selesai

1. **Sanitasi Nomor Uji & Git Baseline:** Kapan nomor uji pribadi pada `sample_merchants.dart` & `widget_test.dart` disanitasi dan repositori Git diinisialisasi?
2. **Pilihan Akses DB di Backend:** Menggunakan `pg` (SQL terstruktur + migration manual) atau `Prisma`?
3. **Field `unit` (satuan) & Template Pesan WA:** Apakah `unit` ditambahkan sebagai field opsional di DB/API, dan apakah template pesan WA memakai format Flutter aktual atau format Knowledge Base §6.4?
4. **Label Bahasa Status Ketersediaan:** Apakah label UI tetap berbahasa Indonesia (`Tersedia`, `Stok Terbatas`, `Pre-order`, `Habis`) untuk seluruh 4 enum server?
5. **Strategi Cart & Sesi:** Mengonfirmasi strategi *Cart lokal + validasi server (`POST /api/v1/cart/validate`)* untuk P0, serta durasi kedaluwarsa JWT dan alur pasca-registrasi (langsung login atau arahkan ke `/login`).
6. **Daftar Kecamatan Baku Kota Padang:** Mengonfirmasi penggunaan 11 kecamatan resmi Kota Padang sebagai daftar validasi baku di backend (format polos tanpa `"Kec."`).

---

## 9. Kesiapan Menuju Phase 1

Dengan selesainya audit Phase 0 ini:
- **Tidak ada file Flutter yang diubah** dan **tidak ada dependency yang dipasang**.
- Seluruh struktur kode, model, state, tes, konflik dengan Knowledge Base, serta risiko keamanan/privasi telah terdokumentasi berdasarkan inspeksi kode sumber langsung.
- Langkah berikutnya (**Phase 1**, setelah konfirmasi pengguna): menyusun dokumen terpisah **Database Specification (ERD & Schema PostgreSQL)** dan **API Contract (`/api/v1`)** yang kompatibel penuh dengan baseline Flutter di atas.
