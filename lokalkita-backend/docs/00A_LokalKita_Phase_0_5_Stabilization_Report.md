# LokalKita — Phase 0.5 Stabilization & Technical Decisions Report

**Versi Dokumen:** 1.0  
**Tanggal:** 18 Desember 2026  
**Tahap:** Phase 0.5 — Project Stabilization & Technical Decisions  
**Referensi Terkait:**  
- [00_LokalKita_Existing_Flutter_Audit.md](00_LokalKita_Existing_Flutter_Audit.md) *(tidak ditimpa)*  
- [01_LokalKita_Backend_Knowledge_Base.md](01_LokalKita_Backend_Knowledge_Base.md) *(tidak ditimpa)*

---

## 1. Ringkasan Perubahan

Pada Phase 0.5 telah dilakukan stabilisasi proyek Flutter Android **LokalKita** dan persiapan keamanan sebelum masuk ke perancangan database dan kontrak API (Phase 1):

1. **Pelestarian Baseline Lokal (Task A):** Membuat backup lokal ringan terhadap source code Flutter pra-stabilisasi di `.local_backups/flutter-baseline-20261218/` tanpa menyalin cache/build berukuran besar, serta mempertahankan APK debug stabil yang sudah teruji di perangkat Android tanpa menimpanya.
2. **Sanitasi Privasi (Task B):** Mengganti nomor WhatsApp uji pribadi pada `sample_merchants.dart` dan ekspektasi terkait di `widget_test.dart` menjadi nomor placeholder dummy non-nyata (`6281200000001` dan `6281200000002`), tanpa mengubah business logic WhatsApp Order.
3. **Izin Jaringan Android (Task C):** Menambahkan `<uses-permission android:name="android.permission.INTERNET" />` pada `android/app/src/main/AndroidManifest.xml` dengan mempertahankan seluruh konfigurasi Gradle, Kotlin, Android SDK, dan workaround lintas drive (`GRADLE_USER_HOME=D:\.gradle`, `kotlin.incremental=false`).
4. **Kebersihan Git (Task D):** Memperbarui root `.gitignore` untuk melindungi cache Flutter/Android, `lokalkita-backend/node_modules/`, file `.env` & secret (sambil tetap mengizinkan `.env.example`), file kredensial/keystore, backup lokal, dan log sensitif. Memeriksa file `lokalkita-backend/-daet` tanpa menghapusnya secara sepihak.
5. **Verifikasi Otomatis (Task E):** Menjalankan `flutter analyze` dan `flutter test` secara aktual — keduanya lulus penuh tanpa kesalahan.
6. **Git Baseline & Tag (Task F):** Menginisialisasi satu root Git repository pada `D:\metroinstitutstudent\proyekandroidlokalkita`, membuat baseline commit bersih bebas data pribadi, dan menandai commit tersebut dengan tag lokal `mobile-demo-v1.0.0` (tanpa push ke remote).

Tidak ada kode backend, migrasi database, instalasi paket baru, redesign UI, atau perubahan pada model `Product`, `MerchantContact`, dan `CartStore` yang dilakukan pada tahap ini.

---

## 2. Keputusan Teknis Baseline (Technical Decisions)

Keputusan berikut ditetapkan sebagai acuan resmi mulai Phase 1 dan menandai pembaruan atas opsi terbuka pada dokumen audit/knowledge base sebelumnya:

### 2.1 Backend Stack & Arsitektur
- **Runtime & Framework:** Node.js LTS + Express.js (custom REST API).
- **Database Hosting:** PostgreSQL pada **Supabase** (hanya sebagai managed PostgreSQL dan optional image storage; Flutter tidak boleh mengakses PostgreSQL secara langsung).
- **Akses Database *(keputusan terbaru — menyelesaikan opsi terbuka KB §15)*:** Menggunakan **`pg` (`node-postgres`)** dengan *parameterized SQL queries*, *connection pooling*, dan *versioned SQL migrations* — **bukan Prisma** (kecuali terdapat persyaratan resmi mentor).
- **Keamanan & Validasi:** JWT authentication, `bcrypt` password hashing, Role-Based Access Control (`CUSTOMER` dan `ADMIN`, tanpa seller role), `Zod` untuk input validation, `Helmet`, `CORS`, rate limiting, dan konfigurasi berbasis environment variables.
- **Pengujian Backend:** Postman, Supertest, dan Node Test Runner.
- **Catatan Struktur Workspace *(pembaruan atas KB §12)*:** Proyek Flutter (`D:\metroinstitutstudent\proyekandroidlokalkita`) dan Backend (`D:\metroinstitutstudent\proyekandroidlokalkita\lokalkita-backend`) tetap berada dalam satu root workspace VS Code dan satu root Git repository dengan pemisahan logis.

