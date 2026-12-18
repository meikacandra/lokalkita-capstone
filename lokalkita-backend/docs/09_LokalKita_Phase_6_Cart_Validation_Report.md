# LokalKita — Laporan Phase 6: Server-Side Cart & WhatsApp Validation

- **Tanggal:** 18 Desember 2026
- **Fase:** Phase 6 — Server-Side Cart & WhatsApp Validation
- **Status Aktual:** **`COMPLETE`** *(Endpoint terakhir ke-22 `POST /api/v1/cart/validate` telah diimplementasikan dan diverifikasi penuh secara live & otomatis; seluruh **22 dari 22** endpoint kontrak REST API MVP kini aktif dan lulus regresi)*
- **Kesiapan Memasuki Phase 7:** **SIAP** *(Menunggu otorisasi eksplisit pengguna untuk Phase 7 — Flutter Online Integration)*
- **Baseline Git Terjaga:**
  - Mobile Demo Tag: `mobile-demo-v1.0.0` (`2cea7ea`) — utuh
  - Phase 2 Checkpoint: `56a04f6` — utuh
  - Phase 3 Checkpoint: `3ec7906` — utuh
  - Phase 4 Checkpoint: `2343b32` — utuh
  - Phase 5 Checkpoint: `2e86d59` — utuh

---

## 1. Ringkasan Eksekutif

Phase 6 menyelesaikan endpoint terakhir dari kontrak MVP LokalKita (`POST /api/v1/cart/validate`). Keranjang belanja tetap berada di sisi klien (`CartStore`), tanpa tabel `orders`, `payments`, persistensi keranjang server, maupun reservasi stok. Endpoint ini berjalan **100% read-only** di dalam transaksi PostgreSQL `REPEATABLE READ READ ONLY` melalui role runtime least-privilege `lokalkita_app` untuk memverifikasi data UMKM, produk, ketersediaan, harga aktual, subtotal aman, dan kontak WhatsApp kanonik sebelum konsumen membuka WhatsApp Click to Chat secara manual.

---

## 2. File yang Dibuat & Dimodifikasi *(Flutter, Android/Gradle, migrasi SQL, dan dokumen `00_`–`08_` tidak diubah)*

### File Baru
1. `lokalkita-backend/src/modules/cart/cart.validation.js` — Validasi deterministik ketat (`EMPTY_CART` -> `DUPLICATE_PRODUCT` -> `INVALID_QUANTITY` -> `VALIDATION_ERROR`, batas `1..50` item unik, kuantitas `1..99`, harga `1..100000000`, penolakan field tak dikenal/total dari klien).
2. `lokalkita-backend/src/modules/cart/cart.service.js` — Snapshot konsisten `BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY` menggunakan batch query `WHERE p.id = ANY($1::uuid[])`, validasi UMKM/kontak E.164/kepemilikan/aktif/kategori/ketersediaan, deteksi `PRICE_CHANGED` + `updatedSummary`, dan perhitungan integer aman.
3. `lokalkita-backend/src/modules/cart/cart.controller.js` — Handler Express `validateCart`.
4. `lokalkita-backend/src/modules/cart/cart.routes.js` — Routing `POST /api/v1/cart/validate` dengan `authenticateMiddleware` + `authorizeRoles('CUSTOMER')`.
5. `lokalkita-backend/tests/cart.test.js` — 7 tes (6 mocked unit/edge-case tests + 1 live Supabase integration test).
6. `lokalkita-backend/docs/09_LokalKita_Phase_6_Cart_Validation_Report.md` — Laporan Phase 6 ini.

### File Dimodifikasi
1. `lokalkita-backend/src/utils/app_error.js`, `lokalkita-backend/src/utils/api_response.js`, `lokalkita-backend/src/middlewares/error_handler.js` — Dukungan field tambahan opsional (`extra`, mis. `updatedSummary` pada `409 PRICE_CHANGED`) tanpa mengubah format error existing.
2. `lokalkita-backend/src/routes/index.js` & `lokalkita-backend/src/app.js` — Pemasangan `/api/v1/cart` dan dukungan injeksi `cartStore` untuk pengujian terisolasi.
3. `lokalkita-backend/postman/LokalKita_API.postman_collection.json` — Penambahan folder `7. Cart Validation` (5 skenario contoh) sehingga koleksi mencakup seluruh **22 endpoint unik MVP**.

