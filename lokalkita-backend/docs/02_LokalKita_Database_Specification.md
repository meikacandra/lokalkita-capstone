# LokalKita — Database Specification (Phase 1A)

**Versi Dokumen:** 1.0  
**Tanggal:** 18 Desember 2026  
**Tahap:** Phase 1A — Database Specification (Blueprint Desain, Belum Dieksekusi)  
**Target Stack:** PostgreSQL (Hosted on Supabase) · Node.js LTS · Express.js · `pg` (`node-postgres`) · Flutter Mobile Customer (Existing) · React Web (Target)

> **Status Dokumen:** Dokumen ini adalah spesifikasi arsitektur dan cetak biru desain database PostgreSQL untuk tahap implementasi migrasi berikutnya (Phase 2). Tidak ada proyek Supabase yang dibuat, tidak ada SQL yang dieksekusi, dan tidak ada kode Flutter maupun backend yang dimodifikasi pada tahap ini.

---

## 1. Executive Summary

Dokumen ini menetapkan desain database PostgreSQL untuk platform **LokalKita** — katalog digital terpusat dan *hyperlocal discovery* UMKM Kota Padang yang mendukung alur **Discover → Explore → Collect → Connect (WhatsApp Click to Chat)**.

Inti arsitektur database tahap pertama (*Simplified MVP V1.0*) terdiri dari **4 tabel inti**:
1. `users` — akun pengguna terautentikasi dengan dua role teknis (`CUSTOMER` dan `ADMIN`).
2. `umkm` — profil usaha UMKM mitra eksternal Kota Padang yang dikelola terpusat oleh `ADMIN`.
3. `categories` — referensi kategori produk baku untuk pencarian dan filter.
4. `products` — katalog produk UMKM lengkap dengan harga Rupiah eksak (`INTEGER`), satuan (`unit`), status ketersediaan 4 nilai kanonik, dan timestamp pembaruan stok terpisah (`availability_updated_at`).

Keputusan kunci desain mencakup:
- **Primary Key `UUID`** (`DEFAULT gen_random_uuid()`) pada seluruh tabel inti — kompatibel langsung dengan tipe `String` pada seluruh model, rute, dan store Flutter existing, sekaligus mencegah enumerasi ID sekuensial.
- **Harga Rupiah `INTEGER` (`INT4`)** dengan `CHECK (price > 0)` (tanpa tipe floating-point) dan perhitungan agregat subtotal menggunakan `BIGINT` / integer aman di server agar langsung terserialisasi sebagai bilangan bulat JSON dan Dart `int`.
- **`VARCHAR` + `CHECK` constraint** untuk `availability_status` dan `role` (mengungguli `CREATE TYPE ... AS ENUM` untuk fleksibilitas migrasi SQL berversi dengan `pg`).
- **Tanpa persistensi keranjang pada tahap pertama:** `CartStore` Flutter tetap berjalan lokal di memori, sementara database menyediakan sumber kebenaran otoritatif bagi endpoint validasi server (`POST /api/v1/cart/validate`) sebelum pengalihan ke WhatsApp. Tabel `carts` dan `cart_items` didokumentasikan hanya sebagai entitas *deferred* untuk tahap lanjutan.
- **Keamanan berlapis:** koneksi PostgreSQL eksklusif dari backend Express (tidak pernah dari Flutter), pemisahan role migrasi vs runtime (*least privilege*), penutupan/pembatasan Supabase Data API untuk mencegah bypass Express, dan eksklusi total `password_hash` dari respons klien.

---

## 2. Source Documents and Decision Priority

Spesifikasi ini disusun dengan mengacu pada dokumen sumber berikut sesuai urutan otoritas (tertinggi ke terendah):

| Prioritas | Dokumen / Sumber | Lokasi | Peran Otoritas |
|---:|---|---|---|
| 1 | **Phase 0.5 Stabilization & Technical Decisions** | `lokalkita-backend/docs/00A_LokalKita_Phase_0_5_Stabilization_Report.md` | Sumber keputusan teknis terbaru yang mengunci stack (`pg`, bukan Prisma), 4 status kanonik, field `unit`, alur register→login, strategi cart lokal + validasi server, dan template pesan WA kanonik. |
| 2 | **Phase 0 Existing Flutter Audit** | `lokalkita-backend/docs/00_LokalKita_Existing_Flutter_Audit.md` | Bukti verifikasi aktual kode sumber Flutter (26 file `lib/`, 28 widget test, model `Product`, `MerchantContact`, `CartStore`, `DemoSession`, tag Git `mobile-demo-v1.0.0`). |
| 3 | **Backend Knowledge Base** | `lokalkita-backend/docs/01_LokalKita_Backend_Knowledge_Base.md` | Konteks produk, scope 13 fitur MVP, aturan bisnis domain UMKM/availability/WhatsApp, aktor & otorisasi, serta pagar keamanan minimum. |

**Klasifikasi informasi dalam dokumen ini:**
- **Terverifikasi (Verified):** Fakta dari kode Flutter baseline (`mobile-demo-v1.0.0`) dan laporan Phase 0 / 0.5.
- **Keputusan Teknis (Decided):** Keputusan yang dikunci pada Phase 0.5 dan spesifikasi Phase 1A ini.
- **Rekomendasi (Recommended):** Pilihan desain PostgreSQL (mis. `UUID`, `INTEGER`, `VARCHAR + CHECK`, index) untuk disetujui sebelum Phase 2.
- **Asumsi / Belum Final (Unresolved):** Daftar item pada Bagian 22 yang menunggu konfirmasi sebelum migrasi produksi.

---

## 3. Database Objectives

1. **Menjadi Single Source of Truth untuk seluruh klien:** Melayani aplikasi Flutter Mobile Customer (existing), React Web Customer (target), dan Web Admin / Postman melalui satu custom REST API Express.
2. **Menegakkan integritas data dan aturan bisnis di tingkat database:** Melindungi relasi produk–UMKM–kategori, konsistensi harga integer, status ketersediaan valid, format nomor WhatsApp, dan keunikan email walaupun terjadi bug di lapisan aplikasi.
3. **Menjaga kompatibilitas mulus dengan baseline Flutter:** Meminimalkan perubahan model UI Flutter existing (7 layar dan 28 widget test) sekaligus memisahkan Demo Mode dan Online Mode secara eksplisit.
4. **Mendukung validasi keranjang & WhatsApp yang akurat tanpa transaksi internal:** Memungkinkan server memverifikasi harga aktual, keaktifan UMKM/produk, kepemilikan produk, status stok, dan nomor WhatsApp penjual dalam satu query terstruktur.
5. **Sederhana, reproducible, dan mudah dipelihara:** Skema modular 4 tabel inti, migrasi SQL berversi yang idempoten dengan `pg`, tanpa *over-engineering* atau optimasi prematur.

---

## 4. Scope and Exclusions

### 4.1 Dalam Cakupan (In-Scope — 13 Fitur MVP)
- **F01 User Authentication:** Penyimpanan akun `CUSTOMER` dan `ADMIN`, hash sandi `bcrypt`, dan dukungan RBAC server-side.
- **F02 Homepage & F03 Product Catalog:** Query produk aktif dari UMKM aktif, kategori aktif, dan pengurutan dasar.
- **F04 Product Detail & F11 UMKM Profile:** Pengambilan detail produk by ID, profil UMKM by ID, serta katalog produk milik UMKM terkait.
- **F05 Product Search, F09 Regional Filter, F10 Product Category:** Pencarian *case-insensitive* pada nama produk/UMKM, filter kecamatan manual baku Kota Padang, dan filter kategori gabungan.
- **F06 Shopping Cart & F13 WhatsApp Order:** Query otoritatif untuk memvalidasi item keranjang per UMKM, mendeteksi perubahan harga/status, menghitung subtotal server, dan memasok nomor WhatsApp valid.
- **F07 Product Data Management:** Dukungan CRUD penuh oleh `ADMIN` untuk UMKM, produk, dan status ketersediaan (termasuk soft-deactivation `is_active = FALSE`).
- **F08 API & System Integration & F12 Product Availability Information:** 4 status ketersediaan kanonik dan `availability_updated_at` terpisah.

### 4.2 Di Luar Cakupan (Explicit Exclusions)
Tabel berikut **TIDAK BOLEH DIBUAT** pada arsitektur LokalKita MVP:
- ❌ `orders` / `order_items` / riwayat transaksi (redirect WhatsApp bukan transaksi sukses).
- ❌ `payments` / integrasi payment gateway.
- ❌ `shipments` / `deliveries` / tracking pengiriman.
- ❌ `inventory` / `stock_movements` / kuantitas stok aktual / pengurangan atau reservasi stok otomatis.
- ❌ `sellers` / `merchant_accounts` / dashboard seller / switch role seller (UMKM adalah mitra eksternal yang dikelola `ADMIN`).
- ❌ `wishlists`, `reviews`, `vouchers`, `analytics`, atau `merchant_applications`.
- ❌ `carts` dan `cart_items` **ditunda (deferred)** dari implementasi tahap pertama (dibahas khusus di Bagian 21).

---

## 5. Database Architecture

