# LokalKita — REST API Contract & Integration Specification (Phase 1B)

**Versi Dokumen:** 1.0  
**Tanggal:** 18 Desember 2026  
**Tahap:** Phase 1B — REST API Contract & Integration Specification (Blueprint Kontrak, Belum Diimplementasikan)  
**Base Prefix:** `/api/v1`  
**Target Stack:** Node.js LTS · Express.js · PostgreSQL (Supabase) · `pg` (`node-postgres`) · JWT · `bcrypt` · `Zod` · Flutter Mobile Customer (Existing) · React Web (Target)

> **Status Dokumen:** Dokumen ini adalah kontrak REST API dan spesifikasi integrasi siap implementasi untuk tahap pengkodean backend berikutnya. Tidak ada route Express, controller, middleware, tabel database, migrasi, atau kode Flutter yang dibuat atau dimodifikasi pada tahap ini.

---

## 1. Executive Summary

Dokumen ini menetapkan kontrak lengkap **22 endpoint REST API** (`/api/v1`) untuk **LokalKita**, yang menjembatani database PostgreSQL 4 tabel inti (`users`, `umkm`, `categories`, `products`) dengan aplikasi Flutter Mobile Customer existing (7 layar, baseline tag `mobile-demo-v1.0.0`), rencana React Web Customer, dan Web Admin / Postman.

Ringkasan cakupan kontrak:
- **6 Modul Endpoint (22 Endpoint Inti):**
  1. **Health & Readiness (2):** `GET /health`, `GET /ready`.
  2. **Authentication (3):** `POST /auth/register`, `POST /auth/login`, `GET /auth/me`.
  3. **Homepage & Discovery (5):** `GET /home`, `GET /products`, `GET /products/:id`, `GET /categories`, `GET /districts`.
  4. **UMKM Profile (3):** `GET /umkm`, `GET /umkm/:id`, `GET /umkm/:id/products`.
  5. **Cart Validation (1):** `POST /cart/validate` *(khusus `CUSTOMER`, tanpa persistensi keranjang/order)*.
  6. **Admin Management (8):** `GET/POST /admin/umkm`, `GET/PATCH /admin/umkm/:id`, `GET/POST /admin/products`, `GET/PATCH /admin/products/:id`.
- **Standar Desain:** JSON `camelCase` konsisten di seluruh payload (sementara kolom PostgreSQL tetap `snake_case`), ID `UUID` string, harga & subtotal integer Rupiah eksak, timestamp ISO-8601 UTC (ditampilkan WIB di UI), amplop respons seragam (`success`, `data`, `meta`, `error`), dan kode error bisnis yang deterministik.
- **Keputusan Keamanan & Konsistensi:** Autentikasi JWT stateless (24 jam, dapat dikonfigurasi) dengan pemeriksaan status aktif akun, RBAC ketat (`CUSTOMER` dan `ADMIN`), validasi keranjang otoritatif dari PostgreSQL sebelum redirect WhatsApp Click to Chat, serta koreksi batas panjang nomor WhatsApp internasional E.164 (maks. 15 digit total, `^62[0-9]{8,13}$`).

---

## 2. Source Documents and Decision Priority

Kontrak ini disusun berdasarkan urutan otoritas dokumen berikut (tertinggi ke terendah):

| Prioritas | Sumber | Lokasi | Catatan Otoritas |
|---:|---|---|---|
| 1 | **Instruksi & Keputusan Eksplisit Phase 1B** | Dokumen ini (`03_LokalKita_API_Contract.md`) | Mengunci konvensi JSON `camelCase`, 22 endpoint inti, `GET /home`, `GET /districts`, `GET /ready`, payload `cart/validate`, koreksi panjang nomor WA E.164 (<=15 digit), syarat kategori aktif pada katalog publik, dan jadwal integrasi Flutter pada Phase 7. |
| 2 | **Phase 1A Database Specification** | `lokalkita-backend/docs/02_LokalKita_Database_Specification.md` | Skema 4 tabel inti (`users`, `umkm`, `categories`, `products`), `UUID`, `INTEGER` Rupiah, `VARCHAR + CHECK`, indeks, dan keamanan DB. |
| 3 | **Phase 0.5 Stabilization & Technical Decisions** | `lokalkita-backend/docs/00A_LokalKita_Phase_0_5_Stabilization_Report.md` | Stack `pg` (bukan Prisma), 4 status ketersediaan, field `unit`, registrasi → Login tanpa auto-login, cart lokal + validasi server, template pesan WA kanonik. |
| 4 | **Phase 0 Existing Flutter Audit** | `lokalkita-backend/docs/00_LokalKita_Existing_Flutter_Audit.md` | Inventaris kode aktual 26 file `lib/`, 28 widget test, model Dart, dan tag `mobile-demo-v1.0.0`. |
| 5 | **Backend Knowledge Base** | `lokalkita-backend/docs/01_LokalKita_Backend_Knowledge_Base.md` | Konteks produk, 13 fitur MVP, batas sistem WhatsApp, dan aturan bisnis dasar. |

### Daftar Perbedaan / Pembaruan terhadap Dokumen Sebelumnya *(Discrepancy Log)*
Dokumen lama **tidak ditimpa**; perbedaan berikut dicatat eksplisit untuk diterapkan mulai Phase 2:
1. **Penamaan Field JSON (`camelCase` vs `snake_case`):** Audit Phase 0 (§8.1) sempat mengusulkan `snake_case` pada JSON. **Keputusan Phase 1B:** Seluruh request/response JSON memakai **`camelCase`**, sementara kolom PostgreSQL tetap `snake_case`.
2. **Koreksi Validasi Panjang Nomor WhatsApp (Erratum DB Spec §7.2 & §10.1):** Spesifikasi DB Phase 1A mencantumkan regex `^62[0-9]{8,15}$` yang mengizinkan hingga 17 digit total. Sesuai standar internasional ITU-T E.164 (maks. **15 digit total**), constraint PostgreSQL pada migrasi Phase 2 **harus dikoreksi menjadi `^62[0-9]{8,13}$`** (total 10–15 digit, diawali `62`, tanpa spasi/tanda `+`/tanda baca).
3. **Syarat Kategori Aktif pada Katalog Publik & Validasi Cart:** Memperketat DB Spec §10.2 — produk hanya tampil pada katalog konsumen dan lolos `POST /cart/validate` apabila `products.is_active = TRUE` **AND** `umkm.is_active = TRUE` **AND** `categories.is_active = TRUE`.
4. **Konsolidasi Endpoint Availability Admin:** KB §10 dan DB Spec §11.3 menyebut endpoint terpisah `PATCH /admin/products/:id/availability`. Pada kontrak Phase 1B ini, pembaruan maupun konfirmasi ulang status ketersediaan ditangani secara bersih melalui **`PATCH /api/v1/admin/products/:id`** (dengan field `availabilityStatus` dan/atau flag `confirmAvailability: true`) sehingga jumlah endpoint admin ringkas (8 endpoint) tanpa mengubah aturan pemisahan `availability_updated_at` vs `updated_at`.
5. **Penambahan Endpoint Discovery & Readiness:** Menambahkan `GET /api/v1/home`, `GET /api/v1/districts`, `GET /api/v1/umkm`, dan `GET /api/v1/ready` untuk menghilangkan hardcode `HomeTab` dan memisahkan liveness vs readiness.
6. **Penomoran Fase Integrasi Flutter:** Integrasi Flutter terhadap REST API dijadwalkan pada **Phase 7** (bukan Phase 5 seperti estimasi awal di KB §13).

---

## 3. API Architecture

```text
┌─────────────────────────────────────────────────────────────────────────┐
│                             CLIENTS                                     │
│  Flutter Mobile Customer (existing)  │  React Web Customer (target)     │
│  Web Admin / Postman (ADMIN)                                            │
└──────────────────────────────┬──────────────────────────────────────────┘
                               │ HTTPS · JSON (camelCase) · Bearer JWT
                               ▼
┌─────────────────────────────────────────────────────────────────────────┐
│             CUSTOM REST API (Node.js LTS + Express · /api/v1)           │
│  Helmet → CORS → Body Limit → Rate Limit → Auth/RBAC → Zod → Service   │
│                     pg.Pool (Parameterized SQL · TLS)                   │
└──────────────────────────────┬──────────────────────────────────────────┘
                               │ Private Backend Connection Only
                               ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                 PostgreSQL (Supabase · Data API Blocked)                │
│         users · umkm · categories · products · schema_migrations        │
└─────────────────────────────────────────────────────────────────────────┘

Client-side External Action: Flutter/Web ──► https://wa.me/<phone>?text=<encoded>
```

**Batas Arsitektur:**
- Klien berkomunikasi eksklusif dengan Express REST API (`/api/v1`).
- Supabase hanya digunakan sebagai managed PostgreSQL (dan optional image storage), **bukan** Supabase Auth dan **bukan** akses langsung dari mobile/web.
- Pengalihan WhatsApp terjadi di perangkat klien menggunakan data tervalidasi dari API; backend tidak memakai WhatsApp Business API dan tidak mencatat transaksi/order.

---

## 4. API Naming and Versioning

- **Prefix versi:** `/api/v1` (seluruh endpoint berada di bawah prefix ini).
- **Konvensi path:** huruf kecil, jamak untuk koleksi (`/products`, `/categories`, `/districts`), *resource* khusus bahasa domain (`/umkm`), parameter path UUID (`:id`).
- **Metode HTTP:**
  - `GET` — mengambil data (idempoten, tanpa efek samping).
  - `POST` — membuat resource baru atau menjalankan aksi validasi (`POST /auth/register`, `POST /auth/login`, `POST /cart/validate`, `POST /admin/...`).
  - `PATCH` — pembaruan parsial dan aktivasi/deaktivasi logis (`isActive`).
  - Tidak ada endpoint `DELETE` permanen (hard-delete) untuk `umkm` dan `products` pada MVP.
- **Konvensi field JSON:** `camelCase` di seluruh request body, query parameter, dan response body.
- **Tipe data kanonik JSON:**
  - ID: string UUID v4 kanonik huruf kecil (`"550e8400-e29b-41d4-a716-446655440000"`).
  - Harga & subtotal: integer JSON Rupiah (`45000`, tanpa desimal/string).
  - Timestamp: string **ISO-8601 UTC** (`"2026-12-07T01:00:00.000Z"`).
  - Field opsional kosong: `null` secara eksplisit (mis. `"imageUrl": null`, `"logoUrl": null`).

---

## 5. Standard Request and Response Format

### 5.1 Header Standar

| Header | Wajib | Nilai | Keterangan |
|---|---|---|---|
| `Content-Type` | Ya (untuk `POST`, `PATCH`) | `application/json` | Ditolak dengan `400`/`415` jika body JSON tidak valid |
| `Accept` | Direkomendasikan | `application/json` | Respons selalu berformat `application/json; charset=utf-8` |
| `Authorization` | Ya (kecuali endpoint publik) | `Bearer <jwt_access_token>` | Token JWT dari `POST /api/v1/auth/login` |

### 5.2 Amplop Respons Sukses (Single Object / Non-Paginated)

```json
{
  "success": true,
  "data": {}
}
```

### 5.3 Amplop Respons Sukses Terpaginasi (Paginated List)

```json
{
  "success": true,
  "data": [],
  "meta": {
    "page": 1,
    "limit": 20,
    "total": 0,
    "totalPages": 0
  }
}
```
*Aturan `meta`:* `totalPages = total === 0 ? 0 : Math.ceil(total / limit)`. Hasil pencarian kosong selalu mengembalikan HTTP `200 OK` dengan `"data": []` (bukan `404`).

### 5.4 Amplop Respons Error

```json
{
  "success": false,
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Input tidak valid.",
    "details": [
      {
        "field": "email",
        "code": "INVALID_FORMAT",
        "message": "Format email tidak valid."
      }
    ]
  }
}
```

**Struktur Elemen `error.details[]`:**
- Untuk **error validasi input (Zod / `400`)**: `{ "field": "<dot-or-bracket-path>", "code": "<REASON_CODE>", "message": "<pesan aman berbahasa Indonesia>" }`.
- Untuk **konflik item keranjang (`409` pada `/cart/validate`)**: objek terstruktur per item bermasalah (memuat `productId`, `reason`, serta field harga saat `PRICE_CHANGED` — dirinci pada Bagian 14).
- Untuk **error tanpa detail per field** (mis. `401`, `403`, `404`, `500`): `"details": []` (selalu array agar parser klien konsisten).
- **Larangan Kebocoran:** Respons error tidak pernah memuat stack trace, pesan raw PostgreSQL/SQL, nama tabel internal, `password_hash`, JWT secret, maupun connection string.

---

## 6. HTTP Status and Error Code Specification

### 6.1 Pemetaan Kode HTTP
Operasi bisnis yang gagal **tidak pernah** mengembalikan HTTP `200 OK`.

