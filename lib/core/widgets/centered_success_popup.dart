import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Popup keberhasilan terpusat yang ringan dengan animasi halus dan
/// penutupan otomatis (auto-dismiss) untuk aksi keranjang dan checkout.
class CenteredSuccessPopup {
  static bool _isShowing = false;

  /// Menampilkan popup keberhasilan terpusat dan menutup otomatis setelah [duration].
  ///
  /// Mencegah popup ganda jika dipanggil berulang saat popup masih tampil.
  static Future<void> show(
    BuildContext context, {
    required String title,
    required String message,
    String? supportingText,
    Duration duration = const Duration(milliseconds: 1200),
    Key? dialogKey,
  }) async {
    if (_isShowing || !context.mounted) {
      return;
    }
    _isShowing = true;

    final navigator = Navigator.of(context, rootNavigator: true);
    Timer? autoDismissTimer;
    var dialogClosed = false;

    void closeDialog() {
      if (dialogClosed) {
        return;
      }
      dialogClosed = true;
      autoDismissTimer?.cancel();
      if (navigator.mounted && navigator.canPop()) {
        navigator.pop();
      }
    }

    autoDismissTimer = Timer(duration, closeDialog);

    try {
      await showGeneralDialog<void>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: false,
        barrierLabel: title,
        barrierColor: Colors.black.withValues(alpha: 0.42),
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (dialogContext, animation, secondaryAnimation) {
          return PopScope(
            canPop: false,
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Material(
                    color: Colors.transparent,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Container(
                        key: dialogKey ?? const Key('centered_success_popup'),
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                        decoration: BoxDecoration(
                          color: AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.cardBorder),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.14),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 58,
                              height: 58,
                              decoration: const BoxDecoration(
                                color: AppColors.stockAvailableBg,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 34,
                                color: AppColors.success,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              message,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (supportingText != null &&
                                supportingText.trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                supportingText,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brandGreen,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      );
    } finally {
      dialogClosed = true;
      autoDismissTimer.cancel();
      _isShowing = false;
    }
  }
}
