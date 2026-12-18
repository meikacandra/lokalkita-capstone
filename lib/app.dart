import 'package:flutter/material.dart';

import 'core/routes/app_routes.dart';
import 'core/services/app_services.dart';
import 'core/theme/app_theme.dart';

/// Root widget aplikasi LokalKita.
class LokalKitaApp extends StatelessWidget {
  const LokalKitaApp({
    super.key,
    this.initialRoute,
  });

  final String? initialRoute;

  @override
  Widget build(BuildContext context) {
    final services = AppServices.instance;
    final resolvedInitialRoute = initialRoute ??
        (services.isOnline ? AppRoutes.sessionGate : AppRoutes.register);

    return MaterialApp(
      title: 'LokalKita',
      debugShowCheckedModeBanner: false,
      navigatorKey: services.navigatorKey,
      theme: AppTheme.light,
      initialRoute: resolvedInitialRoute,
      routes: AppRoutes.routes,
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}
