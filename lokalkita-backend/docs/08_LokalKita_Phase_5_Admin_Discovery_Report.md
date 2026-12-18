# LokalKita — Laporan Phase 5: Admin CRUD & Product Discovery

- **Tanggal:** 18 Desember 2026
- **Fase:** Phase 5 — Admin CRUD & Product Discovery (5A, 5B, 5C)
- **Status Aktual:** **`COMPLETE`** *(Seluruh 16 endpoint baru Phase 5A/5B/5C telah diimplementasikan dan diverifikasi bersama 5 endpoint Phase 3–4 — total **21 dari 22** endpoint kontrak aktif, lulus automated tests, live 21-endpoint E2E, regresi DB, dan audit keamanan)*
- **Kesiapan Memasuki Phase 6:** **SIAP** *(Menunggu otorisasi eksplisit pengguna untuk Phase 6 — Cart & WhatsApp Validation)*
- **Baseline Git Terjaga:**
  - Mobile Demo Tag: `mobile-demo-v1.0.0` (`2cea7ea`) — utuh
  - Phase 2 Checkpoint: `56a04f6` — utuh
  - Phase 3 Checkpoint: `3ec7906` — utuh
  - Phase 4 Checkpoint: `2343b32` — utuh

---

## 1. Ringkasan Eksekutif & Status Subphase

| Subphase | Cakupan | Jumlah Endpoint | Status |
|---|---|---:|---|
| **Phase 5A** | Admin UMKM & Product Management (`/api/v1/admin/*`) | 8 | **COMPLETE** |
| **Phase 5B** | Homepage, Product Catalog, Detail, Categories & Districts | 5 | **COMPLETE** |
| **Phase 5C** | UMKM Discovery, Merchant Profiles & Merchant Products | 3 | **COMPLETE** |
| **Phase 3–4 (Existing)** | Health, Readiness, Register, Login, `/auth/me` | 5 | **COMPLETE (Regresi Lulus)** |
| **Total Terimplementasi** | **21 dari 22 endpoint kontrak MVP** *(sisa 1: `POST /api/v1/cart/validate` untuk Phase 6)* | **21** | **`COMPLETE`** |

Seluruh endpoint dibangun dengan Node.js ESM, Express 5, `pg.Pool` (parameterized SQL melalui role least-privilege `lokalkita_app`), Zod `.strict()`, JWT `HS256`, dan RBAC berbasis role terkini di PostgreSQL tanpa menambahkan dependency npm baru.

---

## 2. Daftar Lengkap 21 Endpoint Terimplementasi