```text
┌─────────────────────────────────────────────────────────────────────────┐
│                            CLIENT LAYER                                 │
│  ┌─────────────────────────┐  ┌─────────────────────┐  ┌─────────────┐  │
│  │ Flutter Mobile Customer │  │ React Web Customer  │  │ Web Admin / │  │
│  │ (Existing · Cart Lokal) │  │ (Target)            │  │ Postman     │  │
│  └───────────┬─────────────┘  └──────────┬──────────┘  └──────┬──────┘  │
└──────────────┼───────────────────────────┼────────────────────┼─────────┘
               │ HTTPS + Bearer JWT        │ HTTPS + Bearer JWT │ HTTPS + JWT (ADMIN)
               ▼                           ▼                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                   CUSTOM BACKEND API (Node.js LTS + Express)            │
│   Helmet · CORS · Rate Limit · Zod Validation · JWT/RBAC · bcrypt       │
│   pg.Pool (Parameterized SQL · TLS · Runtime Least-Privilege Role)      │
└──────────────────────────────────┬──────────────────────────────────────┘
                                   │ PostgreSQL Wire Protocol (TLS)
                                   ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                  POSTGRESQL (HOSTED ON SUPABASE)                        │
│   [Supabase Data API / PostgREST: DINONAKTIFKAN / DIBATASI]             │
│                                                                         │
│   Core Tables:  users  ·  umkm  ·  categories  ·  products              │
│   Meta Table:   schema_migrations (pelacak versi SQL migration)         │
│                                                                         │
│   Optional: Supabase Storage (bucket publik read-only utk foto/logo)    │
└─────────────────────────────────────────────────────────────────────────┘

External Redirect (Client-side): Flutter / Web ──► https://wa.me/<nomor>?text=<draf>
```

**Prinsip Arsitektur:**
1. **Akses Eksklusif via Express:** Tidak ada SDK Supabase Client, tidak ada koneksi PostgreSQL langsung dari Flutter/Web, dan tidak ada penggunaan Supabase Auth sebagai mekanisme autentikasi utama.
2. **Pemisahan Schema / Akses:** Supabase Data API (`PostgREST`) tidak boleh menjadi jalur bypass Express (detail isolasi pada Bagian 17).
3. **Connection Pooling:** Menggunakan `pg.Pool` pada Express dengan parameter pool yang disesuaikan terhadap mode koneksi Supabase (Direct vs Session/Transaction Pooler diverifikasi saat Phase 2).

---

## 6. Entity Relationship Diagram (Mermaid)

```mermaid
erDiagram
    users {
        uuid id PK "DEFAULT gen_random_uuid()"
        varchar_120 full_name "NOT NULL"
        varchar_255 email UK "NOT NULL, lowercase trimmed"
        text password_hash "NOT NULL, bcrypt hash"
        varchar_20 role "NOT NULL, CUSTOMER | ADMIN"
        boolean is_active "NOT NULL, DEFAULT true"
        timestamptz created_at "NOT NULL, DEFAULT now()"
        timestamptz updated_at "NOT NULL, DEFAULT now()"
    }

    umkm {
        uuid id PK "DEFAULT gen_random_uuid()"
        varchar_150 name "NOT NULL"
        varchar_4 initials "NULL, optional 1-4 chars"
        text story "NOT NULL"
        varchar_60 district "NOT NULL, 11 kec. Padang"
        text address "NOT NULL"
        varchar_20 whatsapp_number "NOT NULL, ^62[0-9]{8,15}$"
        text logo_url "NULL, https URL"
        boolean is_active "NOT NULL, DEFAULT true"
        timestamptz created_at "NOT NULL, DEFAULT now()"
        timestamptz updated_at "NOT NULL, DEFAULT now()"
    }

    categories {
        uuid id PK "DEFAULT gen_random_uuid()"
        varchar_80 name UK "NOT NULL, case-insensitive unique"
        boolean is_active "NOT NULL, DEFAULT true"
        timestamptz created_at "NOT NULL, DEFAULT now()"
        timestamptz updated_at "NOT NULL, DEFAULT now()"
    }

    products {
        uuid id PK "DEFAULT gen_random_uuid()"
        uuid umkm_id FK "NOT NULL -> umkm.id"
        uuid category_id FK "NOT NULL -> categories.id"
        varchar_160 name "NOT NULL"
        text description "NOT NULL"
        integer price "NOT NULL, IDR > 0"
        varchar_30 unit "NOT NULL, DEFAULT 'pcs'"
        text image_url "NULL, https URL"
        varchar_20 availability_status "NOT NULL, 4 canonical values"
        timestamptz availability_updated_at "NOT NULL, DEFAULT now()"
        boolean is_active "NOT NULL, DEFAULT true"
        timestamptz created_at "NOT NULL, DEFAULT now()"
        timestamptz updated_at "NOT NULL, DEFAULT now()"
    }

    umkm ||--o{ products : "memiliki (1:N)"
    categories ||--o{ products : "mengelompokkan (1:N)"
```

*Catatan:* Entitas `users` pada tahap pertama berdiri independen tanpa foreign key ke `umkm` (karena UMKM adalah mitra eksternal, bukan akun seller) maupun ke `carts` (karena keranjang masih lokal di Flutter dan `users.id` diverifikasi via JWT pada endpoint validasi keranjang).

---

## 7. Complete Data Dictionary for Each Table

### 7.1 Tabel `users`

Menyimpan identitas pengguna terautentikasi untuk konsumen (`CUSTOMER`) dan pengelola internal (`ADMIN`).

| Column Name | PostgreSQL Type | Nullable | Default | Constraints | Business Purpose | Flutter Mapping |
|---|---|---|---|---|---|---|
| `id` | `UUID` | `NOT NULL` | `gen_random_uuid()` | `PRIMARY KEY` | Identitas unik permanen pengguna (subjek klaim JWT `sub`) | `AuthUser.id` (`String`, Phase 5) |
| `full_name` | `VARCHAR(120)` | `NOT NULL` | — | `CHECK (char_length(btrim(full_name)) >= 2)` | Nama lengkap pengguna dari form pendaftaran | `RegisterScreen` field `Nama Lengkap` → `AuthUser.fullName` |
| `email` | `VARCHAR(255)` | `NOT NULL` | — | `UNIQUE`, `CHECK (email = lower(btrim(email)) AND email <> '')` | Kredensial login unik yang dinormalisasi huruf kecil & trimmed | `DemoSession.email` → `AuthUser.email` (`String`) |
| `password_hash` | `TEXT` | `NOT NULL` | — | `CHECK (char_length(password_hash) >= 50)` | Hash sandi hasil `bcrypt` (tidak pernah plaintext, tidak pernah dikirim ke klien) | **Tidak dimapping ke Flutter** (server-only) |
| `role` | `VARCHAR(20)` | `NOT NULL` | `'CUSTOMER'` | `CHECK (role IN ('CUSTOMER', 'ADMIN'))` | Otorisasi RBAC server-side (`CUSTOMER` untuk publik, `ADMIN` internal) | `AuthUser.role` (`String`, Phase 5) |
| `is_active` | `BOOLEAN` | `NOT NULL` | `TRUE` | — | Status aktif akun; memungkinkan penonaktifan akun tanpa menghapus jejak | Server-side auth check (menolak login jika `FALSE`) |
| `created_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Waktu pendaftaran akun (UTC di DB) | Opsional (`AuthUser.createdAt`) |
| `updated_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Waktu pembaruan terakhir data akun | Opsional / audit internal |

### 7.2 Tabel `umkm`

Menyimpan profil usaha dan kontak WhatsApp UMKM mitra Kota Padang yang dikelola oleh `ADMIN`.

| Column Name | PostgreSQL Type | Nullable | Default | Constraints | Business Purpose | Flutter Mapping |
|---|---|---|---|---|---|---|
| `id` | `UUID` | `NOT NULL` | `gen_random_uuid()` | `PRIMARY KEY` | Identitas unik UMKM; dasar pengelompokan keranjang & navigasi profil | `MerchantContact.id` & `Product.merchantId` (`String`) |
| `name` | `VARCHAR(150)` | `NOT NULL` | — | `CHECK (char_length(btrim(name)) >= 2)` | Nama usaha UMKM | `MerchantContact.name` & `Product.merchantName` (`String`) |
| `initials` | `VARCHAR(4)` | `NULL` | `NULL` | `CHECK (initials IS NULL OR char_length(btrim(initials)) BETWEEN 1 AND 4)` | Inisial avatar opsional (mis. `UR`, `KR`, `UE`) bila `logo_url` kosong; backend/klien menurunkannya dari `name` jika `NULL` | `MerchantContact.initials` & `Product.merchantInitials` (`String`) |
| `story` | `TEXT` | `NOT NULL` | — | `CHECK (char_length(btrim(story)) > 0)` | Cerita usaha / deskripsi profil UMKM pada layar Profil UMKM | `MerchantContact.story` (`String`) |
| `district` | `VARCHAR(60)` | `NOT NULL` | — | `CHECK (district IN ('Bungus Teluk Kabung', 'Koto Tangah', 'Kuranji', 'Lubuk Begalung', 'Lubuk Kilangan', 'Nanggalo', 'Padang Barat', 'Padang Selatan', 'Padang Timur', 'Padang Utara', 'Pauh'))` | Nama kecamatan baku Kota Padang **tanpa prefiks `Kec.`** untuk filter wilayah | `MerchantContact.district` & `Product.district` (`String`) |
| `address` | `TEXT` | `NOT NULL` | — | `CHECK (char_length(btrim(address)) >= 5)` | Alamat fisik usaha untuk informasi pelanggan di Profil UMKM | `MerchantContact.address` (`String`) |
| `whatsapp_number` | `VARCHAR(20)` | `NOT NULL` | — | `CHECK (whatsapp_number ~ '^62[0-9]{8,15}$')` | Nomor WhatsApp bisnis ternormalisasi (digit internasional tanpa `+`) untuk URL `wa.me` | `MerchantContact.whatsappNumber` (`String`) |
| `logo_url` | `TEXT` | `NULL` | `NULL` | `CHECK (logo_url IS NULL OR logo_url ~ '^https?://')` | URL gambar logo UMKM (persisten, bukan Base64); fallback ke kotak inisial bila `NULL` | `MerchantContact.logoUrl` (`String?`, ditambahkan Phase 5) |
| `is_active` | `BOOLEAN` | `NOT NULL` | `TRUE` | — | Status publikasi UMKM; jika `FALSE`, profil dan seluruh produknya tersembunyi & tidak dapat dipesan | Filter server-side (`is_active = TRUE`) |
| `created_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Waktu profil UMKM ditambahkan admin | Audit internal |
| `updated_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Waktu pembaruan terakhir profil/kontak UMKM | Audit internal |

