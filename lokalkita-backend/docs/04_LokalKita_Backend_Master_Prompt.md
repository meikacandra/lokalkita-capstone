# LokalKita — Backend Master Prompt & Implementation Blueprint (Phase 1C)

**Versi Dokumen:** 1.0  
**Tanggal:** 18 Desember 2026  
**Tahap:** Phase 1C — Master Implementation Blueprint (Instruksi Eksekusi Persisten untuk Phase 2–8)  
**Target Stack:** Node.js LTS (JavaScript · ESM) · Express.js · PostgreSQL (Supabase) · `pg` · JWT (`HS256`) · `bcrypt` · `Zod` · Flutter Mobile Customer (Existing)

> **Status Dokumen:** Ini adalah dokumen perencanaan final sebelum implementasi aktual. Tidak ada kode backend, migrasi SQL, instalasi paket, proyek Supabase, atau modifikasi Flutter yang dilakukan pada tahap ini. Gunakan dokumen ini sebagai **instruksi kerja persisten** saat mengeksekusi **Phase 2 sampai Phase 8** secara bertahap.

---

## 1. Project Context

**LokalKita** adalah proyek Capstone *hyperlocal UMKM discovery* dan katalog digital terpusat Kota Padang dengan alur **Discover → Explore → Collect → Connect (WhatsApp Click to Chat)**. Aplikasi ini bukan marketplace transaksional penuh.

**Baseline Terverifikasi (Snapshot Git `mobile-demo-v1.0.0`):**
- Aplikasi Flutter Android pada `D:\metroinstitutstudent\proyekandroidlokalkita\lib` sudah memiliki **7 layar konsumen lengkap** (*Daftar, Masuk, Beranda, Katalog, Detail Produk, Profil UMKM, Keranjang per UMKM*) dan **Demo Mode** lokal.
- Verifikasi baseline: `flutter analyze` (`0` isu), `flutter test` (`28/28` lulus), izin `android.permission.INTERNET` terpasang di manifest utama, nomor uji pribadi sudah disanitasi dari file terlacak, serta konfigurasi build lintas drive (`GRADLE_USER_HOME=D:\.gradle`, `kotlin.incremental=false`) dipertahankan.
- Karena implementasi FE/BE dari anggota tim lain belum tersedia untuk integrasi, PM/Mobile Developer mengambil alih pemulihan backend custom secara bertahap dengan bantuan AI coding agent.

**Direktori & Batas Workspace:**
- Workspace Root & Root Git Repo (tunggal): `D:\metroinstitutstudent\proyekandroidlokalkita`
- Aplikasi Flutter Existing: `D:\metroinstitutstudent\proyekandroidlokalkita\lib`
- Proyek Backend Custom: `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend`
- Dokumentasi Backend: `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend\docs`
- **Aturan Struktur:** Jangan memindahkan folder Flutter/backend dan **jangan membuat nested Git repository** di dalam `lokalkita-backend`.

---

## 2. Source Document Priority

Seluruh eksekusi Phase 2–8 wajib mematuhi hierarki otoritas dokumen berikut (dari tertinggi ke terendah) dan **tidak boleh menimpa dokumen sebelumnya**:

| Prioritas | Dokumen | Path Relatif (`lokalkita-backend/docs/`) | Peran Utama |
|---:|---|---|---|
| 1 | **Master Implementation Blueprint (Dokumen Ini)** | `04_LokalKita_Backend_Master_Prompt.md` | Urutan eksekusi Phase 2–8, keputusan final ESM, normalisasi input WA Admin `08`→`62`, prioritas P0–P2, protokol verifikasi. |
| 2 | **REST API Contract (Phase 1B)** | `03_LokalKita_API_Contract.md` | Kontrak 22 endpoint `/api/v1`, JSON `camelCase`, amplop respons, error code, RBAC, validasi cart, dan koreksi regex WA E.164 `^62[0-9]{8,13}$`. |
| 3 | **Database Specification (Phase 1A)** | `02_LokalKita_Database_Specification.md` | Skema 4 tabel inti (`users`, `umkm`, `categories`, `products`) + `schema_migrations`, tipe data, constraint, indeks, dan strategi seed. |
| 4 | **Phase 0.5 Stabilization Report** | `00A_LokalKita_Phase_0_5_Stabilization_Report.md` | Keputusan stack (`pg`, bukan Prisma), 4 status ketersediaan, field `unit`, registrasi → Login tanpa auto-login, template WA kanonik, status tag `mobile-demo-v1.0.0`. |
| 5 | **Existing Flutter Audit (Phase 0)** | `00_LokalKita_Existing_Flutter_Audit.md` | Inventaris kode aktual 26 file `lib/`, 28 widget test, model Dart, dan titik integrasi Flutter. |
| 6 | **Backend Knowledge Base** | `01_LokalKita_Backend_Knowledge_Base.md` | Konteks domain, 13 fitur MVP, aturan bisnis dasar, dan batasan proyek Capstone. |

### Catatan Discrepancy yang Wajib Diterapkan Saat Implementasi
Jangan menyelesaikan konflik secara diam-diam. Perbedaan yang sudah diputuskan antar dokumen:
1. **Regex Nomor WhatsApp E.164:** Gunakan **`^62[0-9]{8,13}$`** (maks. 15 digit total, mengoreksi `^62[0-9]{8,15}$` pada `02_LokalKita_Database_Specification.md` §7.2). Input Admin pada `POST/PATCH /admin/umkm` boleh menerima digit bersih berawalan `08` atau `62`, menormalkan `08...` → `628...` sebelum simpan, serta menolak spasi, `+`, tanda hubung, huruf, atau panjang di luar `10..15` digit.
2. **Konvensi JSON `camelCase`:** Menggantikan usulan `snake_case` pada Audit Phase 0 §8.1; kolom DB tetap `snake_case`.
3. **Syarat Kategori Aktif:** Seluruh query katalog konsumen dan `POST /cart/validate` wajib mensyaratkan `products.is_active = TRUE AND umkm.is_active = TRUE AND categories.is_active = TRUE`.
4. **Update Availability Admin:** Dikonsolidasikan melalui `PATCH /api/v1/admin/products/:id` (`availabilityStatus` & `confirmAvailability`), menjaga pemisahan `availability_updated_at` vs `updated_at`.
5. **Integrasi Flutter di Phase 7:** Memperbarui estimasi awal Phase 5 di KB §13 / DB Spec.

---

## 3. Final Technical Decisions

