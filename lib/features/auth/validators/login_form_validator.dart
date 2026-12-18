import 'register_form_validator.dart';

/// Validasi lokal untuk form masuk konsumen LokalKita.
abstract final class LoginFormValidator {
  static String? validateEmail(String? value) {
    return RegisterFormValidator.validateEmail(value);
  }

  static String? validatePassword(String? value) {
    if ((value ?? '').isEmpty) {
      return 'Kata sandi wajib diisi.';
    }
    return null;
  }
}