*Catatan Validasi Nomor WhatsApp:* Pola regex `^62[0-9]{8,15}$` (total 10–17 digit, diawali kode negara Indonesia `62`) menjamin nomor siap pakai untuk tautan Click to Chat `https://wa.me/<whatsapp_number>?text=...`. Namun, **validitas format sintaksis tidak membuktikan kepemilikan nomor atau status registrasi aktif pada WhatsApp** — verifikasi kontak aktual merupakan tanggung jawab prosedur onboarding admin (KB §6.1).

### 7.3 Tabel `categories`

Menyimpan daftar referensi kategori produk baku agar filter kategori konsisten antar klien.

| Column Name | PostgreSQL Type | Nullable | Default | Constraints | Business Purpose | Flutter Mapping |
|---|---|---|---|---|---|---|
| `id` | `UUID` | `NOT NULL` | `gen_random_uuid()` | `PRIMARY KEY` | Identitas unik kategori produk | `Category.id` & `Product.categoryId` (`String`, Phase 5) |
| `name` | `VARCHAR(80)` | `NOT NULL` | — | `CHECK (char_length(btrim(name)) >= 2)`, unique case-insensitive index `UNIQUE (lower(btrim(name)))` | Nama tampilan kategori (mis. `Makanan`, `Kue & Roti`, `Minuman`, `Oleh-oleh`, `Kerajinan`) | `Product.category` (`String`) & tile kategori `HomeTab` |
| `is_active` | `BOOLEAN` | `NOT NULL` | `TRUE` | — | Memungkinkan penonaktifan kategori lama tanpa melanggar FK produk historis/nonaktif | Filter daftar kategori publik `GET /categories` |
| `created_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Waktu kategori dibuat (terutama saat seed) | Audit internal |
| `updated_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Waktu pembaruan terakhir nama/status kategori | Audit internal |

*Justifikasi `is_active` dan timestamps pada `categories`:* Meskipun pada tahap awal kategori dikelola melalui seed data, keberadaan `is_active` mencegah kebutuhan `DELETE` destruktif yang melanggar foreign key dari `products`, sementara `created_at`/`updated_at` menjaga konsistensi audit di seluruh tabel inti.

### 7.4 Tabel `products`

Menyimpan katalog produk UMKM yang ditampilkan pada Beranda, Katalog, Detail Produk, Profil UMKM, dan menjadi sumber kebenaran validasi Keranjang/WhatsApp.