### 3.1 Stack Final (Locked)
- **Backend:** Node.js LTS · JavaScript · **ECMAScript Modules (ESM — `"type": "module"`)** · Express.js.
- **Database:** PostgreSQL hosted on **Supabase** · driver **`pg` (`node-postgres`)** · *parameterized SQL* · *connection pooling* · *versioned SQL migrations*.
- **Keamanan & Validasi:** `jsonwebtoken` (`HS256` eksplisit) · `bcrypt` (batas input <= 72 byte UTF-8) · `zod` (`.strict()`) · `helmet` · `cors` terbatas · `express-rate-limit` · environment variables (`dotenv`).
- **Testing & QA:** Node Test Runner (`node --test`) · `supertest` · Postman · Flutter `flutter analyze` & `flutter test`.
- **Dilarang Memperkenalkan (tanpa kebutuhan terverifikasi):** TypeScript, Prisma, NestJS, microservices, Redis, Docker, Supabase Auth sebagai auth utama, atau koneksi langsung Flutter/Web ke PostgreSQL.
- **Dependency Hygiene:** Verifikasi kompatibilitas versi aktual saat `npm install` di Phase 3, pertahankan `package-lock.json`, dan hindari paket yang tidak perlu.

### 3.2 Scope Freeze (13 Fitur MVP)
- **Stakeholder:** Customer, UMKM (mitra eksternal tanpa akun seller), Internal Administrator.
- **Role Teknis (2 saja):** `CUSTOMER` dan `ADMIN`.
- **In-Scope:** Katalog terpusat, pencarian produk/UMKM, filter kecamatan manual (11 kecamatan Kota Padang tanpa `Kec.`) & kategori, profil UMKM, 4 status ketersediaan (`READY_STOCK`, `LIMITED_STOCK`, `PRE_ORDER`, `OUT_OF_STOCK`), keranjang lokal per UMKM, validasi keranjang server-side (`POST /api/v1/cart/validate`), WhatsApp Click to Chat (template kanonik Phase 0.5), serta API admin terproteksi (Web Admin/Web Customer tetap target; Postman adalah antarmuka admin sementara dengan konfirmasi mentor).
- **Explicit Exclusions:** Seller dashboard/registrasi, payment gateway, checkout internal, tabel `orders`/riwayat order, delivery tracking, kuantitas stok/reservasi/pengurangan stok otomatis, GPS/peta, wishlist, dan persistensi `carts`/`cart_items` di tahap awal.

---

## 4. Architecture and Folder Structure

