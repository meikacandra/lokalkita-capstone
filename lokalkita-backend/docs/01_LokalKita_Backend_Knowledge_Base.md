# LokalKita — Backend Knowledge Base
**Versi 1.0 · Simplified MVP V1.0 · Discover Nearby, Support Local.**

Status: konteks kerja untuk audit dan perencanaan backend, bukan bukti implementasi.

## 1. Tujuan dan otoritas dokumen
Sumber konteks bagi developer/AI coding agent yang akan membangun backend LokalKita secara mandiri. Pertahankan Flutter yang telah berjalan. Audit kode aktual sebelum menetapkan spesifikasi database dan API Contract terpisah. Jangan langsung membangun semua kode.

Prioritas sumber: scope produk terbaru yang disepakati pengguna; ketentuan resmi Capstone yang dapat diperiksa; kode dan tes aktual sebagai bukti implementasi; rekomendasi teknis dokumen ini. Catat konflik antara kode dan scope, jangan diam-diam mengganti konsep. Jangan mengarang riset, progres, endpoint atau keputusan teknis.

## 2. Konteks produk dan kondisi tim
LokalKita adalah platform hyperlocal discovery dan katalog digital terpusat untuk UMKM Kota Padang. Hipotesis masalah: informasi produk tersebar di Instagram, WhatsApp, toko fisik; pelanggan sulit mencari berdasarkan wilayah/kategori; UMKM berpotensi sulit menjangkau pelanggan baru. Belum tersedia hasil riset yang memvalidasi hipotesis.

Solusi: Discover → Explore → Collect → Connect. Konsumen menemukan produk, melihat detail, menyusun daftar pemesanan, lalu menghubungi penjual lewat WhatsApp. Bukan marketplace transaksional penuh.

Nilai utama: Hyperlocal Discovery, Centralized Catalog, Local Business Identity, Low-Barrier Digitalization, Direct-to-Seller Commerce.

Tim awal: 1 UI/UX, 1 FE, 2 BE, 1 Mobile; PM juga menjalankan Mobile. Berdasarkan laporan pengguna, FE dan BE belum memiliki progress untuk integrasi. Pengguna memilih mempertahankan arsitektur custom backend dan mengambil alih BE bertahap. Jangan mengklaim kontribusi anggota tanpa bukti. Jadwal/rubrik resmi dan penerimaan fallback admin perlu konfirmasi mentor.

## 3. Scope produk yang dipertahankan
- 13 fitur: 8 inti dan 5 tambahan prioritas tinggi.
- Web Customer dan Mobile Customer setara fungsi inti; Web Admin untuk pengelola internal. Web belum tersedia menurut laporan pengguna, tetapi tetap target awal.
- Dua role teknis CUSTOMER dan ADMIN. Super Admin hanya label pengelola internal, bukan role ketiga.
- UMKM mitra eksternal, tanpa akun/dashboard seller, switch role atau registrasi seller.
- Satu REST API dan satu PostgreSQL bersama. Client tidak mengakses database langsung.
- Filter kecamatan manual, tanpa GPS, jarak otomatis, atau peta.
- Keranjang per UMKM, subtotal per UMKM, tombol WhatsApp per UMKM.
- Empat status ketersediaan dan waktu update, bukan kuantitas stok aktual.
- Tidak ada checkout internal, payment gateway, order history, order tracking, pengiriman terintegrasi, wishlist, analytics penjualan, monetisasi, reservasi/pengurangan stok otomatis.
- Web Admin CRUD sederhana adalah target; API admin terproteksi melalui Postman merupakan fallback dengan konfirmasi mentor.
- Tombol Gabung sebagai Mitra UMKM adalah usulan komponen homepage/footer, bukan fitur ke-14. Nomor resmi admin, PIC, izin publikasi dan akses sebelum login belum final.

## 4. Baseline Flutter (berdasarkan laporan pengguna)
Lokasi Windows: `D:\metroinstitutstudent\proyekandroidlokalkita`. Struktur `core` dan `features`, tema hijau, komponen bersama. GRADLE_USER_HOME dipindah ke `D:\.gradle`; `kotlin.incremental=false` mengatasi kendala lintas drive. Jangan mengubah konfigurasi build stabil tanpa alasan.