### 2.2 Product Availability (4 Status Kanonik)
Backend dan API menggunakan 4 nilai kanonik berikut:

| API Canonical Value | Flutter Enum (Target Integrasi) | Label UI | Boleh Dipesan |
|---|---|---|---|
| `READY_STOCK` | `available` *(existing)* | `Tersedia` | Ya |
| `LIMITED_STOCK` | `limited` *(existing)* | `Stok Terbatas` | Ya |
| `PRE_ORDER` | `preOrder` *(ditambahkan pada fase integrasi, bukan Phase 0.5)* | `Pre-order` | Ya |
| `OUT_OF_STOCK` | `outOfStock` *(existing)* | `Habis` | Tidak |

*Pembaruan terhadap KB §6.3:* Label UI ditetapkan konsisten berbahasa Indonesia (`Tersedia`, `Stok Terbatas`, `Pre-order`, `Habis`), dengan mempertahankan enum Flutter existing dan menambahkan `preOrder` pada fase integrasi.

### 2.3 Product Unit (Satuan)
- *Keputusan terbaru (menyelesaikan item terbuka Audit §5 #2):* Tambahkan kolom/field `unit` bertipe `string` pada Database Specification dan API Contract (contoh: `kotak`, `bungkus`, `gelas`, `botol`, `pcs`; default `pcs`).
- Model `Product` di Flutter **tidak diubah** pada Phase 0.5 (diintegrasikan saat Phase 5).

### 2.4 Timestamp, Gambar, dan Kecamatan
- **Timestamp:** PostgreSQL `TIMESTAMPTZ` → API ISO-8601 UTC → Flutter `DateTime` saat integrasi → UI tampil format **WIB**.
- **Image Handling:** Pertahankan `imageAsset` untuk Demo Mode; Online Mode akan menggunakan `imageUrl` dan `logoUrl` dengan network image, loading state, dan fallback placeholder. Supabase Storage bersifat opsional untuk tahap awal.
- **District:** Simpan nama kecamatan polos tanpa prefiks `Kec.` (contoh: `Pauh`, `Padang Barat`, `Padang Utara`); prefiks `Kec.` hanya dipasang di lapisan presentasi.

### 2.5 Authentication & Authorization
- *Keputusan terbaru (menyelesaikan item terbuka Audit §8.2 #5):* Setelah registrasi berhasil, pengguna **diarahkan ke halaman Login** (**tidak auto-login**).
- Public registration selalu menetapkan role `CUSTOMER` di server; akun `ADMIN` dibuat secara internal; tidak ada seller role.
- Menggunakan JWT dengan masa berlaku (expiration) dan *secure token storage* di Flutter saat fase integrasi.

### 2.6 Cart Strategy (Tahap Integrasi Pertama)
- Pertahankan `CartStore` lokal di Flutter pada tahap integrasi pertama (persistensi keranjang server-side menjadi tahap lanjutan).
- Rancang endpoint validasi keranjang server-side (`POST /api/v1/cart/validate`) yang menerima ID UMKM, daftar `{ product_id, quantity, last_seen_price }` untuk satu kelompok UMKM.
- Server wajib memvalidasi: identitas customer (JWT), UMKM aktif, produk aktif, kepemilikan produk oleh UMKM yang dipilih, quantity positif dalam batas wajar, availability status (`OUT_OF_STOCK` ditolak), harga terbaru dari database, deteksi perubahan harga (minta konfirmasi customer bila berubah), kalkulasi ulang subtotal, dan nomor WhatsApp UMKM dari database.
- Harga dari client tidak pernah menjadi sumber kebenaran. Tidak dibuat tabel `orders` atau `payments`.

### 2.7 Template Kanonik Pesan WhatsApp
*Pembaruan terhadap kode Flutter demo dan KB §6.4 — ditetapkan satu template kanonik untuk fase integrasi:*

```text
Halo Kak, saya menemukan produk [Nama UMKM] melalui LokalKita dan ingin memesan:

1. [Nama Produk]
   [Jumlah] [Unit] × Rp[Harga Satuan] = Rp[Subtotal Item]

Perkiraan subtotal: Rp[Subtotal UMKM]

Mohon konfirmasi ketersediaan produk, harga akhir, dan informasi pembayarannya.

Terima kasih.
```

- Setiap UMKM tetap memiliki pesan dan nomor tujuan terpisah.
- Konsumen menekan tombol **Kirim** sendiri di aplikasi WhatsApp.
- Keranjang tidak otomatis dihapus setelah WhatsApp terbuka.
- Pada Phase 0.5, format draf pada Demo Mode Flutter existing **tidak diubah**.

---

## 3. File yang Dimodifikasi

| File | Jenis Perubahan | Ringkasan |
|---|---|---|
| `lib/features/catalog/data/sample_merchants.dart` | Sanitasi privasi & dokumentasi komentar | Mengganti 2 nomor uji pribadi menjadi nomor placeholder dummy (`6281200000001`, `6281200000002`) dan menambahkan catatan aturan privasi pengujian WhatsApp |
| `test/widget_test.dart` | Penyesuaian ekspektasi test | Menyelaraskan 4 assertion nomor/path `wa.me` dan tampilan `+62 812-0000-0001` dengan data placeholder hasil sanitasi |
| `android/app/src/main/AndroidManifest.xml` | Penambahan izin Android | Menambahkan `<uses-permission android:name="android.permission.INTERNET" />` |
| `.gitignore` | Kebersihan Git & keamanan | Menambahkan aturan ignore untuk `android/local.properties`, `.gradle/`, `android/app/build/`, `lokalkita-backend/node_modules/`, `.env` & variasi secret (dengan pengecualian `!.env.example`), file kredensial/keystore, `.local_backups/`, dan log |
| `lokalkita-backend/docs/00A_LokalKita_Phase_0_5_Stabilization_Report.md` | Dokumen baru | Laporan stabilisasi Phase 0.5 ini |

*File yang sengaja tidak diubah:* seluruh screen UI, model `Product`, `MerchantContact`, `CartStore`, `WhatsAppOrderLauncher`, `pubspec.yaml`, `pubspec.lock`, `android/app/build.gradle.kts`, `android/gradle.properties`, `00_LokalKita_Existing_Flutter_Audit.md`, `01_LokalKita_Backend_Knowledge_Base.md`, dan APK debug stabil.

---

## 4. Hasil Sanitasi Privasi (Tanpa Data Pribadi)

- **Pemindaian Awal (Pra-Sanitasi):** Terdeteksi 2 kecocokan nomor WhatsApp uji pribadi di `lib/features/catalog/data/sample_merchants.dart` dan 4 kecocokan di `test/widget_test.dart`. Tidak ditemukan kecocokan pada file lain maupun dokumen di `lokalkita-backend/docs/`.
- **Tindakan Sanitasi:** Seluruh kecocokan diganti menjadi nomor placeholder dummy berurutan (`6281200000001`, `6281200000002`, sejajar dengan `6281200000003`) yang bukan merupakan nomor pihak nyata.
- **Pemindaian Ulang (Pasca-Sanitasi & Staged Git Diff):**
  - Scan seluruh file proyek (di luar `.local_backups/`, `build/`, `.dart_tool/`, `.gradle/`, `node_modules/`, `.idea/`): **`0` kecocokan** (`TOTAL_PRIVATE_MATCHES=0`).
  - Scan `git diff --cached` sebelum baseline commit: **`0` kecocokan** (`STAGED_PRIVATE_HITS=0`).
- **Kebijakan Pengujian WhatsApp Perangkat Nyata:** Nomor dummy di kode **tidak boleh** dikirimi pesan WhatsApp sungguhan. Pengujian pembukaan WhatsApp pada perangkat fisik di kemudian hari hanya boleh memakai kontak uji yang telah memberikan izin eksplisit, dan cukup memverifikasi tampilan draf tanpa menekan tombol Kirim.

---

## 5. Verifikasi Izin Jaringan Android

- File: `android/app/src/main/AndroidManifest.xml`
- Perubahan terverifikasi: `<uses-permission android:name="android.permission.INTERNET" />` ditambahkan di dalam elemen `<manifest>` sebelum `<application>`.
- Manifest `<queries>` untuk `ACTION_VIEW` (`https`) dan `ACTION_PROCESS_TEXT` tetap utuh.
- Konfigurasi Gradle (`9.3.1`), AGP (`9.1.0`), Kotlin (`2.4.0`), `GRADLE_USER_HOME=D:\.gradle`, dan `kotlin.incremental=false` tidak diubah.

---

## 6. Konfigurasi Git & Status Baseline

| Item | Status Terverifikasi |
|---|---|
| Lokasi Repository | Satu root Git repository di `D:\metroinstitutstudent\proyekandroidlokalkita\.git` (tidak ada nested `.git` di `lokalkita-backend`) |
| Versi Git | `git version 2.53.0.windows.3` |
| Identitas Git Global | `user.name` dan `user.email` sudah terkonfigurasi sebelumnya di lingkungan lokal (tidak dikarang/diubah) |
| Branch Aktif | `master` |
| Baseline Commit | `2cea7ea` — `chore(baseline): stabilize LokalKita Flutter Mobile Demo (Phase 0.5)` (54 file) |
| Local Tag | `mobile-demo-v1.0.0` (annotated tag menunjuk ke `2cea7ea`) |
| Remote / Push | Tidak ada remote yang ditambahkan; tidak ada `git push`; tidak ada repository publik yang dibuat |
| Status File `lokalkita-backend/-daet` | Teridentifikasi sebagai file kosong `0 byte` (dibuat `2026-12-18 17:18:44`). **Tidak dihapus** dan **tidak di-stage** ke Git demi mencegah operasi destruktif sebelum konfirmasi pemilik workspace |
| Verifikasi File Ter-ignore | `build/`, `.dart_tool/`, `.local_backups/`, `.idea/`, `lokal_kita.iml`, `.flutter-plugins-dependencies`, `android/local.properties`, dan `android/.gradle/` seluruhnya terabaikan oleh `.gitignore` |

---

## 7. Hasil `flutter analyze`

- **Command:** `flutter analyze --no-pub`
- **Status:** **LULUS**
- **Output Aktual:** `Analyzing proyekandroidlokalkita... No issues found! (ran in 5.7s)` (exit code `0`)

---

## 8. Hasil `flutter test`

- **Command:** `flutter test --no-pub`
- **Status:** **LULUS**
- **Jumlah Test:** **28 lulus, 0 gagal** (`00:25 +28: All tests passed!`, exit code `0`)
- **Cakupan:** Seluruh 8 grup widget test (Daftar, Masuk & navigasi dua arah, Beranda & navigasi bawah, Pencarian & filter Katalog, Detail Produk & keranjang, Keranjang per UMKM & verifikasi format `wa.me` dengan nomor placeholder, Profil UMKM, dan Beranda lengkap) lulus tanpa ada test yang dihapus.

---

## 9. Status Backup & APK Stabil

| Artefak | Lokasi | Ukuran / Isi | Status Git |
|---|---|---|---|
| Backup Source Code Flutter (pra-Phase 0.5) | `.local_backups/flutter-baseline-20261218/` | 58 file, `305.93 KB` (`lib/`, `test/`, `android/` tanpa `.gradle`/`build`/`local.properties`, `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `.gitignore`, `.metadata`, `README.md`) | **Ter-ignore** oleh `.local_backups/` di `.gitignore` (tidak masuk Git) |
| APK Debug Stabil (teruji E2E di Xiaomi 17T) | `build/app/outputs/flutter-apk/app-debug.apk` | `190,601,327` byte (~`181.77 MB`), timestamp `2026-12-18 16:25:25` | **Ter-ignore** oleh `/build/` di `.gitignore`; **tidak ditimpa** selama Phase 0.5 |

> **Catatan privasi backup lokal:** Karena `.local_backups/flutter-baseline-20261218/` adalah snapshot pra-sanitasi, direktori ini bersifat lokal-privat saja dan dilarang dimasukkan ke Git atau dibagikan ke publik.

---

## 10. Risiko Tersisa (Remaining Risks)

1. **File kosong `lokalkita-backend/-daet` masih berada di working tree (untracked):** Belum dihapus karena perlu konfirmasi bahwa file 0-byte tersebut memang file tak disengaja.
2. **Belum ada backup eksternal / remote repository pribadi:** Repository Git saat ini hanya tersimpan secara lokal di drive `D:`. Disarankan menyiapkan remote repository **privat** ketika tim siap melakukan sinkronisasi.
3. **APK debug existing belum mencakup izin `INTERNET` di `main/AndroidManifest.xml`:** Disengaja agar tidak menimpa APK stabil yang sudah diuji. Pembangunan APK baru cukup dilakukan pada fase integrasi (Phase 5) setelah pengujian menyeluruh.
4. **Warning konversi line-ending (`LF -> CRLF`) di Windows Git:** Normal pada default Windows `core.autocrlf=true`; disarankan mempertimbangkan `.gitattributes` jika nanti bekerja lintas OS.
5. **Pengecualian `lokalkita-backend/**` pada `analysis_options.yaml`:** Dapat ditambahkan bila diperlukan saat folder backend mulai berisi file lain pada Phase 2.

---

## 11. Kesiapan Menuju Phase 1

**Status: SIAP MEMASUKI PHASE 1 (Database Specification & API Contract).**

- Seluruh keputusan teknis baseline telah dikunci.
- Privacy sanitization terverifikasi 0 kebocoran pada seluruh file sumber, dokumentasi, dan commit Git.
- Izin jaringan Android utama (`INTERNET`) sudah terpasang tanpa mengganggu stabilitas build lintas drive.
- `flutter analyze` (`0` isu) dan `flutter test` (`28/28` lulus) terverifikasi aktual.
- Root Git baseline (`2cea7ea`) dan tag lokal `mobile-demo-v1.0.0` sudah terbentuk bersih, dan backup source serta APK stabil tetap terjaga.