Gunakan pola **Simple Modular Monolith** di dalam `D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend\`:

```text
lokalkita-backend/
├── database/
│   ├── migrations/
│   │   ├── 001_create_migration_helpers.sql
│   │   ├── 002_create_users_table.sql
│   │   ├── 003_create_umkm_table.sql
│   │   ├── 004_create_categories_table.sql
│   │   ├── 005_create_products_table.sql
│   │   ├── 006_optional_search_trgm_indexes.sql
│   │   └── 007_security_grants_and_api_hardening.sql
│   ├── seeds/
│   │   ├── seed_demo_data.js          # Idempoten: 5 kategori, 4 UMKM, 6 produk (4 status), dev customer
│   │   └── seed_admin.js              # Provisioning internal ADMIN dari env lokal
│   └── run_migrations.js              # Runner SQL berversi dengan pelacakan schema_migrations
├── docs/
│   ├── 00_LokalKita_Existing_Flutter_Audit.md
│   ├── 00A_LokalKita_Phase_0_5_Stabilization_Report.md
│   ├── 01_LokalKita_Backend_Knowledge_Base.md
│   ├── 02_LokalKita_Database_Specification.md
│   ├── 03_LokalKita_API_Contract.md
│   └── 04_LokalKita_Backend_Master_Prompt.md
├── postman/
│   ├── LokalKita_API_v1.postman_collection.json      # Dibuat di Phase 8
│   └── LokalKita_Env.postman_environment.example.json
├── src/
│   ├── config/
│   │   ├── env.js                     # Validasi & parsing env var via Zod (fail-fast saat startup)
│   │   ├── constants.js               # 11 kecamatan Padang, 4 status stok, batas validasi
│   │   └── db.js                      # pg.Pool (TLS, pooling, query helper, health ping)
│   ├── middlewares/
│   │   ├── auth.middleware.js         # Verifikasi Bearer JWT (HS256) + cek users.is_active & role
│   │   ├── rbac.middleware.js         # requireRole('ADMIN' | 'CUSTOMER')
│   │   ├── validate.middleware.js     # Wrapper Zod untuk body, params, query
│   │   ├── rateLimit.middleware.js    # Rate limiter umum & ketat untuk /auth
│   │   ├── notFound.middleware.js     # 404 JSON standar
│   │   └── error.middleware.js        # Pemetaan ZodError, pg error codes, AppError → amplop aman
│   ├── utils/
│   │   ├── appError.js                # Class error terstruktur (statusCode, code, message, details)
│   │   ├── response.js                # sendSuccess, sendPaginated, sendError
│   │   ├── phone.js                   # Normalisasi 08/62 → ^62[0-9]{8,13}$
│   │   └── sql.js                     # Escape wildcard LIKE (%, _, \) & hitung pagination meta
│   ├── modules/
│   │   ├── health/                    # GET /health, GET /ready
│   │   ├── auth/                      # POST /auth/register, POST /auth/login, GET /auth/me
│   │   ├── home/                      # GET /home
│   │   ├── products/                  # GET /products, GET /products/:id
│   │   ├── categories/                # GET /categories
│   │   ├── districts/                 # GET /districts
│   │   ├── umkm/                      # GET /umkm, GET /umkm/:id, GET /umkm/:id/products
│   │   ├── cart/                      # POST /cart/validate
│   │   └── admin/                     # 4 endpoint /admin/umkm + 4 endpoint /admin/products
│   ├── routes/
│   │   └── index.js                   # Router root /api/v1 menggabungkan seluruh modul
│   ├── app.js                         # Setup Express mandiri (dapat diimpor langsung oleh Supertest)
│   └── server.js                      # Startup HTTP listener & graceful shutdown (SIGINT/SIGTERM)
├── tests/                             # Node Test Runner + Supertest (health, auth, admin, catalog, cart)
├── .env.example                       # Template placeholder tanpa secret nyata
├── package.json                       # "type": "module", scripts, dependencies
├── package-lock.json
└── README.md
```

**Aturan Modularitas:**
- Setiap modul di `src/modules/<fitur>/` cukup berisi `*.routes.js`, `*.schema.js`, `*.controller.js`, dan `*.service.js` (atau query helper). Hindari generic repository, DI container, atau lapisan abstraksi berlebih.
- **`src/app.js` tidak boleh memanggil `app.listen()`** agar Supertest dapat mengimpor `app` tanpa bentrok port.
- **`src/server.js`** memanggil `app.listen()`, menangani `SIGINT`/`SIGTERM`, menutup server HTTP, lalu memanggil `pool.end()`.

---

## 5. Phase 2 — Database Infrastructure Instructions

**Tujuan:** Menyiapkan PostgreSQL aman di Supabase dengan 4 tabel inti, `schema_migrations`, role terpisah, isolasi Data API, dan seed data tersanitasi.

**Langkah Eksekusi:**
1. **Manual Gate (Pemilik Proyek):** Pemilik membuat proyek Supabase development khusus (bukan DB produksi), menyimpan kredensial hanya pada `lokalkita-backend/.env` lokal (di-ignore Git), dan **tidak pernah menempelkan password DB di chat**.
2. **Evaluasi Koneksi & TLS:** Verifikasi dari dokumentasi/dashboard Supabase aktual apakah jaringan Windows lokal memakai *Direct Connection* (IPv6/IPv4) atau *Session Pooler* (`pg.Pool` paling stabil dengan Session Pooler/Direct untuk prepared statements & transaksi). Pastikan TLS aktif (`ssl` terkonfigurasi aman).
3. **Pemisahan Role & Isolasi Data API:**
   - Siapkan koneksi migrasi (`MIGRATION_DATABASE_URL`) terpisah dari koneksi runtime aplikasi (`DATABASE_URL`).
   - Buat role runtime terbatas (mis. `lokalkita_app`, jika didukung proyek Supabase aktual) hanya dengan `USAGE` pada schema dan `SELECT, INSERT, UPDATE` pada `users`, `umkm`, `categories`, `products` (tanpa `DROP/ALTER/TRUNCATE/DELETE`).
   - Isolasi Supabase Data API (`PostgREST`): nonaktifkan eksposur schema aplikasi pada *Exposed Schemas* (atau pakai schema privat `lokalkita`) **dan** jalankan `REVOKE ALL` dari `PUBLIC`, `anon`, serta `authenticated` pada seluruh tabel inti (jangan mengandalkan RLS sendirian).
4. **Migrasi SQL Berversi (`001`–`007`):**
   - Implementasikan `database/run_migrations.js` yang membuat tabel `schema_migrations` (`version`, `checksum`, `applied_at`) lalu menjalankan file SQL berurutan dalam transaksi.
   - Terapkan penuh skema dari `02_LokalKita_Database_Specification.md` **dengan koreksi wajib E.164**: `CHECK (whatsapp_number ~ '^62[0-9]{8,13}$')` pada `003_create_umkm_table.sql`.
   - Verifikasi ketersediaan ekstensi `pg_trgm` di Supabase sebelum menjalankan migrasi opsional `006`.
5. **Sanitized Seed & Provisioning Admin Internal:**
   - Jalankan `seed_demo_data.js` (idempoten, UUID deterministik dev): 5 kategori (`Makanan`, `Kue & Roti`, `Minuman`, `Oleh-oleh`, `Kerajinan`), 4 UMKM simulasi dengan nomor dummy `6281200000001`–`6281200000004`, dan 6 produk mencakup semua 4 status (`READY_STOCK`, `LIMITED_STOCK`, `PRE_ORDER`, `OUT_OF_STOCK`).
   - Jalankan `seed_admin.js` yang membaca `SEED_ADMIN_EMAIL` & `SEED_ADMIN_PASSWORD` dari `.env` lokal, meng-hash dengan `bcrypt`, dan menyisipkan akun `ADMIN` (dilarang hardcode password di kode).
6. **Verifikasi Phase 2:** Uji koneksi TLS, cek tabel & constraint (tolak email duplikat, harga `<= 0`, WA > 15 digit, role selain `CUSTOMER`/`ADMIN`, `ON DELETE RESTRICT`), dan uji HTTP langsung ke Supabase Data API memakai `anon` key untuk memastikan akses ditolak.

*Stop-Rule:* Jika pembuatan proyek Supabase, pembuatan custom role, atau pengaturan *Exposed Schemas* memerlukan klik manual di dashboard, berikan langkah persisnya dan tunggu konfirmasi pemilik.

---

## 6. Phase 3 — Express Backend Foundation Instructions

**Tujuan:** Membangun fondasi server Express yang bersih, aman, teruji otomatis, dan langsung menghasilkan `GET /api/v1/health` serta `GET /api/v1/ready`.

**Urutan Implementasi Inkremental:**
1. **Verifikasi Runtime:** Jalankan `node -v` dan `npm -v` (pastikan Node.js LTS kompatibel dengan Express & `node --test`).
2. **Inisialisasi Paket (`lokalkita-backend/`):** Buat `package.json` dengan `"type": "module"`, instal hanya dependency inti (`express`, `pg`, `zod`, `bcrypt`, `jsonwebtoken`, `helmet`, `cors`, `express-rate-limit`, `dotenv`) dan dev dependency (`supertest`), simpan `package-lock.json`.
3. **Required npm Scripts:**
   - `"dev"`: menjalankan server dengan `--watch` (`node --watch src/server.js`)
   - `"start"`: `node src/server.js`
   - `"db:migrate"`: `node database/run_migrations.js`
   - `"db:seed"`: `node database/seeds/seed_demo_data.js`
   - `"db:seed:admin"`: `node database/seeds/seed_admin.js`
   - `"test"`: `node --test tests/**/*.test.js`
4. **Konfigurasi Lingkungan:** Buat `.env.example` (hanya placeholder: `PORT`, `NODE_ENV`, `DATABASE_URL`, `MIGRATION_DATABASE_URL`, `DB_SSL`, `JWT_SECRET`, `JWT_EXPIRES_IN`, `CORS_ORIGINS`, `BCRYPT_ROUNDS`, `RATE_LIMIT_WINDOW_MS`, `RATE_LIMIT_MAX`, `AUTH_RATE_LIMIT_MAX`, `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD`) dan `src/config/env.js` dengan validasi Zod *fail-fast* (laporkan env yang hilang dengan jelas tanpa mencetak nilainya).
5. **Database Pool (`src/config/db.js`):** Konfigurasi `pg.Pool` (TLS, `max`, `idleTimeoutMillis`, `connectionTimeoutMillis`) + fungsi `checkDatabaseReady()` (`SELECT 1` dengan timeout singkat).
6. **Middleware & Helpers Inti:**
   - `helmet()`, `cors()` terbatas pada `CORS_ORIGINS`, `express.json({ limit: '100kb' })`, `rateLimit.middleware.js`.
   - `response.js` (`{ success: true, data }` / `{ success: true, data, meta }` / `{ success: false, error: { code, message, details } }`).
   - `validate.middleware.js` (Zod `.strict()`), `notFound.middleware.js`, dan `error.middleware.js` (menangkap `SyntaxError` JSON → `400 INVALID_JSON`, `ZodError` → `400 VALIDATION_ERROR`, `pg` error `23505`/`23503`/`22P02` → kode aman tanpa stack trace atau detail SQL).
7. **Health & Readiness (`src/modules/health/`):**
   - `GET /api/v1/health` → `200` (`status: "ok"`, tanpa akses DB).
   - `GET /api/v1/ready` → `200` (`database: "up"`) atau `503 SERVICE_UNAVAILABLE` tersanitasi bila DB down.
8. **Graceful Shutdown (`src/server.js`) & Tes Awal (`tests/health.test.js`):** Uji `/health` (`200`), `/ready` (`200` & mock/simulasi gagal `503`), route tak dikenal (`404`), dan JSON rusak (`400`) memakai Supertest + Node Test Runner.

---

## 7. Phase 4 — Authentication & Authorization Instructions

**Tujuan:** Mengimplementasikan 3 endpoint autentikasi (`POST /auth/register`, `POST /auth/login`, `GET /auth/me`) dan middleware RBAC penuh sesuai `03_LokalKita_API_Contract.md` §7–8.

**Langkah Implementasi:**
1. **Validator & Schema (`src/modules/auth/auth.schema.js`):**
   - `registerSchema`: `fullName` (`2..120` trimmed), `email` (`trim().toLowerCase()`, valid, `<= 255`), `password` (`>= 8` char & `Buffer.byteLength(v, 'utf8') <= 72`). Deteksi eksplisit bila payload mengirim `role` → kembalikan **`403 ROLE_ASSIGNMENT_FORBIDDEN`** sebelum `400` unknown key.
   - `loginSchema`: `email` (`trim().toLowerCase()`), `password` (`min(1)` & `<= 72` byte UTF-8).
2. **Service (`src/modules/auth/auth.service.js`):**
   - **Register:** Hash sandi via `bcrypt.hash`, `INSERT` dengan `role = 'CUSTOMER'` hardcoded; tangkap `pg` unique violation `23505` untuk mencegah *race condition* email ganda → `409 EMAIL_ALREADY_EXISTS`. Kembalikan `201` profil tersanitasi **tanpa `accessToken`** (tidak auto-login).
   - **Login:** Query user by normalized email; lakukan `bcrypt.compare` (jalankan dummy compare jika user tidak ada agar respons waktu seragam); bila salah → `401 INVALID_CREDENTIALS`; bila `is_active === false` → `401 ACCOUNT_INACTIVE`; terbitkan JWT `HS256` (`sub`, `role`, `exp` default 24 jam via `JWT_EXPIRES_IN`).
   - **Me:** Ambil profil aktif berdasarkan `req.user.id`. Pastikan **tidak ada query/mapper** yang meloloskan `password_hash`.
3. **Middleware (`auth.middleware.js` & `rbac.middleware.js`):**
   - Ekstrak `Authorization: Bearer <token>`, verifikasi `jwt.verify(token, secret, { algorithms: ['HS256'] })` (bedakan `TokenExpiredError` → `401 TOKEN_EXPIRED` vs invalid → `401 UNAUTHORIZED`).
   - Query `SELECT id, full_name, email, role, is_active FROM users WHERE id = $1` pada setiap request terproteksi: tolak `401 ACCOUNT_INACTIVE` jika nonaktif, dan gunakan `role` terbaru dari DB untuk `requireRole(...)`.
4. **Rate Limiting Ketat:** Pasang limiter khusus pada `POST /auth/register` dan `POST /auth/login`.
5. **Pengujian (`tests/auth.test.js`):** Registrasi sukses (`201`), email duplikat beda kapital (`409`), injeksi `role: "ADMIN"` (`403`), sandi < 8 / > 72 byte (`400`), login valid (`200`), sandi salah (`401`), akun nonaktif (`401`), token hilang/rusak/expired (`401`), `CUSTOMER` akses route admin (`403`), dan verifikasi `passwordHash`/`password_hash` absen dari seluruh respons.

---

## 8. Phase 5 — Admin CRUD & Product Discovery Instructions

**Tujuan:** Mengimplementasikan 8 endpoint Admin dan 8 endpoint Discovery/Homepage/UMKM sesuai `03_LokalKita_API_Contract.md` §9–13 & §16–17.

**Urutan Dependensi Implementasi (Ikuti Urutan Ini):**
1. **Admin UMKM (`GET/POST /admin/umkm`, `GET/PATCH /admin/umkm/:id`):**
   - Semua route diproteksi `authenticate` + `requireRole('ADMIN')`.
   - `phone.js`: terima `08...` atau `62...` (hanya digit murni, tolak spasi/`+`/simbol), normalkan `0` → `62`, validasi `^62[0-9]{8,13}$`.
   - `district`: validasi whitelist 11 kecamatan baku Kota Padang tanpa `Kec.`.
   - `PATCH`: whitelist eksplisit (`name`, `initials`, `story`, `district`, `address`, `whatsappNumber`, `logoUrl`, `isActive`), minimal 1 field, tolak `id`/`createdAt`/`updatedAt`.
2. **Admin Products (`GET/POST /admin/products`, `GET/PATCH /admin/products/:id`):**
   - `POST`: cek eksistensi `umkmId` & `categoryId` (`404 NOT_FOUND` bila tidak ada) dan keaktifannya (`422 INACTIVE_REFERENCE` bila salah satunya nonaktif). Default `unit: 'pcs'`, `availabilityStatus: 'READY_STOCK'`, `isActive: true`.
   - `PATCH`: whitelist (`categoryId`, `name`, `description`, `price`, `unit`, `imageUrl`, `availabilityStatus`, `confirmAvailability`, `isActive`); tolak `id`, `umkmId`, timestamps.
   - **Aturan `availability_updated_at`:** Perbarui `availability_updated_at = NOW()` **hanya** jika `availabilityStatus` berubah dari nilai DB **atau** `confirmAvailability === true`. Edit `description`/`imageUrl`/`price`/`name` saja **dilarang** mengubah `availability_updated_at`.
   - Saat reaktivasi `isActive: true`, tolak `422 INACTIVE_REFERENCE` jika UMKM atau kategorinya nonaktif.
3. **Categories & Districts (`GET /categories`, `GET /districts`):**
   - `GET /categories`: kategori `is_active = TRUE` + `activeProductCount`.
   - `GET /districts`: 11 kecamatan baku Kota Padang polos + `activeMerchantCount` & `activeProductCount` (dukung `?onlyWithProducts=true|false`).
4. **Product Catalog & Detail (`GET /products`, `GET /products/:id`):**
   - Wajib `p.is_active = TRUE AND u.is_active = TRUE AND c.is_active = TRUE`.
   - Gabungan `search` (trimmed, escaped `%`/`_`/`\` pada `ILIKE $n ESCAPE '\'` untuk `p.name` & `u.name`), `district`, `categoryId`, `page` (default `1`), `limit` (default `20`, maks `100`), urut stabil `ORDER BY p.created_at DESC, p.id ASC`.
   - Hasil kosong mengembalikan `200` dengan `data: []` (bukan `404`). Produk `OUT_OF_STOCK` tetap tampil bila aktif.