| Modul | File relatif | Perilaku yang dilaporkan |
|---|---|---|
| Register | lib/features/auth/presentation/register_screen.dart | Nama, email, sandi, konfirmasi; validasi lokal |
| Login | lib/features/auth/presentation/login_screen.dart | Login demo, navigasi dua arah; logout membersihkan sesi dan stack |
| Beranda | lib/features/consumer/presentation/tabs/home_tab.dart | Search, kategori, akses cepat Pauh dan profil UMKM |
| Navigasi | lib/features/consumer/presentation/consumer_main_screen.dart | Beranda, Katalog, Keranjang, badge unit |
| Katalog | lib/features/consumer/presentation/tabs/catalog_tab.dart | Grid, search nama produk/UMKM, filter gabungan, reset, empty state, posisi scroll |
| Product card | lib/features/catalog/widgets/product_card.dart | Komponen reusable |
| Detail | lib/features/catalog/presentation/product_detail_screen.dart | Foto, harga, kategori, kecamatan, status, timestamp, deskripsi, UMKM, quantity; habis tidak dapat ditambah |
| Profil UMKM | lib/features/catalog/presentation/merchant_profile_screen.dart | Profil, cerita, alamat, chat WA umum, katalog usaha |
| Data contoh | lib/features/catalog/data/sample_merchants.dart | Sumber data UMKM; nomor uji pribadi perlu disanitasi |
| Cart state | lib/features/cart/state/cart_store.dart | State di memori, akumulasi jumlah |
| Keranjang | lib/features/consumer/presentation/tabs/cart_tab.dart | Grup ID UMKM, subtotal, tambah/kurang/hapus, empty state |
| WhatsApp | lib/features/cart/services/whatsapp_order_launcher.dart | Click to Chat, draf per UMKM, cart tetap utuh |
| Tests | test/widget_test.dart | 28 widget tests dilaporkan lulus |

Laporan pengguna: `flutter analyze` tanpa isu; `flutter test` 28/28; debug APK `build/app/outputs/flutter-apk/app-debug.apk` terpasang dan diuji pada perangkat Android. Dua draf chat berbeda berhasil tampil; contoh subtotal Rp125.000 dan Rp44.000. Ini bukan audit independen. Auth, katalog dan cart masih lokal; belum terintegrasi REST API.

Data contoh: Brownies Cokelat Panggang, Bolu Pisang Raja Lembut, Kopi Susu Gula Aren Minang, Keripik Sanjai Balado Crisp (Habis). ID, harga, satuan, kecamatan dan kategori final harus dibaca dari kode. Nomor pribadi tidak disalin; gunakan kontak uji berizin dan cukup periksa draf tanpa mengirim pesan sungguhan.

## 5. Aktor dan otorisasi
| Fungsi | CUSTOMER | ADMIN | UMKM eksternal |
|---|---|---|---|
| Registrasi publik | Ya, selalu CUSTOMER | Tidak | Tidak sebagai seller |
| Login/logout | Ya | Ya, akun internal | Tidak wajib |
| Katalog, profil, filter | Ya | Ya, web/API | Tidak sebagai seller |
| Keranjang dan WA Order | Milik sendiri | Tidak | Menerima chat |
| CRUD UMKM/produk/status | Tidak | Ya | Memberikan info ke admin |
| Mengubah role | Tidak | Tidak melalui API publik | Tidak |

Katalog membutuhkan login sesuai baseline terakhir. CTA mitra sebelum login perlu keputusan eksplisit dan tidak harus membuka katalog. Pemilik UMKM dapat memiliki akun customer biasa tanpa akses pengelolaan. Admin bukan pemilik toko, tidak menerima pembayaran atau pesanan. Hak akses harus ditegakkan server; menyembunyikan tombol tidak cukup.

## 6. Business rules
### 6.1 Onboarding dan pemeliharaan UMKM
UMKM menghubungi WA resmi admin → menyerahkan profil dan produk → admin memeriksa kelengkapan dan persetujuan publikasi → membuat profil UMKM → menambahkan produk terkait ID UMKM → database menyimpan → client mengambil data terbaru.

Profil: nama, logo/foto, cerita/deskripsi, alamat, kecamatan baku, nomor WA bisnis. Produk: nama, foto, deskripsi, harga rupiah, kategori, status; satuan dikonfirmasi dari kode Flutter. Perubahan harga, profil, stok dilaporkan ke admin. Nonaktifkan UMKM/produk yang tidak lagi dipasarkan; produk dari UMKM nonaktif tidak tampil dan tidak dapat dipesan. Tidak perlu coding ulang, tabel pengajuan atau approval otomatis. CTA mitra menuju WA ADMIN, sedangkan order menuju WA UMKM.

