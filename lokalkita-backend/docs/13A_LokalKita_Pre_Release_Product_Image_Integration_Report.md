# LokalKita — Pre-Release Product Image Integration Report (`13A`)

**Status:** `COMPLETE`  
**Tanggal Verifikasi:** 2026-12-18 (UTC) / 2026-12-19 (WIB)  
**Fase:** Pre-Release Product Image Implementation *(jeda resmi sebelum Phase 8D — Authorization Gate 3: Android Release Signing)*  
**Branch / Parent Commit:** `master` (berbasis commit `6f3428a`; baseline tag `mobile-demo-v1.0.0` → `2cea7ea` tetap terjaga)  
**Production Cloud API:** `https://lokalkita-capstone-production.up.railway.app/api/v1` (Railway — Singapore)

---

## 1. Ringkasan Eksekutif

Integrasi foto produk pra-rilis untuk **6 produk katalog UMKM Kota Padang** telah diselesaikan secara end-to-end baik untuk **Production Online Mode** (melalui Supabase Storage public-read bucket `lokalkita-catalog` + pembaruan `imageUrl` via live Admin API Railway) maupun **Offline Demo Mode** (aset lokal `assets/images/products/*.webp` pada Flutter).

Seluruh batasan ruang lingkup yang disetujui dipatuhi secara ketat:
- Hanya 6 produk existing yang diperbarui `imageUrl`-nya; tidak ada penambahan/penghapusan produk, perubahan harga, deskripsi, kategori, asosiasi UMKM, status ketersediaan, maupun timestamp `availabilityUpdatedAt`.
- Avatar inisial UMKM (`logoUrl: null` pada 4/4 UMKM) dan ikon kategori tetap dipertahankan.
- Skema database PostgreSQL, kontrak REST API, serta deployment backend Railway tidak diubah.
- Tidak ada `git push` otomatis, tidak ada pembuatan layanan berbayar, dan tidak ada kredensial/secret yang diekspos.

---

## 2. Inventaris & Spesifikasi Teknis 6 Foto Produk

Seluruh 6 gambar dikonversi ke format **WebP 1:1 (`1024×1024` px)**, metadata EXIF dihapus, dan ukuran file dioptimasi di bawah batas `512 KB` (rentang aktual `78.6 KB` – `222.9 KB`) menggunakan tool pengolahan gambar terisolasi (`sharp` di direktori scratch sementara; tidak menambah dependensi ke proyek Flutter maupun backend).

| # | Product ID | Nama Produk | UMKM (Kecamatan) | Kategori | Harga / Unit | Status Stok | File Lokal (`assets/images/products/`) | Dimensi & Format | Ukuran File |
|---|---|---|---|---|---|---:|---|---|---:|
| 1 | `33333333-3333-4333-8333-333333333331` | Brownies Cokelat Panggang | Dapur Uni Rani (Pauh) | Kue & Roti | Rp45.000 / kotak | `READY_STOCK` | `brownies-cokelat-panggang.webp` | 1024×1024 WebP (q88) | 182,272 B (178.0 KB) |
| 2 | `33333333-3333-4333-8333-333333333332` | Bolu Pisang Raja Lembut | Dapur Uni Rani (Pauh) | Kue & Roti | Rp35.000 / kotak | `LIMITED_STOCK` | `bolu-pisang-raja-lembut.webp` | 1024×1024 WebP (q88) | 147,962 B (144.5 KB) |
| 3 | `33333333-3333-4333-8333-333333333333` | Kopi Susu Gula Aren Minang | Kopi Ranah Minang (Padang Barat) | Minuman | Rp22.000 / botol | `READY_STOCK` | `kopi-susu-gula-aren-minang.webp` | 1024×1024 WebP (q92) | 80,474 B (78.6 KB) |
| 4 | `33333333-3333-4333-8333-333333333334` | Keripik Sanjai Balado Crisp | Sanjai & Kriya Uni Eli (Padang Utara) | Oleh-oleh | Rp28.000 / bungkus | `OUT_OF_STOCK` | `keripik-sanjai-balado-crisp.webp` | 1024×1024 WebP (q88) | 102,702 B (100.3 KB) |
| 5 | `33333333-3333-4333-8333-333333333335` | Totebag Tenun Songket | Sanjai & Kriya Uni Eli (Padang Utara) | Kerajinan | Rp65.000 / pcs | `PRE_ORDER` | `totebag-tenun-songket.webp` | 1024×1024 WebP (q92) | 97,578 B (95.3 KB) |
| 6 | `33333333-3333-4333-8333-333333333336` | Rendang Daging Sapi 250g | Rendang Mak Cik (Kuranji) | Makanan | Rp85.000 / bungkus | `READY_STOCK` | `rendang-daging-sapi-250g.webp` | 1024×1024 WebP (q88) | 228,218 B (222.9 KB) |