5. **UMKM Profile & Products (`GET /umkm`, `GET /umkm/:id`, `GET /umkm/:id/products`):**
   - Hanya `u.is_active = TRUE` (`404` bila nonaktif). Produk UMKM hanya `p.is_active = TRUE AND c.is_active = TRUE`. Turunkan `initials` deterministik jika `NULL`.
6. **Dynamic Homepage (`GET /home`):**
   - Ambil `categories` aktif, `featuredProducts` terbaru (`featuredLimit` default `6`, `1..20`), `featuredMerchant` deterministik (`activeProductCount DESC, u.created_at ASC, u.id ASC`), dan `featuredDistrict` deterministik (`activeProductCount DESC, activeMerchantCount DESC, district ASC`) — tanpa hardcode ID demo dan mendukung data kosong (`null` / `[]`).
7. **Pengujian (`tests/admin.test.js`, `tests/discovery.test.js`):** Verifikasi alur admin membuat UMKM → membuat produk → customer melihat produk lewat API, nonaktif UMKM menyembunyikan produk, `availabilityUpdatedAt` terpisah, search/filter gabungan, empty state, dan penolakan RBAC `CUSTOMER` (`403`).

---

## 9. Phase 6 — Cart Validation & WhatsApp Instructions

**Tujuan:** Mengimplementasikan `POST /api/v1/cart/validate` yang menjadi penjaga integritas sebelum WhatsApp Click to Chat, tanpa membuat order atau menyentuh stok.