| HTTP Status | Kapan Digunakan |
|---|---|
| `200 OK` | Permintaan `GET`, `PATCH`, `POST /auth/login`, dan `POST /cart/validate` yang berhasil penuh |
| `201 Created` | Resource baru berhasil dibuat (`POST /auth/register`, `POST /admin/umkm`, `POST /admin/products`) |
| `400 Bad Request` | JSON rusak, gagal validasi schema/tipe/panjang/UUID/query (Zod), keranjang kosong, quantity invalid, atau duplikat `productId` di request |
| `401 Unauthorized` | Token tidak ada, format header salah, tanda tangan JWT tidak valid, token kedaluwarsa, kredensial login salah, atau akun tidak aktif |
| `403 Forbidden` | Pengguna terautentikasi tetapi role tidak diizinkan (mis. `CUSTOMER` mengakses `/admin/*`, `ADMIN` mengakses `/cart/validate`, atau percobaan menyuplai role `ADMIN` pada registrasi publik) |
| `404 Not Found` | Resource berdasarkan `:id` tidak ditemukan atau tidak aktif pada endpoint konsumen |
| `409 Conflict` | Konflik state/keunikan: email sudah terdaftar, produk/UMKM menjadi tidak tersedia/habis saat validasi cart, ketidakcocokan produk–UMKM, harga berubah, kontak UMKM tidak valid, atau kategori masih dipakai produk aktif |
| `422 Unprocessable Entity` | Payload valid secara sintaksis tetapi melanggar aturan relasi bisnis saat Admin menulis data (mis. membuat/mengaktifkan produk yang mengacu pada `umkmId` atau `categoryId` yang sedang nonaktif) |
| `429 Too Many Requests` | Melebihi batas rate limit (terutama pada endpoint autentikasi) |
| `500 Internal Server Error` | Kesalahan internal tak terduga di server (pesan generik tanpa detail internal) |
| `503 Service Unavailable` | Database PostgreSQL tidak dapat dijangkau pada `GET /api/v1/ready` atau gangguan koneksi kritikal |

### 6.2 Katalog Error Code Kanonik (`error.code`)

| Error Code | HTTP | Makna |
|---|---:|---|
| `VALIDATION_ERROR` | `400` | Input body, path param, atau query param gagal validasi Zod |
| `INVALID_JSON` | `400` | Body request bukan JSON valid |
| `INVALID_UUID` | `400` | Parameter `:id` atau referensi ID bukan UUID valid |
| `PAYLOAD_TOO_LARGE` | `413` / `400` | Ukuran request body melampaui batas Express (maks. `100kb`) |
| `EMPTY_CART` | `400` | Array `items` pada `/cart/validate` kosong |
| `INVALID_QUANTITY` | `400` | `quantity` di luar rentang `1..99` atau bukan bilangan bulat |
| `DUPLICATE_PRODUCT` | `400` | Terdapat `productId` ganda dalam satu request `/cart/validate` |
| `INVALID_CREDENTIALS` | `401` | Email tidak ditemukan atau kata sandi salah (pesan generik, anti-enumerasi akun) |
| `UNAUTHORIZED` | `401` | Header `Authorization: Bearer` hilang atau format/signature JWT tidak valid |
| `TOKEN_EXPIRED` | `401` | Token JWT sudah melampaui waktu `exp` |
| `ACCOUNT_INACTIVE` | `401` | Akun pengguna berstatus `is_active = FALSE` |
| `FORBIDDEN` | `403` | Role tidak memiliki hak akses ke endpoint ini |
| `ROLE_ASSIGNMENT_FORBIDDEN` | `403` | Klien mencoba mengirim `role` (mis. `ADMIN`) pada endpoint registrasi publik |
| `NOT_FOUND` | `404` | Resource tidak ditemukan (atau tidak aktif untuk konsumen) |
| `EMAIL_ALREADY_EXISTS` | `409` | Email (setelah normalisasi lowercase) sudah terdaftar |
| `MERCHANT_UNAVAILABLE` | `409` | UMKM tidak ditemukan atau berstatus nonaktif saat validasi cart |
| `PRODUCT_UNAVAILABLE` | `409` | Produk tidak ditemukan, nonaktif, kategorinya nonaktif, atau berstatus `OUT_OF_STOCK` |
| `PRODUCT_MERCHANT_MISMATCH` | `409` | Satu atau lebih `productId` bukan milik `merchantId` yang diminta |
| `PRICE_CHANGED` | `409` | Harga di database berbeda dengan `displayedUnitPrice` yang dilihat konsumen |
| `INVALID_MERCHANT_CONTACT` | `409` | Nomor WhatsApp UMKM di database kosong atau tidak memenuhi format E.164 kanonik |
| `CATEGORY_IN_USE` | `409` | Kategori tidak dapat dinonaktifkan karena masih dirujuk produk aktif *(jika endpoint kategori admin diaktifkan)* |
| `INACTIVE_REFERENCE` | `422` | Admin mencoba menautkan/mengaktifkan produk pada UMKM atau kategori yang berstatus nonaktif |
| `RATE_LIMITED` | `429` | Terlalu banyak permintaan dalam jendela waktu tertentu |
| `INTERNAL_ERROR` | `500` | Kesalahan internal server |
| `SERVICE_UNAVAILABLE` | `503` | Ketergantungan database PostgreSQL tidak siap |

---

## 7. Authentication Contract

**Keputusan Sesi & JWT (Phase 1B):**
- **Algoritma JWT:** `HS256` (eksplisit dibatasi pada `algorithms: ['HS256']` saat `jwt.verify`, menolak `alg: none` maupun downgrade).
- **Masa Berlaku Token:** Default **24 jam (`86400` detik)** untuk MVP demo, dikonfigurasi lewat environment variable `JWT_EXPIRES_IN` (mis. `24h`).
- **Tanpa Refresh Token** pada tahap integrasi pertama.
- **Klaim JWT Minimal:** `{ "sub": "<user_uuid>", "role": "CUSTOMER" | "ADMIN", "iat": <epoch>, "exp": <epoch> }`.
- **Pemeriksaan Akun Aktif:** Middleware autentikasi memeriksa baris `users` (`id`, `role`, `is_active`) di database berdasarkan `sub` sehingga akun yang dinonaktifkan (`is_active = FALSE`) atau berubah role langsung ditolak (`401 ACCOUNT_INACTIVE`) meskipun tokennya belum kedaluwarsa.
- **Logout (Stateless JWT Limitation):** Pada tahap awal, logout dilakukan di sisi klien dengan menghapus token dari *secure token storage* serta membersihkan sesi dan keranjang lokal. **Catatan jujur:** logout client-only **tidak mencabut (revoke)** JWT yang sudah terbit sebelum `exp` berakhir. Strategi pencabutan token lanjutan (`token_version` di tabel `users` atau denylist jangka pendek) dicatat pada Bagian 25.

---

### 7.1 `POST /api/v1/auth/register`

- **Deskripsi:** Mendaftarkan akun konsumen baru. Server selalu menetapkan role `CUSTOMER` dan **tidak melakukan auto-login** (konsumen diarahkan ke layar Login setelah sukses).
- **Role / Auth:** Publik (tanpa `Authorization`).
- **Headers:** `Content-Type: application/json`.
- **Path / Query Params:** Tidak ada.
- **Request Schema:**
  ```json
  {
    "fullName": "Nadia Putri",
    "email": "nadia.putri@email.com",
    "password": "PasswordAman123"
  }
  ```
  *Catatan `confirmPassword`:* Konfirmasi kata sandi tetap menjadi validasi form UI di Flutter (`register_screen.dart`), bukan field wajib di payload server, agar payload API tetap bersih dan standar untuk semua klien (Mobile & Web).
- **Validation Rules (Zod — `.strict()`):**
  - `fullName`: string, `trim()`, panjang `2..120` karakter.
  - `email`: string, `trim().toLowerCase()`, format email valid, panjang maks. `255` karakter.
  - `password`: string, panjang min. `8` karakter, panjang **maks. `72` byte UTF-8** (mencegah *bcrypt truncation*).
  - Field tak dikenal ditolak; jika payload menyertakan field `role` (khususnya `ADMIN`), tolak eksplisit dengan **`403 ROLE_ASSIGNMENT_FORBIDDEN`**.
- **Successful Response (`201 Created`):**
  ```json
  {
    "success": true,
    "data": {
      "user": {
        "id": "9f1c2d3e-4b5a-46c7-8d9e-0f1a2b3c4d5e",
        "fullName": "Nadia Putri",
        "email": "nadia.putri@email.com",
        "role": "CUSTOMER",
        "createdAt": "2026-12-18T10:30:00.000Z"
      },
      "message": "Pendaftaran berhasil. Silakan masuk menggunakan akun Anda."
    }
  }
  ```
- **Error Responses:**
  - `400 VALIDATION_ERROR`: nama terlalu pendek, format email salah, sandi < 8 karakter atau > 72 byte UTF-8.
  - `403 ROLE_ASSIGNMENT_FORBIDDEN`: klien mengirim field `role` pada registrasi publik.
  - `409 EMAIL_ALREADY_EXISTS`: email sudah terdaftar (`"Email sudah terdaftar."`).
  - `429 RATE_LIMITED`: terlalu banyak percobaan pendaftaran dari IP yang sama.
- **Database Entities:** `users` (`INSERT` dengan `role = 'CUSTOMER'`, `password_hash = bcrypt(password, cost)`).
- **Business Logic:** Normalisasi email → cek keunikan (`23505` dipetakan ke `409`) → hash sandi `bcrypt` → insert dengan role hardcoded `'CUSTOMER'` → kembalikan ringkasan user tanpa `password_hash` dan tanpa JWT.
- **Flutter Mapping:** `lib/features/auth/presentation/register_screen.dart` (saat sukses, tampilkan SnackBar sukses lalu arahkan ke `AppRoutes.login`).

---

### 7.2 `POST /api/v1/auth/login`

- **Deskripsi:** Mengautentikasi pengguna (`CUSTOMER` atau `ADMIN`) dan menerbitkan JWT access token.
- **Role / Auth:** Publik (tanpa `Authorization`).
- **Headers:** `Content-Type: application/json`.
- **Path / Query Params:** Tidak ada.
- **Request Schema:**
  ```json
  {
    "email": "nadia.putri@email.com",
    "password": "PasswordAman123"
  }
  ```
- **Validation Rules (Zod — `.strict()`):**
  - `email`: string, `trim().toLowerCase()`, format email valid, maks. `255` karakter.
  - `password`: string, wajib tidak kosong (`min(1)`), maks. `72` byte UTF-8.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": {
      "accessToken": "<jwt_access_token>",
      "tokenType": "Bearer",
      "expiresIn": 86400,
      "expiresAt": "2026-12-19T10:35:00.000Z",
      "user": {
        "id": "9f1c2d3e-4b5a-46c7-8d9e-0f1a2b3c4d5e",
        "fullName": "Nadia Putri",
        "email": "nadia.putri@email.com",
        "role": "CUSTOMER",
        "createdAt": "2026-12-18T10:30:00.000Z"
      }
    }
  }
  ```
- **Error Responses:**
  - `400 VALIDATION_ERROR`: email atau sandi kosong / format email salah.
  - `401 INVALID_CREDENTIALS`: email tidak terdaftar **atau** kata sandi salah (pesan seragam `"Email atau kata sandi salah."` agar tidak membocorkan eksistensi akun).
  - `401 ACCOUNT_INACTIVE`: akun ditemukan dan sandi cocok, tetapi `is_active = FALSE` (`"Akun Anda tidak aktif. Hubungi admin LokalKita."`).
  - `429 RATE_LIMITED`: melebihi batas percobaan login.
- **Database Entities:** `users` (`SELECT id, full_name, email, password_hash, role, is_active, created_at FROM users WHERE email = $1`).
- **Business Logic:** Normalisasi email → cari user → bandingkan `bcrypt.compare` (jalankan dummy hash compare bila email tidak ada untuk meredam timing side-channel) → cek `is_active` → terbitkan JWT `HS256` (`sub`, `role`, `exp`) → kembalikan token + profil tersanitasi.
- **Flutter Mapping:** `lib/features/auth/presentation/login_screen.dart` (simpan token di secure storage, bersihkan `CartStore` jika user ID berubah, navigasi `pushNamedAndRemoveUntil(AppRoutes.home, (_) => false)`).

---

### 7.3 `GET /api/v1/auth/me`

- **Deskripsi:** Mengambil profil pengguna yang sedang terautentikasi berdasarkan Bearer JWT sekaligus memverifikasi validitas sesi saat aplikasi dibuka ulang.
- **Role / Auth:** Authenticated (`CUSTOMER` atau `ADMIN`).
- **Headers:** `Authorization: Bearer <token>`.
- **Path / Query Params / Body:** Tidak ada.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": {
      "id": "9f1c2d3e-4b5a-46c7-8d9e-0f1a2b3c4d5e",
      "fullName": "Nadia Putri",
      "email": "nadia.putri@email.com",
      "role": "CUSTOMER",
      "createdAt": "2026-12-18T10:30:00.000Z"
    }
  }
  ```
- **Error Responses:** `401 UNAUTHORIZED`, `401 TOKEN_EXPIRED`, `401 ACCOUNT_INACTIVE`.
- **Database Entities:** `users` (`SELECT id, full_name, email, role, is_active, created_at FROM users WHERE id = $1`).
- **Business Logic:** Verifikasi JWT → cek baris user aktif di DB → kembalikan profil tanpa `password_hash`.
- **Flutter Mapping:** Bootstrap sesi Online Mode pada `lib/app.dart` / `AuthRepository` (Phase 7).

---

## 8. Authorization and Role Matrix

Hak akses ditegakkan sepenuhnya di server melalui middleware autentikasi + RBAC (menyembunyikan tombol di UI tidak pernah dianggap keamanan).

