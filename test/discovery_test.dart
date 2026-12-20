import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lokal_kita/app.dart';
import 'package:lokal_kita/core/config/app_config.dart';
import 'package:lokal_kita/core/routes/app_routes.dart';
import 'package:lokal_kita/core/services/app_services.dart';
import 'package:lokal_kita/core/storage/secure_token_storage.dart';
import 'package:lokal_kita/features/auth/state/demo_session.dart';
import 'package:lokal_kita/features/cart/state/cart_store.dart';
import 'package:lokal_kita/features/catalog/data/sample_merchants.dart';
import 'package:lokal_kita/features/catalog/models/product.dart';

Map<String, dynamic> _productJson({
  required String id,
  required String name,
  required int price,
  String unit = 'kotak',
  String status = 'READY_STOCK',
  String district = 'Pauh',
  String merchantId = '11111111-1111-4111-8111-111111111111',
  String merchantName = 'Dapur Uni Rani',
  String categoryId = '22222222-2222-4222-8222-222222222222',
  String categoryName = 'Kue & Roti',
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'description': 'Deskripsi produk $name.',
    'price': price,
    'unit': unit,
    'imageUrl': null,
    'availabilityStatus': status,
    'availabilityUpdatedAt': '2026-12-07T01:00:00.000Z',
    'category': {'id': categoryId, 'name': categoryName},
    'merchant': {
      'id': merchantId,
      'name': merchantName,
      'initials': 'UR',
      'district': district,
      'logoUrl': null,
    },
  };
}