**Langkah Implementasi (`src/modules/cart/`):**
1. **Otorisasi:** `authenticate` + `requireRole('CUSTOMER')` (`ADMIN` ditolak `403 FORBIDDEN`).
2. **Validasi Input (Zod & Precedence `400`):**
   - `items.length === 0` → `400 EMPTY_CART`.
   - Duplikat `productId` dalam `items` → `400 DUPLICATE_PRODUCT`.
   - `quantity` bukan integer `1..99` → `400 INVALID_QUANTITY`.
   - `merchantId`/`productId` bukan UUID, `items.length > 50`, atau `displayedUnitPrice` di luar `1..100000000` → `400 VALIDATION_ERROR`.
3. **Query Snapshot Konsisten (Read-Only):**
   - Jalankan query UMKM dan batch query produk (`WHERE p.id = ANY($1::uuid[])` + `JOIN categories`) dalam satu koneksi/transaksi `READ ONLY` (`BEGIN TRANSACTION READ ONLY` atau query terkonsolidasi) agar pembacaan status UMKM, produk, kategori, dan harga konsisten.
4. **Evaluasi Aturan Bisnis Deterministik (`409`):**
   - UMKM tidak ada / `is_active = FALSE` → `409 MERCHANT_UNAVAILABLE`.
   - `umkm.whatsapp_number` gagal regex `^62[0-9]{8,13}$` → `409 INVALID_MERCHANT_CONTACT`.
   - Evaluasi seluruh item sesuai urutan input: kumpulkan semua item yang salah UMKM (`PRODUCT_MERCHANT_MISMATCH`) atau tidak ada / `p.is_active = FALSE` / `c.is_active = FALSE` / `availability_status = 'OUT_OF_STOCK'` (`PRODUCT_UNAVAILABLE`). Bila ada >= 1 gagal, kembalikan `409` dengan `details[]` lengkap (tanpa payload order).
   - Cek perubahan harga (`displayedUnitPrice !== db_price`) pada semua item: bila ada >= 1 berubah, hitung `updatedLineSubtotal` & `updatedSummary.merchantSubtotal` dari `db_price`, lalu kembalikan `409 PRICE_CHANGED`.
5. **Kalkulasi Otoritatif & Respons `200 OK`:**
   - Hitung `lineSubtotal = Number(dbPrice) * quantity` dan `merchantSubtotal = SUM(lineSubtotal)` dengan verifikasi `Number.isSafeInteger(...)`. **Jangan pernah memakai `displayedUnitPrice` untuk subtotal.**
   - Kembalikan `validatedAt` (ISO-8601 UTC), `merchant`, `items[]` (termasuk `unit`, `unitPrice`, `lineSubtotal`), dan `merchantSubtotal`.
   - **Dilarang** melakukan `INSERT`/`UPDATE` ke tabel apa pun dan dilarang memanggil API eksternal WhatsApp.
6. **Pengujian (`tests/cart.test.js`):** Multi-item valid (`Rp125.000` & `Rp44.000`), manipulasi harga klien (`409 PRICE_CHANGED` + subtotal server benar), `OUT_OF_STOCK` (`409 PRODUCT_UNAVAILABLE`), produk/UMKM/kategori nonaktif (`409`), item lintas UMKM (`409 PRODUCT_MERCHANT_MISMATCH`), quantity `0`/`100`, duplikat item, > 50 item, dan `ADMIN` ditolak (`403`).

---

## 10. Phase 7 — Existing Flutter Integration Instructions

**Tujuan:** Menghubungkan aplikasi Flutter existing ke custom REST API `/api/v1` secara bertahap **tanpa merusak 7 layar UI, tema, komponen bersama, konfigurasi Gradle/Android, maupun 28 widget test Demo Mode**.

### 10.1 Prasyarat Sebelum Mengubah File Flutter
1. Verifikasi baseline aman: pastikan tag `mobile-demo-v1.0.0` utuh, cek `git status`, dan buat branch/checkpoint integrasi terpisah (mis. `feat/flutter-api-integration`) — jangan pernah mengubah tag baseline.
2. Pastikan seluruh endpoint backend Phase 3–6 berjalan dan lolos automated test.
3. Siapkan paket Flutter minimal yang kompatibel dengan Dart `3.13.3` / Flutter `3.47.4` (tanpa upgrade SDK/Gradle/Kotlin): `http` (atau `dio`) dan `flutter_secure_storage`.

### 10.2 Urutan Integrasi Inkremental (15 Langkah)
1. **API Config & HTTP Client:** Tambahkan `AppConfig` (`--dart-define=API_BASE_URL=...`, `--dart-define=USE_DEMO_MODE=true|false`) dan `ApiClient` (timeout, header `Authorization: Bearer`, parser amplop `success/data/meta/error`, penanganan `401` sesi kedaluwarsa).
2. **Secure Token Storage:** Simpan `accessToken` dan `userId` pada `flutter_secure_storage` (jangan simpan token mentah di SharedPreferences polos atau kode).
3. **Real Registration & Login (`register_screen.dart`, `login_screen.dart`):**
   - Register memanggil `POST /auth/register` → pada `201` tampilkan SnackBar sukses lalu navigasi ke `/login` (tanpa auto-login).
   - Login memanggil `POST /auth/login` → simpan token & profil. **Dilarang fallback diam-diam ke Demo Mode** bila login/request online gagal; tampilkan pesan error yang jujur.