---

## 3. Spesifikasi Endpoint & Contoh Request/Response (Data Sintetis)

- **Endpoint:** `POST /api/v1/cart/validate`
- **Akses:** Authenticated **`CUSTOMER` only** (`401` tanpa/invalid/expired token, `403 FORBIDDEN` untuk `ADMIN`).
- **Urutan Presedensi Validasi:**
  1. JWT & `CUSTOMER` RBAC (`401` / `403`).
  2. Struktur request (`INVALID_JSON` -> field tak dikenal -> `EMPTY_CART` -> `DUPLICATE_PRODUCT` -> `INVALID_QUANTITY` -> `VALIDATION_ERROR`).
  3. Eksistensi & keaktifan UMKM (`409 MERCHANT_UNAVAILABLE`).
  4. Format kontak WhatsApp kanonik `^62[0-9]{8,13}$` (`409 INVALID_MERCHANT_CONTACT`).
  5. Eksistensi, kepemilikan UMKM (`409 PRODUCT_MERCHANT_MISMATCH`), status aktif produk & kategori, dan ketersediaan (`READY_STOCK`, `LIMITED_STOCK`, `PRE_ORDER` diterima; `OUT_OF_STOCK` ditolak `409 PRODUCT_UNAVAILABLE`).
  6. Perbandingan `displayedUnitPrice` terhadap harga otoritatif PostgreSQL (`409 PRICE_CHANGED` + `updatedSummary`).
  7. Perhitungan `lineSubtotal = currentUnitPrice * quantity` dan `merchantSubtotal` menggunakan integer aman (`Number.isSafeInteger`).

### Contoh Request Valid (Sintetis)
```json
{
  "merchantId": "11111111-1111-4111-8111-111111111111",
  "items": [
    { "productId": "33333333-3333-4333-8333-333333333331", "quantity": 2, "displayedUnitPrice": 40000 },
    { "productId": "33333333-3333-4333-8333-333333333332", "quantity": 1, "displayedUnitPrice": 25000 }
  ]
}
```

### Contoh Response Sukses (`200 OK`)
```json
{
  "success": true,
  "data": {
    "validatedAt": "2026-12-18T16:50:00.000Z",
    "merchant": {
      "id": "11111111-1111-4111-8111-111111111111",
      "name": "UMKM Cart A",
      "district": "Pauh",
      "whatsappNumber": "6281200006601"
    },
    "items": [
      {
        "productId": "33333333-3333-4333-8333-333333333331",
        "name": "Kue Cart 1",
        "quantity": 2,
        "unit": "kotak",
        "unitPrice": 40000,
        "lineSubtotal": 80000,
        "availabilityStatus": "READY_STOCK",
        "availabilityUpdatedAt": "2026-12-18T16:49:00.000Z"
      },
      {
        "productId": "33333333-3333-4333-8333-333333333332",
        "name": "Kue Cart 2",
        "quantity": 1,
        "unit": "bungkus",
        "unitPrice": 25000,
        "lineSubtotal": 25000,
        "availabilityStatus": "LIMITED_STOCK",
        "availabilityUpdatedAt": "2026-12-18T16:49:00.000Z"
      }
    ],
    "merchantSubtotal": 105000
  }
}
```

### Contoh Response Perubahan Harga (`409 PRICE_CHANGED`)
```json
{
  "success": false,
  "error": {
    "code": "PRICE_CHANGED",
    "message": "Harga beberapa produk telah diperbarui. Mohon konfirmasi harga terbaru sebelum melanjutkan ke WhatsApp.",
    "details": [
      {
        "productId": "33333333-3333-4333-8333-333333333331",
        "productName": "Kue Cart 1",
        "reason": "PRICE_CHANGED",
        "displayedUnitPrice": 40000,
        "currentUnitPrice": 44000,
        "quantity": 2,
        "updatedLineSubtotal": 88000
      }
    ],
    "updatedSummary": {
      "merchantId": "11111111-1111-4111-8111-111111111111",
      "merchantSubtotal": 113000
    }
  }
}
```

