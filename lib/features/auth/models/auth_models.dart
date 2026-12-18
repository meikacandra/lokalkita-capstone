/// Model pengguna terautentikasi sesuai kontrak `03_LokalKita_API_Contract.md`.
///
/// Tidak pernah mem-parsing atau menyimpan `passwordHash` maupun kata sandi.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String role;
  final DateTime? createdAt;

  bool get isCustomer => role == 'CUSTOMER';
  bool get isAdmin => role == 'ADMIN';

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final id = _requireNonEmptyString(json, 'id');
    final fullName = _requireNonEmptyString(json, 'fullName');
    final email = _requireNonEmptyString(json, 'email');
    final role = _requireNonEmptyString(json, 'role').toUpperCase();
    final createdAtRaw = json['createdAt'];

    return AuthUser(
      id: id,
      fullName: fullName,
      email: email,
      role: role,
      createdAt: createdAtRaw is String ? DateTime.tryParse(createdAtRaw) : null,
    );
  }
}

/// Hasil respons `POST /api/v1/auth/register`.
class AuthRegisterResult {
  const AuthRegisterResult({
    required this.user,
    required this.message,
  });

  final AuthUser user;
  final String message;

  factory AuthRegisterResult.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    if (rawUser is! Map<String, dynamic>) {
      throw const FormatException('Respons pendaftaran tidak memuat data user.');
    }
    final message = json['message'] is String &&
            (json['message'] as String).trim().isNotEmpty
        ? (json['message'] as String).trim()
        : 'Pendaftaran berhasil. Silakan masuk menggunakan akun Anda.';

    return AuthRegisterResult(
      user: AuthUser.fromJson(rawUser),
      message: message,
    );
  }
}

/// Hasil respons `POST /api/v1/auth/login`.
class AuthLoginResult {
  const AuthLoginResult({
    required this.accessToken,
    required this.tokenType,
    required this.expiresIn,
    required this.user,
    this.expiresAt,
  });

  final String accessToken;
  final String tokenType;
  final int expiresIn;
  final DateTime? expiresAt;
  final AuthUser user;

  factory AuthLoginResult.fromJson(Map<String, dynamic> json) {
    final accessToken = _requireNonEmptyString(json, 'accessToken');
    final tokenType = json['tokenType'] is String &&
            (json['tokenType'] as String).trim().isNotEmpty
        ? (json['tokenType'] as String).trim()
        : 'Bearer';
    final rawExpiresIn = json['expiresIn'];
    final expiresIn = rawExpiresIn is int
        ? rawExpiresIn
        : (rawExpiresIn is num ? rawExpiresIn.toInt() : 86400);
    final rawExpiresAt = json['expiresAt'];
    final rawUser = json['user'];
    if (rawUser is! Map<String, dynamic>) {
      throw const FormatException('Respons login tidak memuat data user.');
    }

    return AuthLoginResult(
      accessToken: accessToken,
      tokenType: tokenType,
      expiresIn: expiresIn,
      expiresAt: rawExpiresAt is String ? DateTime.tryParse(rawExpiresAt) : null,
      user: AuthUser.fromJson(rawUser),
    );
  }
}

String _requireNonEmptyString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Field wajib "$key" tidak valid pada respons server.');
  }
  return value.trim();
}