| Modul & Endpoint | Publik | `CUSTOMER` | `ADMIN` | Catatan Otorisasi |
|---|:---:|:---:|:---:|---|
| `GET /api/v1/health` | ✅ | ✅ | ✅ | Liveness minimal tanpa secret |
| `GET /api/v1/ready` | ✅ | ✅ | ✅ | Readiness DB tanpa bocoran host/error |
| `POST /api/v1/auth/register` | ✅ | ✅ | ❌ *(tidak untuk buat admin)* | Selalu menetapkan `role = CUSTOMER` |
| `POST /api/v1/auth/login` | ✅ | ✅ | ✅ | Menerbitkan JWT sesuai role di DB |
| `GET /api/v1/auth/me` | ❌ (`401`) | ✅ | ✅ | Hanya mengembalikan profil pemilik token |
| `GET /api/v1/home` | ❌ (`401`) | ✅ | ✅ | Hanya data aktif |
| `GET /api/v1/products` | ❌ (`401`) | ✅ | ✅ | Hanya produk aktif + UMKM aktif + kategori aktif |
| `GET /api/v1/products/:id` | ❌ (`401`) | ✅ | ✅ | `404` bila produk/UMKM/kategori nonaktif |
| `GET /api/v1/categories` | ❌ (`401`) | ✅ | ✅ | Hanya kategori aktif |
| `GET /api/v1/districts` | ❌ (`401`) | ✅ | ✅ | Daftar kecamatan baku & jumlah UMKM aktif |
| `GET /api/v1/umkm` | ❌ (`401`) | ✅ | ✅ | Hanya UMKM aktif |
| `GET /api/v1/umkm/:id` | ❌ (`401`) | ✅ | ✅ | `404` bila UMKM nonaktif |
| `GET /api/v1/umkm/:id/products` | ❌ (`401`) | ✅ | ✅ | Hanya produk aktif + kategori aktif milik UMKM aktif |
| `POST /api/v1/cart/validate` | ❌ (`401`) | ✅ | ❌ (`403`) | Eksklusif `CUSTOMER` (admin bukan pembeli/pengaju WA) |
| `GET/POST /api/v1/admin/umkm` | ❌ (`401`) | ❌ (`403`) | ✅ | Manajemen penuh UMKM (termasuk nonaktif) |
| `GET/PATCH /api/v1/admin/umkm/:id` | ❌ (`401`) | ❌ (`403`) | ✅ | Edit & aktivasi/deaktivasi logis UMKM |
| `GET/POST /api/v1/admin/products` | ❌ (`401`) | ❌ (`403`) | ✅ | Manajemen penuh produk (termasuk nonaktif) |
| `GET/PATCH /api/v1/admin/products/:id` | ❌ (`401`) | ❌ (`403`) | ✅ | Edit produk, `isActive`, & pembaruan/konfirmasi availability |

---

## 9. Homepage Contract

### 9.1 `GET /api/v1/home`

- **Deskripsi:** Menyediakan data dinamis terpadu untuk layar Beranda (`HomeTab`) tanpa hardcode ID UMKM atau kecamatan, sekaligus menghilangkan ketergantungan pada data contoh saat Online Mode.
- **Role / Auth:** Authenticated (`CUSTOMER` atau `ADMIN`).
- **Headers:** `Authorization: Bearer <token>`.
- **Path Params:** Tidak ada.
- **Query Params (Opsional):**
  - `featuredLimit`: integer `1..20`, default `6` (jumlah produk pilihan terbaru pada grid Beranda).
- **Validation Rules:** `featuredLimit` bilangan bulat positif `1..20`.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": {
      "featuredDistrict": {
        "name": "Pauh",
        "activeMerchantCount": 1,
        "activeProductCount": 2
      },
      "featuredMerchant": {
        "id": "11111111-1111-4111-8111-111111111111",
        "name": "Dapur Uni Rani",
        "initials": "UR",
        "district": "Pauh",
        "logoUrl": null,
        "activeProductCount": 2
      },
      "categories": [
        {
          "id": "22222222-2222-4222-8222-222222222221",
          "name": "Makanan"
        },
        {
          "id": "22222222-2222-4222-8222-222222222222",
          "name": "Kue & Roti"
        },
        {
          "id": "22222222-2222-4222-8222-222222222223",
          "name": "Minuman"
        },
        {
          "id": "22222222-2222-4222-8222-222222222224",
          "name": "Oleh-oleh"
        },
        {
          "id": "22222222-2222-4222-8222-222222222225",
          "name": "Kerajinan"
        }
      ],
      "featuredProducts": [
        {
          "id": "33333333-3333-4333-8333-333333333331",
          "name": "Brownies Cokelat Panggang",
          "price": 45000,
          "unit": "kotak",
          "imageUrl": null,
          "availabilityStatus": "READY_STOCK",
          "availabilityUpdatedAt": "2026-12-07T01:00:00.000Z",
          "category": {
            "id": "22222222-2222-4222-8222-222222222222",
            "name": "Kue & Roti"
          },
          "merchant": {
            "id": "11111111-1111-4111-8111-111111111111",
            "name": "Dapur Uni Rani",
            "initials": "UR",
            "district": "Pauh"
          }
        }
      ]
    }
  }
  ```
- **Respons Kondisi Data Kosong (`200 OK`):** Jika belum ada produk/UMKM aktif, kembalikan `"featuredDistrict": null`, `"featuredMerchant": null`, `"categories": [...]`, `"featuredProducts": []` (bukan `404`).
- **Error Responses:** `400 VALIDATION_ERROR` (bila `featuredLimit` invalid), `401 UNAUTHORIZED` / `401 TOKEN_EXPIRED` / `401 ACCOUNT_INACTIVE`.
- **Database Entities:** `products`, `umkm`, `categories`.
- **Business Logic (Pemilihan Deterministik tanpa Tabel Featured/Analytics):**
  1. `categories`: seluruh kategori dengan `is_active = TRUE`, diurutkan `created_at ASC, name ASC, id ASC`.
  2. `featuredProducts`: produk aktif (`p.is_active = TRUE AND u.is_active = TRUE AND c.is_active = TRUE`), diurutkan `p.created_at DESC, p.id ASC`, dibatasi `featuredLimit`. Produk `OUT_OF_STOCK` tetap boleh tampil (tombol `+` nonaktif di klien).
  3. `featuredMerchant`: 1 UMKM aktif yang memiliki minimal 1 produk aktif berkategori aktif, dipilih secara deterministik berdasarkan `activeProductCount DESC, u.created_at ASC, u.id ASC` (atau `null` jika tidak ada).
  4. `featuredDistrict`: 1 kecamatan dari himpunan UMKM aktif yang memiliki produk aktif berkategori aktif, dipilih secara deterministik berdasarkan `activeProductCount DESC, activeMerchantCount DESC, district ASC` (atau `null` jika tidak ada).
- **Flutter Mapping:** `lib/features/consumer/presentation/tabs/home_tab.dart` — kartu *Wilayah Populer* memakai `featuredDistrict` (disembunyikan/fallback bila `null`), kartu *Profil UMKM* memakai `featuredMerchant` (buka `/merchant-profile` dengan `featuredMerchant.id`), baris *Kategori* memakai `categories`, dan grid *Produk UMKM Pilihan* memakai `featuredProducts`.

---

## 10. Product Catalog and Discovery Contract

### 10.1 `GET /api/v1/products`

- **Deskripsi:** Mengambil daftar produk katalog publik konsumen dengan dukungan pencarian (*case-insensitive*), filter kecamatan, filter kategori, dan paginasi stabil.
- **Role / Auth:** Authenticated (`CUSTOMER` atau `ADMIN`).
- **Headers:** `Authorization: Bearer <token>`.
- **Path Params:** Tidak ada.
- **Query Params:**

| Query Param | Tipe | Wajib | Default | Aturan Validasi |
|---|---|---:|---|---|
| `search` | `string` | Tidak | `""` | Di-`trim()`; bila kosong setelah trim dianggap tanpa filter; maks. `100` karakter; karakter wildcard `%`, `_`, `\` di-escape sebelum dipakai pada `ILIKE` berparameter |
| `district` | `string` | Tidak | — | Di-`trim()`; harus salah satu dari 11 kecamatan baku Kota Padang (tanpa prefiks `Kec.`) |
| `categoryId` | `UUID` | Tidak | — | Harus UUID valid |
| `page` | `integer` | Tidak | `1` | Minimal `1` |
| `limit` | `integer` | Tidak | `20` | Rentang `1..100` |

- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": [
      {
        "id": "33333333-3333-4333-8333-333333333331",
        "name": "Brownies Cokelat Panggang",
        "description": "Brownies panggang cokelat pekat ukuran 20×10 cm dengan taburan almond panggang dan choco chips.",
        "price": 45000,
        "unit": "kotak",
        "imageUrl": null,
        "availabilityStatus": "READY_STOCK",
        "availabilityUpdatedAt": "2026-12-07T01:00:00.000Z",
        "category": {
          "id": "22222222-2222-4222-8222-222222222222",
          "name": "Kue & Roti"
        },
        "merchant": {
          "id": "11111111-1111-4111-8111-111111111111",
          "name": "Dapur Uni Rani",
          "initials": "UR",
          "district": "Pauh"
        }
      }
    ],
    "meta": {
      "page": 1,
      "limit": 20,
      "total": 1,
      "totalPages": 1
    }
  }
  ```
- **Error Responses:**
  - `400 VALIDATION_ERROR`: `page < 1`, `limit < 1` atau `> 100`, `categoryId` bukan UUID valid, `district` di luar 11 kecamatan Kota Padang, atau `search > 100` karakter.
  - `401 UNAUTHORIZED` / `401 TOKEN_EXPIRED` / `401 ACCOUNT_INACTIVE`.
- **Database Entities:** `products p JOIN umkm u ON p.umkm_id = u.id JOIN categories c ON p.category_id = c.id`.
- **Business Logic:**
  - Syarat wajib: `p.is_active = TRUE AND u.is_active = TRUE AND c.is_active = TRUE`.
  - `search` diterapkan secara bersamaan dengan `district` dan `categoryId`: `(p.name ILIKE $n ESCAPE '\' OR u.name ILIKE $n ESCAPE '\')` menggunakan nilai `'%'+escapedQuery+'%'` sebagai parameter `$n` (tidak pernah menyambung string SQL langsung).
  - Pengurutan stabil dengan *tie-breaker*: `ORDER BY p.created_at DESC, p.id ASC`.
  - Produk `OUT_OF_STOCK` tetap tampil pada hasil bila masih aktif.
  - Hasil tidak cocok mengembalikan `200 OK` dengan `data: []`, `meta: { page, limit, total: 0, totalPages: 0 }`.
- **Flutter Mapping:** `lib/features/consumer/presentation/tabs/catalog_tab.dart` & `CatalogFilterController`.

---

### 10.2 `GET /api/v1/products/:id`

- **Deskripsi:** Mengambil detail lengkap satu produk aktif beserta ringkasan UMKM dan kategorinya.
- **Role / Auth:** Authenticated (`CUSTOMER` atau `ADMIN`).
- **Headers:** `Authorization: Bearer <token>`.
- **Path Params:** `id` (UUID produk, wajib).
- **Query Params:** Tidak ada.
- **Validation Rules:** `id` wajib UUID valid (`400 INVALID_UUID` bila bukan UUID).
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": {
      "id": "33333333-3333-4333-8333-333333333331",
      "name": "Brownies Cokelat Panggang",
      "description": "Brownies panggang cokelat pekat ukuran 20×10 cm dengan taburan almond panggang dan choco chips. Dipanggang setiap pagi tanpa bahan pengawet.",
      "price": 45000,
      "unit": "kotak",
      "imageUrl": null,
      "availabilityStatus": "READY_STOCK",
      "availabilityUpdatedAt": "2026-12-07T01:00:00.000Z",
      "category": {
        "id": "22222222-2222-4222-8222-222222222222",
        "name": "Kue & Roti"
      },
      "merchant": {
        "id": "11111111-1111-4111-8111-111111111111",
        "name": "Dapur Uni Rani",
        "initials": "UR",
        "district": "Pauh",
        "logoUrl": null
      }
    }
  }
  ```
- **Error Responses:**
  - `400 INVALID_UUID`: format `:id` bukan UUID.
  - `401 UNAUTHORIZED` / `401 TOKEN_EXPIRED` / `401 ACCOUNT_INACTIVE`.
  - `404 NOT_FOUND`: produk tidak ada, atau `p.is_active = FALSE`, atau `u.is_active = FALSE`, atau `c.is_active = FALSE`.
- **Database Entities:** `products`, `umkm`, `categories`.
- **Business Logic:** Ambil 1 baris dengan join aktif penuh; produk `OUT_OF_STOCK` tetap mengembalikan `200 OK` agar konsumen dapat melihat detailnya (klien menonaktifkan tombol tambah ke keranjang).
- **Flutter Mapping:** `lib/features/catalog/presentation/product_detail_screen.dart`.

---

## 11. Category and District Contract

### 11.1 `GET /api/v1/categories`

- **Deskripsi:** Mengambil seluruh kategori produk aktif untuk baris kategori Beranda dan dropdown filter Katalog.
- **Role / Auth:** Authenticated (`CUSTOMER` atau `ADMIN`).
- **Headers:** `Authorization: Bearer <token>`.
- **Path / Query Params:** Tidak ada.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": [
      {
        "id": "22222222-2222-4222-8222-222222222221",
        "name": "Makanan",
        "activeProductCount": 1
      },
      {
        "id": "22222222-2222-4222-8222-222222222222",
        "name": "Kue & Roti",
        "activeProductCount": 2
      }
    ]
  }
  ```