| # | Method | Path | Akses | Ringkasan |
|---:|---|---|---|---|
| 1 | `GET` | `/api/v1/health` | Publik | Liveness check proses API |
| 2 | `GET` | `/api/v1/ready` | Publik | Readiness check PostgreSQL (`SELECT 1`) |
| 3 | `POST` | `/api/v1/auth/register` | Publik | Registrasi konsumen (`role='CUSTOMER'`, tanpa auto-login) |
| 4 | `POST` | `/api/v1/auth/login` | Publik | Login `CUSTOMER`/`ADMIN`, terbit JWT `HS256` (`24h`) |
| 5 | `GET` | `/api/v1/auth/me` | `CUSTOMER` \| `ADMIN` | Profil akun aktif berdasarkan DB |
| 6 | `GET` | `/api/v1/admin/umkm` | `ADMIN` | Daftar UMKM terpaginasi (termasuk nonaktif), filter `search`, `district`, `isActive` |
| 7 | `POST` | `/api/v1/admin/umkm` | `ADMIN` | Buat UMKM baru, normalisasi WA `08...`->`628...`, validasi 11 kecamatan |
| 8 | `GET` | `/api/v1/admin/umkm/:id` | `ADMIN` | Detail UMKM + `productCount` & `activeProductCount` |
| 9 | `PATCH` | `/api/v1/admin/umkm/:id` | `ADMIN` | Edit parsial & soft deactivation (`isActive`) tanpa hard-delete |
| 10 | `GET` | `/api/v1/admin/products` | `ADMIN` | Daftar produk terpaginasi + filter `search`, `umkmId`, `categoryId`, `district`, `availabilityStatus`, `isActive` |
| 11 | `POST` | `/api/v1/admin/products` | `ADMIN` | Buat produk baru, tolak referensi hilang (`404`) atau nonaktif (`422 INACTIVE_REFERENCE`) |
| 12 | `GET` | `/api/v1/admin/products/:id` | `ADMIN` | Detail produk admin lengkap (`category`, `merchant`, timestamps) |
| 13 | `PATCH` | `/api/v1/admin/products/:id` | `ADMIN` | Edit parsial, `isActive`, `availabilityStatus`, & `confirmAvailability` |
| 14 | `GET` | `/api/v1/home` | `CUSTOMER` \| `ADMIN` | Beranda dinamis deterministik (`featuredDistrict`, `featuredMerchant`, `categories`, `featuredProducts`) |
| 15 | `GET` | `/api/v1/products` | `CUSTOMER` \| `ADMIN` | Katalog publik terpaginasi dengan `search` (nama produk/UMKM), `district`, `categoryId` |
| 16 | `GET` | `/api/v1/products/:id` | `CUSTOMER` \| `ADMIN` | Detail produk aktif + ringkasan UMKM & kategori (`404` bila nonaktif) |
| 17 | `GET` | `/api/v1/categories` | `CUSTOMER` \| `ADMIN` | Kategori aktif dari PostgreSQL + `activeProductCount` |
| 18 | `GET` | `/api/v1/districts` | `CUSTOMER` \| `ADMIN` | 11 kecamatan baku Kota Padang (tanpa `Kec.`) + agregasi aktif & `onlyWithProducts` |
| 19 | `GET` | `/api/v1/umkm` | `CUSTOMER` \| `ADMIN` | Direktori UMKM aktif terpaginasi (`search`, `district`, urut alfabetis) |
| 20 | `GET` | `/api/v1/umkm/:id` | `CUSTOMER` \| `ADMIN` | Profil lengkap UMKM aktif (termasuk `story`, `address`, `whatsappNumber`, `logoUrl`, inisial fallback) |
| 21 | `GET` | `/api/v1/umkm/:id/products` | `CUSTOMER` \| `ADMIN` | Katalog produk aktif milik satu UMKM aktif secara terpaginasi |

---

## 3. Perilaku Kunci yang Diverifikasi

### A. Admin Management & Deaktivasi (`Phase 5A`)
- Seluruh 8 endpoint `/api/v1/admin/*` dilindungi `authenticateMiddleware` + `authorizeRoles('ADMIN')` (`401` tanpa token, `403 FORBIDDEN` untuk `CUSTOMER`).
- **Normalisasi WhatsApp:** Menerima digit lokal bersih `08...` (dinormalkan menjadi `628...`) dan digit kanonik `62...`, serta menegakkan regex `^62[0-9]{8,13}$` (10–15 digit total); menolak `+`, spasi, huruf, tanda baca, dan panjang tidak valid. *(Validasi format tidak membuktikan kepemilikan nomor atau pendaftaran WhatsApp).*
- **Shared District Source:** Satu sumber tunggal `PADANG_DISTRICTS` (11 kecamatan baku Kota Padang tanpa prefiks `Kec.`) dipakai seragam pada Admin UMKM, Product Catalog, UMKM Discovery, dan `GET /api/v1/districts`.
- **Soft Deactivation & Proteksi Referensi:** Tidak ada hard-delete. Menautkan produk baru atau mengaktifkan kembali produk pada UMKM/kategori nonaktif ditolak dengan `422 INACTIVE_REFERENCE`. Menonaktifkan UMKM tidak menimpa flag `products.is_active`, tetapi langsung menyembunyikan produknya dari seluruh endpoint discovery.