4. **Session Restoration & Logout:** Panggil `GET /auth/me` saat startup Online Mode; saat logout atau saat `userId` yang login berbeda dari akun sebelumnya, **bersihkan token dan kosongkan `CartStore`** untuk mencegah kebocoran keranjang antar akun.
5. **Online Homepage (`home_tab.dart`):** Hubungkan ke `GET /api/v1/home` dengan loading, error + retry, dan empty state; hilangkan hardcode `'Pauh'` & `'umkm-dapur-uni-rani'` pada Online Mode.
6. **Product Catalog (`catalog_tab.dart`):** Hubungkan ke `GET /api/v1/products` dengan paginasi & pull-to-refresh.
7. **Search, District, & Category Filters:** Hubungkan `CatalogFilterController` ke `GET /api/v1/categories`, `GET /api/v1/districts`, dan query `search`/`district`/`categoryId` (debounce pencarian, pertahankan filter & posisi gulir saat kembali dari Detail).
8. **Product Detail (`product_detail_screen.dart`):** Fetch `GET /api/v1/products/:id` (tangani `404` bila produk dinonaktifkan admin).
9. **UMKM Profile (`merchant_profile_screen.dart`):** Fetch `GET /api/v1/umkm/:id` dan `GET /api/v1/umkm/:id/products`; tombol *Chat WhatsApp* memakai `whatsappNumber` profil.
10. **4 Availability Status Mappings:** Tambahkan `ProductStockStatus.preOrder` (`'Pre-order'`) + warna badge pada `product_card.dart`, `product_detail_screen.dart`, dan `cart_tab.dart`, serta pemetaan `READY_STOCK`→`available`, `LIMITED_STOCK`→`limited`, `PRE_ORDER`→`preOrder`, `OUT_OF_STOCK`→`outOfStock`.
11. **Unit & Timestamp Mapping:** Tambahkan `Product.unit` (default `'pcs'`) dan konversi `availabilityUpdatedAt` (ISO-8601 UTC `DateTime`) ke tampilan **WIB (`UTC+7`)**.
12. **Network Images with Fallback:** Tambahkan `Product.imageUrl` dan `MerchantContact.logoUrl` (`Image.network` + indikator loading + fallback placeholder `Foto Produk` / avatar `initials`); pertahankan `imageAsset` untuk Demo Mode.
13. **Existing `CartStore` Adaptation:** Pertahankan grouping per `merchantId` dan simpan `displayedUnitPrice` + `unit` pada item keranjang lokal.
14. **Server-Side Cart Validation (`cart_tab.dart`):** Sebelum membuka WhatsApp, panggil `POST /api/v1/cart/validate`. Tampilkan dialog konfirmasi harga terbaru saat `409 PRICE_CHANGED` (perbarui harga lokal lalu validasi ulang), atau tampilkan item bermasalah saat `409 PRODUCT_UNAVAILABLE` / `MERCHANT_UNAVAILABLE` tanpa membuka WhatsApp.
15. **WhatsApp Launcher (`whatsapp_order_launcher.dart`):** Bangun pesan menggunakan **template kanonik Phase 0.5** dari respons `200 OK` server, encode URL sekali, pertahankan keranjang saat kembali, dan pertahankan Demo Mode terpisah.

### 10.3 Jaringan Emulator vs Perangkat Fisik Android
- **Android Emulator:** `localhost` di emulator menunjuk ke emulator itu sendiri; gunakan `http://10.0.2.2:<PORT>/api/v1` hanya untuk pengujian lokal sementara.
- **Perangkat Fisik Android (HP):** Tidak dapat memakai `localhost` komputer. Gunakan URL **HTTPS deployment** untuk integrasi final, atau IP LAN lokal (`http://<LAN_IP>:<PORT>/api/v1`) / `adb reverse tcp:<PORT> tcp:<PORT>` khusus debug.
- **Keamanan Cleartext:** Jangan pernah mengaktifkan `android:usesCleartextTraffic="true"` pada manifest utama/release; bila HTTP lokal terpaksa dipakai saat development, batasi hanya pada source set `android/app/src/debug/`.

---

## 11. Phase 8 — Testing, Deployment & Finalization Instructions

**Tujuan:** Menyiapkan rilis demo end-to-end **LokalKita Mobile + Backend** yang terverifikasi, terdokumentasi, dan aman.

**Deliverable & Langkah:**
1. **Automated Testing Lengkap:**
   - Backend: jalankan seluruh suite `npm test` (health, auth, RBAC, admin CRUD, discovery, cart validation, negative cases, DB integration).
   - Flutter: jalankan `flutter analyze` dan `flutter test` (pastikan 28 tes baseline Demo Mode + tes baru Online Mode lulus seluruhnya).
2. **Postman Artifacts (`lokalkita-backend/postman/`):**
   - Ekspor koleksi sesuai struktur `03_LokalKita_API_Contract.md` §24 beserta `LokalKita_Env.postman_environment.example.json` **tanpa secret/password nyata** (untuk demo Admin API terproteksi).
3. **Deployment Backend & Verifikasi HTTPS:**
   - Pilih penyedia hosting (mis. Railway / Render / setara) **hanya setelah** pemilik memverifikasi kuota, kompatibilitas Node.js LTS, dan konektivitas ke Supabase PostgreSQL.
   - Konfigurasikan environment variables produksi di dashboard hosting (jangan commit `.env`), pastikan HTTPS aktif, dan verifikasi langsung `GET https://<domain>/api/v1/health` (`200`) serta `GET https://<domain>/api/v1/ready` (`200`). Jangan klaim sukses deployment sebelum endpoint benar-benar dapat diakses dan diverifikasi.
4. **Sanitized Demo Data & Build APK Final:**
   - Pastikan database demo hanya berisi data fiktif atau kontak berizin.
   - Bangun APK baru yang mengarah ke URL HTTPS produksi (`GRADLE_USER_HOME=D:\.gradle`) dan uji langsung di HP fisik. **Jangan mendistribusikan APK lama pra-sanitasi ke publik.**
   - Untuk uji WhatsApp di HP fisik, gunakan hanya kontak uji yang memberi izin eksplisit (berhenti sebelum menekan Kirim) atau launcher simulasi; **jangan hubungi nomor dummy**.
5. **Dokumentasi Final & Demo:**
   - Lengkapi `lokalkita-backend/README.md` (cara setup lokal, env var, migrasi, seed, menjalankan server & tes, cara pakai API/Postman, batasan diketahui, serta panduan recovery/rollback).
   - Rekam demonstrasi alur 12 langkah E2E (Bagian 17) dan dokumentasikan keterbatasan yang diketahui secara jujur.

---

## 12. Security Requirements (Non-Negotiable Across Phases 2–8)

