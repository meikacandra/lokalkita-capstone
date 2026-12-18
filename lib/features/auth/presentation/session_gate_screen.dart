import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/app_services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lokal_kita_banner.dart';
import '../state/session_controller.dart';

/// Layar gerbang startup khusus Online Mode untuk memulihkan sesi via `GET /api/v1/auth/me`.
class SessionGateScreen extends StatefulWidget {
  const SessionGateScreen({super.key});

  @override
  State<SessionGateScreen> createState() => _SessionGateScreenState();
}

class _SessionGateScreenState extends State<SessionGateScreen> {
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _runRestore();
    });
  }

  Future<void> _runRestore() async {
    final session = AppServices.instance.sessionController;
    if (session == null) {
      _navigateTo(AppRoutes.login);
      return;
    }

    await session.restoreSession();
    if (!mounted || _hasNavigated) {
      return;
    }

    if (session.status == SessionStatus.authenticated) {
      _navigateTo(AppRoutes.home);
    } else if (session.status == SessionStatus.unauthenticated) {
      _navigateTo(AppRoutes.login);
    }
  }

  void _navigateTo(String route) {
    if (_hasNavigated || !mounted) {
      return;
    }
    _hasNavigated = true;
    Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);
  }

  Future<void> _handleReLogin() async {
    await AppServices.instance.sessionController?.logout();
    _navigateTo(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final session = AppServices.instance.sessionController;
    if (session == null) {
      return const Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightSystemUiOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: ListenableBuilder(
                  listenable: session,
                  builder: (context, _) {
                    if (session.status == SessionStatus.restoreError) {
                      return Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.cardBorder,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const LokalKitaBanner(),
                            const SizedBox(height: 18),
                            const Icon(
                              Icons.wifi_off_rounded,
                              size: 36,
                              color: AppColors.error,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Gagal Memeriksa Sesi',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              session.restoreErrorMessage ??
                                  'Tidak dapat menghubungi server LokalKita.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13.5,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 18),
                            ElevatedButton(
                              key: const Key('session_restore_retry_button'),
                              onPressed: _runRestore,
                              child: const Text('Coba Lagi'),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              key: const Key('session_restore_login_button'),
                              onPressed: _handleReLogin,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.brandGreen,
                                side: const BorderSide(
                                  color: AppColors.brandGreen,
                                  width: 1.2,
                                ),
                                minimumSize: const Size(double.infinity, 46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text('Masuk Ulang'),
                            ),
                          ],
                        ),
                      );
                    }

                    return const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LokalKitaBanner(),
                        SizedBox(height: 24),
                        CircularProgressIndicator(color: AppColors.brandGreen),
                        SizedBox(height: 14),
                        Text(
                          'Memeriksa sesi akun...',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