### B. Product Availability & Timestamps
- Mendukung tepat 4 status kanonik: `READY_STOCK`, `LIMITED_STOCK`, `PRE_ORDER`, `OUT_OF_STOCK`.
- Terverifikasi live terhadap PostgreSQL:
  - Edit bidang tak terkait (`description`) memperbarui `updatedAt` sambil **mempertahankan `availabilityUpdatedAt` tetap identik**.
  - Perubahan `availabilityStatus` (`READY_STOCK` -> `LIMITED_STOCK` / `PRE_ORDER`) memperbarui `availabilityUpdatedAt`.
  - Konfirmasi ulang status yang sama (`confirmAvailability: true`) memperbarui `availabilityUpdatedAt`.
- Produk `OUT_OF_STOCK` tetap tampil pada katalog & detail konsumen dengan status akurat (klien menonaktifkan aksi tambah ke keranjang).

### C. Discovery, Pencarian, Filter & Profil UMKM (`Phase 5B & 5C`)
- `GET /api/v1/home` tidak memakai UUID/UMKM hardcoded dan tetap mengembalikan `200 OK` dengan `null`/`[]` saat data kosong.
- Pencarian `ILIKE` melakukan *trim*, *case-insensitive*, dan *escaping* karakter wildcard `%`, `_`, `\` (`ESCAPE '\'`) melalui parameter SQL `$n` (resisten SQL injection & literal `%` tidak mencocokkan semua baris).
- Filter gabungan `district` + `categoryId` + `search` memakai semantik `AND` dan eksklusi ketat (`p.is_active = TRUE AND u.is_active = TRUE AND c.is_active = TRUE`).
- `GET /api/v1/umkm/:id` menurunkan inisial deterministik bila `initials` bernilai `NULL`; `GET /api/v1/umkm/:id/products` terisolasi ketat pada produk milik UMKM tersebut.

---

## 4. Hasil Pengujian & Regresi Terverifikasi

### A. Live End-to-End Verification (`node src/server.js` + Supabase `lokalkita_app`)
- **Hasil:** **16/16 checks PASS, 0 FAIL — seluruh 21 endpoint terverifikasi live HTTP**.
- Alur Admin-to-Customer penuh teruji: Login `ADMIN` -> buat UMKM & produk sintetis -> register & login `CUSTOMER` -> cek `/home`, `/products` (katalog, cari nama produk, cari nama UMKM, filter gabungan kecamatan + kategori), `/products/:id`, `/umkm`, `/umkm/:id`, `/umkm/:id/products` -> Admin ubah status ke `PRE_ORDER` & terverifikasi di API customer -> `CUSTOMER` ditolak `403` pada API Admin -> soft-deactivate produk & UMKM dan terverifikasi `404` pada discovery -> pembersihan terisolasi hanya data uji sintetis.
- Integritas data baseline pasca-uji: **`activeAdmins=1`, `categories=5`, `umkm=4`, `products=6`**.

### B. Automated Backend Tests (`npm --prefix lokalkita-backend test`)
- **Hasil:** **44 PASS, 0 FAIL** (`11` suites, `--test-concurrency=1` untuk determinisme DB):
  - `tests/foundation.test.js`: 17 PASS (15 mocked + 2 live Supabase runtime).
  - `tests/auth.test.js`: 15 PASS (unit & mocked auth/JWT/RBAC).
  - `tests/admin.test.js`: 4 PASS (3 mocked auth/validation + 1 live PostgreSQL CRUD & timestamp lifecycle).
  - `tests/discovery.test.js`: 5 PASS (2 mocked auth/validation/empty-state + 3 live PostgreSQL discovery & inactive exclusion).
  - `tests/umkm.test.js`: 3 PASS (1 mocked auth/validation + 2 live PostgreSQL profile/scoping/inactive exclusion).