---

## 4. Kontrak WhatsApp & Jaminan Read-Only

- **Template Pesan Kanonik (disusun di klien Flutter Phase 7 dari respons `200 OK`):**
  ```text
  Halo Kak, saya menemukan produk [Nama UMKM] melalui LokalKita dan ingin memesan:

  1. [Nama Produk]
     [Jumlah] [Unit] × Rp[Harga Satuan] = Rp[Subtotal Item]

  Perkiraan subtotal: Rp[Subtotal UMKM]

  Mohon konfirmasi ketersediaan produk, harga akhir, dan informasi pembayarannya.

  Terima kasih.
  ```
- Server hanya mengembalikan data terverifikasi (tanpa `orderId`, `paymentId`, `cartId`, dan tanpa mengirim pesan WhatsApp). Konsumen membuka `https://wa.me/<whatsappNumber>?text=<encoded>` dan menekan Kirim sendiri; keranjang lokal tidak dihapus otomatis.
- **Jaminan Read-Only:** Transaksi `REPEATABLE READ READ ONLY` dan verifikasi snapshot DB live sebelum vs sesudah `POST /cart/validate` membuktikan **0 mutasi** pada `price`, `availability_status`, `updated_at`, `availability_updated_at`, maupun jumlah baris. Validasi hanya merupakan *point-in-time snapshot*; harga/ketersediaan tetap dapat berubah setelah validasi dan dikonfirmasi langsung dengan UMKM.

---

## 5. Hasil Pengujian & Regresi

### A. Live HTTP End-to-End Verification (`node src/server.js` + Supabase `lokalkita_app`)
- **Hasil:** **18/18 checks PASS, 0 FAIL** mencakup seluruh 22 langkah alur uji:
  - Login `ADMIN` -> buat 2 UMKM & 3 produk sintetis -> register & login `CUSTOMER` -> validasi keranjang valid (`2×Rp40.000 + 1×Rp25.000 = Rp105.000`) -> verifikasi 0 mutasi DB -> Admin ubah harga ke `Rp44.000` -> `409 PRICE_CHANGED` (`updatedSummary.merchantSubtotal: 113000`) -> revalidasi pasca-konfirmasi (`200 OK`, `Rp113.000`) -> `OUT_OF_STOCK` ditolak `409 PRODUCT_UNAVAILABLE` -> `PRE_ORDER` lolos `200 OK` -> produk UMKM lain ditolak `409 PRODUCT_MERCHANT_MISMATCH` -> produk nonaktif ditolak `409 PRODUCT_UNAVAILABLE` -> UMKM nonaktif ditolak `409 MERCHANT_UNAVAILABLE` -> tanpa token `401` & `ADMIN` `403 FORBIDDEN` -> pembersihan terisolasi data uji sintetis & integritas baseline utuh (`activeAdmins=1`, `categories=5`, `umkm=4`, `products=6`).

### B. Automated Backend Test Suite (`npm --prefix lokalkita-backend test`)
- **Hasil:** **51 PASS, 0 FAIL** (`14` suites):
  - `tests/foundation.test.js` (17), `tests/auth.test.js` (15), `tests/admin.test.js` (4), `tests/discovery.test.js` (5), `tests/umkm.test.js` (3), `tests/cart.test.js` (7: 6 mocked + 1 live Supabase).

