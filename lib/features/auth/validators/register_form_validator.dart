import 'dart:convert';

/// Validasi lokal untuk form pendaftaran akun konsumen LokalKita.
abstract final class RegisterFormValidator {
  static const int maxPasswordUtf8Bytes = 72;

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  static String? validateFullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Nama lengkap wajib diisi.';
    }
    if (trimmed.length < 2) {
      return 'Nama lengkap minimal 2 karakter.';
    }
    if (trimmed.length > 120) {
      return 'Nama lengkap maksimal 120 karakter.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Email wajib diisi.';
    }
    if (trimmed.length > 255) {
      return 'Email maksimal 255 karakter.';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Format email tidak valid.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Kata sandi wajib diisi.';
    }
    if (password.length < 8) {
      return 'Kata sandi minimal 8 karakter.';
    }
    if (utf8.encode(password).length > maxPasswordUtf8Bytes) {
      return 'Kata sandi maksimal 72 byte UTF-8.';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    final confirmPassword = value ?? '';
    if (confirmPassword.isEmpty) {
      return 'Konfirmasi kata sandi wajib diisi.';
    }
    if (confirmPassword != password) {
      return 'Konfirmasi kata sandi tidak cocok.';
    }
    return null;
  }
}