void main() {
  setUp(() {
    DemoSession.clear();
    CartStore.instance.clear();
    AppServices.reset();
  });

  tearDown(() {
    AppServices.reset();
    DemoSession.clear();
  });

  group('Phase 7B — Models & Availability Status Mapping (Unit Tests)', () {
    test('Product.fromApiJson parses UUID, integer price, unit, WIB timestamp, and all 4 statuses + unknown', () {
      final ready = Product.fromApiJson(
        _productJson(
          id: '33333333-3333-4333-8333-333333333331',
          name: 'Brownies Server',
          price: 45000,
          unit: 'kotak',
          status: 'READY_STOCK',
        ),
      );
      expect(ready.stockStatus, ProductStockStatus.available);
      expect(ready.stockStatus.isOrderable, isTrue);
      expect(ready.unit, 'kotak');
      expect(ready.updatedAt, '7 Des 2026, 08:00 WIB');

      final preOrder = Product.fromApiJson(
        _productJson(
          id: '33333333-3333-4333-8333-333333333332',
          name: 'Totebag Tenun',
          price: 65000,
          unit: 'pcs',
          status: 'PRE_ORDER',
        ),
      );
      expect(preOrder.stockStatus, ProductStockStatus.preOrder);
      expect(preOrder.stockStatus.label, 'Pre-order');
      expect(preOrder.stockStatus.isOrderable, isTrue);

      final outOfStock = Product.fromApiJson(
        _productJson(
          id: '33333333-3333-4333-8333-333333333333',
          name: 'Keripik Habis',
          price: 28000,
          status: 'OUT_OF_STOCK',
        ),
      );
      expect(outOfStock.stockStatus, ProductStockStatus.outOfStock);
      expect(outOfStock.stockStatus.isOrderable, isFalse);

      final unknown = Product.fromApiJson(
        _productJson(
          id: '33333333-3333-4333-8333-333333333334',
          name: 'Status Baru',
          price: 10000,
          status: 'FUTURE_STATUS',
        ),
      );
      expect(unknown.stockStatus, ProductStockStatus.unknown);
      expect(unknown.stockStatus.isOrderable, isFalse);
    });

    test('MerchantContact.fromApiJson parses profile & derives initials fallback when null', () {
      final merchant = MerchantContact.fromApiJson({
        'id': '11111111-1111-4111-8111-111111111111',
        'name': 'Kopi Ranah Minang',
        'initials': null,
        'story': 'Cerita usaha kopi lokal.',
        'district': 'Padang Barat',
        'address': 'Jl. Khatib Sulaiman No. 42',
        'whatsappNumber': '6281200000002',
        'logoUrl': null,
        'activeProductCount': 3,
      });
      expect(merchant.initials, 'KR');
      expect(merchant.logoUrl, isNull);
      expect(merchant.activeProductCount, 3);
    });
  });

  group('Phase 7B — Dynamic Home & Paginated Catalog (Mocked HTTP Widget Tests)', () {
    testWidgets('Home loads dynamic server data (including PRE_ORDER & OUT_OF_STOCK) and handles retry on error', (tester) async {
      tester.view.physicalSize = const Size(390, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = InMemoryTokenStorage();
      await storage.writeAccessToken('valid-token');
      var failHomeOnce = true;

      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/home')) {
          if (failHomeOnce) {
            failHomeOnce = false;
            throw http.ClientException('Offline');
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'featuredDistrict': {
                  'name': 'Kuranji',
                  'activeMerchantCount': 2,
                  'activeProductCount': 4,
                },
                'featuredMerchant': {
                  'id': '11111111-1111-4111-8111-111111111199',
                  'name': 'Rendang Mak Cik',
                  'initials': 'RM',
                  'district': 'Kuranji',
                  'logoUrl': null,
                  'activeProductCount': 2,
                },
                'categories': [
                  {'id': '22222222-2222-4222-8222-222222222221', 'name': 'Makanan'},
                  {'id': '22222222-2222-4222-8222-222222222225', 'name': 'Kerajinan'},
                ],
                'featuredProducts': [
                  _productJson(
                    id: '33333333-3333-4333-8333-333333333391',
                    name: 'Totebag Songket Server',
                    price: 65000,
                    unit: 'pcs',
                    status: 'PRE_ORDER',
                    district: 'Kuranji',
                    merchantName: 'Rendang Mak Cik',
                  ),
                  _productJson(
                    id: '33333333-3333-4333-8333-333333333392',
                    name: 'Keripik Habis Server',
                    price: 28000,
                    status: 'OUT_OF_STOCK',
                    district: 'Kuranji',
                    merchantName: 'Rendang Mak Cik',
                  ),
                ],
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/categories')) {
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
          );
        }
        if (req.url.path.endsWith('/districts')) {
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [],
            'meta': {'page': 1, 'limit': 20, 'total': 0, 'totalPages': 0},
          }),
          200,
        );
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

      await tester.pumpWidget(const LokalKitaApp(initialRoute: AppRoutes.home));
      await tester.pumpAndSettle();

      // Network error is shown without falling back to demo products
      expect(find.byKey(const Key('home_retry_button')), findsOneWidget);
      expect(find.text('Brownies Cokelat Panggang'), findsNothing);

      // Retry loads real dynamic server home data
      await tester.tap(find.byKey(const Key('home_retry_button')));
      await tester.pumpAndSettle();

      expect(find.text('Kecamatan Kuranji'), findsOneWidget);
      expect(find.text('Rendang Mak Cik'), findsOneWidget);
      expect(find.text('Totebag Songket Server'), findsOneWidget);
      expect(find.text('Pre-order'), findsOneWidget);

      // OUT_OF_STOCK add button is disabled
      final oosAddBtn = tester.widget<IconButton>(
        find.byKey(const Key('product_card_add_33333333-3333-4333-8333-333333333392')),
      );
      expect(oosAddBtn.onPressed, isNull);
    });

    testWidgets('Catalog supports server-side search, combined filters with categoryId UUID, pagination, and stale-response protection', (tester) async {
      tester.view.physicalSize = const Size(390, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = InMemoryTokenStorage();
      await storage.writeAccessToken('valid-token');
      final recordedQueries = <Map<String, String>>[];
      final slowFirstSearch = Completer<http.Response>();

      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/home')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'featuredDistrict': null,
                'featuredMerchant': null,
                'categories': [],
                'featuredProducts': [],
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/categories')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': '22222222-2222-4222-8222-222222222223',
                  'name': 'Minuman',
                  'activeProductCount': 2,
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/districts')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'name': 'Padang Barat', 'activeMerchantCount': 1, 'activeProductCount': 2},
                {'name': 'Pauh', 'activeMerchantCount': 1, 'activeProductCount': 1},
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/products')) {
          recordedQueries.add(Map<String, String>.from(req.url.queryParameters));
          final page = req.url.queryParameters['page'] ?? '1';
          final search = req.url.queryParameters['search'];

          if (search == 'lambat') {
            return slowFirstSearch.future;
          }
          if (search == 'cepat') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  _productJson(
                    id: '33333333-3333-4333-8333-333333333409',
                    name: 'Hasil Cepat Terbaru',
                    price: 22000,
                  ),
                ],
                'meta': {'page': 1, 'limit': 20, 'total': 1, 'totalPages': 1},
              }),
              200,
            );
          }

          if (page == '2') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  _productJson(
                    id: '33333333-3333-4333-8333-333333333402',
                    name: 'Produk Halaman 2',
                    price: 30000,
                  ),
                ],
                'meta': {'page': 2, 'limit': 20, 'total': 2, 'totalPages': 2},
              }),
              200,
            );
          }

          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                _productJson(
                  id: '33333333-3333-4333-8333-333333333401',
                  name: 'Produk Halaman 1',
                  price: 22000,
                  district: 'Padang Barat',
                  categoryId: '22222222-2222-4222-8222-222222222223',
                  categoryName: 'Minuman',
                ),
              ],
              'meta': {'page': 1, 'limit': 20, 'total': 2, 'totalPages': 2},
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

      await tester.pumpWidget(const LokalKitaApp(initialRoute: AppRoutes.home));
      await tester.pumpAndSettle();

      // Switch to Catalog tab
      await tester.tap(find.byKey(const Key('nav_tab_catalog')));
      await tester.pumpAndSettle();

      expect(find.text('Produk Halaman 1'), findsOneWidget);
      expect(find.byKey(const Key('catalog_load_more_button')), findsOneWidget);

      // Load page 2 pagination
      await tester.ensureVisible(find.byKey(const Key('catalog_load_more_button')));
      await tester.tap(find.byKey(const Key('catalog_load_more_button')));
      await tester.pumpAndSettle();

      expect(find.text('Produk Halaman 1'), findsOneWidget);
      expect(find.text('Produk Halaman 2'), findsOneWidget);

      // Select Padang Barat + Minuman -> sends district & categoryId UUID to API
      await tester.tap(find.byKey(const Key('catalog_district_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Padang Barat').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalog_category_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Minuman').last);
      await tester.pumpAndSettle();

      expect(
        recordedQueries.any(
          (q) =>
              q['district'] == 'Padang Barat' &&
              q['categoryId'] == '22222222-2222-4222-8222-222222222223',
        ),
        isTrue,
      );

      // Stale search response protection: slow query 'lambat' resolves AFTER faster query 'cepat'
      await tester.enterText(find.byKey(const Key('catalog_search_field')), 'lambat');
      await tester.pump(const Duration(milliseconds: 400));

      await tester.enterText(find.byKey(const Key('catalog_search_field')), 'cepat');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('Hasil Cepat Terbaru'), findsOneWidget);

      // Now complete the old stale request -> must NOT overwrite newer results!
      slowFirstSearch.complete(
        http.Response(
          jsonEncode({
            'success': true,
            'data': [
              _productJson(
                id: '33333333-3333-4333-8333-333333333499',
                name: 'Hasil Basi Lambat',
                price: 10000,
              ),
            ],
            'meta': {'page': 1, 'limit': 20, 'total': 1, 'totalPages': 1},
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hasil Cepat Terbaru'), findsOneWidget);
      expect(find.text('Hasil Basi Lambat'), findsNothing);
    });
  });
}
