import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lokal_kita/app.dart';
import 'package:lokal_kita/core/config/app_config.dart';
import 'package:lokal_kita/core/routes/app_routes.dart';
import 'package:lokal_kita/core/services/app_services.dart';
import 'package:lokal_kita/core/theme/app_colors.dart';
import 'package:lokal_kita/features/auth/state/demo_session.dart';
import 'package:lokal_kita/features/cart/services/whatsapp_order_launcher.dart';
import 'package:lokal_kita/features/cart/state/cart_store.dart';
import 'package:lokal_kita/features/catalog/data/sample_products.dart';
import 'package:lokal_kita/features/catalog/models/product.dart';

void main() {
  setUp(() {
    AppServices.configure(
      AppServices.build(
        config: const AppConfig(
          mode: AppMode.demo,
          apiBaseUrl: '',
        ),
      ),
    );
    DemoSession.clear();
    CartStore.instance.clear();
    WhatsAppOrderLauncher.resetTestOverrides();
  });

  tearDown(() {
    WhatsAppOrderLauncher.resetTestOverrides();
    CartStore.instance.clear();
    DemoSession.clear();
    AppServices.reset();
  });

  Future<void> pumpMainDemoApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    DemoSession.start(email: 'customer@demo.test');
    await tester.pumpWidget(
      const LokalKitaApp(initialRoute: AppRoutes.home),
    );
    await tester.pumpAndSettle();
  }

  group('UX v1.0.1 — Centered Success Popup & Automatic Return to Catalog', () {
    testWidgets(
      'menampilkan popup sukses terpusat, menutup otomatis, dan kembali ke Katalog sambil mempertahankan filter & pencarian',
      (tester) async {
        await pumpMainDemoApp(tester);

        // Buka tab Katalog
        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        // Terapkan filter kecamatan Pauh dan pencarian "Brownies"
        await tester.tap(find.byKey(const Key('catalog_district_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pauh').last);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('catalog_search_field')),
          'Brownies',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
          findsOneWidget,
        );

        // Buka Detail Produk
        await tester.tap(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('detail_add_to_cart_button')), findsOneWidget);

        // Tambah ke keranjang
        await tester.tap(find.byKey(const Key('detail_add_to_cart_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Popup terpusat tampil (bukan SnackBar)
        expect(find.byKey(const Key('add_to_cart_success_popup')), findsOneWidget);
        expect(find.text('Berhasil Ditambahkan!'), findsOneWidget);
        expect(
          find.text('Produk telah masuk ke keranjang belanja.'),
          findsOneWidget,
        );
        expect(find.text('Kembali ke katalog...'), findsOneWidget);

        // Auto-dismiss & kembali ke Katalog secara otomatis
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('add_to_cart_success_popup')), findsNothing);
        expect(find.byKey(const Key('catalog_scroll_view')), findsOneWidget);
        expect(CartStore.instance.quantityOf('prod-brownies-uni-rani'), 1);

        // Filter kecamatan Pauh & pencarian "Brownies" tetap terjaga
        expect(find.text('Pauh'), findsWidgets);
        final searchField = tester.widget<TextField>(
          find.byKey(const Key('catalog_search_field')),
        );
        expect(searchField.controller?.text, 'Brownies');
      },
    );

    testWidgets(
      'kembali ke tab Katalog secara otomatis saat Detail Produk dibuka dari Beranda',
      (tester) async {
        await pumpMainDemoApp(tester);
        expect(find.byKey(const Key('home_scroll_view')), findsOneWidget);

        // Buka detail produk langsung dari Beranda (gulir dulu bila kartu masih di luar viewport)
        final cardFinder = find.byKey(
          const Key('home_product_card_prod-brownies-uni-rani'),
        );
        await tester.drag(
          find.byKey(const Key('home_scroll_view')),
          const Offset(0, -350),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(cardFinder);
        await tester.pumpAndSettle();
        await tester.tap(cardFinder);
        await tester.pumpAndSettle();

        // Tambah ke keranjang -> otomatis pindah ke tab Katalog
        await tester.tap(find.byKey(const Key('detail_add_to_cart_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('catalog_scroll_view')), findsOneWidget);
        expect(CartStore.instance.quantityOf('prod-brownies-uni-rani'), 1);
      },
    );

    testWidgets(
      'mencegah penambahan ganda dan popup ganda saat tombol Tambah ke Keranjang ditekan cepat berulang',
      (tester) async {
        await pumpMainDemoApp(tester);
        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();

        // Tap cepat dua kali
        await tester.tap(find.byKey(const Key('detail_add_to_cart_button')));
        await tester.tap(
          find.byKey(const Key('detail_add_to_cart_button')),
          warnIfMissed: false,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byKey(const Key('add_to_cart_success_popup')), findsOneWidget);
        expect(CartStore.instance.quantityOf('prod-brownies-uni-rani'), 1);

        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('catalog_scroll_view')), findsOneWidget);
      },
    );

    testWidgets(
      'saat penambahan ke keranjang gagal (batas maksimum), tetap di Detail Produk dan tidak menampilkan popup sukses',
      (tester) async {
        final brownies = SampleProducts.findById('prod-brownies-uni-rani')!;
        CartStore.instance.addItem(brownies, quantity: CartStore.maxQuantityPerItem);

        await pumpMainDemoApp(tester);
        await tester.tap(find.byKey(const Key('home_open_catalog_button')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('product_card_prod-brownies-uni-rani')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('detail_add_to_cart_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('add_to_cart_success_popup')), findsNothing);
        expect(find.byKey(const Key('detail_add_to_cart_button')), findsOneWidget);
        expect(
          find.text(
            'Jumlah item telah mencapai batas maksimum atau produk tidak tersedia.',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('UX v1.0.1 — Merchant-Specific Post-WhatsApp Cart Cleanup', () {
    Product buildDemoProduct({
      required String id,
      required String name,
      required String merchantId,
      required String merchantName,
      required String district,
      required int price,
    }) {
      return Product(
        id: id,
        name: name,
        merchantId: merchantId,
        merchantName: merchantName,
        merchantInitials: 'UM',
        district: district,
        category: 'Makanan',
        price: price,
        unit: 'porsi',
        description: 'Produk uji coba UMKM Padang.',
        stockStatus: ProductStockStatus.available,
        updatedAt: 'Baru saja',
        placeholderColor: AppColors.placeholderSage,
      );
    }

    int cartTotalAmount() => CartStore.instance.groupedByMerchant
        .fold<int>(0, (sum, group) => sum + group.subtotal);

    test(
      'CartStore.removeOrderedSnapshot menghapus hanya milik merchantId dan menjaga tambahan pasca-snapshot',
      () {
        final prodA1 = buildDemoProduct(
          id: 'prod-shared-a1',
          name: 'Rendang A1',
          merchantId: 'umkm-shared-a',
          merchantName: 'Dapur Shared A',
          district: 'Kuranji',
          price: 50000,
        );
        final prodB1 = buildDemoProduct(
          id: 'prod-shared-b1',
          name: 'Kopi B1',
          merchantId: 'umkm-shared-b',
          merchantName: 'Kedai Shared B',
          district: 'Nanggalo',
          price: 20000,
        );

        CartStore.instance.addItem(prodA1, quantity: 2);
        CartStore.instance.addItem(prodB1, quantity: 3);

        // Snapshot checkout untuk umkm-shared-a mencatat qty=2 untuk prod-shared-a1.
        // Sebelum konfirmasi, pelanggan menambahkan 1 unit lagi prod-shared-a1 (total 3).
        CartStore.instance.addItem(prodA1, quantity: 1);
        expect(CartStore.instance.quantityOf('prod-shared-a1'), 3);

        final removed = CartStore.instance.removeOrderedSnapshot(
          merchantId: 'umkm-shared-a',
          orderedQuantitiesByProductId: const {'prod-shared-a1': 2},
        );

        expect(removed, 2);
        // Sisa 1 unit yang ditambahkan setelah snapshot tetap dipertahankan!
        expect(CartStore.instance.quantityOf('prod-shared-a1'), 1);
        // Item milik UMKM lain tetap utuh!
        expect(CartStore.instance.quantityOf('prod-shared-b1'), 3);
        expect(CartStore.instance.groupedByMerchant.length, 2);
        expect(cartTotalAmount(), 50000 + 60000);
      },
    );

    testWidgets(
      'konfirmasi "Ya, sudah dikirim" menghapus hanya item UMKM yang dipesan meski dua UMKM berbagi nomor WhatsApp sama, dan menampilkan popup Pesanan Selesai',
      (tester) async {
        final launchedUris = <Uri>[];
        WhatsAppOrderLauncher.setTestOverrides(
          launcher: (uri) async {
            launchedUris.add(uri);
            return true;
          },
          // Kedua UMKM berbagi satu nomor WhatsApp sintetis uji coba yang sama
          phoneResolver: (_) => '6281200009999',
        );

        final prodA = buildDemoProduct(
          id: 'prod-shared-wa-a',
          name: 'Dendeng Balado A',
          merchantId: 'umkm-shared-wa-a',
          merchantName: 'Dapur Demo A',
          district: 'Lubuk Begalung',
          price: 45000,
        );
        final prodB = buildDemoProduct(
          id: 'prod-shared-wa-b',
          name: 'Kopi Susu B',
          merchantId: 'umkm-shared-wa-b',
          merchantName: 'Kedai Demo B',
          district: 'Nanggalo',
          price: 18000,
        );
        CartStore.instance.addItem(prodA, quantity: 2);
        CartStore.instance.addItem(prodB, quantity: 1);

        await pumpMainDemoApp(tester);

        // Pindah ke tab Keranjang
        await tester.tap(find.byKey(const Key('nav_tab_cart')));
        await tester.pumpAndSettle();

        // Tekan Pesan via WhatsApp untuk Dapur Demo A
        await tester.tap(
          find.byKey(const Key('cart_whatsapp_button_umkm-shared-wa-a')),
        );
        await tester.pumpAndSettle();
        expect(launchedUris.length, 1);

        // Simulasikan pengguna kembali dari aplikasi WhatsApp
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('wa_order_confirmation_dialog')),
          findsOneWidget,
        );
        expect(find.text('Sudah mengirim pesanan?'), findsOneWidget);
        expect(
          find.text(
            'Konfirmasi untuk menghapus produk yang telah dipesan dari keranjang.',
          ),
          findsOneWidget,
        );

        // Konfirmasi sudah dikirim
        await tester.tap(find.byKey(const Key('wa_confirm_sent_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Popup sukses Pesanan Selesai tampil
        expect(
          find.byKey(const Key('order_cleanup_success_popup')),
          findsOneWidget,
        );
        expect(find.text('Pesanan Selesai!'), findsOneWidget);
        expect(
          find.text('Produk yang telah dipesan dihapus dari keranjang.'),
          findsOneWidget,
        );

        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();

        // Hanya item Dapur Demo A yang dihapus; Kedai Demo B (dengan nomor WA sama) tetap utuh!
        expect(CartStore.instance.quantityOf('prod-shared-wa-a'), 0);
        expect(CartStore.instance.quantityOf('prod-shared-wa-b'), 1);
        expect(CartStore.instance.groupedByMerchant.length, 1);
        expect(cartTotalAmount(), 18000);

        // Resume ulang tidak boleh memicu dialog atau penghapusan ganda
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('wa_order_confirmation_dialog')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'memilih "Belum" atau gagal membuka WhatsApp mempertahankan seluruh isi keranjang tanpa popup sukses palsu',
      (tester) async {
        // 1. Uji gagal membuka WhatsApp
        WhatsAppOrderLauncher.setTestOverrides(
          launcher: (uri) async => false,
        );

        final brownies = SampleProducts.findById('prod-brownies-uni-rani')!;
        CartStore.instance.addItem(brownies, quantity: 2);

        await pumpMainDemoApp(tester);
        await tester.tap(find.byKey(const Key('nav_tab_cart')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('cart_whatsapp_button_umkm-dapur-uni-rani')),
        );
        await tester.pumpAndSettle();

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('wa_order_confirmation_dialog')),
          findsNothing,
        );
        expect(CartStore.instance.quantityOf('prod-brownies-uni-rani'), 2);

        // 2. Uji berhasil membuka WhatsApp lalu pengguna memilih "Belum"
        WhatsAppOrderLauncher.setTestOverrides(
          launcher: (uri) async => true,
        );

        await tester.tap(
          find.byKey(const Key('cart_whatsapp_button_umkm-dapur-uni-rani')),
        );
        await tester.pumpAndSettle();

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('wa_order_confirmation_dialog')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('wa_confirm_not_yet_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('order_cleanup_success_popup')),
          findsNothing,
        );
        expect(CartStore.instance.quantityOf('prod-brownies-uni-rani'), 2);
      },
    );
  });
}