### C. Database Regression & Security Audit
- **`npm --prefix lokalkita-backend run db:verify`:** **12 PASS, 0 FAIL** (`TLSv1.3 authorized=true`, 7 migrasi, 4 tabel inti, least-privilege `lokalkita_app`, RLS aktif, internal `ADMIN` utuh).
- **`npm --prefix lokalkita-backend audit`:** **`0 vulnerabilities`** (0 dependency baru).
- **Postman Collection:** `lokalkita-backend/postman/LokalKita_API.postman_collection.json` tervalidasi JSON dengan **7 folder, 27 request contoh, mencakup seluruh 22/22 endpoint unik MVP**.
- **Hygiene & Privasi:** `0` kebocoran secret di staged diff; `.env` tetap di-ignore Git; Flutter (`lib/`, `test/`, `pubspec.yaml`), Android/Gradle, dan tag `mobile-demo-v1.0.0` tidak berubah.

---

## 6. Ringkasan Implementasi Lengkap 22 Endpoint MVP

| Modul | Jumlah Endpoint | Status |
|---|---:|---|
| 1. Health & Readiness (`GET /health`, `GET /ready`) | 2 | **COMPLETE** |
| 2. Authentication (`POST /auth/register`, `POST /auth/login`, `GET /auth/me`) | 3 | **COMPLETE** |
| 3. Admin UMKM Management (`GET/POST /admin/umkm`, `GET/PATCH /admin/umkm/:id`) | 4 | **COMPLETE** |
| 4. Admin Product Management (`GET/POST /admin/products`, `GET/PATCH /admin/products/:id`) | 4 | **COMPLETE** |
| 5. Homepage & Product Discovery (`GET /home`, `/products`, `/products/:id`, `/categories`, `/districts`) | 5 | **COMPLETE** |
| 6. UMKM Discovery (`GET /umkm`, `/umkm/:id`, `/umkm/:id/products`) | 3 | **COMPLETE** |
| 7. Cart Validation (`POST /cart/validate`) | 1 | **COMPLETE** |
| **Total MVP API Contract** | **22 / 22** | **`COMPLETE`** |

---

## 7. Penyesuaian Integrasi Flutter (Direncanakan untuk Phase 7 — Kode Flutter Belum Diubah)

Berdasarkan inspeksi read-only pada `cart_store.dart`, `cart_tab.dart`, dan `whatsapp_order_launcher.dart`:
- Kelompokkan item per `merchantId` (sudah tersedia di `CartStore.groupedByMerchant`) dan kirim `{ merchantId, items: [{ productId, quantity, displayedUnitPrice }] }` dengan header `Authorization: Bearer <customerToken>`.
- Tambahkan loading state & disable tombol *Pesan via WhatsApp* selama validasi berlangsung agar tidak terjadi double-tap.
- Saat gangguan jaringan/API gagal pada Online Mode, tampilkan pesan error eksplisit (jangan fallback diam-diam ke Demo Mode).
- Saat menerima `409 PRICE_CHANGED`, tampilkan dialog perbandingan harga lama vs baru + `updatedSummary.merchantSubtotal`; perbarui harga lokal hanya setelah konfirmasi eksplisit konsumen, lalu panggil ulang `POST /api/v1/cart/validate`.
- Saat `409 PRODUCT_UNAVAILABLE` / `MERCHANT_UNAVAILABLE` / `INVALID_MERCHANT_CONTACT`, tampilkan pesan jelas dan tahan pembukaan WhatsApp.
- Susun draf WhatsApp **hanya dari respons `200 OK` server** memakai template kanonik Phase 0.5 (termasuk `unit`, `unitPrice`, `lineSubtotal`, `merchantSubtotal`), pertahankan `CartStore` saat kembali dari WhatsApp, dan bersihkan `CartStore` saat logout atau berganti akun.

---

## 8. Keterbatasan Keamanan & Kesiapan Phase 7

- **Keterbatasan Arsitektur yang Dicatat Jujur:**
  - Validasi adalah *point-in-time snapshot* (tanpa reservasi stok/order di server).
  - Validasi format E.164 tidak membuktikan kepemilikan nomor atau ketersediaan akun WhatsApp.
  - Logout JWT masih client-side (tanpa token revocation sebelum `exp`).
- **Blocker Phase 6:** **Tidak ada.**
- **Kesiapan Phase 7:** **SIAP** untuk melanjutkan ke **Phase 7 — Flutter Online Integration** setelah otorisasi eksplisit pengguna.