**Total ukuran 6 aset lokal:** `839,206` bytes (`~819.5 KB`), ringan untuk bundel APK Android.

---

## 3. Sumber, Provenance & Catatan Inspeksi Visual

- **Sumber Aset:** Keenam gambar disediakan langsung oleh pemilik proyek (pengguna) sebagai **foto produk demonstrasi ilustratif** untuk kebutuhan presentasi Capstone LokalKita (bukan foto dokumentasi asli dari merchant fiktif).
- **Inspeksi Visual & Transparansi:**
  - Seluruh 6 file hasil konversi `1024×1024` WebP telah diperiksa secara visual: komposisi simetris 1:1, tidak pecah, tidak ada crop yang memotong subjek utama, dan sesuai deskripsi produk di database.
  - **Catatan provenance jujur:** Foto ilustratif `totebag-tenun-songket.webp` memiliki label kain kecil pada sisi tas (`LIBERTYSOCIETY`), dan `kopi-susu-gula-aren-minang.webp` menampilkan stiker kemasan botol (`KOPI SUSU KELAPA GULA AREN · KHARA RASA · 250 ML`). Kedua gambar diterima atas persetujuan eksplisit pemilik proyek untuk demonstrasi akademik dan dicatat transparan sebagai aset ilustratif, bukan foto komersial asli UMKM mitra.

---

## 4. Konfigurasi & Keamanan Supabase Storage

- **Bucket ID / Name:** `lokalkita-catalog`
- **Public Read URL:** `public = true` (akses baca langsung non-sensitif via HTTPS CDN untuk aset katalog)
- **Batas Ukuran File:** `524,288` bytes (`512 KB`)
- **Allowed MIME Types:** `image/webp`, `image/jpeg`, `image/png`
- **Row-Level Security (RLS):** Aktif (`relrowsecurity = true`) pada `storage.buckets` dan `storage.objects`
- **Kebijakan `storage.objects`:** `[]` (0 policy permisif untuk `anon`/`authenticated`; tidak mengizinkan directory listing maupun anonymous upload/update/delete)
- **Verifikasi Negative Security Probes:**
  - `POST /storage/v1/object/list/lokalkita-catalog` tanpa autentikasi → **HTTP 400** (ditolak)
  - `POST /storage/v1/object/lokalkita-catalog/products/unauthorized-probe.webp` tanpa autentikasi → **HTTP 400** (ditolak)
- **Kredensial di Flutter:** Tidak ada `service_role` key maupun kredensial storage apa pun di aplikasi Flutter; aplikasi hanya memuat URL publik HTTPS read-only.

---

## 5. Verifikasi Public HTTPS Image URLs

Seluruh 6 objek terverifikasi tersimpan pada `storage.objects` di `lokalkita-catalog/products/` dan lolos uji `HTTP GET` langsung:

| Produk | Verified Public HTTPS URL | HTTP | Content-Type | Cache-Control | Remote = Local Bytes | WebP Magic Header | Latency |
|---|---|---:|---|---|---:|---:|---:|
| Brownies Cokelat Panggang | `https://ilveoozcqdecdlppqvkr.supabase.co/storage/v1/object/public/lokalkita-catalog/products/brownies-cokelat-panggang.webp` | 200 | `image/webp` | `public, max-age=3600` | 182,272 = 182,272 (`PASS`) | `RIFF..WEBP` (`PASS`) | 631 ms |
| Bolu Pisang Raja Lembut | `https://ilveoozcqdecdlppqvkr.supabase.co/storage/v1/object/public/lokalkita-catalog/products/bolu-pisang-raja-lembut.webp` | 200 | `image/webp` | `public, max-age=3600` | 147,962 = 147,962 (`PASS`) | `RIFF..WEBP` (`PASS`) | 411 ms |
| Kopi Susu Gula Aren Minang | `https://ilveoozcqdecdlppqvkr.supabase.co/storage/v1/object/public/lokalkita-catalog/products/kopi-susu-gula-aren-minang.webp` | 200 | `image/webp` | `public, max-age=3600` | 80,474 = 80,474 (`PASS`) | `RIFF..WEBP` (`PASS`) | 282 ms |
| Keripik Sanjai Balado Crisp | `https://ilveoozcqdecdlppqvkr.supabase.co/storage/v1/object/public/lokalkita-catalog/products/keripik-sanjai-balado-crisp.webp` | 200 | `image/webp` | `public, max-age=3600` | 102,702 = 102,702 (`PASS`) | `RIFF..WEBP` (`PASS`) | 317 ms |
| Totebag Tenun Songket | `https://ilveoozcqdecdlppqvkr.supabase.co/storage/v1/object/public/lokalkita-catalog/products/totebag-tenun-songket.webp` | 200 | `image/webp` | `public, max-age=3600` | 97,578 = 97,578 (`PASS`) | `RIFF..WEBP` (`PASS`) | 307 ms |
| Rendang Daging Sapi 250g | `https://ilveoozcqdecdlppqvkr.supabase.co/storage/v1/object/public/lokalkita-catalog/products/rendang-daging-sapi-250g.webp` | 200 | `image/webp` | `public, max-age=3600` | 228,218 = 228,218 (`PASS`) | `RIFF..WEBP` (`PASS`) | 288 ms |

---

## 6. Pembaruan `imageUrl` via Live Admin API & Preservasi Data

Pembaruan dilakukan melalui endpoint resmi produksi:
- `POST https://lokalkita-capstone-production.up.railway.app/api/v1/auth/login` (role `ADMIN` internal)
- `PATCH https://lokalkita-capstone-production.up.railway.app/api/v1/admin/products/:id` dengan payload **hanya** `{ "imageUrl": "<verified_https_url>" }`

Sebelum dan sesudah pembaruan, seluruh field non-gambar (`id`, `name`, `description`, `price`, `unit`, `availabilityStatus`, `availabilityUpdatedAt`, `categoryId`, `umkmId`, `isActive`) dibandingkan terhadap baseline snapshot:

| Produk | HTTP | Latency | `imageUrl` Sebelum | `imageUrl` Sesudah | Diff Field Non-Gambar | Status |
|---|---:|---:|---|---|---:|---|
| Brownies Cokelat Panggang | 200 | 159 ms | `null` | Verified HTTPS WebP URL | `0` diffs | `PASS` |
| Bolu Pisang Raja Lembut | 200 | 83 ms | `null` | Verified HTTPS WebP URL | `0` diffs | `PASS` |
| Kopi Susu Gula Aren Minang | 200 | 85 ms | `null` | Verified HTTPS WebP URL | `0` diffs | `PASS` |
| Keripik Sanjai Balado Crisp | 200 | 78 ms | `null` | Verified HTTPS WebP URL | `0` diffs | `PASS` |
| Totebag Tenun Songket | 200 | 110 ms | `null` | Verified HTTPS WebP URL | `0` diffs | `PASS` |
| Rendang Daging Sapi 250g | 200 | 138 ms | `null` | Verified HTTPS WebP URL | `0` diffs | `PASS` |

