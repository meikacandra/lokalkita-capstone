import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lokal_kita/app.dart';
import 'package:lokal_kita/core/config/app_config.dart';
import 'package:lokal_kita/core/network/api_client.dart';
import 'package:lokal_kita/core/network/api_exception.dart';
import 'package:lokal_kita/core/routes/app_routes.dart';
import 'package:lokal_kita/core/services/app_services.dart';
import 'package:lokal_kita/core/storage/secure_token_storage.dart';
import 'package:lokal_kita/core/utils/wib_date_formatter.dart';
import 'package:lokal_kita/features/auth/state/demo_session.dart';
import 'package:lokal_kita/features/auth/validators/register_form_validator.dart';
import 'package:lokal_kita/features/cart/state/cart_store.dart';
import 'package:lokal_kita/features/catalog/data/sample_products.dart';

void main() {
  setUp(() {
    DemoSession.clear();
    CartStore.instance.clear();
    CartStore.instance.resetAccountScope();
    AppServices.reset();
  });

  tearDown(() {
    AppServices.reset();
    DemoSession.clear();
  });

  group('Phase 7A — AppConfig, ApiClient & Validators (Unit Tests)', () {
    test('normalizes API base URL without duplicate /api/v1 and rejects invalid scheme', () {
      expect(
        AppConfig.normalizeApiBaseUrl('http://10.0.2.2:3000'),
        'http://10.0.2.2:3000/api/v1',
      );
      expect(
        AppConfig.normalizeApiBaseUrl('http://127.0.0.1:3000/api/v1/'),
        'http://127.0.0.1:3000/api/v1',
      );
      expect(
        AppConfig.normalizeApiBaseUrl('https://api.lokalkita.id/api/v1/api/v1/'),
        'https://api.lokalkita.id/api/v1',
      );
      expect(
        () => AppConfig.normalizeApiBaseUrl('ftp://invalid.host'),
        throwsFormatException,
      );
    });

    test('WibDateFormatter converts UTC ISO-8601 explicitly to UTC+7 WIB', () {
      expect(
        WibDateFormatter.formatFromIso('2026-12-07T01:00:00.000Z'),
        '7 Des 2026, 08:00 WIB',
      );
      expect(
        WibDateFormatter.formatFromIso('2026-12-07T18:30:00.000Z'),
        '8 Des 2026, 01:30 WIB',
      );
    });

    test('RegisterFormValidator enforces bcrypt 72 UTF-8 byte password limit', () {
      final ascii72 = 'a' * 72;
      final ascii73 = 'a' * 73;
      final multiByte73 = 'é' * 37; // 74 UTF-8 bytes
      expect(RegisterFormValidator.validatePassword(ascii72), isNull);
      expect(RegisterFormValidator.validatePassword(ascii73), isNotNull);
      expect(RegisterFormValidator.validatePassword(multiByte73), isNotNull);
    });

    test('ApiClient encodes query params, attaches Bearer header, and distinguishes 401 vs 403', () async {
      Uri? capturedUri;
      String? capturedAuth;
      var expiredTriggered = 0;

      final mockHttp = MockClient((req) async {
        capturedUri = req.url;
        capturedAuth = req.headers['Authorization'];
        if (req.url.path.endsWith('/forbidden')) {
          return http.Response(
            jsonEncode({
              'success': false,
              'error': {
                'code': 'FORBIDDEN',
                'message': 'Akses ditolak.',
                'details': <dynamic>[],
              },
            }),
            403,
          );
        }
        if (req.url.path.endsWith('/expired')) {
          return http.Response(
            jsonEncode({
              'success': false,
              'error': {
                'code': 'TOKEN_EXPIRED',
                'message': 'Token kedaluwarsa.',
                'details': <dynamic>[],
              },
            }),
            401,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'data': {'ok': true}}),
          200,
        );
      });

      final client = ApiClient(
        baseUrl: 'http://127.0.0.1:3000/api/v1',
        httpClient: mockHttp,
        tokenProvider: () async => 'mock-jwt-token',
        onAuthExpired: (_) async {
          expiredTriggered++;
        },
      );

      final res = await client.getJson(
        '/products',
        queryParameters: {'search': 'uni rani', 'district': 'Padang Barat'},
      );
      expect(res['success'], isTrue);
      expect(capturedAuth, 'Bearer mock-jwt-token');
      expect(capturedUri?.queryParameters['search'], 'uni rani');
      expect(capturedUri?.queryParameters['district'], 'Padang Barat');

      await expectLater(
        () => client.getJson('/forbidden'),
        throwsA(isA<ApiException>().having((e) => e.isForbidden, 'isForbidden', isTrue)),
      );
      expect(expiredTriggered, 0);

      await expectLater(
        () => client.getJson('/expired'),
        throwsA(isA<ApiException>().having((e) => e.isAuthExpired, 'isAuthExpired', isTrue)),
      );
      expect(expiredTriggered, 1);
    });
  });

  group('Phase 7A — Online Auth, Session Restoration & Account Isolation (Mocked HTTP Widget Tests)', () {
    testWidgets('Online registration succeeds without auto-login and navigates to Login', (tester) async {
      Map<String, dynamic>? sentBody;
      final storage = InMemoryTokenStorage();
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/auth/register')) {
          sentBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'user': {
                  'id': '11111111-1111-4111-8111-111111111111',
                  'fullName': 'Nadia Putri',
                  'email': 'nadia@example.com',
                  'role': 'CUSTOMER',
                  'createdAt': '2026-12-18T10:00:00.000Z',
                },
                'message': 'Pendaftaran berhasil. Silakan masuk menggunakan akun Anda.',
              },
            }),
            201,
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

      await tester.pumpWidget(const LokalKitaApp(initialRoute: AppRoutes.register));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('register_full_name_field')),
        'Nadia Putri',
      );
      await tester.enterText(
        find.byKey(const Key('register_email_field')),
        'Nadia@Example.com',
      );
      await tester.enterText(
        find.byKey(const Key('register_password_field')),
        ' Rahasia123 ',
      );
      await tester.enterText(
        find.byKey(const Key('register_confirm_password_field')),
        ' Rahasia123 ',
      );

      final submitBtn = find.byKey(const Key('register_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(sentBody?['role'], isNull);
      expect(sentBody?['email'], 'nadia@example.com');
      // Password tidak di-trim sebelum dikirim ke server
      expect(sentBody?['password'], ' Rahasia123 ');
      expect(await storage.readAccessToken(), isNull);
      expect(find.text('Masuk Konsumen'), findsOneWidget);
    });

    testWidgets('Online login rejects ADMIN accounts and allows CUSTOMER login with account isolation', (tester) async {
      final storage = InMemoryTokenStorage();
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/auth/login')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (body['email'] == 'admin@lokalkita.id') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'admin-jwt-token-xyz',
                  'tokenType': 'Bearer',
                  'expiresIn': 86400,
                  'user': {
                    'id': '22222222-2222-4222-8222-222222222222',
                    'fullName': 'Admin LokalKita',
                    'email': 'admin@lokalkita.id',
                    'role': 'ADMIN',
                  },
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'accessToken': 'customer-jwt-token-123',
                'tokenType': 'Bearer',
                'expiresIn': 86400,
                'user': {
                  'id': '33333333-3333-4333-8333-333333333333',
                  'fullName': 'Nadia Putri',
                  'email': 'nadia@example.com',
                  'role': 'CUSTOMER',
                },
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      // Seed cart under a different user scope to verify isolation clears it on login
      CartStore.instance.switchAccountScope('online:other-user');
      CartStore.instance.addItem(SampleProducts.items.first, quantity: 2);
      expect(CartStore.instance.totalQuantity, 2);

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

      await tester.pumpWidget(const LokalKitaApp(initialRoute: AppRoutes.login));
      await tester.pumpAndSettle();

      // 1) ADMIN login must be rejected with clear message and NOT store token
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'admin@lokalkita.id',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'AdminPass123!',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(await storage.readAccessToken(), isNull);
      expect(find.textContaining('Akun Administrator'), findsOneWidget);
      expect(find.text('Masuk Konsumen'), findsOneWidget);

      // 2) CUSTOMER login succeeds, stores token, clears previous account cart, opens Home without Demo notice
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'nadia@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'CustomerPass123!',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(await storage.readAccessToken(), 'customer-jwt-token-123');
      expect(CartStore.instance.totalQuantity, 0);
      expect(find.text('Mode demo · Menggunakan data contoh'), findsNothing);
      expect(find.byKey(const Key('consumer_bottom_nav')), findsOneWidget);

      // 3) Logout clears token and returns to Login
      await tester.tap(find.byKey(const Key('consumer_logout_button')));
      await tester.pumpAndSettle();
      expect(await storage.readAccessToken(), isNull);
      expect(find.text('Masuk Konsumen'), findsOneWidget);
    });

    testWidgets('SessionGate restores valid session, handles expired token, and keeps token on network error', (tester) async {
      final storage = InMemoryTokenStorage();
      await storage.writeAccessToken('valid-token-123');

      var mode = 'network_error';
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/auth/me')) {
          if (mode == 'network_error') {
            throw http.ClientException('Offline');
          }
          if (mode == 'expired') {
            return http.Response(
              jsonEncode({
                'success': false,
                'error': {
                  'code': 'TOKEN_EXPIRED',
                  'message': 'Sesi Anda telah kedaluwarsa.',
                  'details': <dynamic>[],
                },
              }),
              401,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': '44444444-4444-4444-8444-444444444444',
                'fullName': 'Nadia Putri',
                'email': 'nadia@example.com',
                'role': 'CUSTOMER',
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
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

      // 1) Network error preserves stored token and shows Retry button
      await tester.pumpWidget(const LokalKitaApp());
      await tester.pumpAndSettle();
      expect(find.text('Gagal Memeriksa Sesi'), findsOneWidget);
      expect(await storage.readAccessToken(), 'valid-token-123');

      // 2) Retry when server succeeds restores session to Home
      mode = 'ok';
      await tester.tap(find.byKey(const Key('session_restore_retry_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('consumer_bottom_nav')), findsOneWidget);

      // 3) Expired token clears stored token and redirects to Login
      mode = 'expired';
      await AppServices.instance.sessionController!.restoreSession();
      expect(await storage.readAccessToken(), isNull);
    });
  });
}