- **Error Responses:** `401 UNAUTHORIZED` / `401 TOKEN_EXPIRED` / `401 ACCOUNT_INACTIVE`.
- **Database Entities:** `categories` (`LEFT JOIN` produk aktif & UMKM aktif untuk menghitung `activeProductCount`).
- **Business Logic:** Hanya kategori dengan `c.is_active = TRUE`; urut `c.created_at ASC, c.name ASC, c.id ASC`.
- **Flutter Mapping:** Dropdown `Semua Kategori` di `catalog_tab.dart` dan baris kategori di `home_tab.dart`.

---

### 11.2 `GET /api/v1/districts`

- **Deskripsi:** Mengambil daftar kecamatan baku Kota Padang (tanpa prefiks `Kec.`) beserta jumlah UMKM dan produk aktif untuk dropdown filter wilayah.
- **Role / Auth:** Authenticated (`CUSTOMER` atau `ADMIN`).
- **Headers:** `Authorization: Bearer <token>`.
- **Path Params:** Tidak ada.
- **Query Params (Opsional):**
  - `onlyWithProducts`: boolean string (`"true"` | `"false"`, default `"false"`). Bila `"true"`, hanya mengembalikan kecamatan yang memiliki minimal 1 produk aktif dari UMKM aktif berkategori aktif.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": [
      {
        "name": "Bungus Teluk Kabung",
        "activeMerchantCount": 0,
        "activeProductCount": 0
      },
      {
        "name": "Padang Barat",
        "activeMerchantCount": 1,
        "activeProductCount": 1
      },
      {
        "name": "Pauh",
        "activeMerchantCount": 1,
        "activeProductCount": 2
      }
    ]
  }
  ```
- **Error Responses:** `400 VALIDATION_ERROR` (bila `onlyWithProducts` bukan `true`/`false`), `401 UNAUTHORIZED`.
- **Database Entities:** Daftar konstanta 11 kecamatan baku Kota Padang digabung agregasi dari `umkm` & `products` aktif.
- **Business Logic:** Mengembalikan nama polos tanpa `Kec.` terurut alfabetis (`ASC`). Presentation layer Flutter menambahkan prefiks `Kec. <name>, Padang`.
- **Flutter Mapping:** Dropdown `Semua Kecamatan` di `catalog_tab.dart`.

---

## 12. UMKM Profile Contract

### 12.1 `GET /api/v1/umkm`

- **Deskripsi:** Mengambil daftar UMKM aktif dengan opsi pencarian nama, filter kecamatan, dan paginasi.
- **Role / Auth:** Authenticated (`CUSTOMER` atau `ADMIN`).
- **Headers:** `Authorization: Bearer <token>`.
- **Query Params:**
  - `search`: string opsional, trimmed, maks. `100` karakter (`ILIKE` pada `umkm.name`).
  - `district`: string opsional (salah satu dari 11 kecamatan baku Kota Padang).
  - `page`: integer `>= 1`, default `1`.
  - `limit`: integer `1..100`, default `20`.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": [
      {
        "id": "11111111-1111-4111-8111-111111111111",
        "name": "Dapur Uni Rani",
        "initials": "UR",
        "story": "Berdiri sejak 2021 dari dapur rumahan di kawasan Limau Manis...",
        "district": "Pauh",
        "address": "Jl. Limau Manis No. 18, Kec. Pauh, Kota Padang",
        "whatsappNumber": "6281200000001",
        "logoUrl": null,
        "activeProductCount": 2
      }
    ],
    "meta": {
      "page": 1,
      "limit": 20,
      "total": 1,
      "totalPages": 1
    }
  }
  ```
- **Error Responses:** `400 VALIDATION_ERROR`, `401 UNAUTHORIZED`.
- **Database Entities:** `umkm` (hanya `is_active = TRUE`) + agregasi jumlah produk aktif berkategori aktif.
- **Business Logic:** Urut stabil `u.name ASC, u.id ASC`. UMKM nonaktif tidak pernah tampil.
- **Flutter Mapping:** Mendukung direktori UMKM & resolusi kontak/profil bila dibutuhkan pada Online Mode.

---

### 12.2 `GET /api/v1/umkm/:id`

- **Deskripsi:** Mengambil profil publik lengkap satu UMKM aktif untuk layar Profil UMKM (termasuk kontak WhatsApp untuk aksi **Chat WhatsApp umum**, terpisah dari draf pesanan Keranjang).
- **Role / Auth:** Authenticated (`CUSTOMER` atau `ADMIN`).
- **Headers:** `Authorization: Bearer <token>`.
- **Path Params:** `id` (UUID UMKM, wajib).
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": {
      "id": "11111111-1111-4111-8111-111111111111",
      "name": "Dapur Uni Rani",
      "initials": "UR",
      "story": "Berdiri sejak 2021 dari dapur rumahan di kawasan Limau Manis, Dapur Uni Rani memanggang brownies cokelat dan bolu pisang raja segar setiap pagi.",
      "district": "Pauh",
      "address": "Jl. Limau Manis No. 18, Kec. Pauh, Kota Padang",
      "whatsappNumber": "6281200000001",
      "logoUrl": null,
      "activeProductCount": 2
    }
  }
  ```
- **Error Responses:** `400 INVALID_UUID`, `401 UNAUTHORIZED`, `404 NOT_FOUND` (UMKM tidak ada atau `is_active = FALSE`).
- **Database Entities:** `umkm`, `products`, `categories`.
- **Business Logic:** Hanya UMKM `is_active = TRUE`. Jika `umkm.initials IS NULL`, server menurunkan 2 huruf inisial deterministik dari `umkm.name`. Kontak `whatsappNumber` pada endpoint ini digunakan oleh tombol **Chat WhatsApp** (sapaan umum), **bukan** sebagai pengganti validasi `POST /cart/validate` saat memesan dari Keranjang.
- **Flutter Mapping:** `lib/features/catalog/presentation/merchant_profile_screen.dart` & `MerchantContact`.

---

### 12.3 `GET /api/v1/umkm/:id/products`

- **Deskripsi:** Mengambil katalog produk aktif milik satu UMKM aktif secara terpaginasi.
- **Role / Auth:** Authenticated (`CUSTOMER` atau `ADMIN`).
- **Headers:** `Authorization: Bearer <token>`.
- **Path Params:** `id` (UUID UMKM, wajib).
- **Query Params:** `page` (default `1`, min `1`), `limit` (default `20`, `1..100`).
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": [
      {
        "id": "33333333-3333-4333-8333-333333333331",
        "name": "Brownies Cokelat Panggang",
        "description": "Brownies panggang cokelat pekat ukuran 20×10 cm...",
        "price": 45000,
        "unit": "kotak",
        "imageUrl": null,
        "availabilityStatus": "READY_STOCK",
        "availabilityUpdatedAt": "2026-12-07T01:00:00.000Z",
        "category": {
          "id": "22222222-2222-4222-8222-222222222222",
          "name": "Kue & Roti"
        },
        "merchant": {
          "id": "11111111-1111-4111-8111-111111111111",
          "name": "Dapur Uni Rani",
          "initials": "UR",
          "district": "Pauh"
        }
      }
    ],
    "meta": {
      "page": 1,
      "limit": 20,
      "total": 2,
      "totalPages": 1
    }
  }
  ```
- **Error Responses:** `400 INVALID_UUID` / `400 VALIDATION_ERROR`, `401 UNAUTHORIZED`, `404 NOT_FOUND` (jika UMKM `:id` tidak ada atau `is_active = FALSE`).
- **Database Entities:** `umkm`, `products`, `categories`.
- **Business Logic:** Verifikasi eksistensi & keaktifan UMKM terlebih dahulu (`404` bila nonaktif). Kemudian ambil produk milik `umkm_id = :id` dengan `p.is_active = TRUE AND c.is_active = TRUE`, urut `p.created_at DESC, p.id ASC`. Jika UMKM aktif tetapi belum punya produk aktif, kembalikan `200 OK` dengan `data: []`.
- **Flutter Mapping:** Grid `Katalog <Nama UMKM>` di `lib/features/catalog/presentation/merchant_profile_screen.dart`.

---

## 13. Product Availability Contract

| Nilai Kanonik API (`availabilityStatus`) | Enum Flutter (`ProductStockStatus`) | Label UI | Tampil di Katalog Aktif | Boleh Lolos `/cart/validate` |
|---|---|---|:---:|:---:|
| `READY_STOCK` | `available` *(existing)* | `Tersedia` | ✅ | ✅ |
| `LIMITED_STOCK` | `limited` *(existing)* | `Stok Terbatas` | ✅ | ✅ |
| `PRE_ORDER` | `preOrder` *(ditambah Phase 7)* | `Pre-order` | ✅ | ✅ |
| `OUT_OF_STOCK` | `outOfStock` *(existing)* | `Habis` | ✅ *(aksi tambah nonaktif)* | ❌ (`409 PRODUCT_UNAVAILABLE`) |

**Aturan Kontrak Availability:**
1. Seluruh objek produk wajib menyertakan `availabilityStatus` (salah satu dari 4 nilai di atas), `availabilityUpdatedAt` (ISO-8601 UTC), `unit` (`String`, default `'pcs'`), dan `price` (`integer` Rupiah).
2. Status ketersediaan bersifat **informasional kualitatif** — tidak pernah menyertakan angka kuantitas stok fisik dan tidak menjamin ketersediaan aktual saat transaksi WhatsApp.
3. `imageUrl` dan `logoUrl` bersifat nullable; klien wajib menampilkan placeholder/inisial saat `null` atau gagal muat, sementara `imageAsset` tetap dipertahankan khusus untuk Demo Mode.

---

## 14. Cart Validation Contract

### 14.1 `POST /api/v1/cart/validate`

- **Deskripsi:** Memvalidasi satu kelompok keranjang milik satu UMKM secara otoritatif terhadap PostgreSQL sebelum klien membuka WhatsApp Click to Chat. **Tidak membuat order, tidak mencatat transaksi, tidak memotong/mereservasi stok, dan tidak menyimpan keranjang ke database.**
- **Role / Auth:** Authenticated — **`CUSTOMER` only** (`ADMIN` ditolak `403 FORBIDDEN`).
- **Headers:** `Authorization: Bearer <token>`, `Content-Type: application/json`.
- **Path / Query Params:** Tidak ada.
- **Request Schema:**
  ```json
  {
    "merchantId": "11111111-1111-4111-8111-111111111111",
    "items": [
      {
        "productId": "33333333-3333-4333-8333-333333333331",
        "quantity": 2,
        "displayedUnitPrice": 45000
      },
      {
        "productId": "33333333-3333-4333-8333-333333333332",
        "quantity": 1,
        "displayedUnitPrice": 35000
      }
    ]
  }
  ```
- **Validation Rules (Zod & Batas Input):**
  - `merchantId`: UUID valid.
  - `items`: array wajib tidak kosong (`min 1`, bila kosong → `400 EMPTY_CART`), maksimal **`50` item unik** (`max 50` → `400 VALIDATION_ERROR`).
  - Setiap item:
    - `productId`: UUID valid; tidak boleh duplikat dalam satu array `items` (bila duplikat → `400 DUPLICATE_PRODUCT`).
    - `quantity`: integer `1..99` (bila di luar rentang atau bukan integer → `400 INVALID_QUANTITY`).
    - `displayedUnitPrice`: integer `1..100000000` (hanya dipakai untuk deteksi perubahan harga, **tidak pernah** dipakai menghitung subtotal otoritatif).

- **Urutan Presedensi Validasi Deterministik (Server-Side):**
  1. **Otorisasi (`401` / `403`):** Validasi JWT, `users.is_active = TRUE`, dan `users.role === 'CUSTOMER'`.
  2. **Struktur & Batas Input (`400`):** `INVALID_JSON` → `EMPTY_CART` → `DUPLICATE_PRODUCT` → `INVALID_QUANTITY` → `VALIDATION_ERROR` (UUID / batas 50 item / rentang `displayedUnitPrice`).
  3. **Validasi UMKM (`409`):**
     - `umkm` tidak ada atau `umkm.is_active = FALSE` → `409 MERCHANT_UNAVAILABLE`.
     - `umkm.whatsapp_number` tidak memenuhi format kanonik E.164 `^62[0-9]{8,13}$` → `409 INVALID_MERCHANT_CONTACT`.
  4. **Validasi Kepemilikan & Ketersediaan Seluruh Item (`409`):** Server mengambil seluruh produk via `WHERE p.id = ANY($1::uuid[])` + join `categories` dan memeriksa **semua** item dalam urutan input:
     - Jika ada item milik UMKM lain (`p.umkm_id !== merchantId`) → kumpulkan ke `details[]` dengan `reason: "PRODUCT_MERCHANT_MISMATCH"`.
     - Jika ada item tidak ditemukan, `p.is_active = FALSE`, `c.is_active = FALSE`, atau `p.availability_status === 'OUT_OF_STOCK'` → kumpulkan ke `details[]` dengan `reason: "PRODUCT_UNAVAILABLE"` (dan `availabilityStatus` jika tersedia).
     - Bila `details[]` tidak kosong: kembalikan **`409 Conflict`** dengan top-level `code`: `PRODUCT_MERCHANT_MISMATCH` jika ada kesalahan kepemilikan, atau `PRODUCT_UNAVAILABLE` jika seluruh error berupa ketidaksediaan. **Jangan pernah mengembalikan payload ordering bila ada satu pun item tidak valid.**
  5. **Deteksi Perubahan Harga (`409 PRICE_CHANGED`):** Jika seluruh item aktif, milik UMKM yang benar, dan bukan `OUT_OF_STOCK`, bandingkan `displayedUnitPrice` setiap item terhadap `p.price` aktual di DB:
     - Jika ada >= 1 item yang harganya berubah, hitung `updatedLineSubtotal = p.price * quantity` dan `updatedMerchantSubtotal = SUM(updatedLineSubtotal)` (integer aman), lalu kembalikan **`409 PRICE_CHANGED`** dengan daftar perubahan harga lengkap agar klien meminta konfirmasi konsumen dan memanggil ulang `POST /cart/validate` dengan harga terbaru yang disetujui.
  6. **Sukses (`200 OK`):** Semua pemeriksaan lolos → hitung subtotal item dan subtotal UMKM dari `p.price` database (menggunakan integer eksak aman `Number.isSafeInteger`), lalu kembalikan payload tervalidasi.

- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": {
      "validatedAt": "2026-12-18T11:00:00.000Z",
      "merchant": {
        "id": "11111111-1111-4111-8111-111111111111",
        "name": "Dapur Uni Rani",
        "district": "Pauh",
        "whatsappNumber": "6281200000001"
      },
      "items": [
        {
          "productId": "33333333-3333-4333-8333-333333333331",
          "name": "Brownies Cokelat Panggang",
          "quantity": 2,
          "unit": "kotak",
          "unitPrice": 45000,
          "lineSubtotal": 90000,
          "availabilityStatus": "READY_STOCK",
          "availabilityUpdatedAt": "2026-12-07T01:00:00.000Z"
        },
        {
          "productId": "33333333-3333-4333-8333-333333333332",
          "name": "Bolu Pisang Raja Lembut",
          "quantity": 1,
          "unit": "kotak",
          "unitPrice": 35000,
          "lineSubtotal": 35000,
          "availabilityStatus": "LIMITED_STOCK",
          "availabilityUpdatedAt": "2026-12-07T02:15:00.000Z"
        }
      ],
      "merchantSubtotal": 125000
    }
  }
  ```

- **Contoh Error Response — Perubahan Harga (`409 PRICE_CHANGED`):**
  ```json
  {
    "success": false,
    "error": {
      "code": "PRICE_CHANGED",
      "message": "Harga beberapa produk telah diperbarui. Mohon konfirmasi harga terbaru sebelum melanjutkan ke WhatsApp.",
      "details": [
        {
          "productId": "33333333-3333-4333-8333-333333333331",
          "productName": "Brownies Cokelat Panggang",
          "reason": "PRICE_CHANGED",
          "displayedUnitPrice": 45000,
          "currentUnitPrice": 48000,
          "quantity": 2,
          "updatedLineSubtotal": 96000
        }
      ],
      "updatedSummary": {
        "merchantId": "11111111-1111-4111-8111-111111111111",
        "merchantSubtotal": 131000
      }
    }
  }
  ```

- **Contoh Error Response — Produk Habis / Tidak Tersedia (`409 PRODUCT_UNAVAILABLE`):**
  ```json
  {
    "success": false,
    "error": {
      "code": "PRODUCT_UNAVAILABLE",
      "message": "Satu atau lebih produk di keranjang tidak tersedia untuk dipesan.",
      "details": [
        {
          "productId": "33333333-3333-4333-8333-333333333334",
          "productName": "Keripik Sanjai Balado Crisp",
          "reason": "PRODUCT_UNAVAILABLE",
          "availabilityStatus": "OUT_OF_STOCK",
          "message": "Produk sedang habis dan tidak dapat dipesan."
        }
      ]
    }
  }
  ```

- **Database Entities:** `users` (auth), `umkm`, `products`, `categories` (hanya `SELECT` read-only).
- **Flutter Mapping:** `lib/features/consumer/presentation/tabs/cart_tab.dart`, `CartStore`, dan `CartValidationService` (Phase 7). Klien dilarang membuka WhatsApp sebelum `POST /cart/validate` mengembalikan `200 OK`.

---

## 15. WhatsApp Order Contract

### 15.1 Mekanisme WhatsApp Click to Chat
- Aplikasi Flutter dan Web menggunakan **WhatsApp Click to Chat** (`https://wa.me/<whatsappNumber>?text=<encodedMessage>`), **bukan** WhatsApp Business API.
- Backend **tidak mengirim** pesan WhatsApp secara otomatis dan **tidak dapat mengonfirmasi** apakah konsumen benar-benar menekan Kirim, apakah pesan diterima penjual, atau apakah transaksi disepakati.
- Klien menyusun pesan hanya dari **data respons `200 OK` milik `POST /api/v1/cart/validate`** (menggunakan nama UMKM, nomor tujuan, nama produk, jumlah, satuan, harga satuan, subtotal baris, dan subtotal UMKM dari server).

### 15.2 Template Pesan Kanonik (Keputusan Phase 0.5)

```text
Halo Kak, saya menemukan produk [Nama UMKM] melalui LokalKita dan ingin memesan:

1. [Nama Produk]
   [Jumlah] [Unit] × Rp[Harga Satuan] = Rp[Subtotal Item]

Perkiraan subtotal: Rp[Subtotal UMKM]

Mohon konfirmasi ketersediaan produk, harga akhir, dan informasi pembayarannya.

Terima kasih.
```

**Contoh Hasil Render (Dapur Uni Rani — 2 Brownies + 1 Bolu):**
```text
Halo Kak, saya menemukan produk Dapur Uni Rani melalui LokalKita dan ingin memesan:

1. Brownies Cokelat Panggang
   2 kotak × Rp45.000 = Rp90.000
2. Bolu Pisang Raja Lembut
   1 kotak × Rp35.000 = Rp35.000

Perkiraan subtotal: Rp125.000

Mohon konfirmasi ketersediaan produk, harga akhir, dan informasi pembayarannya.

Terima kasih.
```

**Aturan Pembentukan URL & Interaksi:**
1. Seluruh pesan di-encode **tepat satu kali** dengan URL-safe encoding (`Uri.encodeComponent(message)` di Dart / `encodeURIComponent(message)` di JavaScript).
2. Setiap UMKM memiliki tombol, pesan, dan tujuan WhatsApp terpisah (tidak ada penggabungan multi-UMKM).
3. Konsumen menekan tombol **Kirim** secara manual di aplikasi WhatsApp.
4. Isi `CartStore` lokal **wajib tetap utuh** saat konsumen kembali ke aplikasi LokalKita dari WhatsApp.
5. **Pembedaan Chat Umum Profil UMKM:** Tombol *Chat WhatsApp* pada `merchant_profile_screen.dart` membuka sapaan umum (`"Halo <Nama UMKM>, saya ingin bertanya tentang produk UMKM Anda di LokalKita."`) menggunakan `whatsappNumber` dari `GET /api/v1/umkm/:id` dan tidak melalui `POST /cart/validate`.

### 15.3 Koreksi Standar Format Nomor WhatsApp (E.164 — Erratum DB Spec Phase 1A)
- Standar nomor telepon internasional **ITU-T E.164** membatasi panjang total maksimum **15 digit** (termasuk kode negara).
- Spesifikasi Database Phase 1A (§7.2 & §10.1) sebelumnya mencantumkan `^62[0-9]{8,15}$` (mengizinkan hingga 17 digit). **Koreksi wajib untuk migrasi Phase 2 dan validator Zod:**
  - Nilai kanonik tersimpan di database (`umkm.whatsapp_number`): hanya digit, diawali `62`, **tanpa `+`, spasi, tanda hubung, atau tanda baca**, dengan panjang total **10 hingga 15 digit**:
    - Regex kanonik: **`^62[0-9]{8,13}$`** (`VARCHAR(15)` atau `VARCHAR(20)` dengan `CHECK (whatsapp_number ~ '^62[0-9]{8,13}$')`).
  - Pada input Admin (`POST /admin/umkm`, `PATCH /admin/umkm/:id`): bila kebijakan normalisasi diaktifkan, backend dapat menerima format lokal bersih `08...` atau `62...` (atau mewajibkan digit `62...` tanpa spasi/simbol sesuai aturan ketat di Bagian 20), menormalkan awalan `0` → `62`, lalu **menolak** segala spasi, `+`, tanda baca, atau panjang di luar `10..15` digit total.
- **Peringatan Kepemilikan & Pengujian:** Format sintaksis valid tidak membuktikan kepemilikan nomor atau ketersediaan akun WhatsApp. Pengujian perangkat nyata hanya boleh memakai kontak uji berizin; nomor dummy tidak boleh pernah dihubungi.

---

## 16. Admin UMKM Management Contract

Seluruh endpoint pada Bagian 16 dan 17 mewajibkan Bearer JWT dengan `role = 'ADMIN'`.
- Tanpa token / token invalid / expired / akun nonaktif → **`401 UNAUTHORIZED` / `TOKEN_EXPIRED` / `ACCOUNT_INACTIVE`**.
- Token valid milik `CUSTOMER` → **`403 FORBIDDEN`**.
- Tidak ada endpoint `DELETE` (hard-delete); penonaktifan dilakukan lewat `PATCH` dengan `"isActive": false`.

---

### 16.1 `GET /api/v1/admin/umkm`

- **Deskripsi:** Mengambil seluruh daftar UMKM (termasuk yang nonaktif) untuk manajemen admin dengan pencarian, filter kecamatan, filter status aktif, dan paginasi.
- **Role / Auth:** Authenticated — **`ADMIN` only**.
- **Headers:** `Authorization: Bearer <admin_token>`.
- **Query Params:**
  - `search`: string opsional (trimmed, maks. `100` karakter; `ILIKE` pada `umkm.name`).
  - `district`: string opsional (salah satu dari 11 kecamatan baku Kota Padang).
  - `isActive`: boolean string opsional (`"true"` | `"false"`; bila kosong menampilkan aktif dan nonaktif).
  - `page`: integer `>= 1`, default `1`.
  - `limit`: integer `1..100`, default `20`.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": [
      {
        "id": "11111111-1111-4111-8111-111111111111",
        "name": "Dapur Uni Rani",
        "initials": "UR",
        "story": "Berdiri sejak 2021 dari dapur rumahan di kawasan Limau Manis...",
        "district": "Pauh",
        "address": "Jl. Limau Manis No. 18, Kec. Pauh, Kota Padang",
        "whatsappNumber": "6281200000001",
        "logoUrl": null,
        "isActive": true,
        "productCount": 2,
        "createdAt": "2026-12-07T01:00:00.000Z",
        "updatedAt": "2026-12-07T01:00:00.000Z"
      }
    ],
    "meta": {
      "page": 1,
      "limit": 20,
      "total": 1,
      "totalPages": 1
    }
  }
  ```
- **Error Responses:** `400 VALIDATION_ERROR`, `401 UNAUTHORIZED`, `403 FORBIDDEN`.
- **Database Entities:** `umkm`, `products` (agregasi `productCount`).
- **Business Logic:** Urut stabil `u.created_at DESC, u.id ASC`.
- **Flutter Mapping:** Tidak dikonsumsi Flutter Customer (untuk Web Admin / Postman).

---

### 16.2 `POST /api/v1/admin/umkm`

- **Deskripsi:** Membuat profil UMKM mitra baru oleh `ADMIN` (wajib dibuat sebelum menambahkan produk terkait).
- **Role / Auth:** Authenticated — **`ADMIN` only**.
- **Headers:** `Authorization: Bearer <admin_token>`, `Content-Type: application/json`.
- **Request Schema (Whitelist Strict — field tak dikenal ditolak `400`):**
  ```json
  {
    "name": "Dapur Uni Rani",
    "initials": "UR",
    "story": "Berdiri sejak 2021 dari dapur rumahan di kawasan Limau Manis, Dapur Uni Rani memanggang brownies cokelat dan bolu pisang raja segar setiap pagi.",
    "district": "Pauh",
    "address": "Jl. Limau Manis No. 18, Kec. Pauh, Kota Padang",
    "whatsappNumber": "6281200000001",
    "logoUrl": null,
    "isActive": true
  }
  ```
- **Validation Rules (Zod `.strict()`):**
  - `name`: string, trimmed, `2..150` karakter (wajib).
  - `initials`: string opsional/nullable, trimmed, `1..4` karakter (huruf kapital).
  - `story`: string, trimmed, `1..2000` karakter (wajib).
  - `district`: enum ketat 11 kecamatan baku Kota Padang tanpa prefiks `Kec.` (wajib).
  - `address`: string, trimmed, `5..500` karakter (wajib).
  - `whatsappNumber`: string wajib memenuhi `^62[0-9]{8,13}$` (10–15 digit, tanpa `+`, spasi, atau tanda baca).
  - `logoUrl`: nullable/opsional URL `http://` atau `https://`, maks. `1000` karakter (menolak `data:` / Base64).
  - `isActive`: boolean opsional, default `true`.
  - Field terproteksi (`id`, `createdAt`, `updatedAt`) ditolak.