---

## 7. Verifikasi Endpoint Discovery Produksi (Railway)

Pengujian langsung terhadap API produksi Railway dengan token autentikasi mengonfirmasi seluruh endpoint konsumen kini mengembalikan `imageUrl` HTTPS valid:

| Endpoint Produksi | HTTP | Hasil Verifikasi |
|---|---:|---|
| `GET /api/v1/home` | 200 | `6/6` `featuredProducts` mengembalikan URL HTTPS Supabase Storage valid |
| `GET /api/v1/products?limit=50` | 200 | `6/6` produk katalog mengembalikan URL HTTPS tepat sesuai ID produk |
| `GET /api/v1/products/:id` (×6) | 200 | `6/6` detail produk mengembalikan `imageUrl` identik & `umkm.logoUrl === null` |
| `GET /api/v1/umkm?limit=50` | 200 | `4/4` UMKM mempertahankan `logoUrl === null` (avatar inisial tidak berubah) |
| `GET /api/v1/umkm/:id/products` (×4) | 200 | Seluruh produk milik Dapur Uni Rani (2), Kopi Ranah Minang (1), Rendang Mak Cik (1), dan Sanjai & Kriya Uni Eli (2) mengembalikan `imageUrl` HTTPS valid |

---

## 8. Integrasi Aset Lokal Flutter & Demo Mode

Perubahan Flutter dibatasi minimal untuk mendukung Demo Mode offline tanpa mengubah logika jaringan Online Mode (yang sudah menggunakan `Image.network` dengan loading indicator dan error fallback placeholder):

- `pubspec.yaml`: mendaftarkan direktori aset `assets/images/products/`.
- `assets/images/products/*.webp`: menyimpan 6 file WebP teroptimasi (`1024×1024`).
- `lib/features/catalog/data/sample_products.dart`: menghubungkan `imageAsset` untuk 4 produk Demo Mode existing (`Brownies Cokelat Panggang`, `Bolu Pisang Raja Lembut`, `Kopi Susu Gula Aren Minang`, `Keripik Sanjai Balado Crisp`) tanpa mengubah harga, deskripsi, stok, atau ID.

---

## 9. Hasil Pengujian Regresi

| Suite Pengujian | Perintah | Hasil | Keterangan |
|---|---|---|---|
| Flutter Static Analysis | `flutter analyze` | **0 issues** (`PASS`, 4.2s) | Zero warning/error |
| Flutter Automated Tests | `flutter test` | **45/45 PASS** | Mencakup seluruh widget test Demo Mode & mocked Online Mode |
| Backend Automated Tests | `npm --prefix lokalkita-backend test` | **55/55 PASS** (15/15 suites) | Mencakup integrasi live Supabase `lokalkita_app` |
| Database Verification | `npm --prefix lokalkita-backend run db:verify` | **12/12 PASS** | `TLSv1.3` (`authorized=true`, `customCA=true`), 5 kategori, 4 UMKM, 6 produk (4/4 status), least-privilege `lokalkita_app` |

---

## 10. Batasan Tersisa & Tahap Selanjutnya

- **Verifikasi Visual di Perangkat Fisik Android:** Rendering visual ke-6 foto produk pada layar Beranda, Katalog, Detail Produk, dan Profil UMKM di perangkat fisik (`Online Mode` via Railway HTTPS + Supabase Storage dan `Demo Mode` via aset lokal) dijadwalkan untuk diverifikasi langsung selama **Phase 8D — Release APK UAT** setelah signing & build APK rilis disetujui.
- **Tahap Selanjutnya:** Kembali ke **Authorization Gate 3 — Android Release Signing** (`Phase 8D`). Pembuatan keystore rilis, konfigurasi `android/key.properties`, build release APK, maupun `git push` ke GitHub tetap ditahan hingga ada otorisasi eksplisit pengguna.