### 6.2 Customer journey dan batas sistem
Register/login → beranda → katalog → search nama produk/UMKM + kecamatan + kategori → detail/status/profil → cart → atur jumlah → subtotal per UMKM → validasi server → buka WhatsApp penjual → customer memeriksa dan mengirim sendiri.

Batas sistem adalah pengalihan WhatsApp. Stok fisik, harga final, ongkir, pembayaran, pickup/delivery, pembatalan terjadi di luar sistem. Redirect bukan transaksi sukses. Jangan mencatat order palsu atau mengurangi stok.

### 6.3 Availability
| Label UI | Enum usulan | Boleh diajukan |
|---|---|---|
| Ready Stock | READY_STOCK | Ya |
| Limited Stock | LIMITED_STOCK | Ya |
| Pre-order | PRE_ORDER | Ya |
| Out of Stock/Habis | OUT_OF_STOCK | Tidak |

Simpan `availability_updated_at` sebagai waktu pembaruan informasi stok, bukan setiap edit deskripsi. Timestamp ditetapkan server. Status tidak menjamin stok fisik: Ready Stock pukul 08.00 dapat berarti tinggal 3 bungkus ketika customer meminta 5 pukul 11.00. Konfirmasi tetap lewat WA. Habis boleh terlihat pada katalog aktif, tetapi tidak boleh ditambah/diajukan. Jika berubah saat di cart, informasikan dan blokir pengajuan grup sampai disesuaikan. Produk nonaktif tidak tampil untuk customer.

### 6.4 Shopping Cart dan WhatsApp
Quantity bilangan bulat positif dengan batas wajar; satu baris per produk, penambahan mengakumulasi jumlah. Kelompok ditentukan dari relasi produk→UMKM di server, bukan klaim client. Subtotal = jumlah × harga server dalam rupiah integer.

Usulan pemulihan: pertahankan CartStore lokal dahulu. Server menerima satu ID UMKM, daftar ID produk, quantity, dan harga terakhir dilihat untuk mendeteksi perubahan; mengambil ulang harga, status, kontak, keaktifan dan relasi. Jangan mempercayai harga/nomor WA client. Harga berubah: kembalikan data baru, minta konfirmasi sebelum retry. Item tidak valid/habis/nonaktif atau jaringan gagal: jangan redirect. Batasi ukuran request dan jumlah item. Jika cart terpusat dipilih, periksa kepemilikan berdasarkan JWT, bukan user_id request. Jangan membuat kedua strategi sekaligus tanpa kebutuhan.

Contoh: 2 brownies × Rp45.000 + 1 bolu × Rp35.000 = Rp125.000. Grup UMKM lain memiliki subtotal sendiri; tanpa checkout gabungan.

Template: “Halo Kak, saya menemukan produk Kakak melalui LokalKita dan ingin memesan: [daftar produk, jumlah, satuan, harga, subtotal]. Mohon konfirmasi ketersediaan dan informasi pembayarannya. Terima kasih.” Gunakan data tervalidasi; URL encode text sekali; nomor WA internasional digit tanpa plus. Client membuka `https://wa.me/<nomor>?text=<pesan>`. Bukan WhatsApp Business API. Jangan hapus cart otomatis saat kembali; sistem tidak tahu pesan dikirim. Chat umum di profil berbeda dari order keranjang.

## 7. Pemetaan 13 fitur
| ID | Fitur | Kebutuhan backend | Acceptance |
|---|---|---|---|
| F01 | User Authentication | Register/login, hash, JWT, RBAC, sesi | Akun valid berhasil; password salah dan eskalasi role ditolak |
| F02 | Homepage | Produk aktif, kategori | Data baru tampil setelah fetch |
| F03 | Product Catalog | Query katalog dan relasi | Produk/UMKM aktif benar |
| F04 | Product Detail | Detail berdasarkan ID | Data lengkap, ID tidak ada ditangani |
| F05 | Product Search | Search nama produk/UMKM | Case-insensitive, trim, hasil kosong valid |
| F06 | Shopping Cart | Validasi subtotal; CRUD jika server-side | Jumlah, grup dan subtotal benar |
| F07 | Product Data Management | CRUD admin UMKM/produk, seed kategori | Admin simpan/edit/nonaktifkan tanpa coding |
| F08 | API & System Integration | REST API bersama dan DB | Flutter memakai data server; web tetap target |
| F09 | Regional Filter | Kecamatan UMKM | Hasil sesuai pilihan manual |
| F10 | Product Category | Referensi kategori dan filter | Kombinasi search/wilayah/kategori bekerja |
| F11 | UMKM Profile | Profil dan produk terkait | Relasi benar |
| F12 | Product Availability Information | Enum, timestamp, update admin | Habis ditolak sebelum order |
| F13 | WhatsApp Order | Validasi ulang dan data pesan | Nomor/subtotal benar, tidak buat order |

