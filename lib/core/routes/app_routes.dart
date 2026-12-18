import 'package:flutter/material.dart';

import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/session_gate_screen.dart';
import '../../features/catalog/presentation/merchant_profile_screen.dart';
import '../../features/catalog/presentation/product_detail_screen.dart';
import '../../features/consumer/presentation/consumer_main_screen.dart';
import '../services/app_services.dart';

/// Daftar nama rute dan registrasi halaman aplikasi LokalKita.
abstract final class AppRoutes {
  static const String sessionGate = '/session-gate';
  static const String register = '/register';
  static const String login = '/login';
  static const String home = '/home';
  static const String productDetail = '/product-detail';
  static const String merchantProfile = '/merchant-profile';

  static Map<String, WidgetBuilder> get routes => <String, WidgetBuilder>{
        sessionGate: (_) => const SessionGateScreen(),
        register: (_) => const RegisterScreen(),
        login: (_) => const LoginScreen(),
        home: (_) => ConsumerMainScreen(
              showDemoNotice: AppServices.instance.isDemo,
            ),
      };

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    if (settings.name == productDetail) {
      final productId =
          settings.arguments is String ? settings.arguments as String : '';
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => ProductDetailScreen(productId: productId),
      );
    }
    if (settings.name == merchantProfile) {
      final merchantId =
          settings.arguments is String ? settings.arguments as String : '';
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => MerchantProfileScreen(merchantId: merchantId),
      );
    }
    return null;
  }

  static bool hasRoute(String routeName) =>
      routes.containsKey(routeName) ||
      routeName == productDetail ||
      routeName == merchantProfile;
}