| Column Name | PostgreSQL Type | Nullable | Default | Constraints | Business Purpose | Flutter Mapping |
|---|---|---|---|---|---|---|
| `id` | `UUID` | `NOT NULL` | `gen_random_uuid()` | `PRIMARY KEY` | Identitas unik produk; kunci item di `CartStore` dan argumen `/product-detail` | `Product.id` (`String`) |
| `umkm_id` | `UUID` | `NOT NULL` | — | `FOREIGN KEY REFERENCES umkm(id) ON DELETE RESTRICT ON UPDATE RESTRICT` | Menautkan produk tepat ke satu UMKM pemilik | `Product.merchantId` (`String`) |
| `category_id` | `UUID` | `NOT NULL` | — | `FOREIGN KEY REFERENCES categories(id) ON DELETE RESTRICT ON UPDATE RESTRICT` | Menautkan produk tepat ke satu kategori baku | `Product.categoryId` (`String`, Phase 5) + join `category` name |
| `name` | `VARCHAR(160)` | `NOT NULL` | — | `CHECK (char_length(btrim(name)) >= 2)` | Nama produk yang ditampilkan pada kartu, detail, dan draf WhatsApp | `Product.name` (`String`) |
| `description` | `TEXT` | `NOT NULL` | — | `CHECK (char_length(btrim(description)) > 0)` | Deskripsi lengkap produk pada layar Detail Produk | `Product.description` (`String`) |
| `price` | `INTEGER` | `NOT NULL` | — | `CHECK (price > 0 AND price <= 100000000)` | Harga satuan eksak dalam Rupiah (bilangan bulat positif, tanpa desimal/float) | `Product.price` (`int`) |
| `unit` | `VARCHAR(30)` | `NOT NULL` | `'pcs'` | `CHECK (char_length(btrim(unit)) >= 1)` | Satuan penjualan produk (contoh: `kotak`, `bungkus`, `gelas`, `botol`, `pcs`) untuk draf WA kanonik | `Product.unit` (`String`, ditambahkan Phase 5) |
| `image_url` | `TEXT` | `NULL` | `NULL` | `CHECK (image_url IS NULL OR image_url ~ '^https?://')` | URL foto produk (persisten, bukan Base64); fallback placeholder jika `NULL` | `Product.imageUrl` (`String?`, ditambahkan Phase 5; `imageAsset` tetap utk Demo Mode) |
| `availability_status` | `VARCHAR(20)` | `NOT NULL` | `'READY_STOCK'` | `CHECK (availability_status IN ('READY_STOCK', 'LIMITED_STOCK', 'PRE_ORDER', 'OUT_OF_STOCK'))` | Status ketersediaan kualitatif (bukan kuantitas stok fisik) | `Product.stockStatus` (`ProductStockStatus`) |
| `availability_updated_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Waktu terakhir informasi ketersediaan dikonfirmasi/diperbarui server | `Product.updatedAt` (di-format WIB di Flutter, Phase 5) |
| `is_active` | `BOOLEAN` | `NOT NULL` | `TRUE` | — | Status publikasi produk; `FALSE` menyembunyikan produk dari konsumen dan memblokir pemesanan | Filter server-side (`is_active = TRUE`) |
| `created_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Waktu produk ditambahkan admin | Pengurutan katalog default |
| `updated_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Waktu pembaruan terakhir atribut umum produk (terpisah dari `availability_updated_at`) | Audit internal / admin |

### 7.5 Pertimbangan Representasi Moneter (`products.price`) & Serialisasi JSON

- **Mengapa `INTEGER` (`INT4`), bukan `FLOAT`/`DOUBLE PRECISION`, `BIGINT`, atau `NUMERIC`:**
  1. **Tanpa Floating-Point:** Rupiah ritel UMKM tidak memiliki pecahan sen dan tidak boleh menggunakan `REAL`/`DOUBLE PRECISION` karena risiko kesalahan presisi biner.
  2. **Kapasitas `INT4` Sangat Memadai:** `INTEGER` bertanda 32-bit menampung hingga `Rp2.147.483.647` per satuan produk. Dengan constraint `CHECK (price > 0 AND price <= 100000000)` (batas atas wajar Rp100 juta per unit produk UMKM), risiko typo harga ekstrem juga tertahan di level database.
  3. **Keamanan Serialisasi JSON pada `pg` (`node-postgres`):** Driver `pg` mengonversi `INT4` PostgreSQL secara otomatis menjadi JavaScript `number` (integer eksak), sedangkan `BIGINT` (`INT8`) dan `NUMERIC` secara default dikembalikan oleh `pg` sebagai **`string`** di JavaScript (berisiko menimbulkan bug penggabungan string atau mewajibkan konversi manual di setiap query).
  4. **Keselarasan dengan Flutter:** `Product.price` di Flutter sudah bertipe `int` (64-bit signed di Dart VM Android) dan diformat langsung dengan `Product.formatRupiah(int)`.
  5. **Perhitungan Subtotal Aman:** Saat menghitung subtotal grup UMKM (`SUM(price::BIGINT * quantity)`), server memakai aritmetika `BIGINT` / JavaScript safe integer (`<= Number.MAX_SAFE_INTEGER`, yaitu $9 \times 10^{15}$) dan mengembalikan integer JSON eksak ke klien.
- **Keputusan Harga Positif (`price > 0`):** Harga `0` ditolak karena seluruh entri katalog adalah produk komersial UMKM; produk dengan harga belum ditetapkan tidak boleh dipublikasikan dengan harga `Rp0` yang menyesatkan konsumen di draf WhatsApp.

### 7.6 Tabel Metadata Migrasi (`schema_migrations`)

Untuk mendukung *versioned SQL migrations* menggunakan `pg` tanpa ORM, runner migrasi pada Phase 2 akan memelihara tabel metadata ringan:

| Column Name | PostgreSQL Type | Nullable | Default | Constraints | Purpose |
|---|---|---|---|---|---|
| `version` | `VARCHAR(50)` | `NOT NULL` | — | `PRIMARY KEY` | Nomor/kode unik file migrasi (mis. `001_create_users`) |
| `checksum` | `VARCHAR(64)` | `NULL` | `NULL` | — | Hash SHA-256 opsional untuk mendeteksi perubahan file migrasi yang sudah diterapkan |
| `applied_at` | `TIMESTAMPTZ` | `NOT NULL` | `NOW()` | — | Timestamp penerapan migrasi |

---

## 8. Identifier Strategy

### 8.1 Pemeriksaan ID pada Flutter Existing (Terverifikasi Phase 0)
Pada kode Flutter saat ini:
- `Product.id` → `String` (contoh demo: `'prod-brownies-uni-rani'`).
- `Product.merchantId` & `MerchantContact.id` → `String` (contoh demo: `'umkm-dapur-uni-rani'`).
- `CartStore._itemsById` → `Map<String, CartItem>` berkunci `String`.
- `AppRoutes.onGenerateRoute` → menerima argumen `String` untuk `/product-detail` dan `/merchant-profile`.

### 8.2 Evaluasi Kandidat Strategi Primary Key

| Kriteria | `UUID` (`gen_random_uuid()`) *(Direkomendasikan)* | `BIGSERIAL` / `INTEGER` | Custom Slug `TEXT` (`prod-...`) |
|---|---|---|---|
| Kompatibilitas dengan Flutter `String` ID | **Langsung cocok** tanpa konversi tipe | Perlu konversi int ↔ String | Cocok, tetapi rawan inkonsistensi |
| Keamanan (Anti-Enumeration) | **Tinggi** — ID tidak dapat ditebak secara berurutan | Rendah — `/users/1`, `/products/2` mudah ditebak | Sedang — membocorkan nama usaha/produk |
| Kemudahan Admin CRUD | **Otomatis di DB** (`DEFAULT gen_random_uuid()`), bebas bentrok nama | Otomatis di DB | Kompleks (harus kelola regenerasi/tabrakan slug saat nama berubah) |
| Ukuran & Indeks PostgreSQL | 16 byte native binary (`UUID` type, lebih kecil & cepat dibanding `TEXT` 36 byte) | 4–8 byte | Bervariasi (30–60+ byte `TEXT`) |
| Kompatibilitas Web React (Target) | Standar URL-safe & JSON string | Standar | URL-safe |

### 8.3 Keputusan Rekomendasi & Mapping ke Flutter
- **Strategi Final yang Direkomendasikan:** Gunakan **`UUID` (`DEFAULT gen_random_uuid()`)** untuk seluruh 4 tabel inti (`users`, `umkm`, `categories`, `products`). PostgreSQL 13+ (termasuk PostgreSQL pada Supabase) sudah menyediakan `gen_random_uuid()` secara *built-in* tanpa ketergantungan ekstensi tambahan.
- **Mapping ke Flutter (Phase 5):**
  - Dalam **Online Mode**, seluruh ID datang dari API sebagai string UUID kanonik 36 karakter huruf kecil (mis. `"a1b2c3d4-..."`) dan langsung masuk ke `Product.id`, `Product.merchantId`, `MerchantContact.id`, `CartStore`, serta argumen navigasi tanpa perubahan tipe data.
  - Dalam **Demo Mode**, ID slug contoh (`prod-...`, `umkm-...`) tetap dipertahankan sehingga **28 widget test baseline tidak terganggu**.
  - **Perhatian khusus (`HomeTab`):** `HomeTab._openFeaturedMerchant()` yang saat ini menanam keras `'umkm-dapur-uni-rani'` wajib disesuaikan pada Phase 5 (Online Mode) agar mengambil UMKM unggulan dari data API atau konfigurasi dinamis, bukan ID slug hardcoded.

---

## 9. Relationships and Cardinality

| Relasi | Parent Table | Child Table | Foreign Key | Kardinalitas | Sifat Relasi |
|---|---|---|---|---|---|
| UMKM → Produk | `umkm` | `products` | `products.umkm_id → umkm.id` | **1 : N** (`1` UMKM memiliki `0..N` produk; setiap produk wajib milik tepat `1` UMKM) | Mandatory di sisi `products` (`NOT NULL`) |
| Kategori → Produk | `categories` | `products` | `products.category_id → categories.id` | **1 : N** (`1` kategori mengelompokkan `0..N` produk; setiap produk wajib milik tepat `1` kategori) | Mandatory di sisi `products` (`NOT NULL`) |
| User ↔ Tabel Lain (Tahap 1) | `users` | — | *(Tidak ada FK di Tahap 1)* | Independen | Kepemilikan aksi terautentikasi (`CUSTOMER` / `ADMIN`) ditegakkan via JWT di Express |

**Aturan Bisnis Relasional Utama:**
1. Produk tidak boleh yatim (*orphan*): `umkm_id` dan `category_id` bersifat `NOT NULL` dengan FK aktif.
2. Pengelompokan keranjang di server pada `POST /api/v1/cart/validate` **harus** diverifikasi terhadap `products.umkm_id = $umkm_id` di database — bukan mempercayai pengelompokan dari klien.
3. Setiap query publik konsumen (`GET /products`, `GET /products/:id`, `GET /umkm/:id`, `GET /umkm/:id/products`, `POST /cart/validate`) wajib menyertakan syarat `umkm.is_active = TRUE` **dan** `products.is_active = TRUE`.

---

## 10. Constraints and Referential Integrity

### 10.1 Ringkasan Constraint Database
- **Primary Keys:** `pk_users`, `pk_umkm`, `pk_categories`, `pk_products` pada kolom `id` (`UUID`).
- **Foreign Keys & Delete/Update Rules:**
  - `fk_products_umkm`: `FOREIGN KEY (umkm_id) REFERENCES umkm(id) ON DELETE RESTRICT ON UPDATE RESTRICT`
  - `fk_products_category`: `FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE RESTRICT ON UPDATE RESTRICT`
  - **Alasan `ON DELETE RESTRICT` (menolak `ON DELETE CASCADE`):** Mencegah penghapusan destruktif tak sengaja terhadap seluruh katalog produk suatu UMKM atau kategori. Penghapusan bisnis dilakukan melalui **soft-deactivation (`is_active = FALSE`)**.
  - **Alasan `ON UPDATE RESTRICT`:** Primary key `UUID` bersifat immutable dan tidak boleh diubah setelah dibuat.
- **Unique Constraints:**
  - `uq_users_email`: unik pada `users(email)` (dipadukan dengan `CHECK (email = lower(btrim(email)))` sehingga `Nadia@Unand.ac.id` dan `nadia@unand.ac.id` tidak mungkin ganda).
  - `uq_categories_name_lower`: unique expression index pada `categories (lower(btrim(name)))`.
- **CHECK Constraints:**
  - `users`: `role IN ('CUSTOMER', 'ADMIN')`, `email = lower(btrim(email)) AND email <> ''`, `char_length(btrim(full_name)) >= 2`, `char_length(password_hash) >= 50`.
  - `umkm`: `district` dalam 11 kecamatan resmi Kota Padang, `whatsapp_number ~ '^62[0-9]{8,15}$'`, `logo_url IS NULL OR logo_url ~ '^https?://'`, `name` & `story` & `address` tidak kosong/whitespace.
  - `categories`: `char_length(btrim(name)) >= 2`.
  - `products`: `price > 0 AND price <= 100000000`, `availability_status IN ('READY_STOCK', 'LIMITED_STOCK', 'PRE_ORDER', 'OUT_OF_STOCK')`, `image_url IS NULL OR image_url ~ '^https?://'`, `name` & `description` & `unit` tidak kosong/whitespace.

### 10.2 Perilaku Deaktivasi (Soft-Deactivation Rules)

| Skenario Deaktivasi | Efek di Database | Efek ke Konsumen (API Publik & Validasi Cart) | Efek ke Admin |
|---|---|---|---|
| Admin set `products.is_active = FALSE` | Baris tetap tersimpan, `updated_at` berubah | Produk hilang dari Beranda, Katalog, Profil UMKM; `GET /products/:id` mengembalikan `404`; `POST /cart/validate` memblokir pengajuan item tersebut | Tetap terlihat di endpoint admin (`GET /admin/products`) dan dapat diaktifkan kembali |
| Admin set `umkm.is_active = FALSE` | Baris UMKM tetap tersimpan; baris `products` terkait **tidak perlu diubah secara destruktif** | Profil UMKM (`GET /umkm/:id`) mengembalikan `404`; **seluruh produk UMKM tersebut otomatis tidak muncul** di katalog & **diblokir** pada `POST /cart/validate` karena join selalu memeriksa `u.is_active = TRUE AND p.is_active = TRUE` | Tetap terlihat di endpoint admin (`GET /admin/umkm`) dan dapat diaktifkan kembali tanpa kehilangan status produk masing-masing |
| Admin set `categories.is_active = FALSE` | Kategori tidak lagi muncul di `GET /categories` | Produk aktif tetap valid di database; admin disarankan memindahkan produk ke kategori aktif sebelum menonaktifkan kategori | Tetap dapat dipantau oleh admin |

### 10.3 Penanganan Timestamp (`updated_at`)
- Seluruh 4 tabel inti memiliki `created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()` dan `updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()`.
- Disarankan satu fungsi trigger PostgreSQL bersama (`set_updated_at()`) pada `BEFORE UPDATE` di keempat tabel agar `updated_at` selalu terjamin mutakhir di level database tanpa bergantung pada ketelitian setiap query aplikasi.
- **Pengecualian Kritis:** Trigger `set_updated_at()` **TIDAK BOLEH** menyentuh kolom `products.availability_updated_at` (lihat Bagian 11).

---

## 11. Availability Status Business Rules

### 11.1 Empat Nilai Kanonik & Pemetaan Flutter

| Database & API Value | Flutter Enum (`ProductStockStatus`) | Label UI | Tampil di Katalog Aktif | Boleh Ditambah / Diajukan WA |
|---|---|---|---|---|
| `READY_STOCK` | `available` *(existing)* | `Tersedia` | Ya | Ya |
| `LIMITED_STOCK` | `limited` *(existing)* | `Stok Terbatas` | Ya | Ya |
| `PRE_ORDER` | `preOrder` *(ditambah pada Phase 5)* | `Pre-order` | Ya | Ya |
| `OUT_OF_STOCK` | `outOfStock` *(existing)* | `Habis` | Ya *(tombol tambah nonaktif)* | **Tidak** (ditolak UI & server) |

### 11.2 Evaluasi PostgreSQL `ENUM` vs `VARCHAR` + `CHECK` Constraint
**Keputusan Rekomendasi: `VARCHAR(20)` + Named `CHECK` Constraint (`chk_products_availability_status`).**

Alasan teknis untuk proyek LokalKita:
1. **Kemudahan Migrasi SQL Berversi (`pg`):** Mengubah atau menghapus nilai pada PostgreSQL `CREATE TYPE ... AS ENUM` rumit (tidak ada `DROP VALUE`, memerlukan penggantian tipe/tabel), sedangkan `CHECK` constraint cukup `DROP CONSTRAINT` + `ADD CONSTRAINT` dalam satu transaksi migrasi bersih.
2. **Kesederhanaan Driver `pg`:** Nilai langsung kembali sebagai `string` JavaScript standar tanpa bergantung pada cache OID custom type di connection pool.
3. **Integritas Setara:** Database tetap menolak 100% nilai di luar keempat string kanonik tersebut.
4. **Trade-off:** Selisih penyimpanan beberapa byte per baris dibanding 4-byte `ENUM` sama sekali tidak signifikan untuk skala ratusan hingga ribuan produk UMKM Kota Padang.

### 11.3 Pemisahan `updated_at` vs `availability_updated_at`

| Kejadian | `products.updated_at` | `products.availability_updated_at` |
|---|---|---|
| Produk baru dibuat (`INSERT`) | Diisi `NOW()` | Diisi `NOW()` |
| Admin mengubah deskripsi, nama, foto, satuan, atau harga (`PATCH /admin/products/:id`) tanpa menyentuh status stok | **Berubah** ke `NOW()` | **TIDAK BERUBAH** (tetap waktu konfirmasi stok terakhir) |
| Admin mengubah atau mengonfirmasi ulang status stok via endpoint khusus (`PATCH /admin/products/:id/availability`) — termasuk mengonfirmasi status yang sama tetap `READY_STOCK` pada jam baru | **Berubah** ke `NOW()` | **Berubah** ke `NOW()` (ditetapkan oleh server, tidak menerima timestamp dari client) |
| Admin mengubah `availability_status` ke nilai berbeda melalui `PATCH /admin/products/:id` (jika diizinkan di API Contract) | **Berubah** ke `NOW()` | **Berubah** ke `NOW()` hanya bila nilai status berubah (`IS DISTINCT FROM`) |
| Konsumen membuka WhatsApp / validasi keranjang | **Tidak berubah** | **Tidak berubah** (tidak ada mutasi stok otomatis) |

*Catatan Domain:* Status `READY_STOCK` yang diperbarui pukul 08:00 WIB bersifat informasional kualitatif dan **tidak menjamin ketersediaan fisik** beberapa jam kemudian; konfirmasi final tetap terjadi melalui WhatsApp penjual.

---

## 12. Indexing Strategy

Index dirancang secara proporsional berdasarkan pola query aktual aplikasi (menghindari *premature over-indexing*):

### 12.1 Index Inti Wajib (Tahap Migrasi Awal)

| Nama Index | Tabel | Definisi Kolom / Ekspresi | Jenis | Query yang Didukung |
|---|---|---|---|---|
| `pk_users` / `uq_users_email` | `users` | `(id)` / `(email)` | B-Tree (PK / Unique) | Login by email, cek duplikat registrasi, lookup JWT `sub` |
| `pk_umkm` | `umkm` | `(id)` | B-Tree (PK) | `GET /umkm/:id`, join dari `products`, validasi cart |
| `idx_umkm_active_district` | `umkm` | `(district) WHERE is_active = TRUE` | Partial B-Tree | Filter wilayah kecamatan (`F09`) pada UMKM aktif |
| `pk_categories` / `uq_categories_name_lower` | `categories` | `(id)` / `(lower(btrim(name)))` | B-Tree (PK / Unique) | `GET /categories`, pencegahan duplikat nama kategori |
| `pk_products` | `products` | `(id)` | B-Tree (PK) | `GET /products/:id`, `WHERE p.id = ANY($1::uuid[])` saat validasi cart |
| `idx_products_umkm_active` | `products` | `(umkm_id, is_active)` | Composite B-Tree | `GET /umkm/:id/products` (`F11`), pengecekan FK `ON DELETE RESTRICT`, filter produk aktif milik UMKM |
| `idx_products_category_active` | `products` | `(category_id, is_active)` | Composite B-Tree | Filter kategori (`F10`) pada produk aktif |
| `idx_products_active_created` | `products` | `(created_at DESC) WHERE is_active = TRUE` | Partial B-Tree | Daftar katalog default (`F02`, `F03`) urut terbaru |

### 12.2 Index Pencarian Substring (`pg_trgm` — Opsional / Direkomendasikan)
Pencarian LokalKita (`F05`) bersifat *case-insensitive substring match* (`ILIKE '%uni rani%'`) pada `products.name` dan `umkm.name`. B-Tree standar tidak digunakan oleh `ILIKE '%...%'` (awalan wildcard `%`).
- Untuk skala awal (< 1.000 baris), sequential scan pada tabel aktif masih sangat cepat (< 5 ms).
- Jika ekstensi standar `pg_trgm` tersedia dan diizinkan pada proyek Supabase (diperiksa saat Phase 2), dapat ditambahkan dua GIN trigram index ringan:
  - `idx_products_name_trgm` pada `products USING GIN (lower(name) gin_trgm_ops)`
  - `idx_umkm_name_trgm` pada `umkm USING GIN (lower(name) gin_trgm_ops)`
- Tidak diperlukan *full-text search* (`tsvector`) maupun mesin pencari eksternal (Elasticsearch/Meilisearch) karena tidak relevan untuk skala MVP dan *stemming* bahasa Inggris dapat mengganggu nama lokal Minangkabau (seperti *"Sanjai"*, *"Uni Rani"*, *"Pauh"*).

### 12.3 Index yang Sengaja Dihindari
- Tidak membuat index pada kolom kardinalitas rendah seperti `users.role` atau `products.is_active` berdiri sendiri (lebih efektif memakai *partial index* `WHERE is_active = TRUE`).

---

## 13. Authentication and Role Data Requirements

1. **Dua Role Teknis Saja:** `CUSTOMER` dan `ADMIN` (ditegakkan oleh `CHECK (role IN ('CUSTOMER', 'ADMIN'))` dengan default `'CUSTOMER'`). Label operasional seperti "Super Admin" bukan role ketiga.
2. **Registrasi Publik (`POST /api/v1/auth/register`):**
   - Server **selalu** mengisi `role = 'CUSTOMER'` secara hardcoded di query `INSERT` — field `role` apa pun dari payload klien wajib diabaikan atau ditolak oleh validator Zod.
   - Email dinormalisasi dengan `email.trim().toLowerCase()` sebelum pengecekan keunikan dan penyimpanan.
   - Panjang sandi divalidasi minimal `8` karakter dan maksimal `72` byte UTF-8 (mencegah *bcrypt silent truncation* sesuai KB §11).
   - Sandi di-hash menggunakan `bcrypt` (cost factor minimal `10`–`12`, diuji latensinya saat Phase 3). Plaintext tidak pernah disimpan atau dicatat di log.
   - **Keputusan Phase 0.5:** Registrasi sukses **tidak melakukan auto-login**; klien diarahkan ke layar Login.
3. **Provisioning Akun `ADMIN`:**
   - Tidak ada endpoint registrasi atau promosi role ke `ADMIN`.
   - Akun `ADMIN` awal dibuat secara internal melalui script seed/CLI terpisah yang membaca kredensial dari environment variable lokal (bukan password hardcoded di Git).
4. **Penegakan RBAC & Eksklusi `password_hash`:**
   - Middleware autentikasi memverifikasi tanda tangan JWT, expiry, dan (disarankan) status `is_active` + `role` dari sumber tepercaya di server.
   - Query `SELECT` yang dikembalikan ke klien hanya boleh memproyeksikan `(id, full_name, email, role, created_at)` — **`password_hash` tidak pernah keluar dari lapisan service autentikasi**.

---

## 14. Flutter Model-to-Database Mapping

### 14.1 Tabel Pemetaan `Product` (`lib/features/catalog/models/product.dart`)

| Field Flutter Existing | Tipe Dart | Sumber Kolom DB | Transformasi / Catatan Integrasi (Phase 5) |
|---|---|---|---|
| `id` | `String` | `products.id` (`UUID`) | Langsung sebagai string UUID |
| `name` | `String` | `products.name` | Langsung |
| `price` | `int` | `products.price` (`INTEGER`) | Langsung sebagai `int` Rupiah |
| `unit` *(baru Phase 5)* | `String` | `products.unit` | Default `'pcs'` jika kosong pada Demo Mode |
| `merchantId` | `String` | `products.umkm_id` (`UUID`) | Langsung sebagai string UUID |
| `merchantName` | `String` | `umkm.name` (via `JOIN umkm`) | Disediakan dalam respons JSON produk agar kartu & pencarian tetap efisien |
| `merchantInitials` | `String` | `umkm.initials` (atau fallback turunan dari `umkm.name`) | Server/Flutter menurunkan 2 huruf inisial bila `umkm.initials IS NULL` |
| `district` | `String` | `umkm.district` (via `JOIN umkm`) | Disimpan polos tanpa `Kec.`; UI menambahkan `'Kec. $district, Padang'` |
| `categoryId` *(baru Phase 5)* | `String` | `products.category_id` (`UUID`) | Memudahkan filter kategori berbasis ID maupun nama |
| `category` | `String` | `categories.name` (via `JOIN categories`) | Nama tampilan kategori pada pil Detail & dropdown Katalog |
| `stockStatus` | `ProductStockStatus` | `products.availability_status` | Mapping: `READY_STOCK`→`available`, `LIMITED_STOCK`→`limited`, `PRE_ORDER`→`preOrder`, `OUT_OF_STOCK`→`outOfStock` |
| `updatedAt` | `String` *(Demo)* / `DateTime` *(Phase 5)* | `products.availability_updated_at` (`TIMESTAMPTZ`) | API kirim ISO-8601 UTC; Flutter format menjadi tampilan WIB (mis. `7 Des 2026, 08:00 WIB`) |
| `description` | `String` | `products.description` | Langsung |
| `imageAsset` | `String?` | *(Tidak di DB — Demo Mode only)* | Tetap dipertahankan untuk Demo Mode |
| `imageUrl` *(baru Phase 5)* | `String?` | `products.image_url` | Dirender via `Image.network` dengan loading & fallback placeholder |
| `placeholderColor` | `Color` | *(Tidak di DB — UI derived)* | Diturunkan secara deterministik di UI berdasarkan kategori/index |

### 14.2 Tabel Pemetaan `MerchantContact` (`lib/features/catalog/data/sample_merchants.dart`)

| Field Flutter Existing | Tipe Dart | Sumber Kolom DB | Transformasi / Catatan Integrasi (Phase 5) |
|---|---|---|---|
| `id` | `String` | `umkm.id` (`UUID`) | Langsung sebagai string UUID |
| `name` | `String` | `umkm.name` | Langsung |
| `initials` | `String` | `umkm.initials` (fallback derived dari `name`) | Digunakan saat `logoUrl == null` atau gagal muat |
| `district` | `String` | `umkm.district` | Polos tanpa `Kec.` |
| `address` | `String` | `umkm.address` | Langsung |
| `story` | `String` | `umkm.story` | Langsung ke kartu `Cerita Usaha` |
| `whatsappNumber` | `String` | `umkm.whatsapp_number` | Digit `62...` tanpa `+`; getter `formattedWhatsapp` memformat `+62 ...` di UI |
| `logoUrl` *(baru Phase 5)* | `String?` | `umkm.logo_url` | Dirender via `Image.network` dengan fallback avatar inisial |

### 14.3 Pemetaan `DemoSession` → Sesi Online (Phase 5)
- `DemoSession` saat ini hanya menyimpan `isActive` & `email` di memori.
- Pada Phase 5, model sesi online menyimpan `AuthUser { id, fullName, email, role }` dan `accessToken` di *secure token storage*, sementara Demo Mode tetap terpisah secara eksplisit tanpa fallback diam-diam ketika API gagal.

---

## 15. Timestamp and Image Handling

### 15.1 Standar Waktu (Timezone Discipline)
1. **Database:** Seluruh kolom waktu menggunakan `TIMESTAMPTZ` (disimpan internal dalam UTC oleh PostgreSQL).
2. **REST API:** Diserialisasi sebagai string **ISO-8601 UTC** (mis. `"2026-12-07T01:00:00.000Z"`).
3. **Klien Flutter / Web:** Mem-parse menjadi objek `DateTime`, mengonversi ke **WIB (`UTC+7`)**, dan menampilkan format lokal yang mudah dibaca (contoh: `7 Des 2026, 08:00 WIB`).
4. **Otoritas Waktu:** Server/PostgreSQL selalu menetapkan `created_at`, `updated_at`, dan `availability_updated_at` menggunakan jam server (`NOW()`); klien tidak pernah mengirim timestamp untuk ditulis ke database.

### 15.2 Standar Gambar & Logo
1. **Tanpa Base64 di Database:** Kolom `products.image_url` dan `umkm.logo_url` hanya menyimpan URL `http://` atau `https://` yang persisten (bukan `data:image/...;base64,...` dan bukan path filesystem sementara pada server hosting).
2. **Nullable by Design:** Kedua kolom bersifat `NULL` secara default agar onboarding UMKM/produk baru tidak terhambat bila foto belum siap.
3. **Perilaku Klien:**
   - **Demo Mode:** Tetap memakai `imageAsset` / `placeholderColor` / `initials` tanpa perubahan.
   - **Online Mode:** Jika `imageUrl` / `logoUrl` tidak `null`, gunakan `Image.network` dengan indikator loading dan `errorBuilder` yang jatuh kembali secara rapi ke placeholder `Foto Produk` atau avatar `initials`.