F01–F08 inti, F09–F13 tambahan prioritas tinggi berdasarkan perencanaan. Ketentuan resmi perlu diverifikasi pada guidebook/mentor.

## 8. Arsitektur target: Custom Backend + Managed PostgreSQL
```text
Flutter Mobile Customer (existing) ─┐
React Web Customer (target) ────────┼─ HTTPS REST API (Node.js + Express)
React Web Admin / Postman ──────────┘        │
                                             ├─ PostgreSQL hosted on Supabase
                                             └─ Storage opsional (foto)
Flutter/Web → WhatsApp Click to Chat (external)
```
Supabase sebagai hosting PostgreSQL, bukan pengganti custom REST API atau autentikasi aplikasi. JWT, bcrypt, RBAC, validasi dan business logic di Express. Jangan menggunakan Supabase Auth/SDK client atau akses DB langsung tanpa perubahan arsitektur disetujui. Supabase Data API untuk tabel backend-only harus dinonaktifkan atau dibatasi sehingga tidak menjadi jalur bypass Express.

Stack usulan: Node.js LTS + Express, JavaScript, PostgreSQL, driver `pg` atau Prisma (pilih satu berdasarkan kemampuan/kompatibilitas), JWT, bcrypt, Postman, GitHub. Deployment API Railway/Render atau penyedia sesuai, belum dipilih/diuji. Web React+Vite+Tailwind tetap target. Storage opsional; URL foto persisten cukup untuk MVP, bukan filesystem sementara hosting.

Jangan mengasumsikan versi paket, free tier, direct/pooler, IPv4/IPv6 atau format connection string. Periksa dokumentasi resmi saat implementasi; gunakan TLS sesuai provider dan pooling yang cocok. Tidak ada kredensial nyata dalam dokumen ini.

## 9. Konsep database (bukan schema final)
| Entitas | Atribut konseptual |
|---|---|
| users | id, full_name, email unique, password_hash, role, created_at |
| umkm | id, name, description/story, address, district, whatsapp_number, logo_url, is_active |
| categories | id, name unique |
| products | id, umkm_id FK, category_id FK, name, description, price, image_url, availability_status, availability_updated_at, is_active |
| carts (opsional tahap 2) | id, user_id FK, satu cart aktif per user jika dipilih |
| cart_items (opsional tahap 2) | id, cart_id FK, product_id FK, quantity, unique(cart_id, product_id) |

UMKM 1:N produk; kategori 1:N produk; user 1:1 cart aktif (usulan), cart 1:N items, produk 1:N items. Tipe ID setelah audit Flutter (jangan memaksa UUID/integer tanpa mapping). Normalisasi email, constraint unique/FK, harga integer positif, quantity positif, enum status/role, kecamatan baku. Timestamp dengan zona waktu konsisten, UI dapat tampil WIB. Migration/SQL reproducible, seed simulasi berlabel, admin internal dengan password dari konfigurasi aman. Index berdasarkan query, tanpa optimasi prematur. Tidak ada tabel orders/payments/shipments/inventory/seller.

## 10. Peta API awal (bukan kontrak final)
Prefix usulan `/api/v1`. Katalog/customer terproteksi sesuai baseline.
| Method | Path relatif | Akses/fungsi |
|---|---|---|
| GET | /health | Publik; status minimal tanpa secret |
| POST | /auth/register | Publik; hanya customer |
| POST | /auth/login | Publik; login akun |
| GET | /auth/me | Authenticated |
| POST | /auth/logout | Opsional sesuai sesi/revocation |
| GET | /products | Auth; search, district, category |
| GET | /products/:id | Auth; detail |
| GET | /categories | Auth |
| GET | /umkm/:id | Auth; profil |
| GET | /umkm/:id/products | Auth; katalog usaha |
| GET/POST | /admin/umkm | ADMIN; list/create |
| PATCH | /admin/umkm/:id | ADMIN; edit/nonaktifkan |
| GET/POST | /admin/products | ADMIN; list/create |
| PATCH | /admin/products/:id | ADMIN; edit/nonaktifkan |
| PATCH | /admin/products/:id/availability | ADMIN; update status |
| POST | /cart/validate | CUSTOMER; validasi grup untuk WA |
| GET | /cart | CUSTOMER; jika server-side |
| POST | /cart/items | CUSTOMER; jika server-side |
| PATCH/DELETE | /cart/items/:id | CUSTOMER; jika server-side |

