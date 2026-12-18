import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lokal_kita/core/config/app_config.dart';
import 'package:lokal_kita/core/services/app_services.dart';
import 'package:lokal_kita/core/storage/secure_token_storage.dart';
import 'package:lokal_kita/core/theme/app_colors.dart';
import 'package:lokal_kita/core/theme/app_theme.dart';
import 'package:lokal_kita/features/auth/state/demo_session.dart';
import 'package:lokal_kita/features/cart/models/cart_validation_models.dart';
import 'package:lokal_kita/features/cart/services/whatsapp_order_launcher.dart';
import 'package:lokal_kita/features/cart/state/cart_store.dart';
import 'package:lokal_kita/features/catalog/models/product.dart';
import 'package:lokal_kita/features/consumer/presentation/tabs/cart_tab.dart';

const String _merchantId = '11111111-1111-4111-8111-111111111111';
const String _prod1Id = '33333333-3333-4333-8333-333333333331';
const String _prod2Id = '33333333-3333-4333-8333-333333333332';

Product _makeProduct({
  required String id,
  required String name,
  required int price,
  String unit = 'kotak',
  ProductStockStatus status = ProductStockStatus.available,
}) {
  return Product(
    id: id,
    name: name,
    price: price,
    unit: unit,
    merchantId: _merchantId,
    merchantName: 'Dapur Uni Rani',
    merchantInitials: 'UR',
    district: 'Pauh',
    category: 'Kue & Roti',
    stockStatus: status,
    updatedAt: '7 Des 2026, 08:00 WIB',
    description: 'Produk uji.',
    placeholderColor: AppColors.placeholderSage,
  );
}