1. **Kredensial & Secret:** Tidak pernah meminta atau menempelkan password DB, JWT secret, atau Supabase service-role key di chat, kode, APK, log, atau Git. `.env` wajib ter-ignore; `.env.example` hanya berisi placeholder.
2. **Backend-Only DB & Isolasi Supabase:** Flutter/Web tidak pernah mengakses PostgreSQL atau Supabase Data API secara langsung. Schema/tabel inti harus diisolasi dari `anon`/`authenticated`/`PUBLIC` dan memakai role runtime *least privilege* terpisah dari kredensial migrasi.
3. **Autentikasi & RBAC:** JWT `HS256` eksplisit (`algorithms: ['HS256']`), expiry terverifikasi, cek `users.is_active` & `role` di DB, `bcrypt` dengan batas `<= 72` byte UTF-8, registrasi selalu `CUSTOMER` dan menolak injeksi `role`, tanpa `password_hash` di respons/log.
4. **Input & Query Safety:** Zod `.strict()` + body limit `100kb` + 100% *parameterized SQL* (`$1, $2, ...`) + escape wildcard `LIKE` (`%`, `_`, `\`).
5. **Perlindungan Jaringan & Error:** `helmet()`, `cors()` terbatas `CORS_ORIGINS` (bukan pengganti auth), rate limiting ketat pada `/auth/*`, HTTPS di deployment, dan error handler terpusat tanpa stack trace/detail SQL.
6. **Privasi & Integritas Demo:** Nomor pribadi dilarang masuk Git; keranjang dibersihkan saat ganti akun; tidak ada fallback diam-diam ke data demo saat Online Mode error.

---

## 13. Git and Recovery Strategy

- **Single Root Repository:** Tetap gunakan satu Git repo di `D:\metroinstitutstudent\proyekandroidlokalkita\.git` (jangan membuat `.git` di dalam `lokalkita-backend`).
- **Perlindungan Baseline:** Tag lokal **`mobile-demo-v1.0.0`** (`2cea7ea`) bersifat **immutable** — dilarang menghapus, memindahkan, atau menulis ulang riwayatnya.
- **Disiplin Branch & Checkpoint:**
  - Buat branch fitur atau commit checkpoint lokal kecil per fase yang lulus uji (mis. `feat/phase-2-db`, `feat/phase-3-foundation`, ..., `feat/phase-7-flutter-integration`).
  - Dilarang `git push --force`, `git reset --hard` destruktif, menghapus branch kerja tanpa izin, atau melakukan `git push` ke remote tanpa otorisasi eksplisit pemilik.
- **Prosedur Recovery Cepat:**
  - Kembali ke kondisi Flutter Mobile Demo stabil: `git checkout mobile-demo-v1.0.0` (atau bandingkan diff terhadap tag tersebut).
  - Salinan pra-Phase 0.5 juga tersimpan secara lokal (gitignored) di `.local_backups/flutter-baseline-20261218/` beserta APK stabil pra-integrasi di `build/app/outputs/flutter-apk/app-debug.apk`.
- **File Untracked `-daet`:** Jangan menghapus file `lokalkita-backend/-daet` tanpa instruksi eksplisit pemilik.

---

## 14. Testing and Acceptance Criteria

### 14.1 Protokol Kerja & Verifikasi Setiap Fase (10 Langkah Wajib)
Untuk setiap fase implementasi (Phase 2–8), AI coding agent wajib menjalankan urutan ini:
1. Baca bagian spesifikasi terkait (`02_`, `03_`, `04_`).
2. Periksa file aktual dan `git status`.
3. Pilih inkremen implementasi terkecil yang dapat diuji.
4. Implementasikan **hanya** ruang lingkup fase berjalan.
5. Jalankan test otomatis aktual (`npm test`, `flutter analyze`, `flutter test`).
6. Perbaiki kegagalan terverifikasi **tanpa menghapus test bermakna**.
7. Tinjau implikasi keamanan & privasi (cek tidak ada secret/nomor pribadi).
8. Laporkan hasil command aktual secara jujur (dilarang mengarang output atau mengklaim lulus sebelum diuji).
9. Buat checkpoint commit lokal bila gate lulus.
10. Laporkan blocker & kesiapan fase berikutnya, lalu tunggu persetujuan bila ada manual gate.

### 14.2 Matriks Acceptance Gate per Fase

| Fase | Gate Kelulusan Minimal (Harus Terverifikasi Aktual) |
|---|---|
| **Phase 2** | Koneksi TLS PostgreSQL sukses; 4 tabel inti + `schema_migrations` terbentuk; constraint & FK teruji; seed tersanitasi; akses langsung Supabase Data API via `anon` key ditolak. |
| **Phase 3** | Server start tanpa error; `GET /api/v1/health` → `200`; `GET /api/v1/ready` → `200` (DB up) & `503` tersanitasi (DB down); `npm test` lulus; tidak ada file Flutter berubah. |
| **Phase 4** | Register (`201`, no auto-login), duplikat (`409`), role injection (`403`), login valid (`200` JWT), salah (`401`), akun nonaktif (`401`), token expired/invalid (`401`), `CUSTOMER` → admin (`403`), nol `password_hash` di respons. |
| **Phase 5** | Admin buat UMKM & produk → langsung terbaca customer via `GET /products` & `GET /home`; search + filter gabungan + empty array `200`; nonaktif UMKM/kategori menyembunyikan produk; `availabilityUpdatedAt` terpisah; 4 status stok aktif. |
| **Phase 6** | `POST /cart/validate` menghitung subtotal server akurat; `PRICE_CHANGED` (`409`), `PRODUCT_UNAVAILABLE` (`409`), `PRODUCT_MERCHANT_MISMATCH` (`409`), `EMPTY_CART`/`INVALID_QUANTITY`/`DUPLICATE_PRODUCT` (`400`), `ADMIN` ditolak (`403`); nol mutasi order/stok. |
| **Phase 7** | Register/login real, katalog/detail/profil/beranda dari API, produk baru admin muncul di HP setelah refresh, validasi cart + draf WA kanonik bekerja, Demo Mode tetap jalan, `flutter analyze` & `flutter test` lulus, APK terbangun. |
| **Phase 8** | Suite tes BE & Flutter hijau, Postman collection + env template siap, backend HTTPS deployed & `/health`/`/ready` terverifikasi, uji E2E di HP fisik lulus, README & dokumentasi lengkap. |

---

## 15. Priorities and Dependencies

### 15.1 Prioritas Eksekusi
Seluruh **22 endpoint** tetap menjadi target lengkap; prioritas menentukan urutan pembuktian risiko (bukan alasan menghapus fitur secara diam-diam):

- **P0 — Critical Path (Integrasi Nyata Pertama):**
  `Phase 2 (DB Supabase + Migrasi + Seed + Admin)` → `Phase 3 (Express + /health + /ready)` → `Phase 4 (Auth + RBAC)` → `Phase 5a (Admin UMKM/Produk + GET /products)` → `Phase 7a (Flutter Auth + Dynamic Catalog)`
- **P1 — Complete Mobile MVP Behavior:**
  `Phase 5b (Detail, Profil UMKM, Search/Filter, /categories, /districts, /home)` → `Phase 6 (POST /cart/validate)` → `Phase 7b (Flutter Detail, Profil, Beranda, 4 Status, Unit/WIB, Network Image, Cart Validation & WA Handoff)`
- **P2 — Final Quality & Delivery:**
  `Phase 8 (Full Regression Tests, Postman Collection, HTTPS Deployment, Sanitized APK, README, Demo Recording)`

*Aturan Disiplin:* Dilarang menghabiskan waktu pada ekstensi opsional (persistensi cart server-side, upload media, manajemen kategori admin, refresh token) sebelum seluruh P0, P1, dan P2 lulus.

---

## 16. Manual User Actions (Stop-Gates Wajib)

AI agent **harus berhenti dan meminta tindakan pemilik** pada titik berikut:
1. **Phase 2 — Pembuatan Proyek Supabase & Kredensial Lokal:** Pemilik membuat proyek Supabase dev, menyalin connection string ke `lokalkita-backend/.env` lokal (bukan ke chat), dan menetapkan `SEED_ADMIN_EMAIL` / `SEED_ADMIN_PASSWORD` / `JWT_SECRET` di `.env` lokal.
2. **Phase 2 — Pengaturan Dashboard Supabase:** Konfirmasi/penutupan *Exposed Schemas* (Supabase Data API) dan verifikasi dukungan custom runtime DB role pada paket Supabase yang dipakai.
3. **Phase 7/8 — Pengujian WhatsApp Perangkat Nyata:** Pemilik menyediakan kontak uji yang telah memberi izin eksplisit (bila menguji pembukaan ruang chat WhatsApp nyata) dan memeriksa draf di HP tanpa menekan Kirim.
4. **Phase 8 — Akun & Konfigurasi Hosting Backend:** Pemilik memilih penyedia hosting (mis. Railway/Render), mengatur env var produksi di dashboard hosting, dan menyetujui deployment.
5. **Konfirmasi Capstone & Kebijakan Mentor:** Konfirmasi penerimaan Postman sebagai antarmuka admin sementara (bila Web Admin belum tersedia) dan konfirmasi penghapusan file kosong `lokalkita-backend/-daet` bila diinginkan.
6. **Git Remote / Push (Opsional):** Pemilik menyediakan URL remote repository **privat** dan memberi izin eksplisit sebelum `git push`.

---

## 17. Definition of Done (End-to-End Minimum Success)

Pemulihan LokalKita dinyatakan **Selesai (Minimum Integrated MVP)** apabila seluruh **12 langkah E2E** berikut terbukti berjalan nyata pada backend HTTPS + PostgreSQL + aplikasi Flutter Android:

1. `ADMIN` login melalui `POST /api/v1/auth/login` dan memperoleh JWT.
2. `ADMIN` membuat UMKM baru melalui `POST /api/v1/admin/umkm`.
3. `ADMIN` menambahkan produk baru terkait UMKM tersebut melalui `POST /api/v1/admin/products`.
4. Data tersimpan permanen dan tervalidasi di PostgreSQL Supabase.
5. `CUSTOMER` mendaftar (`POST /auth/register` → diarahkan ke Login) dan login (`POST /auth/login`) melalui aplikasi Flutter.
6. Aplikasi Flutter menampilkan produk baru yang dibuat admin setelah mengambil data dari REST API (`/home` & `/products`).
7. `CUSTOMER` menjalankan pencarian dan filter kecamatan + kategori berbasis API.
8. `CUSTOMER` membuka Detail Produk dan Profil UMKM berbasis API.
9. `CUSTOMER` menambahkan produk ke keranjang lokal (`CartStore`) yang dikelompokkan per UMKM.
10. Backend memvalidasi keranjang terhadap data database terkini melalui `POST /api/v1/cart/validate` (serta menolak produk habis / meminta konfirmasi bila harga berubah).
11. Flutter menyusun pesan WhatsApp menggunakan template kanonik Phase 0.5 dari data tervalidasi server.
12. `CUSTOMER` diarahkan ke ruang chat WhatsApp kontak uji berizin (atau simulasi aman) dengan isi keranjang tetap utuh saat kembali ke aplikasi.

> **Disclaimer Batas Sistem:** Pengalihan WhatsApp yang berhasil **tidak pernah direpresentasikan sebagai pembayaran selesai atau transaksi berhasil**. Apabila **Web Customer** dan **Web Admin UI** belum sempat dibangun pada tenggat demo, keduanya wajib dicatat secara eksplisit sebagai **deferred deliverables** (tetap kompatibel dengan kontrak `/api/v1` yang sama).

---

## 18. Remaining Risks and Limitations

1. **Stateless JWT Logout Limitation:** Logout pada tahap awal hanya menghapus token di klien; token lama tetap valid sampai `exp` (24 jam) kecuali akun dinonaktifkan (`users.is_active = FALSE`). Pencabutan token aktif (`token_version`) dijadwalkan sebagai peningkatan pasca-MVP.
2. **Kompatibilitas Jaringan & Pooler Supabase:** Dukungan IPv4/IPv6, Session vs Transaction Pooler, custom runtime DB role, dan ekstensi `pg_trgm` baru dapat dipastikan secara empiris saat proyek Supabase dibuat pada Phase 2.
3. **Keterbatasan Validasi Nomor WhatsApp:** Validasi regex E.164 (`^62[0-9]{8,13}$`) tidak membuktikan kepemilikan nomor atau status aktif akun WhatsApp; nomor dummy tidak boleh dihubungi.
4. **Ketidaksinkronan Stok Fisik Real-Time:** Status ketersediaan (`READY_STOCK`, `LIMITED_STOCK`, `PRE_ORDER`, `OUT_OF_STOCK`) adalah informasi kualitatif yang diperbarui manual oleh admin; konfirmasi akhir tetap melalui chat WhatsApp penjual.
5. **Keranjang Lokal Tidak Lintas Perangkat:** Karena `CartStore` tetap lokal di memori pada tahap integrasi pertama, keranjang tidak tersinkronisasi antar perangkat dan terhapus saat aplikasi ditutup penuh atau saat ganti akun.
6. **Status Web Customer & Web Admin UI:** Masih menjadi target yang ditunda (*deferred*) selama fokus pemulihan diarahkan ke Mobile Customer + Custom Backend + Protected Admin API (Postman fallback memerlukan konfirmasi mentor).
7. **Keamanan Distribusi APK:** APK lama sebelum sanitasi Phase 0.5 dilarang dibagikan ke publik; rilis demo hanya boleh menggunakan APK baru hasil Phase 8 yang terverifikasi bersih dan memakai HTTPS.
8. **File Untracked `lokalkita-backend/-daet`:** Masih dibiarkan sesuai aturan non-destruktif hingga pemilik mengonfirmasi penghapusannya.