Bearer JWT, JSON konsisten, status HTTP 200/201/400/401/403/404/409/500 (429 bila rate limit), error_code stabil dan detail validasi aman. Hasil kosong array kosong. Jangan tampilkan hash, secret, stack trace atau connection string. Field, query, ID, enum, unit, harga, timestamp, nullability, pagination dan contoh JSON diputuskan pada API Contract setelah audit. Daftar ini bukan endpoint yang sudah ada.

## 11. Keamanan minimum
- bcrypt work factor sesuai tes; jangan simpan/log plaintext; tangani batas panjang input bcrypt agar tidak terjadi truncation diam-diam.
- JWT secret kuat hanya di server; validasi signature, expiry, algoritma dan identitas; tetapkan durasi/logout. Logout client-only tidak mencabut JWT sebelum expiry.
- Registrasi tidak boleh menentukan ADMIN; role diperiksa dari sumber tepercaya; admin dibuat internal.
- Query parameterized/ORM aman; validasi whitelist field, tipe dan batas nilai; hindari mass assignment.
- Rate limit auth, pesan login gagal yang tidak membocorkan akun, HTTPS, CORS origin yang diperlukan, batas request body.
- DB credential, JWT secret, service-role/secret key tidak masuk Flutter, APK, log, git, screenshot atau chat; `.env` di-ignore, `.env.example` placeholder.
- DB role runtime hak minimum, pisahkan migration/admin credentials. Jangan mengandalkan RLS jika role koneksi bisa bypass. Batasi grants/Data API dan uji akses langsung yang tidak sah.
- Token Flutter disimpan aman; hapus sesi dan cart milik user saat logout sesuai keputusan; jangan fallback diam-diam ke demo bila login server gagal.
- Foto publik hanya aset berizin; upload dibatasi tipe/ukuran/otorisasi; tidak ada write publik.
- Sanitasi nomor uji pribadi dan data pelanggan. Jika secret terlanjur ter-commit, rotasi dan tangani riwayat Git.

## 12. Strategi pengembangan mandiri
```text
D:\metroinstitutstudent\
  proyekandroidlokalkita\   # existing, jangan overwrite
  lokalkita-backend\       # custom Express baru
  lokalkita-web\           # target nanti
```
Backend modular sederhana: `src/config`, `routes`, `controllers`, `services`, `middlewares`, `validators`, `database/migrations`, `database/seeds`, `docs`, `postman`, `tests`, `.env.example`, `.gitignore`, README. Hindari microservices, Redis, arsitektur berlapis berlebihan.

Pertahankan tujuh layar, theme, navigasi, komponen, test dan konfigurasi Gradle. Audit source, model, sample data, cart, session, dependencies, JSON mapping dan test. Simpan commit/tag baseline dan APK aman; branch integrasi terpisah. Demo/online eksplisit; online error tidak boleh disamarkan dengan sample data. Integrasi melalui service/repository, base URL configurable, loading/error/retry, token/session dan mapping. HP fisik tidak memakai localhost komputer; gunakan jaringan pengujian atau HTTPS deployment; jangan menurunkan keamanan release untuk debug.

## 13. Roadmap dan acceptance gates
| Tahap | Pekerjaan | Gate/bukti |
|---|---|---|
| 0 | Audit Flutter, backup, dependency | Baseline dan laporan kode; demo tetap lulus |
| 1 | Requirement, ERD/schema, API Contract | Keputusan dan mapping disepakati |
| 2 | PostgreSQL Supabase + Express | Migration, seed, health, koneksi DB |
| 3 | Auth/RBAC | Register/login dan tes penolakan akses |
| 4 | Admin CRUD + discovery | Admin menambah data yang terbaca client; validasi input |
| 5 | Flutter auth + dynamic catalog | Login server dan data baru tampil di HP tanpa edit kode |
| 6 | Cart validation + WA | Harga berubah/habis/nonaktif ditangani; draf per UMKM benar |
| 7 | Testing/deploy/docs | HTTPS, tes BE/Postman/Flutter, APK, demo E2E |