4. **Supabase Storage (Opsional):** Pada tahap awal, URL persisten sudah cukup. Bila Supabase Storage diaktifkan nanti, hanya endpoint `ADMIN` terautentikasi yang diizinkan mengunggah gambar dengan validasi MIME type (`image/jpeg`, `image/png`, `image/webp`) dan batas ukuran file (mis. maks. 2 MB), tanpa akses tulis publik (*no public write*).

---

## 16. Shopping Cart Validation Data Requirements

Karena `CartStore` tetap berjalan lokal di Flutter pada tahap integrasi pertama, database harus melayani satu proses validasi otoritatif sebelum pengalihan WhatsApp (`POST /api/v1/cart/validate`).

### 16.1 Data yang Diterima dari Klien vs Diverifikasi di Database

| Input dari Klien | Validasi di Backend / Database | Sumber Kebenaran |
|---|---|---|
| Bearer JWT (`Authorization`) | Verifikasi identitas `CUSTOMER` (`users.id`, `role = 'CUSTOMER'`, `is_active = TRUE`) | Server + tabel `users` |
| `umkm_id` | Query `umkm` berdasarkan `id`: harus ada dan `is_active = TRUE` | Tabel `umkm` |
| `items[].product_id` | Query `products` dengan `WHERE p.id = ANY($1::uuid[])`: setiap ID harus ada, `p.is_active = TRUE`, dan **`p.umkm_id = $umkm_id`** (menolak pencampuran item beda UMKM) | Tabel `products` |
| `items[].quantity` | Harus bilangan bulat positif dalam batas wajar (mis. `1..99`, tanpa duplikat `product_id` dalam satu request, batas maksimum jumlah item unik mis. `<= 50`) | Validator Zod (app) |
| `items[].last_seen_price` | Dibandingkan terhadap `products.price` terbaru **hanya untuk mendeteksi perubahan harga** (`price_changed = (last_seen_price !== db_price)`). **Tidak pernah dipakai menghitung subtotal!** | Tabel `products.price` |
| Status ketersediaan | Periksa `products.availability_status`: jika `OUT_OF_STOCK`, item masuk daftar `unavailable_items` dan validasi **gagal (diblokir)** sebelum redirect WA | Tabel `products.availability_status` |
| Nomor WhatsApp & nama UMKM | Diambil langsung dari `umkm.whatsapp_number` dan `umkm.name` yang tervalidasi aktif | Tabel `umkm` |
| Subtotal item & grup | Dihitung di server: `item_subtotal = db_price * quantity`, `group_subtotal = SUM(item_subtotal)` | Kalkulasi server dari `products.price` |

