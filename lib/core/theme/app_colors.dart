import 'package:flutter/material.dart';

/// Palet warna utama aplikasi LokalKita berdasarkan desain Customer Mobile.
abstract final class AppColors {
  // Background & surface
  static const Color scaffoldBackground = Color(0xFFF8FAFC);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color cardBorder = Color(0xFFE9EEF4);
  static const Color inputBackground = Color(0xFFF8FAFC);
  static const Color inputBorder = Color(0xFFE5EAF0);
  static const Color divider = Color(0xFFEDF1F5);

  // Brand greens
  static const Color bannerBackground = Color(0xFFE6F3EA);
  static const Color bannerAccentRing = Color(0xFFD6EADF);
  static const Color brandGreen = Color(0xFF115E38);
  static const Color brandGreenBright = Color(0xFF17B857);
  static const Color primaryButton = Color(0xFF244B34);
  static const Color primaryButtonPressed = Color(0xFF1C3B29);

  // Text & icons
  static const Color textPrimary = Color(0xFF1D2430);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textHint = Color(0xFF808DA0);
  static const Color iconMuted = Color(0xFF7B8798);

  // Semantic feedback
  static const Color error = Color(0xFFDC2626);
  static const Color errorSurface = Color(0xFFFEF2F2);
  static const Color success = Color(0xFF15803D);

  // Consumer shell & catalog accents
  static const Color heroGreen = Color(0xFF14532D);
  static const Color heroGreenRing = Color(0xFF1E6B3E);
  static const Color heroAccentGold = Color(0xFFFDE68A);
  static const Color darkCardSurface = Color(0xFF162032);

  // Stock badges & photo placeholders
  static const Color stockAvailableBg = Color(0xFFE6F4EA);
  static const Color stockAvailableText = Color(0xFF137333);
  static const Color stockLimitedBg = Color(0xFFFEF3C7);
  static const Color stockLimitedText = Color(0xFFB45309);
  static const Color stockPreOrderBg = Color(0xFFEFF6FF);
  static const Color stockPreOrderText = Color(0xFF1D4ED8);
  static const Color stockEmptyBg = Color(0xFFF1F5F9);
  static const Color stockEmptyText = Color(0xFF64748B);

  static const Color placeholderSage = Color(0xFFE6F0E8);
  static const Color placeholderCream = Color(0xFFF3ECE1);
  static const Color placeholderMist = Color(0xFFEEF2F6);
}