- **Successful Response (`201 Created`):**
  ```json
  {
    "success": true,
    "data": {
      "id": "11111111-1111-4111-8111-111111111111",
      "name": "Dapur Uni Rani",
      "initials": "UR",
      "story": "Berdiri sejak 2021 dari dapur rumahan di kawasan Limau Manis, Dapur Uni Rani memanggang brownies cokelat dan bolu pisang raja segar setiap pagi.",
      "district": "Pauh",
      "address": "Jl. Limau Manis No. 18, Kec. Pauh, Kota Padang",
      "whatsappNumber": "6281200000001",
      "logoUrl": null,
      "isActive": true,
      "createdAt": "2026-12-18T11:10:00.000Z",
      "updatedAt": "2026-12-18T11:10:00.000Z"
    }
  }
  ```
- **Error Responses:** `400 VALIDATION_ERROR`, `401 UNAUTHORIZED`, `403 FORBIDDEN`.
- **Database Entities:** `umkm`.

---

### 16.3 `GET /api/v1/admin/umkm/:id`

- **Deskripsi:** Mengambil detail lengkap satu UMKM oleh `ADMIN` (baik aktif maupun nonaktif).
- **Role / Auth:** Authenticated — **`ADMIN` only**.
- **Headers:** `Authorization: Bearer <admin_token>`.
- **Path Params:** `id` (UUID UMKM).
- **Successful Response (`200 OK`):** Struktur objek UMKM lengkap sama seperti `201 Created` ditambah `productCount` dan `activeProductCount`.
- **Error Responses:** `400 INVALID_UUID`, `401 UNAUTHORIZED`, `403 FORBIDDEN`, `404 NOT_FOUND`.
- **Database Entities:** `umkm`, `products`.

---

### 16.4 `PATCH /api/v1/admin/umkm/:id`

- **Deskripsi:** Memperbarui sebagian atribut profil UMKM, menonaktifkan UMKM (`isActive: false`), atau mengaktifkan kembali (`isActive: true`).
- **Role / Auth:** Authenticated — **`ADMIN` only**.
- **Headers:** `Authorization: Bearer <admin_token>`, `Content-Type: application/json`.
- **Path Params:** `id` (UUID UMKM).
- **Request Schema (Whitelist Parsial — minimal 1 field wajib dikirim; field tak dikenal / terproteksi ditolak `400`):**
  - Field yang diizinkan: `name`, `initials`, `story`, `district`, `address`, `whatsappNumber`, `logoUrl`, `isActive`.
  - Contoh penonaktifan: `{ "isActive": false }`.
  - Contoh edit kontak: `{ "whatsappNumber": "6281200000009" }`.
- **Successful Response (`200 OK`):** Mengembalikan objek UMKM terbaru dengan `updatedAt` terbarukan.
- **Error Responses:** `400 INVALID_UUID` / `400 VALIDATION_ERROR` (termasuk body kosong `{}` atau field non-whitelist seperti `id`/`createdAt`), `401 UNAUTHORIZED`, `403 FORBIDDEN`, `404 NOT_FOUND`.
- **Database Entities:** `umkm`.
- **Business Logic Deaktivasi & Reaktivasi:**
  - Saat `isActive` diubah menjadi `false`: seluruh produk milik UMKM tersebut langsung tersembunyi dari katalog konsumen dan ditolak pada `POST /cart/validate` (`409 MERCHANT_UNAVAILABLE`) tanpa mengubah flag `products.is_active` masing-masing produk.
  - Saat `isActive` diaktifkan kembali menjadi `true`: hanya produk yang memang berstatus `products.is_active = TRUE` (dan kategorinya aktif) yang otomatis kembali tampil ke konsumen; produk yang sebelumnya dinonaktifkan secara individual tetap nonaktif.

---

## 17. Admin Product Management Contract

### 17.1 `GET /api/v1/admin/products`

- **Deskripsi:** Mengambil seluruh daftar produk (termasuk produk/UMKM nonaktif) untuk manajemen admin dengan filter gabungan dan paginasi.
- **Role / Auth:** Authenticated — **`ADMIN` only**.
- **Headers:** `Authorization: Bearer <admin_token>`.
- **Query Params:**
  - `search`: string opsional (trimmed, maks. `100` karakter; `ILIKE` pada `products.name` atau `umkm.name`).
  - `umkmId`: UUID opsional.
  - `categoryId`: UUID opsional.
  - `district`: string opsional (11 kecamatan baku Kota Padang).
  - `availabilityStatus`: opsional (`READY_STOCK` | `LIMITED_STOCK` | `PRE_ORDER` | `OUT_OF_STOCK`).
  - `isActive`: boolean string opsional (`"true"` | `"false"`).
  - `page`: integer `>= 1`, default `1`.
  - `limit`: integer `1..100`, default `20`.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": [
      {
        "id": "33333333-3333-4333-8333-333333333331",
        "name": "Brownies Cokelat Panggang",
        "description": "Brownies panggang cokelat pekat ukuran 20×10 cm...",
        "price": 45000,
        "unit": "kotak",
        "imageUrl": null,
        "availabilityStatus": "READY_STOCK",
        "availabilityUpdatedAt": "2026-12-07T01:00:00.000Z",
        "isActive": true,
        "category": {
          "id": "22222222-2222-4222-8222-222222222222",
          "name": "Kue & Roti",
          "isActive": true
        },
        "merchant": {
          "id": "11111111-1111-4111-8111-111111111111",
          "name": "Dapur Uni Rani",
          "district": "Pauh",
          "isActive": true
        },
        "createdAt": "2026-12-07T01:00:00.000Z",
        "updatedAt": "2026-12-07T01:00:00.000Z"
      }
    ],
    "meta": {
      "page": 1,
      "limit": 20,
      "total": 1,
      "totalPages": 1
    }
  }
  ```
- **Error Responses:** `400 VALIDATION_ERROR`, `401 UNAUTHORIZED`, `403 FORBIDDEN`.
- **Database Entities:** `products`, `umkm`, `categories`.

---

### 17.2 `POST /api/v1/admin/products`

- **Deskripsi:** Menambahkan produk baru milik UMKM yang sudah ada dan aktif.
- **Role / Auth:** Authenticated — **`ADMIN` only**.
- **Headers:** `Authorization: Bearer <admin_token>`, `Content-Type: application/json`.
- **Request Schema (Zod `.strict()`):**
  ```json
  {
    "umkmId": "11111111-1111-4111-8111-111111111111",
    "categoryId": "22222222-2222-4222-8222-222222222222",
    "name": "Brownies Cokelat Panggang",
    "description": "Brownies panggang cokelat pekat ukuran 20×10 cm dengan taburan almond panggang dan choco chips.",
    "price": 45000,
    "unit": "kotak",
    "imageUrl": null,
    "availabilityStatus": "READY_STOCK",
    "isActive": true
  }
  ```
- **Validation Rules (Zod `.strict()`):**
  - `umkmId`: UUID valid (wajib).
  - `categoryId`: UUID valid (wajib).
  - `name`: string, trimmed, `2..160` karakter (wajib).
  - `description`: string, trimmed, `1..2000` karakter (wajib).
  - `price`: integer `1..100000000` (wajib, tanpa desimal).
  - `unit`: string opsional, trimmed, `1..30` karakter, default `"pcs"`.
  - `imageUrl`: nullable/opsional URL `http://` atau `https://`, maks. `1000` karakter (menolak Base64).
  - `availabilityStatus`: opsional (`READY_STOCK` | `LIMITED_STOCK` | `PRE_ORDER` | `OUT_OF_STOCK`), default `"READY_STOCK"`.
  - `isActive`: boolean opsional, default `true`.
  - Field terproteksi (`id`, `createdAt`, `updatedAt`, `availabilityUpdatedAt`) ditolak.
- **Successful Response (`201 Created`):** Mengembalikan objek produk lengkap dengan `category`, `merchant`, `availabilityUpdatedAt`, `createdAt`, `updatedAt`.
- **Error Responses:**
  - `400 VALIDATION_ERROR`: input tidak memenuhi schema atau field tidak dikenal.
  - `401 UNAUTHORIZED` / `403 FORBIDDEN`.
  - `404 NOT_FOUND`: `umkmId` atau `categoryId` tidak ditemukan di database.
  - `422 INACTIVE_REFERENCE`: `umkmId` atau `categoryId` ditemukan tetapi berstatus `is_active = FALSE` (produk baru tidak boleh ditautkan ke UMKM/kategori nonaktif).
- **Database Entities:** `umkm`, `categories`, `products`.

---

### 17.3 `GET /api/v1/admin/products/:id`

- **Deskripsi:** Mengambil detail lengkap satu produk (aktif maupun nonaktif) untuk keperluan edit admin.
- **Role / Auth:** Authenticated — **`ADMIN` only**.
- **Headers:** `Authorization: Bearer <admin_token>`.
- **Path Params:** `id` (UUID produk).
- **Successful Response (`200 OK`):** Struktur objek produk admin lengkap (sama seperti item `GET /admin/products`).
- **Error Responses:** `400 INVALID_UUID`, `401 UNAUTHORIZED`, `403 FORBIDDEN`, `404 NOT_FOUND`.
- **Database Entities:** `products`, `umkm`, `categories`.

---

### 17.4 `PATCH /api/v1/admin/products/:id`

- **Deskripsi:** Memperbarui sebagian data produk, menonaktifkan/mengaktifkan produk (`isActive`), serta memperbarui atau mengonfirmasi ulang status ketersediaan (`availabilityStatus` / `confirmAvailability`).
- **Role / Auth:** Authenticated — **`ADMIN` only**.
- **Headers:** `Authorization: Bearer <admin_token>`, `Content-Type: application/json`.
- **Path Params:** `id` (UUID produk).
- **Request Schema (Whitelist Parsial — Zod `.strict()`, minimal 1 field):**
  - Field yang diizinkan: `categoryId`, `name`, `description`, `price`, `unit`, `imageUrl`, `availabilityStatus`, `confirmAvailability` (`boolean`, opsional), `isActive`.
  - Field terproteksi yang **ditolak (`400`)**: `id`, `umkmId` *(produk tidak dipindahkan kepemilikan UMKM-nya secara diam-diam)*, `createdAt`, `updatedAt`, `availabilityUpdatedAt` *(timestamp selalu ditetapkan oleh server)*.
  - Contoh edit deskripsi saja (tidak mengubah `availabilityUpdatedAt`):
    ```json
    {
      "description": "Brownies panggang cokelat pekat ukuran 20×10 cm dengan taburan almond panggang."
    }
    ```
  - Contoh pembaruan/konfirmasi ketersediaan (memperbarui `availabilityUpdatedAt = NOW()`):
    ```json
    {
      "availabilityStatus": "LIMITED_STOCK"
    }
    ```
    atau konfirmasi ulang status yang sama tanpa mengubah nilainya:
    ```json
    {
      "availabilityStatus": "READY_STOCK",
      "confirmAvailability": true
    }
    ```
- **Aturan Pembaruan `availabilityUpdatedAt`:**
  - Jika `availabilityStatus` dikirim dengan nilai berbeda dari nilai DB saat ini **ATAU** `confirmAvailability === true`, server mengeksekusi `availability_updated_at = NOW()`.
  - Jika admin hanya mengubah `name`, `description`, `price`, `unit`, `imageUrl`, `categoryId`, atau `isActive` tanpa menyentuh availability, **`availability_updated_at` WAJIB tetap tidak berubah**.
- **Aturan Reaktivasi & Referensi:**
  - Jika `categoryId` baru tidak ditemukan → `404 NOT_FOUND`; jika `categoryId` baru nonaktif → `422 INACTIVE_REFERENCE`.
  - Jika `isActive` diubah menjadi `true` sementara UMKM atau kategori produk tersebut sedang nonaktif → `422 INACTIVE_REFERENCE` (`"Aktifkan UMKM dan kategori terkait terlebih dahulu sebelum mengaktifkan produk."`).
- **Successful Response (`200 OK`):** Mengembalikan objek produk admin terbaru.
- **Error Responses:** `400 INVALID_UUID` / `400 VALIDATION_ERROR`, `401 UNAUTHORIZED`, `403 FORBIDDEN`, `404 NOT_FOUND`, `422 INACTIVE_REFERENCE`.
- **Database Entities:** `products`, `umkm`, `categories`.

### 17.5 Catatan Opsional: Manajemen Kategori Admin
Kategori pada MVP awal dikelola melalui seed data. Jika kelak ditambahkan endpoint opsional `POST /api/v1/admin/categories` dan `PATCH /api/v1/admin/categories/:id`, maka penonaktifan kategori (`isActive: false`) yang masih dirujuk oleh minimal 1 produk aktif wajib mengembalikan **`409 CATEGORY_IN_USE`**.

---

## 18. Health and Readiness Contract

### 18.1 `GET /api/v1/health`