### 16.2 Ilustrasi Query Validasi Otoritatif *(Illustrative Only — Tidak Dieksekusi)*

```sql
-- 1. Validasi UMKM aktif dan ambil kontak otoritatif
SELECT id, name, district, whatsapp_number, is_active
FROM umkm
WHERE id = $1;

-- 2. Ambil seluruh produk dalam grup keranjang secara batch (parameterized)
SELECT
  p.id,
  p.umkm_id,
  p.name,
  p.price,
  p.unit,
  p.availability_status,
  p.availability_updated_at,
  p.is_active
FROM products p
WHERE p.id = ANY($1::uuid[]);
```

### 16.3 Aturan Perilaku Pasca-Validasi
- **Jika ada item tidak ditemukan / nonaktif / bukan milik `umkm_id` / `OUT_OF_STOCK` / UMKM nonaktif:** Kembalikan status penolakan dengan detail terstruktur; klien **tidak boleh membuka WhatsApp**.
- **Jika semua item tersedia tetapi `price_changed = true`:** Kembalikan harga baru, subtotal baru, dan penanda perubahan harga agar Flutter menampilkan konfirmasi ke konsumen sebelum melanjutkan/mengulang pengajuan.
- **Jika valid penuh:** Susun data pesanan sesuai **template kanonik Phase 0.5** (memuat `[Nama UMKM]`, nomor urut, `[Nama Produk]`, `[Jumlah] [Unit] × Rp[Harga Satuan] = Rp[Subtotal Item]`, dan `Perkiraan subtotal: Rp[Subtotal UMKM]`).
- **Tanpa Efek Samping Transaksional:** Validasi **tidak membuat** baris order, **tidak mengurangi** stok, dan keranjang lokal **tidak otomatis dihapus** saat konsumen kembali dari WhatsApp.

---

## 17. Database Security and Access Strategy

Keamanan database dirancang dengan prinsip *defense in depth* dan *least privilege*:

### 17.1 Isolasi Akses & Pencegahan Bypass Supabase Data API
1. **Backend-Only Access:** Hanya server Express yang memiliki kredensial koneksi PostgreSQL. Flutter, Web, dan APK tidak pernah menyimpan connection string, DB password, JWT secret, maupun Supabase service-role key.
2. **Menutup Jalur Supabase Data API (`PostgREST`):**
   - Secara default, Supabase mengekspos tabel pada schema `public` melalui REST Data API untuk role `anon` dan `authenticated`.
   - **Strategi Isolasi Wajib (pilih salah satu atau kombinasikan saat Phase 2):**
     - **Opsi A (Direkomendasikan — Schema Terpisah + Revoke):** Letakkan tabel aplikasi dalam schema privat khusus (mis. `app` atau `lokalkita`) yang **tidak** ditambahkan ke *Exposed Schemas* Supabase Data API, **DAN** cabut seluruh hak akses dari role `anon`, `authenticated`, serta `PUBLIC` (`REVOKE ALL ON SCHEMA ... FROM PUBLIC, anon, authenticated;`).
     - **Opsi B (Jika tetap di schema `public`):** Nonaktifkan eksposur Data API pada dashboard Supabase (atau kosongkan *Exposed Schemas*), cabut seluruh privilege `SELECT, INSERT, UPDATE, DELETE` pada keempat tabel dari `PUBLIC`, `anon`, dan `authenticated`, serta aktifkan RLS **tanpa** policy permisif untuk `anon`/`authenticated` sebagai lapisan tambahan.
   - **Peringatan RLS:** Mengaktifkan RLS saja **tidak cukup** apabila role koneksi backend memiliki atribut `BYPASSRLS` atau superuser (`postgres`). Karena itu, penegakan isolasi harus menggabungkan pembatasan schema/Data API, pencabutan `GRANT`, dan validasi otorisasi penuh di Express.
   - **Verifikasi Wajib Phase 2:** Uji akses langsung HTTP ke endpoint Supabase Data API memakai `anon` key dan pastikan hasilnya ditolak (`401`/`403`/`404` — tidak ada data tabel yang bocor).

### 17.2 Pemisahan Role Database (Migration vs Runtime)