### C. Regresi Database & Keamanan
- **`npm --prefix lokalkita-backend run db:verify`:** **12 PASS, 0 FAIL** (`TLSv1.3 authorized=true`, 7 migrasi utuh, least-privilege `lokalkita_app`, RLS aktif, internal `ADMIN` utuh).
- **`npm --prefix lokalkita-backend audit`:** **`0 vulnerabilities`** (tidak ada dependency baru yang ditambahkan).
- **Hygiene & Privasi:** `0` rahasia/kredensial/nomor pribadi di staged diff; `.env` tetap di-ignore Git; Flutter (`lib/`, `test/`, `pubspec.yaml`), Android/Gradle, migrasi SQL Phase 2, dokumen `00_`–`07_`, dan tag `mobile-demo-v1.0.0` tidak berubah.

---

## 5. Koleksi Postman

- Koleksi 21 endpoint (6 grup, 22 request dengan assertions): `lokalkita-backend/postman/LokalKita_API.postman_collection.json`
- Contoh environment aman (placeholder saja, tanpa secret nyata): `lokalkita-backend/postman/LokalKita_Local.postman_environment.example.json`

---

## 6. Kesiapan Integrasi Flutter (Pemetaan untuk Phase 7 — Kode Flutter Tidak Diubah)

| Field API (Phase 5 JSON `camelCase`) | Field Flutter Existing (`lib/features/catalog/models/`) | Penyesuaian Terencana di Phase 7 |
|---|---|---|
| `product.id` (UUID string) | `Product.id` (`String`) | Ganti string ID demo lokal menjadi UUID server |
| `product.name`, `description`, `price` (int) | `Product.name`, `description`, `price` (`int`) | Kompatibel langsung |
| `product.unit` (`String`) | *(Belum ada)* | Tambahkan field `unit` (default `'pcs'`) |
| `product.imageUrl` (`String?`) | `Product.imageAsset` (`String?`) | Tambahkan `imageUrl` (`Image.network` + placeholder); pertahankan `imageAsset` untuk Demo Mode |
| `product.availabilityStatus` (`READY_STOCK` \| `LIMITED_STOCK` \| `PRE_ORDER` \| `OUT_OF_STOCK`) | `Product.stockStatus` (`available`, `limited`, `outOfStock`) | Tambahkan enum `ProductStockStatus.preOrder` (`'Pre-order'`) |
| `product.availabilityUpdatedAt` (ISO-8601 UTC) | `Product.updatedAt` (WIB string) | Parse `DateTime` UTC -> format tampilan WIB di UI |
| `product.category.{id, name}` | `Product.category` (`String`) | Simpan `categoryId` (UUID) untuk query `GET /products?categoryId=` |
| `product.merchant.{id, name, initials, district, logoUrl}` | `Product.merchantId`, `merchantName`, `merchantInitials`, `district` | Gunakan UUID `merchant.id` & `district` polos (tambah prefiks `Kec. ` hanya di UI) |
| `umkm.{id, name, initials, story, district, address, whatsappNumber, logoUrl}` | `MerchantContact.{id, name, initials, story, district, address, whatsappNumber}` | Tambahkan `logoUrl` nullable; ganti `SampleMerchants` saat Online Mode |

---

## 7. Blocker Tersisa & Kesiapan Phase 6

- **Blocker Phase 5:** **Tidak ada.**
- **Catatan Operasional Non-Blocker:**
  - `POST /api/v1/cart/validate` (endpoint ke-22) sengaja ditunda ke **Phase 6** sesuai rencana bertahap.
  - Rotasi password akun migrasi `postgres` di Dashboard Supabase dan verifikasi manual penonaktifan Supabase Data API tetap menjadi tindakan operasional pengguna.
- **Kesiapan Phase 6:** **SIAP** untuk mengimplementasikan Phase 6 — Server-Side Cart & WhatsApp Validation setelah otorisasi pengguna.
