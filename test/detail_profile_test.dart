import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lokal_kita/core/config/app_config.dart';
import 'package:lokal_kita/core/routes/app_routes.dart';
import 'package:lokal_kita/core/services/app_services.dart';
import 'package:lokal_kita/core/storage/secure_token_storage.dart';
import 'package:lokal_kita/core/theme/app_theme.dart';
import 'package:lokal_kita/features/auth/state/demo_session.dart';
import 'package:lokal_kita/features/cart/services/whatsapp_order_launcher.dart';
import 'package:lokal_kita/features/cart/state/cart_store.dart';
import 'package:lokal_kita/features/catalog/presentation/merchant_profile_screen.dart';
import 'package:lokal_kita/features/catalog/presentation/product_detail_screen.dart';

const String _merchantUuid = '11111111-1111-4111-8111-111111111177';
const String _productUuid1 = '33333333-3333-4333-8333-333333333371';
const String _productUuid2 = '33333333-3333-4333-8333-333333333372';
const String _missingUuid = '99999999-9999-4999-8999-999999999999';

void main() {
  setUp(() {
    DemoSession.clear();
    CartStore.instance.clear();
    AppServices.reset();
    WhatsAppOrderLauncher.resetTestOverrides();
  });

  tearDown(() {
    WhatsAppOrderLauncher.resetTestOverrides();
    AppServices.reset();
    DemoSession.clear();
  });

  group('Phase 7C — Dynamic Product Detail & UMKM Profile (Mocked HTTP Widget Tests)', () {
    testWidgets('ProductDetail loads fresh API data by UUID, shows unit & WIB timestamp, navigates to UMKM profile, and adds to cart', (tester) async {
      tester.view.physicalSize = const Size(390, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Uri? launchedWaUri;
      WhatsAppOrderLauncher.setTestOverrides(
        launcher: (uri) async {
          launchedWaUri = uri;
          return true;
        },
      );

      final storage = InMemoryTokenStorage();
      await storage.writeAccessToken('valid-token');

      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/products/$_productUuid1')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': _productUuid1,
                'name': 'Rendang Daging Sapi 250g',
                'description': 'Rendang daging sapi dimasak 6 jam dengan bumbu Minang asli.',
                'price': 85000,
                'unit': 'bungkus',
                'imageUrl': null,
                'availabilityStatus': 'PRE_ORDER',
                'availabilityUpdatedAt': '2026-12-07T01:45:00.000Z',
                'category': {'id': '22222222-2222-4222-8222-222222222221', 'name': 'Makanan'},
                'merchant': {
                  'id': _merchantUuid,
                  'name': 'Rendang Mak Cik',
                  'initials': 'RM',
                  'district': 'Kuranji',
                  'logoUrl': null,
                },
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/umkm/$_merchantUuid')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': _merchantUuid,
                'name': 'Rendang Mak Cik',
                'initials': 'RM',
                'story': 'Resep turun-temurun keluarga Kuranji sejak 2015.',
                'district': 'Kuranji',
                'address': 'Jl. By Pass Kuranji No. 15, Padang',
                'whatsappNumber': '6281200000077',
                'logoUrl': null,
                'activeProductCount': 2,
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/umkm/$_merchantUuid/products')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': _productUuid1,
                  'name': 'Rendang Daging Sapi 250g',
                  'description': 'Rendang daging sapi.',
                  'price': 85000,
                  'unit': 'bungkus',
                  'imageUrl': null,
                  'availabilityStatus': 'PRE_ORDER',
                  'availabilityUpdatedAt': '2026-12-07T01:45:00.000Z',
                  'category': {'id': '22222222-2222-4222-8222-222222222221', 'name': 'Makanan'},
                  'merchant': {
                    'id': _merchantUuid,
                    'name': 'Rendang Mak Cik',
                    'initials': 'RM',
                    'district': 'Kuranji',
                  },
                },
                {
                  'id': _productUuid2,
                  'name': 'Dendeng Batokok',
                  'description': 'Dendeng sapi tipis renyah.',
                  'price': 75000,
                  'unit': 'kotak',
                  'imageUrl': null,
                  'availabilityStatus': 'READY_STOCK',
                  'availabilityUpdatedAt': '2026-12-07T02:00:00.000Z',
                  'category': {'id': '22222222-2222-4222-8222-222222222221', 'name': 'Makanan'},
                  'merchant': {
                    'id': _merchantUuid,
                    'name': 'Rendang Mak Cik',
                    'initials': 'RM',
                    'district': 'Kuranji',
                  },
                },
              ],
              'meta': {'page': 1, 'limit': 20, 'total': 2, 'totalPages': 1},
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {'code': 'NOT_FOUND', 'message': 'Tidak ditemukan.', 'details': <dynamic>[]},
          }),
          404,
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

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          routes: AppRoutes.routes,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: const ProductDetailScreen(productId: _productUuid1),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rendang Daging Sapi 250g'), findsOneWidget);
      expect(find.text('Rp85.000'), findsOneWidget);
      expect(find.text('/ bungkus'), findsOneWidget);
      expect(find.text('Pre-order'), findsOneWidget);
      expect(find.textContaining('7 Des 2026, 08:45 WIB'), findsOneWidget);

      // Navigate to UMKM Profile
      await tester.ensureVisible(
        find.byKey(const Key('product_detail_merchant_profile_button')),
      );
      await tester.tap(
        find.byKey(const Key('product_detail_merchant_profile_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rendang Mak Cik'), findsOneWidget);
      expect(find.text('Resep turun-temurun keluarga Kuranji sejak 2015.'), findsOneWidget);
      expect(find.text('Dendeng Batokok'), findsOneWidget);

      // Chat WhatsApp uses live server phone number (6281200000077)
      await tester.tap(find.byKey(const Key('merchant_profile_chat_wa_button')));
      await tester.pumpAndSettle();
      expect(launchedWaUri?.path, '/6281200000077');

      // Add Dendeng Batokok from merchant profile catalog to CartStore
      await tester.ensureVisible(
        find.byKey(const Key('product_card_add_$_productUuid2')),
      );
      await tester.tap(
        find.byKey(const Key('product_card_add_$_productUuid2')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pumpAndSettle();
      expect(CartStore.instance.quantityOf(_productUuid2), 1);
    });

    testWidgets('ProductDetail and MerchantProfile show clean 404 not-found states for inactive/missing records', (tester) async {
      final storage = InMemoryTokenStorage();
      await storage.writeAccessToken('valid-token');
      final mockHttp = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {'code': 'NOT_FOUND', 'message': 'Data tidak ditemukan.', 'details': <dynamic>[]},
          }),
          404,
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

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const ProductDetailScreen(productId: _missingUuid),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('tidak ditemukan'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MerchantProfileScreen(merchantId: _missingUuid),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Profil UMKM tidak ditemukan'), findsOneWidget);
    });
  });
}