| Role Database | Penggunaan | Hak Akses Minimum | Penyimpanan Kredensial |
|---|---|---|---|
| **Migration Role** (mis. role pemilik schema / admin DB Supabase) | Hanya saat menjalankan SQL migration & seed terkontrol | DDL (`CREATE`, `ALTER`, `INDEX`) + DML pada schema aplikasi | Environment lokal / CI khusus migrasi; **tidak dipakai** pada runtime Express |
| **Runtime App Role** (mis. `lokalkita_app`, jika didukung paket Supabase) | Dipakai oleh `pg.Pool` pada Express API | `USAGE` pada schema + `SELECT, INSERT, UPDATE` pada `users`, `umkm`, `categories`, `products` (tanpa `DROP`, `ALTER`, `TRUNCATE`, dan tanpa `DELETE` pada tabel bisnis inti) | Environment variable server produksi (`DATABASE_URL`) |

*Catatan Realistis Supabase:* Pembuatan role PostgreSQL kustom dan kompatibilitasnya dengan Supabase Transaction/Session Pooler harus diverifikasi langsung terhadap dokumentasi resmi dan proyek Supabase aktual saat Phase 2.

### 17.3 Keamanan Koneksi, Query, dan Operasional
- **Parameterized Queries Wajib:** Seluruh query pada `pg` wajib memakai placeholder `$1, $2, ...`. Dilarang keras menyambung input user via string interpolation SQL.
- **TLS / SSL:** Wajib mengaktifkan koneksi TLS ke PostgreSQL Supabase sesuai sertifikat/mode koneksi resmi provider pada Phase 2.
- **Connection Pooling:** Batasi `max` koneksi `pg.Pool`, `idleTimeoutMillis`, dan `connectionTimeoutMillis` agar tidak menghabiskan kuota koneksi database managed.
- **Environment Variables:** Gunakan `.env` lokal yang di-ignore `.gitignore` dan sediakan `.env.example` hanya berisi placeholder kosong (tanpa secret, connection string nyata, atau kunci API).
- **Eksklusi `password_hash`:** Lapisan repository/mapper user hanya memetakan field publik aman; uji otomatis wajib memastikan `password_hash` tidak pernah muncul pada respons JSON maupun log error.
- **Backup & Recovery:** Manfaatkan jadwal backup otomatis Supabase (sesuai tier yang diverifikasi di Phase 2) ditambah backup logis berkala (`pg_dump --schema-only` / `--data-only` untuk data non-rahasia) serta simpan seluruh migrasi dan seed secara berversi di Git agar database dapat dibangun ulang secara deterministik.

---

## 18. Seed Data Specification

Seed data tahap awal dirancang **idempoten**, **tersanitasi penuh**, dan selaras dengan Flutter Demo sekaligus menutup seluruh 5 kategori Beranda dan **seluruh 4 status ketersediaan kanonik**.

### 18.1 Seed Kategori (`categories` — 5 Kategori Baku)

| Nama Kategori | Status | Keterangan |
|---|---|---|
| `Makanan` | `is_active = TRUE` | Sesuai tile kategori ke-1 di `HomeTab` |
| `Kue & Roti` | `is_active = TRUE` | Sesuai tile kategori ke-2 di `HomeTab` & produk Dapur Uni Rani |
| `Minuman` | `is_active = TRUE` | Sesuai tile kategori ke-3 di `HomeTab` & produk Kopi Ranah Minang |
| `Oleh-oleh` | `is_active = TRUE` | Sesuai tile kategori ke-4 di `HomeTab` & produk Sanjai & Kriya Uni Eli |
| `Kerajinan` | `is_active = TRUE` | Sesuai tile kategori ke-5 di `HomeTab` |

### 18.2 Seed UMKM (`umkm` — 4 UMKM Simulasi Kota Padang)

| Nama UMKM | Inisial | Kecamatan | Alamat (Simulasi) | Nomor WhatsApp Placeholder | Status |
|---|---|---|---|---|---|
| Dapur Uni Rani | `UR` | `Pauh` | Jl. Limau Manis No. 18, Kec. Pauh, Kota Padang | `6281200000001` *(dummy)* | Aktif *(cocok Flutter Demo)* |
| Kopi Ranah Minang | `KR` | `Padang Barat` | Jl. Khatib Sulaiman No. 42, Kec. Padang Barat, Kota Padang | `6281200000002` *(dummy)* | Aktif *(cocok Flutter Demo)* |
| Sanjai & Kriya Uni Eli | `UE` | `Padang Utara` | Jl. Prof. Dr. Hamka No. 27, Kec. Padang Utara, Kota Padang | `6281200000003` *(dummy)* | Aktif *(cocok Flutter Demo)* |
| Rendang Mak Cik *(simulasi tambahan)* | `RM` | `Kuranji` | Jl. Bypass KM 9 No. 12, Kec. Kuranji, Kota Padang | `6281200000004` *(dummy)* | Aktif *(melengkapi kategori `Makanan`)* |

> **Peringatan Etika & Keamanan Nomor Dummy:** Nomor placeholder berurutan di atas (`6281200000001`–`6281200000004`) digunakan semata-mata untuk validasi format sintaksis di lingkungan pengembangan. **Validitas format tidak menjamin suatu nomor fiktif benar-benar tidak terdaftar oleh pihak lain di masa depan.** Dilarang mengirim pesan WhatsApp sungguhan ke nomor dummy; pengujian perangkat nyata hanya boleh memakai kontak uji yang telah memberikan izin eksplisit.

### 18.3 Seed Produk (`products` — 6 Produk, Mencakup 4 Status & 5 Kategori)

| Nama Produk | UMKM | Kategori | Harga (IDR) | Unit | Availability Status | Keterangan |
|---|---|---|---:|---|---|---|
| Brownies Cokelat Panggang | Dapur Uni Rani | `Kue & Roti` | `45000` | `kotak` | `READY_STOCK` | Cocok Flutter Demo |
| Bolu Pisang Raja Lembut | Dapur Uni Rani | `Kue & Roti` | `35000` | `kotak` | `LIMITED_STOCK` | Cocok Flutter Demo |
| Kopi Susu Gula Aren Minang | Kopi Ranah Minang | `Minuman` | `22000` | `botol` | `READY_STOCK` | Cocok Flutter Demo |
| Keripik Sanjai Balado Crisp | Sanjai & Kriya Uni Eli | `Oleh-oleh` | `28000` | `bungkus` | `OUT_OF_STOCK` | Cocok Flutter Demo (uji produk Habis) |
| Totebag Tenun Songket | Sanjai & Kriya Uni Eli | `Kerajinan` | `65000` | `pcs` | `PRE_ORDER` | Melengkapi status `PRE_ORDER` & kategori `Kerajinan` |
| Rendang Daging Sapi 250g | Rendang Mak Cik | `Makanan` | `85000` | `bungkus` | `READY_STOCK` | Melengkapi kategori `Makanan` & kecamatan `Kuranji` |

*Catatan UUID Seed:* Gunakan UUID tetap deterministik khusus lingkungan dev/test pada script seed dengan `ON CONFLICT (id) DO NOTHING` agar re-run seed aman dan idempoten.

### 18.4 Strategi Akun Pengguna Seed (Development Customer & Internal Admin)
- **Tidak ada password produksi yang di-hardcode** pada file SQL atau repositori Git.
- Script seed Node.js (Phase 2) membaca konfigurasi dari environment lokal:
  - `SEED_ADMIN_EMAIL` & `SEED_ADMIN_PASSWORD` → di-hash runtime dengan `bcrypt`, dimasukkan ke `users` dengan `role = 'ADMIN'` (hanya bila belum ada).
  - `SEED_CUSTOMER_EMAIL` & `SEED_CUSTOMER_PASSWORD` (opsional, khusus `NODE_ENV=development` / `test`) → di-hash runtime dengan `bcrypt`, dimasukkan dengan `role = 'CUSTOMER'`.
- Seed akun dev **diblokir otomatis** apabila `NODE_ENV=production` kecuali dijalankan melalui script provisioning admin internal yang eksplisit.

---

## 19. Proposed Migration Sequence

Migrasi dikelola sebagai file SQL berversi berurutan di `lokalkita-backend/database/migrations/` dan dieksekusi oleh runner `pg` dalam transaksi per file *(contoh SQL di bawah bersifat ilustratif dan belum dieksekusi)*:

| Urutan | Nama File Migrasi Usulan | Cakupan Utama |
|---:|---|---|
| 1 | `001_create_migration_helpers.sql` | Membuat fungsi trigger `set_updated_at()` (serta schema privat jika Opsi A dipilih) |
| 2 | `002_create_users_table.sql` | Tabel `users`, PK UUID, `UNIQUE (email)`, constraint email lowercase & `role IN ('CUSTOMER', 'ADMIN')`, trigger `updated_at` |
| 3 | `003_create_umkm_table.sql` | Tabel `umkm`, PK UUID, constraint 11 kecamatan Kota Padang, regex `whatsapp_number`, URL `logo_url`, trigger `updated_at`, `idx_umkm_active_district` |
| 4 | `004_create_categories_table.sql` | Tabel `categories`, PK UUID, unique index `lower(btrim(name))`, trigger `updated_at` |
| 5 | `005_create_products_table.sql` | Tabel `products`, PK UUID, FK `umkm_id` & `category_id` (`ON DELETE RESTRICT ON UPDATE RESTRICT`), `price > 0`, `unit DEFAULT 'pcs'`, 4 status kanonik, `availability_updated_at`, trigger `updated_at`, index FK & katalog aktif |
| 6 | `006_optional_search_trgm_indexes.sql` | *(Opsional setelah verifikasi `pg_trgm` di Supabase)* GIN trigram index untuk `lower(products.name)` dan `lower(umkm.name)` |
| 7 | `007_security_grants_and_api_hardening.sql` | Pencabutan hak akses `PUBLIC`, `anon`, `authenticated` serta pemberian *least-privilege grants* ke role runtime backend |

### Ilustrasi Ringkas DDL Inti *(Illustrative Only — Tidak Dieksekusi)*