- **Deskripsi:** Pemeriksaan *liveness* untuk memastikan proses aplikasi Express aktif dan mampu merespons HTTP. Tidak mengakses database.
- **Role / Auth:** Publik.
- **Headers / Params:** Tidak ada.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": {
      "status": "ok",
      "service": "lokalkita-api",
      "timestamp": "2026-12-18T11:15:00.000Z"
    }
  }
  ```
- **Keamanan:** Tidak mencantumkan hostname database, versi Node/Express detail, environment variables, atau info infrastruktur internal.

---

### 18.2 `GET /api/v1/ready`

- **Deskripsi:** Pemeriksaan *readiness* untuk memverifikasi bahwa proses Express siap melayani lalu lintas dan koneksi PostgreSQL berfungsi (`SELECT 1` dengan timeout singkat, mis. 2–3 detik).
- **Role / Auth:** Publik.
- **Headers / Params:** Tidak ada.
- **Successful Response (`200 OK`):**
  ```json
  {
    "success": true,
    "data": {
      "status": "ready",
      "dependencies": {
        "database": "up"
      },
      "timestamp": "2026-12-18T11:15:00.000Z"
    }
  }
  ```
- **Error Response (`503 Service Unavailable`):**
  ```json
  {
    "success": false,
    "error": {
      "code": "SERVICE_UNAVAILABLE",
      "message": "Layanan sementara tidak siap menerima permintaan.",
      "details": []
    }
  }
  ```
- **Keamanan:** Detail kegagalan koneksi DB hanya dicatat secara aman di log server (tanpa password/connection string), tidak pernah dikirim ke respons HTTP.

---

## 19. Database-to-JSON-to-Flutter Field Mapping

| PostgreSQL (`snake_case`) | JSON API (`camelCase`) | Flutter Dart Field | Tipe & Transformasi |
|---|---|---|---|
| `users.id` | `user.id` | `AuthUser.id` *(Phase 7)* | `UUID` → `String` |
| `users.full_name` | `user.fullName` | `AuthUser.fullName` *(Phase 7)* | `String` |
| `users.email` | `user.email` | `DemoSession.email` → `AuthUser.email` | `String` (lowercase trimmed) |
| `users.password_hash` | *(Dilarang di JSON)* | *(Tidak ada di Flutter)* | Server-only (`bcrypt`) |
| `users.role` | `user.role` | `AuthUser.role` *(Phase 7)* | `'CUSTOMER'` \| `'ADMIN'` |
| `users.created_at` | `user.createdAt` | `AuthUser.createdAt` *(opsional)* | `TIMESTAMPTZ` → ISO-8601 UTC → `DateTime` |
| `umkm.id` | `id` / `merchant.id` | `MerchantContact.id` / `Product.merchantId` | `UUID` → `String` |
| `umkm.name` | `name` / `merchant.name` | `MerchantContact.name` / `Product.merchantName` | `String` |
| `umkm.initials` | `initials` / `merchant.initials` | `MerchantContact.initials` / `Product.merchantInitials` | `String` (derived bila `NULL`) |
| `umkm.story` | `story` | `MerchantContact.story` | `String` |
| `umkm.district` | `district` / `merchant.district` | `MerchantContact.district` / `Product.district` | Polos tanpa `Kec.` (UI tambah `Kec. `) |
| `umkm.address` | `address` | `MerchantContact.address` | `String` |
| `umkm.whatsapp_number` | `whatsappNumber` | `MerchantContact.whatsappNumber` | Digit E.164 `^62[0-9]{8,13}$` |
| `umkm.logo_url` | `logoUrl` | `MerchantContact.logoUrl` *(Phase 7)* | `String?` (nullable URL) |
| `categories.id` | `id` / `category.id` | `CategoryItem.id` / `Product.categoryId` *(Phase 7)* | `UUID` → `String` |
| `categories.name` | `name` / `category.name` | `Product.category` | `String` |
| `products.id` | `id` / `items[].productId` | `Product.id` | `UUID` → `String` |
| `products.name` | `name` | `Product.name` | `String` |
| `products.description` | `description` | `Product.description` | `String` |
| `products.price` | `price` / `unitPrice` | `Product.price` | `INTEGER` → JSON integer → Dart `int` |
| `products.unit` | `unit` | `Product.unit` *(Phase 7)* | `String` (default `'pcs'`) |
| `products.image_url` | `imageUrl` | `Product.imageUrl` *(Phase 7)* | `String?` (`imageAsset` tetap utk Demo Mode) |
| `products.availability_status` | `availabilityStatus` | `Product.stockStatus` | `READY_STOCK`→`available`, `LIMITED_STOCK`→`limited`, `PRE_ORDER`→`preOrder`, `OUT_OF_STOCK`→`outOfStock` |
| `products.availability_updated_at` | `availabilityUpdatedAt` | `Product.updatedAt` / `availabilityUpdatedAt` | `TIMESTAMPTZ` → ISO-8601 UTC → WIB di UI |

---

## 20. Input Validation Rules

Seluruh input (body, path params, query params) divalidasi di Express menggunakan schema **Zod** dengan mode `.strict()` pada body `POST`/`PATCH` untuk mencegah *mass assignment*:

1. **Request Body Size Limit:** `express.json({ limit: '100kb' })` (menolak payload besar/DoS).
2. **UUID Params & Foreign Keys:** Regex UUID standar RFC 4122 (`z.string().uuid()`).
3. **String Sanitization:** `trim()` diterapkan pada nama, email, search, district, address, story, unit; menolak string kosong/hanya spasi pada field wajib.
4. **Email:** `trim().toLowerCase()`, format email valid, maks. `255` karakter.
5. **Password:** Register minimal `8` karakter dan **maksimal `72` byte UTF-8** (`Buffer.byteLength(pwd, 'utf8') <= 72`); Login minimal `1` karakter dan maks. `72` byte UTF-8.
6. **District:** Whitelist ketat 11 kecamatan resmi Kota Padang tanpa prefiks `Kec.`: `Bungus Teluk Kabung`, `Koto Tangah`, `Kuranji`, `Lubuk Begalung`, `Lubuk Kilangan`, `Nanggalo`, `Padang Barat`, `Padang Selatan`, `Padang Timur`, `Padang Utara`, `Pauh`.
7. **WhatsApp Number (Kanonik E.164):** Hanya digit `^62[0-9]{8,13}$` (10–15 digit total); menolak spasi, tanda `+`, tanda hubung, huruf, atau panjang > 15 digit.
8. **URL Gambar/Logo:** Nullable; bila diisi wajib `http://` atau `https://`, maks. `1000` karakter, menolak `javascript:` dan `data:` (Base64).
9. **Harga & Kuantitas:** Harga integer `1..100000000` Rupiah; kuantitas keranjang integer `1..99`; jumlah item unik per `/cart/validate` `1..50` tanpa duplikat `productId`.
10. **Pencarian (`search`) & Wildcard SQL:** Maks. `100` karakter setelah `trim()`; karakter `\`, `%`, `_` di-escape (`value.replace(/[\\%_]/g, '\\$&')`) sebelum disisipkan ke parameter `$n` pada `ILIKE $n ESCAPE '\'`.
11. **Paginasi:** `page` integer `>= 1` (default `1`), `limit` integer `1..100` (default `20`).

---

## 21. Security Requirements

| Area | Kontrol Wajib |
|---|---|
| **Bearer JWT Authentication** | Verifikasi signature (`HS256` eksplisit via `algorithms: ['HS256']`), `exp`, dan klaim `sub` pada setiap endpoint non-publik. |
| **Account Activity Check** | Middleware autentikasi mengecek `users.is_active` & `users.role` di DB sehingga akun nonaktif langsung ditolak (`401 ACCOUNT_INACTIVE`) walau JWT belum kedaluwarsa. |
| **RBAC Enforcement** | Middleware `requireRole('ADMIN')` untuk `/admin/*` dan `requireRole('CUSTOMER')` untuk `/cart/validate`. UUID tidak pernah dianggap sebagai kontrol akses. |
| **Password Hashing** | `bcrypt` (cost factor 10–12) dengan penolakan sandi > 72 byte UTF-8; `password_hash` tidak pernah masuk respons JSON maupun log. |
| **SQL Injection Prevention** | 100% query `pg` memakai *parameterized statements* (`$1, $2, ...`); dilarang menyambung input klien ke string SQL. |
| **Input & Body Hardening** | Zod `.strict()` pada seluruh payload + batas body `100kb` + penolakan field terproteksi (`id`, `role`, timestamps). |
| **Rate Limiting** | Rate limit ketat pada `POST /auth/login` dan `POST /auth/register` (mis. maks. 10–15 req / 15 menit per IP), serta rate limit umum pada `/api/v1/*` (mengembalikan `429 RATE_LIMITED`). |
| **HTTP Headers & CORS** | `helmet()` aktif; CORS dibatasi secara eksplisit pada origin Web yang diizinkan (`CORS_ORIGINS` env var). **CORS bukan pengganti autentikasi/otorisasi.** |
| **Transport Security** | Wajib HTTPS pada lingkungan staging/produksi (tidak menurunkan keamanan release Android dengan `usesCleartextTraffic=true`). |
| **Safe Error Handling** | Global error handler memetakan error DB/runtime ke `INTERNAL_ERROR` (`500`) tanpa stack trace, kode SQL mentah, atau nama tabel/kolom internal. |
| **Secrets & Env Hygiene** | Seluruh secret (`DATABASE_URL`, `JWT_SECRET`, dll.) hanya di `.env` server (gitignored); tidak pernah dimasukkan ke Flutter, Web, APK, Git, atau log. |
| **Database Least Privilege & Supabase Isolation** | Pemisahan kredensial migration vs runtime app role; Supabase Data API diblokir/dibatasi dari tabel inti; tidak ada Supabase service-role key di klien dan tidak ada koneksi langsung Flutter → DB. |
| **Sensitive Logging Restrictions** | Dilarang mencatat header `Authorization`, password, JWT, `password_hash`, atau connection string di log aplikasi. |

---

## 22. API Test Cases and Acceptance Criteria

Skenario wajib untuk automated integration tests (**Node Test Runner + Supertest**) dan verifikasi **Postman** sebelum implementasi backend dinyatakan siap:

| ID | Endpoint / Modul | Skenario Uji | Expected HTTP | Expected `error.code` / Hasil |
|---|---|---|---:|---|
| T01 | `GET /health` & `/ready` | Server aktif & DB terhubung | `200` | `status: "ok"` / `database: "up"` tanpa secret |
| T02 | `GET /ready` | Simulasi DB tidak dapat dijangkau | `503` | `SERVICE_UNAVAILABLE` tanpa bocoran host/stack |
| T03 | `POST /auth/register` | Registrasi konsumen valid | `201` | `role: "CUSTOMER"`, tanpa `passwordHash`, tanpa `accessToken` |
| T04 | `POST /auth/register` | Field wajib hilang / email invalid / sandi < 8 / > 72 byte | `400` | `VALIDATION_ERROR` dengan `details[]` per field |
| T05 | `POST /auth/register` | Email duplikat (termasuk beda huruf kapital) | `409` | `EMAIL_ALREADY_EXISTS` |
| T06 | `POST /auth/register` | Payload menyertakan `"role": "ADMIN"` | `403` | `ROLE_ASSIGNMENT_FORBIDDEN` |
| T07 | `POST /auth/login` | Login valid (`CUSTOMER` & `ADMIN`) | `200` | `accessToken`, `expiresIn`, `user` tanpa `passwordHash` |
| T08 | `POST /auth/login` | Email salah atau kata sandi salah | `401` | `INVALID_CREDENTIALS` (pesan seragam) |
| T09 | `POST /auth/login` & `/auth/me` | Akun berstatus `is_active = FALSE` | `401` | `ACCOUNT_INACTIVE` |
| T10 | Protected routes | Token hilang / rusak / signature salah / expired | `401` | `UNAUTHORIZED` atau `TOKEN_EXPIRED` |
| T11 | `/admin/*` | `CUSTOMER` mencoba mengakses endpoint admin | `403` | `FORBIDDEN` |
| T12 | `POST /cart/validate` | `ADMIN` mencoba mengakses validasi keranjang | `403` | `FORBIDDEN` |
| T13 | `GET /home` | Beranda dengan data aktif & kondisi DB kosong | `200` | Data deterministik; `featuredMerchant: null` & `featuredProducts: []` saat kosong |
| T14 | `GET /products` | Gabungan `search` (case-insensitive + spasi), `district`, `categoryId` | `200` | Hanya produk aktif + UMKM aktif + kategori aktif; keempat status tampil |
| T15 | `GET /products` | Pencarian tanpa hasil cocok | `200` | `data: []`, `meta.total: 0`, `meta.totalPages: 0` (bukan `404`) |
| T16 | `GET /products` | Paginasi invalid (`page=0`, `limit=101`) atau `categoryId` bukan UUID | `400` | `VALIDATION_ERROR` |
| T17 | `GET /products/:id` | UUID invalid vs tidak ada vs produk/UMKM/kategori nonaktif | `400` / `404` | `INVALID_UUID` (`400`) / `NOT_FOUND` (`404`) |
| T18 | `GET /umkm/:id` & `/products` | UMKM aktif vs UMKM nonaktif | `200` / `404` | UMKM nonaktif & produknya tidak terekspos (`404 NOT_FOUND`) |
| T19 | `POST /cart/validate` | Multi-item valid (2 Brownies `45000` + 1 Bolu `35000`) | `200` | `merchantSubtotal: 125000`, `unit: "kotak"`, `whatsappNumber` valid |
| T20 | `POST /cart/validate` | Keranjang kosong / quantity `0` atau `100` / duplikat `productId` / > 50 item | `400` | `EMPTY_CART` / `INVALID_QUANTITY` / `DUPLICATE_PRODUCT` / `VALIDATION_ERROR` |
| T21 | `POST /cart/validate` | Produk `OUT_OF_STOCK` / nonaktif / kategori nonaktif / UMKM nonaktif | `409` | `PRODUCT_UNAVAILABLE` atau `MERCHANT_UNAVAILABLE` (tanpa payload order) |
| T22 | `POST /cart/validate` | Item milik UMKM berbeda dari `merchantId` | `409` | `PRODUCT_MERCHANT_MISMATCH` |
| T23 | `POST /cart/validate` | Harga DB berubah vs `displayedUnitPrice` | `409` | `PRICE_CHANGED` memuat harga lama, harga baru, dan `updatedSummary.merchantSubtotal` |
| T24 | `POST /admin/umkm` & `PATCH` | Buat UMKM, validasi WA > 15 digit ditolak (`400`), nonaktifkan UMKM menyembunyikan produknya | `201` / `400` / `200` | Produk hilang di `GET /products` dan ditolak di `/cart/validate` |
| T25 | `POST /admin/products` & `PATCH` | Tautkan ke UMKM/kategori nonaktif ditolak (`422`); edit deskripsi tidak ubah `availabilityUpdatedAt`; ubah/konfirmasi status memperbarui `availabilityUpdatedAt` | `422` / `200` | Timestamp terpisah terverifikasi |