P0: backup, audit, DB, auth, CRUD, katalog, integrasi minimum dan validasi WA. P1: penyempurnaan error/loading/foto dan deployment (deployment P0 bila demo online). P2: cart lintas perangkat, upload foto lengkap, Web Admin UI dan Web Customer sesuai waktu; web tetap deliverable awal, bukan dihapus. Tidak ada estimasi pasti karena kode dan kapasitas belum diaudit.

## 14. Pengujian wajib sebelum klaim siap
- Auth: email duplikat, password salah, register role admin, JWT expired/invalid, customer mengakses admin.
- Data: FK salah, harga/quantity invalid, produk/UMKM nonaktif, kategori/kecamatan invalid, timestamp availability.
- Discovery: search case-insensitive, kombinasi filter, hasil kosong, ID tidak ada, profil hanya produk terkait.
- Cart/WA: multi-UMKM, subtotal server, manipulasi harga client, produk habis setelah masuk cart, kontak invalid, jaringan gagal, quantity negatif, item beda UMKM, kepemilikan bila terpusat; tanpa redirect ketika gagal; cart tetap utuh saat kembali.
- E2E: admin login → tambah UMKM → tambah produk → data terlihat di Flutter online setelah fetch → customer login → search/filter → cart → validasi → draf WA penjual benar. Web diuji jika tersedia. Gunakan kontak uji berizin, cukup periksa draf.
- Regression: `flutter analyze`, `flutter test`, build APK, uji HP; catat hasil aktual. Tes BE/Postman mencakup kasus gagal.

## 15. Keputusan terbuka
| Topik | Rekomendasi awal/konfirmasi |
|---|---|
| ORM | pg atau Prisma, cek kompetensi/rubrik |
| Cart | Lokal dahulu + validasi server; terpusat opsional |
| ID/field | Audit Flutter, tetapkan mapping |
| Auth/session | JWT+bcrypt; expiry, revocation/logout dan token storage |
| Foto | URL persisten dahulu, upload opsional |
| Kecamatan/kategori | Daftar baku yang disepakati, cocokkan kode |
| Admin contact/CTA | Nomor resmi, PIC, akses sebelum login, izin |
| Hosting | Supabase PostgreSQL + host Express; biaya, kuota, koneksi diverifikasi |
| Web | Target tetap; fallback Postman perlu mentor |
| Capstone | Rubrik, jadwal, penilaian kontribusi, persetujuan pemulihan |
| Data demo | Simulasi berlabel/nyata berizin; nomor uji disanitasi |

## 16. Instruksi penggunaan oleh AI coding agent
1. Audit project Flutter aktual. Laporkan file, model, dependency, perbedaan dengan dokumen, tes baseline, risiko dan keputusan terbuka.
2. Jangan langsung edit project existing atau membangun semua kode. Hasilkan usulan Database Specification dan API Contract kompatibel, termasuk contoh JSON berdasarkan model.
3. Jangan membuat project cloud, migration destruktif, akun atau deployment tanpa persetujuan pemilik. Jangan meminta secret di chat; gunakan placeholder dan konfigurasi lokal.
4. Setelah persetujuan tahap, implementasikan modul kecil berurutan; satu server dan database; test setiap tahap dan catat perubahan.
5. Jangan mengganti konsep atau mengarang progres. Laporkan command tes, hasil, kendala, file berubah dan langkah berikutnya.
6. Demo tetap terpisah. Integrasi online harus membuktikan sumber API dan otorisasi server.
7. Gunakan dokumentasi resmi teknologi sesuai versi aktual. Jangan menambahkan scope.

## 17. Definisi sukses dan sumber konteks
Sukses pemulihan minimum: Express REST API terhubung PostgreSQL, admin terproteksi memasukkan data, Flutter online membaca data aktual dengan autentikasi dan validasi WA. Sukses scope penuh: web customer dan web admin (atau fallback yang diterima mentor) bekerja pada API yang sama, 13 fitur lulus pengujian sesuai rubrik. Tidak ada klaim transaksi berhasil.

Dasar dokumen: keputusan Simplified MVP dalam percakapan proyek, Work Plan BE, klarifikasi role/kemitraan/WhatsApp, laporan progres Flutter pengguna. Kode lokal Windows, kredensial, DB, server, hasil tes dan rubrik resmi belum diperiksa langsung. Rancangan teknis bersifat usulan, bukan implementasi yang sudah selesai.
