import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/state/session_controller.dart';
import '../../features/cart/services/cart_validation_service.dart';
import '../../features/catalog/data/discovery_repository.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../routes/app_routes.dart';
import '../storage/secure_token_storage.dart';

/// Wadah dependency ringan untuk memisahkan Demo Mode dan Online Mode secara eksplisit.
class AppServices {
  AppServices._({
    required this.config,
    required this.navigatorKey,
    this.tokenStorage,
    this.apiClient,
    this.authRepository,
    this.sessionController,
    this.discoveryRepository,
    this.cartValidationService,
  });

  static AppServices _instance = _buildDefault();

  static AppServices get instance => _instance;

  final AppConfig config;
  final GlobalKey<NavigatorState> navigatorKey;
  final TokenStorage? tokenStorage;
  final ApiClient? apiClient;
  final AuthRepository? authRepository;
  final SessionController? sessionController;
  final DiscoveryRepository? discoveryRepository;
  final CartValidationService? cartValidationService;

  bool get isDemo => config.isDemo;
  bool get isOnline => config.isOnline;

  static AppServices _buildDefault() {
    return build(config: AppConfig.fromEnvironment());
  }

  /// Membangun instance `AppServices` baru (berguna untuk produksi maupun test injection).
  static AppServices build({
    required AppConfig config,
    http.Client? httpClient,
    TokenStorage? tokenStorage,
    GlobalKey<NavigatorState>? navigatorKey,
  }) {
    final navKey = navigatorKey ?? GlobalKey<NavigatorState>();
    if (config.isDemo) {
      return AppServices._(
        config: config,
        navigatorKey: navKey,
      );
    }

    final storage = tokenStorage ?? SecureTokenStorage();
    late final SessionController sessionController;

    final apiClient = ApiClient(
      baseUrl: config.apiBaseUrl,
      httpClient: httpClient,
      timeout: config.requestTimeout,
      tokenProvider: storage.readAccessToken,
      onAuthExpired: (reason) async {
        final shouldRedirect =
            await sessionController.handleSessionExpired(reason);
        if (!shouldRedirect) {
          return;
        }
        final navState = navKey.currentState;
        if (navState != null && navState.mounted) {
          navState.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
        }
      },
    );

    final authRepository = AuthRepository(apiClient: apiClient);
    final discoveryRepository = DiscoveryRepository(apiClient: apiClient);
    final cartValidationService = CartValidationService(apiClient: apiClient);
    sessionController = SessionController(
      tokenStorage: storage,
      authRepository: authRepository,
    );

    return AppServices._(
      config: config,
      navigatorKey: navKey,
      tokenStorage: storage,
      apiClient: apiClient,
      authRepository: authRepository,
      sessionController: sessionController,
      discoveryRepository: discoveryRepository,
      cartValidationService: cartValidationService,
    );
  }

  /// Mengganti singleton layanan (digunakan di pengujian atau konfigurasi kustom).
  static void configure(AppServices services) {
    _instance = services;
  }

  /// Mengembalikan layanan ke konfigurasi environment default.
  static void reset() {
    _instance = _buildDefault();
  }
}