void main() {
  setUp(() {
    DemoSession.clear();
    CartStore.instance.clear();
    CartStore.instance.resetAccountScope();
    AppServices.reset();
    WhatsAppOrderLauncher.resetTestOverrides();
  });

  tearDown(() {
    WhatsAppOrderLauncher.resetTestOverrides();
    AppServices.reset();
    CartStore.instance.clear();
  });

  group('Phase 7D — Cart Limits & Canonical Verified WhatsApp Template (Unit Tests)', () {
    test('enforces max 99 quantity per item, max 50 distinct items per merchant, and blocks non-orderable items', () {
      final oos = _makeProduct(
        id: '33333333-3333-4333-8333-333333333991',
        name: 'Habis',
        price: 10000,
        status: ProductStockStatus.outOfStock,
      );
      final unknown = _makeProduct(
        id: '33333333-3333-4333-8333-333333333992',
        name: 'Unknown',
        price: 10000,
        status: ProductStockStatus.unknown,
      );
      expect(CartStore.instance.addItem(oos), isFalse);
      expect(CartStore.instance.addItem(unknown), isFalse);

      final p1 = _makeProduct(id: _prod1Id, name: 'Brownies', price: 45000);
      expect(CartStore.instance.addItem(p1, quantity: 99), isTrue);
      expect(CartStore.instance.addItem(p1, quantity: 1), isFalse);
      CartStore.instance.incrementQuantity(_prod1Id);
      expect(CartStore.instance.quantityOf(_prod1Id), 99);

      CartStore.instance.clear();
      for (var i = 0; i < 50; i++) {
        final ok = CartStore.instance.addItem(
          _makeProduct(
            id: '33333333-3333-4333-8333-${(i + 1).toString().padLeft(12, '0')}',
            name: 'Item $i',
            price: 10000,
          ),
        );
        expect(ok, isTrue);
      }
      final fiftyFirst = CartStore.instance.addItem(
        _makeProduct(
          id: '33333333-3333-4333-8333-000000000051',
          name: 'Item 51',
          price: 10000,
        ),
      );
      expect(fiftyFirst, isFalse);
    });

    test('builds exact canonical verified WhatsApp message & safely encodes URI once without double-encoding', () {
      const validated = ValidatedCartResponse(
        validatedAt: null,
        merchant: ValidatedCartMerchant(
          id: _merchantId,
          name: 'Dapur Uni Rani',
          district: 'Pauh',
          whatsappNumber: '6281200000001',
        ),
        items: [
          ValidatedCartItem(
            productId: _prod1Id,
            name: 'Brownies Cokelat Panggang',
            quantity: 2,
            unit: 'kotak',
            unitPrice: 45000,
            lineSubtotal: 90000,
            availabilityStatus: ProductStockStatus.available,
          ),
          ValidatedCartItem(
            productId: _prod2Id,
            name: 'Bolu Pisang Raja Lembut',
            quantity: 1,
            unit: 'kotak',
            unitPrice: 35000,
            lineSubtotal: 35000,
            availabilityStatus: ProductStockStatus.limited,
          ),
        ],
        merchantSubtotal: 125000,
      );

      final draft = WhatsAppOrderLauncher.buildVerifiedOrderDraft(validated);
      expect(
        draft,
        'Halo Kak, saya menemukan produk Dapur Uni Rani melalui LokalKita dan ingin memesan:\n'
        '\n'
        '1. Brownies Cokelat Panggang\n'
        '   2 kotak × Rp45.000 = Rp90.000\n'
        '2. Bolu Pisang Raja Lembut\n'
        '   1 kotak × Rp35.000 = Rp35.000\n'
        '\n'
        'Perkiraan subtotal: Rp125.000\n'
        '\n'
        'Mohon konfirmasi ketersediaan produk, harga akhir, dan informasi pembayarannya.\n'
        '\n'
        'Terima kasih.',
      );

      final uri = WhatsAppOrderLauncher.buildVerifiedWhatsAppUri(validated);
      expect(uri, isNotNull);
      expect(uri!.host, 'wa.me');
      expect(uri.path, '/6281200000001');
      expect(uri.toString().contains('%25'), isFalse);
      expect(uri.queryParameters['text'], draft);
    });
  });

  group('Phase 7D — Online Cart Validation, PRICE_CHANGED Dialog & Guards (Mocked HTTP Widget Tests)', () {
    testWidgets('handles PRICE_CHANGED cancel vs accept + revalidation, launches verified WhatsApp, and preserves cart', (tester) async {
      tester.view.physicalSize = const Size(390, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final launchedUris = <Uri>[];
      WhatsAppOrderLauncher.setTestOverrides(
        launcher: (uri) async {
          launchedUris.add(uri);
          return true;
        },
      );

      final storage = InMemoryTokenStorage();
      await storage.writeAccessToken('customer-token');

      final receivedPayloads = <Map<String, dynamic>>[];
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/cart/validate')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          receivedPayloads.add(body);
          final items = body['items'] as List<dynamic>;
          final firstDisplayed = (items[0] as Map<String, dynamic>)['displayedUnitPrice'];

          if (firstDisplayed == 45000) {
            return http.Response(
              jsonEncode({
                'success': false,
                'error': {
                  'code': 'PRICE_CHANGED',
                  'message': 'Harga beberapa produk telah diperbarui.',
                  'details': [
                    {
                      'productId': _prod1Id,
                      'productName': 'Brownies Cokelat Panggang',
                      'reason': 'PRICE_CHANGED',
                      'displayedUnitPrice': 45000,
                      'currentUnitPrice': 48000,
                      'quantity': 2,
                      'updatedLineSubtotal': 96000,
                    },
                  ],
                  'updatedSummary': {
                    'merchantId': _merchantId,
                    'merchantSubtotal': 131000,
                  },
                },
              }),
              409,
            );
          }

          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'validatedAt': '2026-12-18T11:00:00.000Z',
                'merchant': {
                  'id': _merchantId,
                  'name': 'Dapur Uni Rani',
                  'district': 'Pauh',
                  'whatsappNumber': '6281200000001',
                },
                'items': [
                  {
                    'productId': _prod1Id,
                    'name': 'Brownies Cokelat Panggang',
                    'quantity': 2,
                    'unit': 'kotak',
                    'unitPrice': 48000,
                    'lineSubtotal': 96000,
                    'availabilityStatus': 'READY_STOCK',
                    'availabilityUpdatedAt': '2026-12-07T01:00:00.000Z',
                  },
                  {
                    'productId': _prod2Id,
                    'name': 'Bolu Pisang Raja Lembut',
                    'quantity': 1,
                    'unit': 'kotak',
                    'unitPrice': 35000,
                    'lineSubtotal': 35000,
                    'availabilityStatus': 'LIMITED_STOCK',
                    'availabilityUpdatedAt': '2026-12-07T02:15:00.000Z',
                  },
                ],
                'merchantSubtotal': 131000,
              },
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      AppServices.configure(
        AppServices.build(
          config: const AppConfig(
            mode: AppMode.online,
            apiBaseUrl: 'http://127.0.0.1:3000/api/v1',
          ),
          httpClient: mockHttp,
          tokenStorage: storage,
        ),
      );

      CartStore.instance.addItem(
        _makeProduct(id: _prod1Id, name: 'Brownies Cokelat Panggang', price: 45000),
        quantity: 2,
      );
      CartStore.instance.addItem(
        _makeProduct(
          id: _prod2Id,
          name: 'Bolu Pisang Raja Lembut',
          price: 35000,
          status: ProductStockStatus.limited,
        ),
        quantity: 1,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: CartTab(onAddProducts: () {})),
        ),
      );
      await tester.pumpAndSettle();

      // 1) Tap order -> triggers 409 PRICE_CHANGED dialog; Cancel MUST NOT launch WhatsApp
      await tester.tap(find.byKey(const Key('cart_whatsapp_button_$_merchantId')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('price_changed_dialog')), findsOneWidget);
      expect(find.textContaining('Rp48.000'), findsOneWidget);
      expect(find.textContaining('Rp131.000'), findsOneWidget);

      await tester.tap(find.byKey(const Key('price_changed_cancel_button')));
      await tester.pumpAndSettle();

      expect(launchedUris, isEmpty);
      expect(CartStore.instance.groupByMerchantId(_merchantId)?.subtotal, 125000);

      // 2) Tap order again -> Accept updated price -> updates local cart, revalidates with 48000, opens WhatsApp
      await tester.tap(find.byKey(const Key('cart_whatsapp_button_$_merchantId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('price_changed_accept_button')));
      await tester.pumpAndSettle();

      expect(receivedPayloads.length, 3);
      expect(
        ((receivedPayloads.last['items'] as List)[0] as Map)['displayedUnitPrice'],
        48000,
      );
      expect(launchedUris.length, 1);
      expect(launchedUris.first.path, '/6281200000001');
      expect(launchedUris.first.queryParameters['text'], contains('Perkiraan subtotal: Rp131.000'));
      // Cart remains intact after WhatsApp launch
      expect(CartStore.instance.totalQuantity, 3);
      expect(CartStore.instance.groupByMerchantId(_merchantId)?.subtotal, 131000);
    });

    testWidgets('blocks WhatsApp on PRODUCT_UNAVAILABLE, network error, duplicate taps, and stale cart mutation during validation', (tester) async {
      tester.view.physicalSize = const Size(390, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var launchCount = 0;
      WhatsAppOrderLauncher.setTestOverrides(
        launcher: (_) async {
          launchCount++;
          return true;
        },
      );

      final storage = InMemoryTokenStorage();
      await storage.writeAccessToken('customer-token');

      var scenario = 'unavailable';
      var validateCalls = 0;
      Completer<http.Response>? inFlightCompleter;

      final mockHttp = MockClient((req) async {
        validateCalls++;
        if (scenario == 'unavailable') {
          return http.Response(
            jsonEncode({
              'success': false,
              'error': {
                'code': 'PRODUCT_UNAVAILABLE',
                'message': 'Produk sedang habis dan tidak dapat dipesan.',
                'details': [
                  {
                    'productId': _prod1Id,
                    'productName': 'Brownies Cokelat Panggang',
                    'reason': 'PRODUCT_UNAVAILABLE',
                    'availabilityStatus': 'OUT_OF_STOCK',
                  },
                ],
              },
            }),
            409,
          );
        }
        if (scenario == 'network') {
          throw http.ClientException('Offline');
        }
        return inFlightCompleter!.future;
      });

      AppServices.configure(
        AppServices.build(
          config: const AppConfig(
            mode: AppMode.online,
            apiBaseUrl: 'http://127.0.0.1:3000/api/v1',
          ),
          httpClient: mockHttp,
          tokenStorage: storage,
        ),
      );

      CartStore.instance.addItem(
        _makeProduct(id: _prod1Id, name: 'Brownies Cokelat Panggang', price: 45000),
        quantity: 1,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: CartTab(onAddProducts: () {})),
        ),
      );
      await tester.pumpAndSettle();

      // 1) PRODUCT_UNAVAILABLE blocks WhatsApp & identifies affected product
      await tester.tap(find.byKey(const Key('cart_whatsapp_button_$_merchantId')));
      await tester.pumpAndSettle();
      expect(launchCount, 0);
      expect(find.textContaining('Brownies Cokelat Panggang'), findsWidgets);

      // 2) Network failure blocks unverified WhatsApp ordering
      scenario = 'network';
      await tester.tap(find.byKey(const Key('cart_whatsapp_button_$_merchantId')));
      await tester.pumpAndSettle();
      expect(launchCount, 0);

      // 3) Duplicate taps ignored while in-flight + cart mutation during validation blocks stale WhatsApp launch
      scenario = 'slow';
      inFlightCompleter = Completer<http.Response>();
      final callsBefore = validateCalls;

      await tester.tap(find.byKey(const Key('cart_whatsapp_button_$_merchantId')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cart_whatsapp_button_$_merchantId')));
      await tester.pump();
      expect(validateCalls, callsBefore + 1);

      // Mutate cart while validation is still in flight
      CartStore.instance.incrementQuantity(_prod1Id);
      await tester.pump();

      // Complete validation with old quantity=1 response -> MUST NOT launch WhatsApp!
      inFlightCompleter.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'validatedAt': '2026-12-18T11:00:00.000Z',
              'merchant': {
                'id': _merchantId,
                'name': 'Dapur Uni Rani',
                'district': 'Pauh',
                'whatsappNumber': '6281200000001',
              },
              'items': [
                {
                  'productId': _prod1Id,
                  'name': 'Brownies Cokelat Panggang',
                  'quantity': 1,
                  'unit': 'kotak',
                  'unitPrice': 45000,
                  'lineSubtotal': 45000,
                  'availabilityStatus': 'READY_STOCK',
                },
              ],
              'merchantSubtotal': 45000,
            },
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();

      expect(launchCount, 0);
      expect(find.textContaining('Isi keranjang berubah'), findsOneWidget);
    });
  });
}
