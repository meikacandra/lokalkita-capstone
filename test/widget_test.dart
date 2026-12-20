import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lokal_kita/app.dart';
import 'package:lokal_kita/features/auth/state/demo_session.dart';
import 'package:lokal_kita/features/cart/services/whatsapp_order_launcher.dart';
import 'package:lokal_kita/features/cart/state/cart_store.dart';

void main() {
  setUp(() {
    DemoSession.clear();
    WhatsAppOrderLauncher.resetTestOverrides();
  });

  tearDown(() {
    WhatsAppOrderLauncher.resetTestOverrides();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    Size surfaceSize = const Size(390, 844),
  }) async {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const LokalKitaApp());
    await tester.pumpAndSettle();
  }

  Future<void> openLoginFromRegister(WidgetTester tester) async {
    final loginLink = find.byKey(const Key('register_login_link'));
    await tester.ensureVisible(loginLink);
    await tester.pumpAndSettle();
    await tester.tap(loginLink);
    await tester.pumpAndSettle();
  }

  Future<void> loginToMainDemo(WidgetTester tester) async {
    await openLoginFromRegister(tester);
    await tester.enterText(
      find.byKey(const Key('login_email_field')),
      'nadia@unand.ac.id',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'rahasia123',
    );
    final submitButton = find.byKey(const Key('login_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
  }

  TextField findTextFieldInside(WidgetTester tester, Key fieldKey) {
    final textFieldFinder = find.descendant(
      of: find.byKey(fieldKey),
      matching: find.byType(TextField),
    );
    return tester.widget<TextField>(textFieldFinder);
  }

  group('Layar Daftar Akun Konsumen', () {
    testWidgets('menampilkan elemen utama layar Daftar Akun Konsumen', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.text('Discover Nearby, Support Local'), findsOneWidget);
      expect(find.text('Daftar Akun Konsumen'), findsOneWidget);
      expect(find.text('Nama Lengkap'), findsOneWidget);
      expect(find.text('Contoh: Nadia Putri'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('nama@email.com'), findsOneWidget);
      expect(find.text('Kata Sandi'), findsOneWidget);
      expect(find.text('Minimal 8 karakter'), findsOneWidget);
      expect(find.text('Konfirmasi Kata Sandi'), findsOneWidget);
      expect(find.text('Ulangi kata sandi'), findsOneWidget);
      expect(find.text('Daftar Sekarang'), findsOneWidget);
      expect(find.text('Sudah punya akun? '), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);
    });

    testWidgets('validasi form kosong menampilkan pesan di bawah setiap field', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.tap(find.byKey(const Key('register_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Nama lengkap wajib diisi.'), findsOneWidget);
      expect(find.text('Email wajib diisi.'), findsOneWidget);
      expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);
      expect(find.text('Konfirmasi kata sandi wajib diisi.'), findsOneWidget);
    });

    testWidgets(
      'validasi email tidak valid, kata sandi pendek, dan konfirmasi berbeda',
      (tester) async {
        await pumpApp(tester);

        await tester.enterText(
          find.byKey(const Key('register_full_name_field')),
          'Nadia Putri',
        );
        await tester.enterText(
          find.byKey(const Key('register_email_field')),
          'nadia-email-salah',
        );
        await tester.enterText(
          find.byKey(const Key('register_password_field')),
          '1234567',
        );
        await tester.enterText(
          find.byKey(const Key('register_confirm_password_field')),
          'berbeda123',
        );

        await tester.tap(find.byKey(const Key('register_submit_button')));
        await tester.pumpAndSettle();

        expect(find.text('Format email tidak valid.'), findsOneWidget);
        expect(find.text('Kata sandi minimal 8 karakter.'), findsOneWidget);
        expect(find.text('Konfirmasi kata sandi tidak cocok.'), findsOneWidget);
      },
    );

    testWidgets('ikon mata pada kedua field kata sandi bekerja secara terpisah',
        (tester) async {
      await pumpApp(tester);

      expect(
        findTextFieldInside(tester, const Key('register_password_field'))
            .obscureText,
        isTrue,
      );
      expect(
        findTextFieldInside(
          tester,
          const Key('register_confirm_password_field'),
        ).obscureText,
        isTrue,
      );

      await tester.tap(find.byKey(const Key('toggle_password_visibility')));
      await tester.pumpAndSettle();

      expect(
        findTextFieldInside(tester, const Key('register_password_field'))
            .obscureText,
        isFalse,
      );
      expect(
        findTextFieldInside(
          tester,
          const Key('register_confirm_password_field'),
        ).obscureText,
        isTrue,
      );

      await tester.tap(
        find.byKey(const Key('toggle_confirm_password_visibility')),
      );
      await tester.pumpAndSettle();

      expect(
        findTextFieldInside(tester, const Key('register_password_field'))
            .obscureText,
        isFalse,
      );
      expect(
        findTextFieldInside(
          tester,
          const Key('register_confirm_password_field'),
        ).obscureText,
        isFalse,
      );

      await tester.tap(find.byKey(const Key('toggle_password_visibility')));
      await tester.pumpAndSettle();

      expect(
        findTextFieldInside(tester, const Key('register_password_field'))
            .obscureText,
        isTrue,
      );
      expect(
        findTextFieldInside(
          tester,
          const Key('register_confirm_password_field'),
        ).obscureText,
        isFalse,
      );
    });

    testWidgets('form valid menampilkan pesan validasi lokal', (tester) async {
      await pumpApp(tester);

      await tester.enterText(
        find.byKey(const Key('register_full_name_field')),
        'Nadia Putri',
      );
      await tester.enterText(
        find.byKey(const Key('register_email_field')),
        'nadia.putri@email.com',
      );
      await tester.enterText(
        find.byKey(const Key('register_password_field')),
        'rahasia123',
      );
      await tester.enterText(
        find.byKey(const Key('register_confirm_password_field')),
        'rahasia123',
      );

      await tester.tap(find.byKey(const Key('register_submit_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Form valid. Pendaftaran belum terhubung ke server.'),
        findsOneWidget,
      );
    });
  });

  group('Layar Masuk Konsumen dan Navigasi Daftar <-> Masuk', () {
    testWidgets(
      'tautan Masuk di layar Daftar membuka layar Masuk Konsumen dan tautan Daftar kembali tanpa menumpuk rute',
      (tester) async {
        await pumpApp(tester);

        await tester.enterText(
          find.byKey(const Key('register_full_name_field')),
          'Nadia Putri',
        );

        await openLoginFromRegister(tester);

        expect(find.text('Discover Nearby, Support Local'), findsOneWidget);
        expect(find.text('Masuk Konsumen'), findsOneWidget);
        expect(find.text('Katalog UMKM Kota Padang'), findsOneWidget);
        expect(find.text('Email'), findsOneWidget);
        expect(find.text('nadia@unand.ac.id'), findsOneWidget);
        expect(find.text('Kata Sandi'), findsOneWidget);
        expect(find.text('•••••••••••'), findsOneWidget);
        expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
        expect(find.text('Belum punya akun? '), findsOneWidget);
        expect(find.text('Daftar'), findsOneWidget);

        await tester.tap(find.byKey(const Key('login_register_link')));
        await tester.pumpAndSettle();

        expect(find.text('Daftar Akun Konsumen'), findsOneWidget);
        expect(find.text('Nadia Putri'), findsOneWidget);

        final navigatorState = tester.state<NavigatorState>(
          find.byType(Navigator),
        );
        expect(navigatorState.canPop(), isFalse);
      },
    );

    testWidgets('validasi form kosong dan format email di layar Masuk', (
      tester,
    ) async {
      await pumpApp(tester);
      await openLoginFromRegister(tester);

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Email wajib diisi.'), findsOneWidget);
      expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'format-salah',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'sandi',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Format email tidak valid.'), findsOneWidget);
      expect(find.text('Kata sandi wajib diisi.'), findsNothing);
    });

    testWidgets('ikon mata pada field Kata Sandi di layar Masuk berfungsi', (
      tester,
    ) async {
      await pumpApp(tester);
      await openLoginFromRegister(tester);

      expect(
        findTextFieldInside(tester, const Key('login_password_field'))
            .obscureText,
        isTrue,
      );

      await tester.tap(
        find.byKey(const Key('login_toggle_password_visibility')),
      );
      await tester.pumpAndSettle();

      expect(
        findTextFieldInside(tester, const Key('login_password_field'))
            .obscureText,
        isFalse,
      );
    });
  });

  group('Halaman Utama Konsumen, Navigasi Bawah, dan Katalog Awal', () {
    testWidgets(
      'login valid membuka Beranda dalam mode demo dan menampilkan pemberitahuan',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        expect(DemoSession.isActive, isTrue);
        expect(DemoSession.email, 'nadia@unand.ac.id');
        expect(
          find.text('Mode demo · Menggunakan data contoh'),
          findsOneWidget,
        );
        expect(find.text('Buka Katalog'), findsOneWidget);
        expect(find.text('Keluar'), findsOneWidget);
        expect(find.text('Beranda'), findsOneWidget);
        expect(find.text('Katalog'), findsOneWidget);
        expect(find.text('Keranjang'), findsOneWidget);
      },
    );

    testWidgets(
      'alur Beranda -> Buka Katalog -> Katalog -> Keranjang -> Keluar membersihkan sesi dan stack rute',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        // Dari Beranda, tekan Buka Katalog
        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        // Verifikasi 4 produk contoh beserta UMKM, kecamatan, harga, dan status stok
        expect(find.text('Katalog Produk UMKM'), findsOneWidget);
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(find.text('Rp45.000'), findsOneWidget);
        expect(find.text('Bolu Pisang Raja Lembut'), findsOneWidget);
        expect(find.text('Rp35.000'), findsOneWidget);
        expect(find.text('Dapur Uni Rani · Pauh'), findsNWidgets(2));
        expect(find.text('Kopi Susu Gula Aren Minang'), findsOneWidget);
        expect(find.text('Kopi Ranah Minang · Padang Barat'), findsOneWidget);
        expect(find.text('Rp22.000'), findsOneWidget);
        expect(find.text('Keripik Sanjai Balado Crisp'), findsOneWidget);
        expect(
          find.text('Sanjai & Kriya Uni Eli · Padang Utara'),
          findsOneWidget,
        );
        expect(find.text('Rp28.000'), findsOneWidget);
        expect(find.text('Tersedia'), findsNWidgets(2));
        expect(find.text('Stok Terbatas'), findsOneWidget);
        expect(find.text('Habis'), findsOneWidget);

        // Pindah ke tab Keranjang
        await tester.tap(find.byKey(const Key('nav_tab_cart')));
        await tester.pumpAndSettle();
        expect(find.text('Keranjang masih kosong'), findsOneWidget);

        // Tekan Keluar -> kembali ke layar Masuk dan tidak bisa Back ke halaman utama
        await tester.tap(find.byKey(const Key('consumer_logout_button')));
        await tester.pumpAndSettle();

        expect(DemoSession.isActive, isFalse);
        expect(find.text('Masuk Konsumen'), findsOneWidget);
        expect(find.text('Katalog Produk UMKM'), findsNothing);

        final navigatorState = tester.state<NavigatorState>(
          find.byType(Navigator),
        );
        expect(navigatorState.canPop(), isFalse);
      },
    );

    testWidgets('grid Katalog dua kolom tetap terbaca tanpa overflow di layar kecil',
        (tester) async {
      await pumpApp(tester, surfaceSize: const Size(320, 480));
      await loginToMainDemo(tester);

      await tester.tap(find.byKey(const Key('nav_tab_catalog')));
      await tester.pumpAndSettle();

      expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
      expect(find.text('Bolu Pisang Raja Lembut'), findsOneWidget);

      await tester.drag(
        find.byKey(const Key('catalog_scroll_view')),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kopi Susu Gula Aren Minang'), findsOneWidget);
      expect(find.text('Keripik Sanjai Balado Crisp'), findsOneWidget);
      expect(find.text('Habis'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Pencarian dan Filter Katalog', () {
    Future<void> selectDropdownOption(
      WidgetTester tester,
      Key dropdownKey,
      String optionLabel,
    ) async {
      await tester.tap(find.byKey(dropdownKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text(optionLabel).last);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'cari "uni rani" (dengan spasi dan beda kapital) menampilkan Brownies dan Bolu Dapur Uni Rani',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        expect(find.text('Cari produk atau nama UMKM...'), findsOneWidget);
        expect(find.text('Semua Kecamatan'), findsOneWidget);
        expect(find.text('Semua Kategori'), findsOneWidget);
        expect(find.text('Reset'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('catalog_search_field')),
          '  UNI rani  ',
        );
        await tester.pumpAndSettle();

        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(find.text('Bolu Pisang Raja Lembut'), findsOneWidget);
        expect(find.text('Kopi Susu Gula Aren Minang'), findsNothing);
        expect(find.text('Keripik Sanjai Balado Crisp'), findsNothing);
      },
    );

    testWidgets(
      'filter Padang Barat + Minuman menampilkan Kopi Susu, Pauh + Minuman menampilkan hasil kosong, dan Reset mengembalikan 4 produk',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        // 1. Pilih Padang Barat dan Minuman -> hanya Kopi Susu Gula Aren Minang
        await selectDropdownOption(
          tester,
          const Key('catalog_district_dropdown'),
          'Padang Barat',
        );
        await selectDropdownOption(
          tester,
          const Key('catalog_category_dropdown'),
          'Minuman',
        );

        expect(find.text('Kopi Susu Gula Aren Minang'), findsOneWidget);
        expect(find.text('Brownies Cokelat Panggang'), findsNothing);
        expect(find.text('Bolu Pisang Raja Lembut'), findsNothing);
        expect(find.text('Keripik Sanjai Balado Crisp'), findsNothing);

        // 2. Ubah kecamatan ke Pauh (kategori tetap Minuman) -> hasil kosong
        await selectDropdownOption(
          tester,
          const Key('catalog_district_dropdown'),
          'Pauh',
        );

        expect(find.text('Produk tidak ditemukan'), findsOneWidget);
        expect(
          find.byKey(const Key('catalog_empty_reset_button')),
          findsOneWidget,
        );
        expect(find.text('Kopi Susu Gula Aren Minang'), findsNothing);

        // 3. Tekan Reset -> keempat produk contoh tampil kembali termasuk produk Habis
        await tester.tap(find.byKey(const Key('catalog_reset_button')));
        await tester.pumpAndSettle();

        expect(find.text('Produk tidak ditemukan'), findsNothing);
        expect(find.text('Semua Kecamatan'), findsOneWidget);
        expect(find.text('Semua Kategori'), findsOneWidget);
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(find.text('Bolu Pisang Raja Lembut'), findsOneWidget);
        expect(find.text('Kopi Susu Gula Aren Minang'), findsOneWidget);
        expect(find.text('Keripik Sanjai Balado Crisp'), findsOneWidget);
        expect(find.text('Habis'), findsOneWidget);
      },
    );

    testWidgets(
      'kombinasi pencarian + kecamatan + kategori bekerja bersamaan dan Reset di tampilan kosong memulihkan semua filter',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        await selectDropdownOption(
          tester,
          const Key('catalog_district_dropdown'),
          'Pauh',
        );
        await selectDropdownOption(
          tester,
          const Key('catalog_category_dropdown'),
          'Kue & Roti',
        );
        await tester.enterText(
          find.byKey(const Key('catalog_search_field')),
          'brownies',
        );
        await tester.pumpAndSettle();

        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(find.text('Bolu Pisang Raja Lembut'), findsNothing);

        // Pencarian tidak cocok -> tampilkan kosong lalu tekan Reset Filter
        await tester.enterText(
          find.byKey(const Key('catalog_search_field')),
          'rendang',
        );
        await tester.pumpAndSettle();
        expect(find.text('Produk tidak ditemukan'), findsOneWidget);

        await tester.tap(find.byKey(const Key('catalog_empty_reset_button')));
        await tester.pumpAndSettle();

        final searchField = tester.widget<TextField>(
          find.byKey(const Key('catalog_search_field')),
        );
        expect(searchField.controller?.text, isEmpty);
        expect(find.text('Semua Kecamatan'), findsOneWidget);
        expect(find.text('Semua Kategori'), findsOneWidget);
        expect(find.text('Keripik Sanjai Balado Crisp'), findsOneWidget);
      },
    );

    testWidgets('baris pencarian dan filter tetap terbaca tanpa overflow di layar kecil',
        (tester) async {
      await pumpApp(tester, surfaceSize: const Size(320, 480));
      await loginToMainDemo(tester);

      await tester.tap(find.byKey(const Key('nav_tab_catalog')));
      await tester.pumpAndSettle();

      expect(find.text('Semua Kecamatan'), findsOneWidget);
      expect(find.text('Semua Kategori'), findsOneWidget);
      expect(find.text('Reset'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Detail Produk dan Aksi Tambah ke Keranjang', () {
    Future<void> selectDropdownOption(
      WidgetTester tester,
      Key dropdownKey,
      String optionLabel,
    ) async {
      await tester.tap(find.byKey(dropdownKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text(optionLabel).last);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'cari "uni rani", buka detail Brownies vs Bolu berdasarkan ID, cek Profil UMKM, dan pencarian + filter tetap aktif saat kembali',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('catalog_search_field')),
          'uni rani',
        );
        await tester.pumpAndSettle();
        await selectDropdownOption(
          tester,
          const Key('catalog_district_dropdown'),
          'Pauh',
        );

        // Buka detail Brownies
        await tester.tap(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Detail Produk'), findsOneWidget);
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(find.text('Rp45.000'), findsOneWidget);
        expect(find.text('Kue & Roti'), findsOneWidget);
        expect(find.text('Kec. Pauh, Padang'), findsOneWidget);
        expect(find.text('Tersedia'), findsOneWidget);
        expect(
          find.text('Diperbarui: 7 Des 2026, 08:00 WIB'),
          findsOneWidget,
        );
        expect(find.text('Dapur Uni Rani'), findsOneWidget);
        expect(find.text('Profil UMKM'), findsOneWidget);

        // Uji tombol Profil UMKM membuka layar Profil Dapur Uni Rani lalu kembali ke Detail Brownies
        final merchantProfileButton = find.byKey(
          const Key('product_detail_merchant_profile_button'),
        );
        await tester.ensureVisible(merchantProfileButton);
        await tester.pumpAndSettle();
        await tester.tap(merchantProfileButton);
        await tester.pumpAndSettle();

        expect(find.text('Cerita Usaha'), findsOneWidget);
        expect(find.text('Dapur Uni Rani'), findsOneWidget);

        await tester.tap(find.byKey(const Key('merchant_profile_back_button')));
        await tester.pumpAndSettle();
        expect(find.text('Detail Produk'), findsOneWidget);
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);

        // Kembali ke Katalog -> pencarian "uni rani" dan filter "Pauh" tetap aktif
        await tester.tap(find.byKey(const Key('product_detail_back_button')));
        await tester.pumpAndSettle();

        final searchField = tester.widget<TextField>(
          find.byKey(const Key('catalog_search_field')),
        );
        expect(searchField.controller?.text, 'uni rani');
        expect(find.text('Pauh'), findsOneWidget);
        expect(find.text('Kopi Susu Gula Aren Minang'), findsNothing);

        // Buka detail Bolu dan pastikan menampilkan produk Bolu, bukan Brownies
        await tester.tap(
          find.byKey(const Key('product_card_prod-bolu-pisang-uni-rani')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bolu Pisang Raja Lembut'), findsOneWidget);
        expect(find.text('Rp35.000'), findsOneWidget);
        expect(find.text('Stok Terbatas'), findsOneWidget);
        expect(
          find.text('Diperbarui: 7 Des 2026, 09:15 WIB'),
          findsOneWidget,
        );
        expect(find.text('Brownies Cokelat Panggang'), findsNothing);
      },
    );

    testWidgets(
      'pemilih jumlah mulai dari 1 (minus nonaktif), tambah 2 Brownies lalu 1 lagi diakumulasi jadi 1 item berjumlah 3',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();

        expect(find.text('1'), findsOneWidget);
        expect(
          tester
              .widget<IconButton>(
                find.byKey(const Key('detail_qty_minus_button')),
              )
              .onPressed,
          isNull,
        );

        // Naikkan jumlah menjadi 2
        await tester.tap(find.byKey(const Key('detail_qty_plus_button')));
        await tester.pumpAndSettle();

        expect(find.text('2'), findsOneWidget);
        expect(
          tester
              .widget<IconButton>(
                find.byKey(const Key('detail_qty_minus_button')),
              )
              .onPressed,
          isNotNull,
        );

        // Tambah 2 Brownies -> tampilkan popup sukses terpusat lalu kembali ke katalog
        await tester.tap(find.byKey(const Key('detail_add_to_cart_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(CartStore.instance.itemCount, 1);
        expect(CartStore.instance.quantityOf('prod-brownies-uni-rani'), 2);
        expect(find.text('Berhasil Ditambahkan!'), findsOneWidget);
        expect(
          find.text('Produk telah masuk ke keranjang belanja.'),
          findsOneWidget,
        );
        expect(find.text('Kembali ke katalog...'), findsOneWidget);

        // Tunggu popup menutup otomatis dan kembali ke Katalog
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('catalog_scroll_view')), findsOneWidget);

        // Buka kembali detail Brownies -> jumlah default kembali ke 1
        await tester.tap(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('detail_qty_value')), findsOneWidget);
        expect(find.text('1'), findsOneWidget);

        // Tambah 1 Brownies lagi -> tetap 1 item dengan total jumlah 3
        await tester.tap(find.byKey(const Key('detail_add_to_cart_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(CartStore.instance.itemCount, 1);
        expect(CartStore.instance.totalQuantity, 3);
        expect(CartStore.instance.quantityOf('prod-brownies-uni-rani'), 3);
        expect(find.text('Berhasil Ditambahkan!'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('catalog_scroll_view')), findsOneWidget);
      },
    );

    testWidgets(
      'detail produk Habis (Keripik Sanjai) tetap bisa dibuka dengan tombol Tambah ke Keranjang nonaktif',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('product_card_prod-keripik-sanjai-balado')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Keripik Sanjai Balado Crisp'), findsOneWidget);
        expect(find.text('Rp28.000'), findsOneWidget);
        expect(find.text('Habis'), findsOneWidget);
        expect(find.text('Oleh-oleh'), findsOneWidget);
        expect(find.text('Kec. Padang Utara, Padang'), findsOneWidget);
        expect(find.text('Sanjai & Kriya Uni Eli'), findsOneWidget);

        final addButton = tester.widget<ElevatedButton>(
          find.byKey(const Key('detail_add_to_cart_button')),
        );
        final minusButton = tester.widget<IconButton>(
          find.byKey(const Key('detail_qty_minus_button')),
        );
        final plusButton = tester.widget<IconButton>(
          find.byKey(const Key('detail_qty_plus_button')),
        );

        expect(addButton.onPressed, isNull);
        expect(minusButton.onPressed, isNull);
        expect(plusButton.onPressed, isNull);
        expect(CartStore.instance.itemCount, 0);
      },
    );
  });

  group('Keranjang Belanja per UMKM', () {
    Future<void> addProductFromCatalog(
      WidgetTester tester,
      String productId, {
      int quantity = 1,
    }) async {
      final cardFinder = find.byKey(Key('product_card_$productId'));
      if (cardFinder.evaluate().isEmpty) {
        await tester.drag(
          find.byKey(const Key('catalog_scroll_view')),
          const Offset(0, -300),
        );
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(cardFinder);
      await tester.pumpAndSettle();
      await tester.tap(cardFinder);
      await tester.pumpAndSettle();

      for (var i = 1; i < quantity; i++) {
        await tester.tap(find.byKey(const Key('detail_qty_plus_button')));
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byKey(const Key('detail_add_to_cart_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('catalog_scroll_view')), findsOneWidget);
    }

    testWidgets(
      'mengelompokkan produk per UMKM, menghitung subtotal & badge, mengurangi jumlah, menghapus kelompok, dan menampilkan keadaan kosong',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        // 1. Tambah 2 Brownies dan 1 Bolu dari Dapur Uni Rani -> subtotal Rp125.000
        await addProductFromCatalog(
          tester,
          'prod-brownies-uni-rani',
          quantity: 2,
        );
        await addProductFromCatalog(
          tester,
          'prod-bolu-pisang-uni-rani',
          quantity: 1,
        );

        await tester.tap(find.byKey(const Key('nav_tab_cart')));
        await tester.pumpAndSettle();

        expect(find.text('Keranjang Belanja'), findsOneWidget);
        expect(find.text('Tambah produk'), findsOneWidget);
        expect(
          find.byKey(const Key('cart_group_umkm-dapur-uni-rani')),
          findsOneWidget,
        );
        expect(find.text('Dapur Uni Rani'), findsOneWidget);
        expect(find.text('Kec. Pauh, Padang'), findsOneWidget);
        expect(find.text('2 produk'), findsOneWidget);
        expect(find.text('Rp90.000'), findsOneWidget);
        expect(find.text('Rp125.000'), findsOneWidget);

        // Tombol minus Bolu nonaktif saat jumlah 1; tombol WhatsApp aktif
        expect(
          tester
              .widget<IconButton>(
                find.byKey(
                  const Key('cart_item_minus_prod-bolu-pisang-uni-rani'),
                ),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<ElevatedButton>(
                find.byKey(
                  const Key('cart_whatsapp_button_umkm-dapur-uni-rani'),
                ),
              )
              .onPressed,
          isNotNull,
        );

        // 2. Ketuk "Tambah produk" -> membuka tab Katalog, lalu tambah 2 Kopi
        await tester.tap(find.byKey(const Key('cart_add_product_link')));
        await tester.pumpAndSettle();
        expect(find.text('Katalog Produk UMKM'), findsOneWidget);

        await addProductFromCatalog(
          tester,
          'prod-kopi-susu-gula-aren',
          quantity: 2,
        );

        await tester.tap(find.byKey(const Key('nav_tab_cart')));
        await tester.pumpAndSettle();

        // Subtotal Kopi Rp44.000 dan angka badge pada ikon Keranjang = 5
        expect(
          find.byKey(const Key('cart_group_umkm-kopi-ranah-minang')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(
                  const Key('cart_group_subtotal_umkm-kopi-ranah-minang'),
                ),
              )
              .data,
          'Rp44.000',
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('cart_nav_badge')),
            matching: find.text('5'),
          ),
          findsOneWidget,
        );

        // 3. Kurangi Brownies menjadi 1 -> subtotal Dapur Uni Rani Rp80.000, Kopi tetap Rp44.000
        await tester.tap(
          find.byKey(const Key('cart_item_minus_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<Text>(
                find.byKey(
                  const Key('cart_group_subtotal_umkm-dapur-uni-rani'),
                ),
              )
              .data,
          'Rp80.000',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(
                  const Key('cart_group_subtotal_umkm-kopi-ranah-minang'),
                ),
              )
              .data,
          'Rp44.000',
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('cart_nav_badge')),
            matching: find.text('4'),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<IconButton>(
                find.byKey(
                  const Key('cart_item_minus_prod-brownies-uni-rani'),
                ),
              )
              .onPressed,
          isNull,
        );

        // 4. Hapus Kopi -> kelompok Kopi Ranah Minang hilang
        final deleteKopi = find.byKey(
          const Key('cart_item_delete_prod-kopi-susu-gula-aren'),
        );
        await tester.ensureVisible(deleteKopi);
        await tester.pumpAndSettle();
        await tester.tap(deleteKopi);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('cart_group_umkm-kopi-ranah-minang')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('cart_nav_badge')),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );

        // 5. Hapus sisa item -> tampil "Keranjang masih kosong" dan badge hilang
        await tester.tap(
          find.byKey(const Key('cart_item_delete_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('cart_item_delete_prod-bolu-pisang-uni-rani')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Keranjang masih kosong'), findsOneWidget);
        expect(find.byKey(const Key('cart_nav_badge')), findsNothing);
      },
    );

    testWidgets('tampilan Keranjang per UMKM tetap rapi tanpa overflow di layar kecil',
        (tester) async {
      await pumpApp(tester, surfaceSize: const Size(320, 480));
      await loginToMainDemo(tester);

      await tester.tap(find.byKey(const Key('nav_tab_catalog')));
      await tester.pumpAndSettle();

      await addProductFromCatalog(
        tester,
        'prod-brownies-uni-rani',
        quantity: 2,
      );
      await tester.tap(find.byKey(const Key('nav_tab_cart')));
      await tester.pumpAndSettle();

      expect(find.text('Dapur Uni Rani'), findsOneWidget);
      expect(find.text('Rp90.000'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Pesan via WhatsApp membentuk tautan wa.me dan draf akurat untuk Dapur Uni Rani (Rp125.000 -> Rp80.000) serta Kopi Ranah Minang (Rp44.000) tanpa menghapus keranjang',
      (tester) async {
        final launchedUris = <Uri>[];
        WhatsAppOrderLauncher.setTestOverrides(
          launcher: (uri) async {
            launchedUris.add(uri);
            return true;
          },
        );

        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        await addProductFromCatalog(
          tester,
          'prod-brownies-uni-rani',
          quantity: 2,
        );
        await addProductFromCatalog(
          tester,
          'prod-bolu-pisang-uni-rani',
          quantity: 1,
        );
        await addProductFromCatalog(
          tester,
          'prod-kopi-susu-gula-aren',
          quantity: 2,
        );

        await tester.tap(find.byKey(const Key('nav_tab_cart')));
        await tester.pumpAndSettle();

        // 1. Pesan kelompok Dapur Uni Rani (2 Brownies + 1 Bolu = Rp125.000)
        final uniRaniButton = find.byKey(
          const Key('cart_whatsapp_button_umkm-dapur-uni-rani'),
        );
        await tester.ensureVisible(uniRaniButton);
        await tester.pumpAndSettle();
        await tester.tap(uniRaniButton);
        await tester.pumpAndSettle();

        expect(launchedUris, hasLength(1));
        final uniRaniUri = launchedUris.last;
        expect(uniRaniUri.scheme, 'https');
        expect(uniRaniUri.host, 'wa.me');
        expect(uniRaniUri.path, '/6281200000001');
        expect(uniRaniUri.query, contains('text='));
        final uniRaniDraft = uniRaniUri.queryParameters['text'] ?? '';
        expect(uniRaniDraft, contains('Dapur Uni Rani'));
        expect(uniRaniDraft, contains('Brownies Cokelat Panggang x2'));
        expect(uniRaniDraft, contains('Bolu Pisang Raja Lembut x1'));
        expect(uniRaniDraft, contains('Rp125.000'));
        expect(uniRaniDraft, isNot(contains('Kopi Susu Gula Aren Minang')));

        // 2. Pesan kelompok Kopi Ranah Minang (2 Kopi = Rp44.000)
        final kopiButton = find.byKey(
          const Key('cart_whatsapp_button_umkm-kopi-ranah-minang'),
        );
        await tester.ensureVisible(kopiButton);
        await tester.pumpAndSettle();
        await tester.tap(kopiButton);
        await tester.pumpAndSettle();

        expect(launchedUris, hasLength(2));
        final kopiUri = launchedUris.last;
        expect(kopiUri.host, 'wa.me');
        expect(kopiUri.path, '/6281200000002');
        final kopiDraft = kopiUri.queryParameters['text'] ?? '';
        expect(kopiDraft, contains('Kopi Ranah Minang'));
        expect(kopiDraft, contains('Kopi Susu Gula Aren Minang x2'));
        expect(kopiDraft, contains('Rp44.000'));
        expect(kopiDraft, isNot(contains('Brownies Cokelat Panggang')));

        // 3. Kurangi Brownies jadi 1 -> draf Dapur Uni Rani ikut berubah ke Rp80.000
        final minusBrownies = find.byKey(
          const Key('cart_item_minus_prod-brownies-uni-rani'),
        );
        await tester.ensureVisible(minusBrownies);
        await tester.pumpAndSettle();
        await tester.tap(minusBrownies);
        await tester.pumpAndSettle();

        await tester.ensureVisible(uniRaniButton);
        await tester.pumpAndSettle();
        await tester.tap(uniRaniButton);
        await tester.pumpAndSettle();

        expect(launchedUris, hasLength(3));
        final updatedDraft = launchedUris.last.queryParameters['text'] ?? '';
        expect(updatedDraft, contains('Brownies Cokelat Panggang x1'));
        expect(updatedDraft, contains('Rp80.000'));

        // Isi keranjang tetap dipertahankan setelah membuka WhatsApp
        expect(CartStore.instance.totalQuantity, 4);
        expect(CartStore.instance.quantityOf('prod-brownies-uni-rani'), 1);
        expect(CartStore.instance.quantityOf('prod-bolu-pisang-uni-rani'), 1);
        expect(CartStore.instance.quantityOf('prod-kopi-susu-gula-aren'), 2);
      },
    );

    testWidgets(
      'menampilkan pesan jelas jika nomor WhatsApp kosong atau tautan gagal dibuka tanpa mengubah keranjang',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        await addProductFromCatalog(
          tester,
          'prod-brownies-uni-rani',
          quantity: 1,
        );

        await tester.tap(find.byKey(const Key('nav_tab_cart')));
        await tester.pumpAndSettle();

        // Kasus 1: nomor UMKM kosong
        WhatsAppOrderLauncher.setTestOverrides(
          phoneResolver: (_) => '',
          launcher: (_) async => true,
        );

        final waButton = find.byKey(
          const Key('cart_whatsapp_button_umkm-dapur-uni-rani'),
        );
        await tester.tap(waButton);
        await tester.pumpAndSettle();

        expect(
          find.text('Nomor WhatsApp Dapur Uni Rani belum tersedia.'),
          findsOneWidget,
        );
        expect(CartStore.instance.totalQuantity, 1);

        // Kasus 2: pembukaan tautan gagal
        WhatsAppOrderLauncher.setTestOverrides(
          phoneResolver: (_) => '6281200000001',
          launcher: (_) async => false,
        );

        await tester.tap(waButton);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Gagal membuka WhatsApp. Pastikan WhatsApp atau browser tersedia di perangkat.',
          ),
          findsOneWidget,
        );
        expect(CartStore.instance.totalQuantity, 1);
      },
    );
  });

  group('Profil UMKM', () {
    testWidgets(
      'Detail Brownies -> Profil Dapur Uni Rani menampilkan Brownies & Bolu, tambah 1 Bolu masuk ke Keranjang, dan tombol kembali ke Detail Brownies',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        // Buka Detail Brownies
        await tester.tap(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);

        // Buka Profil Dapur Uni Rani dari Detail Brownies
        final profileButton = find.byKey(
          const Key('product_detail_merchant_profile_button'),
        );
        await tester.ensureVisible(profileButton);
        await tester.pumpAndSettle();
        await tester.tap(profileButton);
        await tester.pumpAndSettle();

        // Verifikasi identitas, alamat, kontak, cerita usaha, dan katalog UMKM
        expect(find.text('Profil UMKM'), findsOneWidget);
        expect(find.text('Dapur Uni Rani'), findsOneWidget);
        expect(find.text('UR'), findsOneWidget);
        expect(find.text('Kec. Pauh, Padang'), findsOneWidget);
        expect(
          find.text('Jl. Limau Manis No. 18, Kec. Pauh, Kota Padang'),
          findsOneWidget,
        );
        expect(find.text('+62 812-0000-0001'), findsOneWidget);
        expect(find.text('Chat WhatsApp'), findsOneWidget);
        expect(find.text('Cerita Usaha'), findsOneWidget);

        // Gulir ke katalog UMKM dan pastikan hanya Brownies & Bolu yang tampil
        await tester.drag(
          find.byKey(const Key('merchant_profile_scroll_view')),
          const Offset(0, -320),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const Key('merchant_product_card_prod-brownies-uni-rani'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const Key('merchant_product_card_prod-bolu-pisang-uni-rani'),
          ),
          findsOneWidget,
        );
        expect(find.text('Kopi Susu Gula Aren Minang'), findsNothing);
        expect(find.text('Keripik Sanjai Balado Crisp'), findsNothing);

        // Tambahkan 1 Bolu dari halaman Profil UMKM
        final addBoluButton = find.byKey(
          const Key('product_card_add_prod-bolu-pisang-uni-rani'),
        );
        await tester.ensureVisible(addBoluButton);
        await tester.pumpAndSettle();
        await tester.tap(addBoluButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();

        expect(CartStore.instance.quantityOf('prod-bolu-pisang-uni-rani'), 1);

        // Kembali ke Detail Brownies
        await tester.tap(find.byKey(const Key('merchant_profile_back_button')));
        await tester.pumpAndSettle();
        expect(find.text('Detail Produk'), findsOneWidget);
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(find.text('Rp45.000'), findsOneWidget);

        // Kembali ke Katalog lalu buka Keranjang -> Bolu tampil dengan subtotal Rp35.000
        await tester.tap(find.byKey(const Key('product_detail_back_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('nav_tab_cart')));
        await tester.pumpAndSettle();

        expect(find.text('Dapur Uni Rani'), findsOneWidget);
        expect(find.text('Bolu Pisang Raja Lembut'), findsOneWidget);
        expect(
          tester
              .widget<Text>(
                find.byKey(
                  const Key('cart_group_subtotal_umkm-dapur-uni-rani'),
                ),
              )
              .data,
          'Rp35.000',
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('cart_nav_badge')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Chat WhatsApp di Profil UMKM membuka tautan wa.me umum dan memberi pesan jelas jika kontak belum tersedia',
      (tester) async {
        final launchedUris = <Uri>[];
        WhatsAppOrderLauncher.setTestOverrides(
          launcher: (uri) async {
            launchedUris.add(uri);
            return true;
          },
        );

        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();

        final profileButton = find.byKey(
          const Key('product_detail_merchant_profile_button'),
        );
        await tester.ensureVisible(profileButton);
        await tester.pumpAndSettle();
        await tester.tap(profileButton);
        await tester.pumpAndSettle();

        // Kasus 1: kontak tersedia -> buka wa.me percakapan umum
        await tester.tap(
          find.byKey(const Key('merchant_profile_chat_wa_button')),
        );
        await tester.pumpAndSettle();

        expect(launchedUris, hasLength(1));
        expect(launchedUris.last.host, 'wa.me');
        expect(launchedUris.last.path, '/6281200000001');
        expect(
          launchedUris.last.queryParameters['text'],
          contains('Halo Dapur Uni Rani'),
        );

        // Kasus 2: kontak belum tersedia -> tampilkan pesan jelas
        WhatsAppOrderLauncher.setTestOverrides(
          phoneResolver: (_) => '',
          launcher: (_) async => true,
        );

        await tester.tap(
          find.byKey(const Key('merchant_profile_chat_wa_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Nomor WhatsApp Dapur Uni Rani belum tersedia.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'produk habis pada katalog Profil UMKM menonaktifkan tombol tambah dan ketukan kartu membuka Detail Produk',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        // Buka Detail Keripik Sanjai (Habis) -> Profil Sanjai & Kriya Uni Eli
        await tester.tap(
          find.byKey(const Key('product_card_prod-keripik-sanjai-balado')),
        );
        await tester.pumpAndSettle();

        final profileButton = find.byKey(
          const Key('product_detail_merchant_profile_button'),
        );
        await tester.ensureVisible(profileButton);
        await tester.pumpAndSettle();
        await tester.tap(profileButton);
        await tester.pumpAndSettle();

        expect(find.text('Sanjai & Kriya Uni Eli'), findsOneWidget);

        await tester.drag(
          find.byKey(const Key('merchant_profile_scroll_view')),
          const Offset(0, -320),
        );
        await tester.pumpAndSettle();

        final addButton = tester.widget<IconButton>(
          find.byKey(
            const Key('product_card_add_prod-keripik-sanjai-balado'),
          ),
        );
        expect(addButton.onPressed, isNull);

        // Ketukan kartu di Profil UMKM tetap membuka Detail Produk
        await tester.tap(
          find.byKey(
            const Key('merchant_product_card_prod-keripik-sanjai-balado'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Detail Produk'), findsOneWidget);
        expect(find.text('Keripik Sanjai Balado Crisp'), findsOneWidget);
      },
    );
  });

  group('Beranda Lengkap (Pencarian, Kategori, dan Produk UMKM Pilihan)', () {
    testWidgets(
      'cari "uni rani" dari Beranda membuka Katalog terisi, buka Detail Brownies lalu kembali tetap mempertahankan hasil pencarian',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        // Pastikan elemen utama Beranda tampil
        expect(
          find.text('Cari produk atau nama UMKM Padang...'),
          findsOneWidget,
        );
        expect(find.text('Kategori'), findsOneWidget);
        expect(find.text('Produk UMKM Pilihan'), findsOneWidget);

        // Cari "uni rani" dari kolom pencarian Beranda
        await tester.enterText(
          find.byKey(const Key('home_search_field')),
          'uni rani',
        );
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();

        // Tab Katalog terbuka dengan kata kunci "uni rani" terisi dan 2 produk Dapur Uni Rani tampil
        expect(find.text('Katalog Produk UMKM'), findsOneWidget);
        final catalogSearch = tester.widget<TextField>(
          find.byKey(const Key('catalog_search_field')),
        );
        expect(catalogSearch.controller?.text, 'uni rani');
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(find.text('Bolu Pisang Raja Lembut'), findsOneWidget);
        expect(find.text('Kopi Susu Gula Aren Minang'), findsNothing);
        expect(find.text('Keripik Sanjai Balado Crisp'), findsNothing);

        // Buka Detail Brownies
        await tester.tap(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Detail Produk'), findsOneWidget);
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(find.text('Rp45.000'), findsOneWidget);

        // Kembali ke Katalog -> hasil pencarian "uni rani" tetap terjaga
        await tester.tap(find.byKey(const Key('product_detail_back_button')));
        await tester.pumpAndSettle();

        expect(find.text('Katalog Produk UMKM'), findsOneWidget);
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('catalog_search_field')))
              .controller
              ?.text,
          'uni rani',
        );
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(find.text('Bolu Pisang Raja Lembut'), findsOneWidget);
        expect(find.text('Kopi Susu Gula Aren Minang'), findsNothing);
      },
    );

    testWidgets(
      'memilih kategori di Beranda membuka Katalog dengan filter kategori tersebut aktif',
      (tester) async {
        await pumpApp(tester);
        await loginToMainDemo(tester);

        await tester.tap(find.byKey(const Key('home_category_Minuman')));
        await tester.pumpAndSettle();

        expect(find.text('Katalog Produk UMKM'), findsOneWidget);
        expect(find.text('Minuman'), findsOneWidget);
        expect(find.text('Kopi Susu Gula Aren Minang'), findsOneWidget);
        expect(find.text('Brownies Cokelat Panggang'), findsNothing);
        expect(find.text('Bolu Pisang Raja Lembut'), findsNothing);
        expect(find.text('Keripik Sanjai Balado Crisp'), findsNothing);
      },
    );

    testWidgets(
      'Produk UMKM Pilihan di Beranda memakai ProductCard, mendukung tambah cepat & detail, dan aman di layar kecil',
      (tester) async {
        await pumpApp(tester, surfaceSize: const Size(320, 480));
        await loginToMainDemo(tester);

        await tester.drag(
          find.byKey(const Key('home_scroll_view')),
          const Offset(0, -600),
        );
        await tester.pumpAndSettle();

        final addBrowniesButton = find.byKey(
          const Key('product_card_add_prod-brownies-uni-rani'),
        );
        await tester.ensureVisible(addBrowniesButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('home_product_card_prod-brownies-uni-rani')),
          findsOneWidget,
        );

        // Tambah 1 Brownies dari Produk UMKM Pilihan di Beranda
        await tester.tap(addBrowniesButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();
        expect(CartStore.instance.quantityOf('prod-brownies-uni-rani'), 1);

        // Buka Detail Brownies langsung dari Beranda
        final browniesCard = find.byKey(
          const Key('home_product_card_prod-brownies-uni-rani'),
        );
        await tester.ensureVisible(browniesCard);
        await tester.pumpAndSettle();
        await tester.tap(browniesCard);
        await tester.pumpAndSettle();
        expect(find.text('Detail Produk'), findsOneWidget);
        expect(find.text('Brownies Cokelat Panggang'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