```sql
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TABLE products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  umkm_id UUID NOT NULL REFERENCES umkm(id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  category_id UUID NOT NULL REFERENCES categories(id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  name VARCHAR(160) NOT NULL CHECK (char_length(btrim(name)) >= 2),
  description TEXT NOT NULL CHECK (char_length(btrim(description)) > 0),
  price INTEGER NOT NULL CHECK (price > 0 AND price <= 100000000),
  unit VARCHAR(30) NOT NULL DEFAULT 'pcs' CHECK (char_length(btrim(unit)) >= 1),
  image_url TEXT NULL CHECK (image_url IS NULL OR image_url ~ '^https?://'),
  availability_status VARCHAR(20) NOT NULL DEFAULT 'READY_STOCK'
    CHECK (availability_status IN ('READY_STOCK', 'LIMITED_STOCK', 'PRE_ORDER', 'OUT_OF_STOCK')),
  availability_updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
```

---

## 20. Database Testing and Acceptance Criteria

Sebelum migrasi Phase 2 dan implementasi layanan Phase 3–4 dinyatakan lulus, seluruh kriteria berikut wajib diuji secara otomatis:

### 20.1 Uji Integritas Skema & Constraint
- [ ] **Migrasi Reproducible:** Seluruh migrasi `001`–`007` berjalan bersih pada database kosong dan idempoten saat dijalankan ulang (tidak menduplikasi tabel/seed).
- [ ] **Email Unik & Ternormalisasi:** Insert `users` dengan email duplikat atau tidak lowercase (`Nadia@Email.com`) ditolak oleh constraint DB (`23505` / `23514`).
- [ ] **Role Restriction:** Insert `users` dengan role `'SELLER'` atau `'SUPER_ADMIN'` ditolak oleh `CHECK` constraint.
- [ ] **Foreign Key & Anti-Cascade:** Insert `products` dengan `umkm_id` atau `category_id` tidak valid ditolak (`23503`); `DELETE FROM umkm` yang masih memiliki produk ditolak (`ON DELETE RESTRICT`).
- [ ] **Harga & Status Valid:** Insert `products` dengan `price = 0`, `price = -5000`, `availability_status = 'AVAILABLE'`, atau `image_url = 'data:image/png;base64,...'` ditolak oleh `CHECK` constraint.
- [ ] **Kecamatan & WhatsApp Valid:** Insert `umkm` dengan `district = 'Kec. Pauh'` (mengandung prefiks), `district = 'Bukittinggi'`, atau `whatsapp_number = '+62812...'` ditolak oleh `CHECK` constraint.
- [ ] **Kategori Duplikat Case-Insensitive:** Insert `'minuman'` ketika `'Minuman'` sudah ada ditolak oleh `uq_categories_name_lower`.

### 20.2 Uji Aturan Bisnis & Query
- [ ] **Pemisahan `availability_updated_at`:** Update `products.description` memperbarui `updated_at` tetapi **mempertahankan** nilai lama `availability_updated_at`; update status via operasi availability memperbarui keduanya.
- [ ] **Deaktivasi UMKM Menutup Produk:** Mengubah `umkm.is_active = FALSE` membuat query katalog publik dan query validasi keranjang tidak lagi mengembalikan/meloloskan produk milik UMKM tersebut.
- [ ] **Validasi Multi-UMKM & Subtotal:** Query validasi mendeteksi item lintas UMKM, produk `OUT_OF_STOCK`, dan perbedaan harga client vs DB secara akurat, dengan subtotal `2 × 45000 + 1 × 35000 = 125000` dan `2 × 22000 = 44000`.

### 20.3 Uji Keamanan Akses
- [ ] **Isolasi Data API Supabase:** Permintaan langsung ke Supabase Data API menggunakan `anon` key tidak dapat membaca baris apa pun dari `users`, `umkm`, `categories`, maupun `products`.
- [ ] **Least Privilege Runtime Role:** Koneksi menggunakan role runtime tidak dapat menjalankan `DROP TABLE` atau `TRUNCATE`.

---

## 21. Deferred Entities and Future Extension

Sesuai keputusan Phase 0.5, persistensi keranjang di server ditunda hingga setelah integrasi awal (P0) berhasil stabil. Bila kelak diputuskan untuk mengaktifkan keranjang lintas perangkat (Mobile ↔ Web), dua tabel berikut dapat ditambahkan secara aditif tanpa memecah 4 tabel inti:

1. **`carts` *(Deferred — Tidak dibuat pada Tahap 1)*:**
   - `id UUID PRIMARY KEY DEFAULT gen_random_uuid()`
   - `user_id UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE` *(1:1 satu keranjang aktif per customer; kepemilikan selalu dari JWT `sub`, bukan request body)*
   - `created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()`, `updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()`
2. **`cart_items` *(Deferred — Tidak dibuat pada Tahap 1)*:**
   - `id UUID PRIMARY KEY DEFAULT gen_random_uuid()`
   - `cart_id UUID NOT NULL REFERENCES carts(id) ON DELETE CASCADE`
   - `product_id UUID NOT NULL REFERENCES products(id) ON DELETE RESTRICT`
   - `quantity INTEGER NOT NULL CHECK (quantity > 0 AND quantity <= 99)`
   - `UNIQUE (cart_id, product_id)` *(satu baris per produk; penambahan mengakumulasi `quantity`)*
   - `created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()`, `updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()`

*Catatan:* Penambahan `carts` & `cart_items` bersifat non-breaking karena tidak mengubah kolom pada `users`, `umkm`, `categories`, maupun `products`.

---

## 22. Technical Decisions and Remaining Risks

### 22.1 Keputusan Desain yang Dikunci di Phase 1A
1. 4 tabel inti (`users`, `umkm`, `categories`, `products`) + 1 tabel metadata migrasi (`schema_migrations`).
2. Primary key `UUID` (`DEFAULT gen_random_uuid()`) pada seluruh tabel inti.
3. Harga Rupiah `INTEGER` (`CHECK (price > 0 AND price <= 100000000)`), tanpa floating-point.
4. `VARCHAR` + `CHECK` constraint untuk `availability_status` (4 nilai kanonik) dan `role` (2 nilai), bukan PostgreSQL `ENUM`.
5. Daftar baku 11 kecamatan resmi Kota Padang tanpa prefiks `Kec.`.
6. Foreign key `ON DELETE RESTRICT ON UPDATE RESTRICT` dengan pola soft-deactivation (`is_active = FALSE`).
7. Pemisahan tegas `updated_at` vs `availability_updated_at`.
8. Tidak ada tabel `orders`, `payments`, `shipments`, `inventory`, `sellers`, `carts`, atau `cart_items` pada implementasi tahap pertama.

### 22.2 Risiko Teknis & Keputusan yang Masih Terbuka
1. **Mode Koneksi & Custom Role pada Supabase (Verifikasi Phase 2):** Apakah tier/konfigurasi proyek Supabase yang akan dipakai mendukung pembuatan role PostgreSQL runtime terpisah melalui Transaction/Session Pooler (IPv4 vs IPv6), dan apakah schema privat (`lokalkita`) atau `public` dengan Data API dinonaktifkan yang paling praktis dikonfigurasi.
2. **Ketersediaan Ekstensi `pg_trgm` (Verifikasi Phase 2):** Perlu diverifikasi pada instance Supabase target sebelum menjalankan migrasi opsional `006`.
3. **Batas Kuantitas Maksimum per Item & Jumlah Item per Grup:** Usulan awal `1..99` per produk dan maks. `50` item unik per validasi — perlu dikunci pada Phase 1B (API Contract).
4. **Penonaktifan Kategori yang Masih Dipakai Produk Aktif:** Perlu disepakati di Phase 1B apakah endpoint admin menolak menonaktifkan kategori yang masih memiliki produk aktif (`409 Conflict`) atau tetap mengizinkannya.
5. **Konfigurasi `HomeTab` Unggulan pada Mode Online:** Kartu *Wilayah Populer* (`Pauh`) dan *Profil UMKM* (`Dapur Uni Rani`) di Flutter saat ini hardcoded; Phase 1B perlu menentukan bagaimana Beranda mengambil UMKM unggulan (mis. mengambil UMKM aktif pertama atau query parameter `featured` / `limit`).
6. **File Untracked `lokalkita-backend/-daet`:** Masih dibiarkan tidak tersentuh sejak Phase 0/0.5 menunggu keputusan pemilik workspace.

---

## 23. Phase 1B API Contract Dependencies

Spesifikasi database ini menjadi input langsung bagi **Phase 1B — API Contract (`/api/v1`)** untuk mengunci detail berikut:
1. **Format Response Envelope & Error Codes:** Struktur konsisten untuk sukses (`data`, `meta`) dan error (`error_code`, `message`, `details`) pada kode HTTP `200/201/400/401/403/404/409/422/429/500`.
2. **Kontrak Payload Autentikasi:** Schema `POST /auth/register` (kembali `201` tanpa token karena diarahkan ke Login), `POST /auth/login` (kembali JWT + objek `user` tanpa `password_hash`), `GET /auth/me`, durasi JWT expiry, dan aturan rate limit.
3. **Kontrak Discovery & Filter:** Parameter query `GET /products` (`search`, `district`, `category_id` atau `category`, pagination `page`/`limit`), struktur join objek `umkm` & `category` di dalam response produk, serta `GET /categories`, `GET /umkm/:id`, `GET /umkm/:id/products`.
4. **Kontrak Validasi Keranjang & Draf WA (`POST /cart/validate`):** Struktur persis request `{ umkm_id, items: [{ product_id, quantity, last_seen_price }] }` dan struktur response untuk 3 kondisi: (a) valid penuh + `whatsapp_number` + `draft_message` sesuai template kanonik Phase 0.5, (b) `price_changed` perlu konfirmasi ulang, dan (c) diblokir karena `OUT_OF_STOCK` / nonaktif / salah UMKM.
5. **Kontrak Admin CRUD:** Request/response untuk `GET/POST/PATCH /admin/umkm`, `GET/POST/PATCH /admin/products`, dan `PATCH /admin/products/:id/availability` (yang khusus memperbarui `availability_updated_at`), serta aturan penamaan JSON (`snake_case` vs `camelCase`) yang konsisten bagi Flutter & React Web.