---

## 23. Flutter Integration Impact *(Dijadwalkan pada Phase 7 — Belum Dimodifikasi Sekarang)*

Seluruh 7 layar UI, tema, navigasi, komponen bersama, konfigurasi Gradle/Android, dan 28 widget test Demo Mode akan dipertahankan. Pemetaan dampak integrasi pada **Phase 7**:

### 23.1 Pemetaan Endpoint ke File Flutter Existing

| File Flutter Existing | Endpoint yang Dikonsumsi (Online Mode) | Perubahan Terencana di Phase 7 |
|---|---|---|
| `lib/features/auth/presentation/register_screen.dart` | `POST /api/v1/auth/register` | Ganti SnackBar lokal menjadi panggilan `AuthRepository.register`; loading state; pada `201` arahkan ke `AppRoutes.login` (tanpa auto-login). |
| `lib/features/auth/presentation/login_screen.dart` | `POST /api/v1/auth/login` | Panggil `AuthRepository.login`; simpan JWT ke secure storage; bersihkan `CartStore` saat berganti akun; **jangan fallback diam-diam ke Demo Mode** bila API gagal. |
| `lib/features/consumer/presentation/tabs/home_tab.dart` | `GET /api/v1/home` | Ganti hardcode kategori, `'Pauh'`, `'umkm-dapur-uni-rani'`, dan `SampleProducts` pada Online Mode dengan data `HomeRepository` (loading, error, retry, empty state). |
| `lib/features/consumer/presentation/tabs/catalog_tab.dart` | `GET /api/v1/products`, `GET /api/v1/categories`, `GET /api/v1/districts` | Query filter ke server (debounce pencarian, parameter `search`/`district`/`categoryId`/`page`/`limit`) sambil mempertahankan state filter & posisi gulir. |
| `lib/features/catalog/presentation/product_detail_screen.dart` | `GET /api/v1/products/:id` | Ambil detail async berdasarkan UUID produk; tampilkan `unit`, `imageUrl` (`Image.network` + fallback), 4 status (`preOrder`), dan format WIB dari ISO-8601 UTC. |
| `lib/features/catalog/presentation/merchant_profile_screen.dart` | `GET /api/v1/umkm/:id`, `GET /api/v1/umkm/:id/products` | Ambil profil UMKM + `logoUrl` (fallback inisial) + katalog UMKM async; tombol `Chat WhatsApp` memakai `whatsappNumber` dari profil. |
| `lib/features/cart/state/cart_store.dart` | *(Tetap lokal di memori)* | Pertahankan grouping per `merchantId`; tambahkan pembersihan otomatis saat logout / pergantian `user.id` untuk mencegah kebocoran keranjang antar akun; simpan harga terakhir dilihat untuk deteksi perubahan harga. |
| `lib/features/consumer/presentation/tabs/cart_tab.dart` | `POST /api/v1/cart/validate` | Sebelum membuka WhatsApp, panggil `CartValidationService`; tampilkan dialog konfirmasi saat `409 PRICE_CHANGED` (perbarui harga lokal lalu validasi ulang) atau peringatan saat `409 PRODUCT_UNAVAILABLE`/`MERCHANT_UNAVAILABLE`. |
| `lib/features/cart/services/whatsapp_order_launcher.dart` | *(Mengkonsumsi output tervalidasi `/cart/validate`)* | Tambahkan builder pesan berdasarkan **template kanonik Phase 0.5** (dengan `unit`, harga satuan, subtotal baris, dan subtotal UMKM) untuk Online Mode sambil menjaga kompatibilitas tes Demo Mode. |

### 23.2 Komponen Baru yang Diperlukan di Flutter pada Phase 7
- `lib/core/config/app_config.dart` — konfigurasi eksplisit `API_BASE_URL` dan `USE_DEMO_MODE` (`--dart-define`).
- `lib/core/network/api_client.dart` — HTTP client (`http` atau `dio`), timeout, injeksi Bearer JWT, parser amplop `success/data/meta/error`, penanganan `401` otomatis logout.
- `lib/core/storage/secure_token_storage.dart` — pembungkus `flutter_secure_storage` untuk token JWT & metadata user ID aktif.
- `lib/features/auth/data/auth_repository.dart`, `lib/features/catalog/data/catalog_repository.dart`, `lib/features/catalog/data/merchant_repository.dart`, dan `lib/features/cart/services/cart_validation_service.dart` (masing-masing punya implementasi `Demo` dan `Remote` terpisah).
- Penambahan `ProductStockStatus.preOrder` (`'Pre-order'`), `Product.unit`, `Product.imageUrl`, `MerchantContact.logoUrl`, serta helper format ISO-8601 UTC → WIB.

---

## 24. Proposed Postman Collection Structure *(Blueprint — Belum Dibuat File Eksekusi)*

Struktur koleksi `LokalKita API v1` (disimpan nanti di `lokalkita-backend/postman/`):

```text
LokalKita API v1 (Collection)
├── Environment Variables (Template tanpa secret nyata):
│   baseUrl, customerEmail, customerPassword, adminEmail, adminPassword,
│   customerToken, adminToken, umkmId, categoryId, productId, outOfStockProductId
├── 01. Health & Readiness
│   ├── GET  Health Check (/api/v1/health)
│   └── GET  Readiness Check (/api/v1/ready)
├── 02. Authentication
│   ├── POST Register Customer (201)
│   ├── POST Register Duplicate Email (409)
│   ├── POST Register Role Escalation Attempt (403)
│   ├── POST Login Customer (200 -> set customerToken)
│   ├── POST Login Admin (200 -> set adminToken)
│   ├── POST Login Invalid Password (401)
│   └── GET  Current User Profile (/api/v1/auth/me)
├── 03. Discovery & Homepage (Customer Token)
│   ├── GET  Homepage (/api/v1/home)
│   ├── GET  Categories (/api/v1/categories)
│   ├── GET  Districts (/api/v1/districts)
│   ├── GET  Products List + Combined Search & Filter (/api/v1/products)
│   ├── GET  Products Empty Search Result (200 empty array)
│   └── GET  Product Detail (/api/v1/products/:id)
├── 04. UMKM Profile (Customer Token)
│   ├── GET  UMKM Directory (/api/v1/umkm)
│   ├── GET  UMKM Detail (/api/v1/umkm/:id)
│   └── GET  UMKM Products (/api/v1/umkm/:id/products)
├── 05. Cart Validation (Customer Token)
│   ├── POST Validate Multi-Item Cart (200 -> Rp125.000)
│   ├── POST Validate Price Changed (409 PRICE_CHANGED)
│   ├── POST Validate Out of Stock Product (409 PRODUCT_UNAVAILABLE)
│   ├── POST Validate Cross-Merchant Mismatch (409 PRODUCT_MERCHANT_MISMATCH)
│   └── POST Validate Forbidden for Admin (403 FORBIDDEN)
└── 06. Admin Management (Admin Token & Negative RBAC)
    ├── GET   Admin List UMKM (include inactive)
    ├── POST  Admin Create UMKM (201)
    ├── GET   Admin Get UMKM Detail
    ├── PATCH Admin Update / Deactivate / Reactivate UMKM
    ├── GET   Admin List Products
    ├── POST  Admin Create Product (201)
    ├── GET   Admin Get Product Detail
    ├── PATCH Admin Edit Product Description (availabilityUpdatedAt unchanged)
    ├── PATCH Admin Update/Confirm Product Availability (availabilityUpdatedAt updated)
    └── GET   Customer Accessing Admin Endpoint (403 FORBIDDEN)
```

---

## 25. Deferred Features (Di Luar Implementasi Tahap Awal)

1. **Server-Side Cart Persistence (`GET/POST/PATCH/DELETE /api/v1/cart`):** Ditunda sampai integrasi lokal + `/cart/validate` stabil; tabel `carts` dan `cart_items` belum dibuat.
2. **Refresh Token & Server-Side Token Revocation (`POST /api/v1/auth/logout`):** Tahap pertama memakai stateless JWT 24 jam + pemeriksaan `users.is_active`; pencabutan token aktif (mis. kolom `token_version` di `users` yang dibandingkan terhadap klaim JWT saat setiap request) dapat ditambahkan secara non-breaking pada iterasi keamanan lanjutan.
3. **Admin Category Management Endpoints (`POST/PATCH /api/v1/admin/categories`):** Kategori dikelola lewat seed data pada tahap awal; jika dibutuhkan nanti, terapkan `409 CATEGORY_IN_USE` saat menonaktifkan kategori yang masih dipakai produk aktif.
4. **Media Upload Endpoint (Supabase Storage):** Tahap awal menerima `imageUrl` / `logoUrl` persisten; endpoint upload multipart admin dapat ditambahkan terpisah kemudian.
5. **Web Customer & Web Admin UI (`lokalkita-web`):** Tetap target deliverable sesuai scope proyek dan akan mengonsumsi kontrak `/api/v1` yang persis sama.

---

## 26. Technical Decisions and Remaining Risks

### 26.1 Keputusan Teknis yang Dikunci di Phase 1B
1. Prefix `/api/v1`, JSON `camelCase`, amplop standar `success/data/meta/error`, dan 22 endpoint inti pada 6 modul.
2. JWT stateless `HS256` 24 jam (configurable) + cek `users.is_active` pada setiap request terproteksi; registrasi tidak auto-login dan menolak `role` klien.
3. Katalog publik dan `/cart/validate` mensyaratkan ketiganya aktif: `products.is_active`, `umkm.is_active`, dan `categories.is_active`.
4. `GET /api/v1/home` menyediakan *featured products, categories, featured merchant, featured district* secara deterministik tanpa tabel analitik.
5. Koreksi validasi WhatsApp E.164 menjadi maks. **15 digit total** (`^62[0-9]{8,13}$`).
6. Pembaruan/konfirmasi availability admin dikonsolidasikan melalui `PATCH /api/v1/admin/products/:id` (`availabilityStatus` & `confirmAvailability`), menjaga pemisahan `availability_updated_at` vs `updated_at`.
7. Integrasi Flutter terhadap REST API dijadwalkan pada **Phase 7**.

### 26.2 Risiko & Keputusan Terbuka yang Tersisa
1. **Verifikasi Migrasi Phase 2 terhadap Koreksi E.164:** Migrasi SQL `003_create_umkm_table.sql` pada Phase 2 wajib menggunakan `CHECK (whatsapp_number ~ '^62[0-9]{8,13}$')` (mengoreksi `^62[0-9]{8,15}$` pada `02_LokalKita_Database_Specification.md`).
2. **Kebijakan Normalisasi Input WhatsApp di Admin (`08...` vs wajib `62...`):** Pada implementasi Zod Phase 3/4, perlu dipastikan apakah endpoint admin hanya menerima format kanonik `62...` secara ketat (direkomendasikan agar eksplisit) atau menerima `08...` lalu menormalkan ke `62...` (tetap menolak spasi/tanda baca).
3. **Konfigurasi CORS & Hosting Produksi:** Origin Web final (localhost dev vs domain produksi) dan penyedia hosting Express (Railway/Render/lainnya) serta dukungan IPv4/IPv6 Supabase Pooler perlu diverifikasi saat Phase 2/Deployment.
4. **Penonaktifan Produk/UMKM Saat Konsumen Sedang Membuka Layar Detail:** Klien Flutter pada Phase 7 harus menangani `404`/`409` secara ramah dengan tombol kembali ke Katalog.
5. **File Untracked `lokalkita-backend/-daet`:** Masih belum dihapus sambil menunggu konfirmasi pemilik workspace.

---

## 27. Dependencies for Backend Implementation

Prasyarat sebelum memasuki **Phase 1C (Backend Master Prompt)** dan **Phase 2 (Backend & Database Bootstrap)**:
- [ ] Persetujuan pemilik proyek atas kontrak 22 endpoint, format amplop JSON `camelCase`, kode error, dan aturan validasi keranjang pada dokumen ini.
- [ ] Konfirmasi koreksi regex E.164 (`^62[0-9]{8,13}$`) untuk diterapkan langsung pada script migrasi PostgreSQL Phase 2.
- [ ] Kesiapan proyek Supabase PostgreSQL (dibuat oleh pemilik pada Phase 2; kredensial hanya disimpan di `lokalkita-backend/.env` lokal, tidak pernah di chat atau Git).
- [ ] Verifikasi versi kompatibel paket Node.js LTS (`express`, `pg`, `zod`, `bcrypt`, `jsonwebtoken`, `helmet`, `cors`, `express-rate-limit`, `dotenv`, `supertest`) pada saat inisialisasi `lokalkita-backend` di Phase 2.
