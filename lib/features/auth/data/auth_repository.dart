import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/auth_models.dart';

/// Repository autentikasi konsumen LokalKita (`POST /auth/register`, `POST /auth/login`, `GET /auth/me`).
class AuthRepository {
  AuthRepository({required this.apiClient});

  final ApiClient apiClient;

  /// Mendaftarkan akun konsumen baru. Tidak mengirim `role` dan tidak memodifikasi kata sandi.
  Future<AuthRegisterResult> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final response = await apiClient.postJson(
      '/auth/register',
      requiresAuth: false,
      triggerAuthExpiredCallback: false,
      body: <String, dynamic>{
        'fullName': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );

    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Respons pendaftaran dari server tidak valid.',
      );
    }

    try {
      return AuthRegisterResult.fromJson(data);
    } on FormatException catch (err) {
      throw ApiException(
        code: 'MALFORMED_RESPONSE',
        message: err.message,
      );
    }
  }

  /// Mengautentikasi pengguna pada aplikasi Mobile Konsumen.
  ///
  /// Menolak akun `ADMIN` agar administrator diarahkan ke antarmuka pengelolaan admin.
  Future<AuthLoginResult> login({
    required String email,
    required String password,
  }) async {
    final response = await apiClient.postJson(
      '/auth/login',
      requiresAuth: false,
      triggerAuthExpiredCallback: false,
      body: <String, dynamic>{
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );

    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Respons login dari server tidak valid.',
      );
    }

    AuthLoginResult result;
    try {
      result = AuthLoginResult.fromJson(data);
    } on FormatException catch (err) {
      throw ApiException(
        code: 'MALFORMED_RESPONSE',
        message: err.message,
      );
    }

    if (!result.user.isCustomer) {
      throw const ApiException(
        statusCode: 403,
        code: 'ADMIN_ROLE_NOT_ALLOWED',
        message:
            'Akun Administrator tidak dapat digunakan di aplikasi Mobile Konsumen. Silakan gunakan antarmuka Web Admin LokalKita.',
      );
    }

    return result;
  }

  /// Memvalidasi sesi aktif melalui `GET /api/v1/auth/me`.
  Future<AuthUser> getMe({bool triggerAuthExpiredCallback = false}) async {
    final response = await apiClient.getJson(
      '/auth/me',
      requiresAuth: true,
      triggerAuthExpiredCallback: triggerAuthExpiredCallback,
    );

    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Respons profil pengguna tidak valid.',
      );
    }

    try {
      return AuthUser.fromJson(data);
    } on FormatException catch (err) {
      throw ApiException(
        code: 'MALFORMED_RESPONSE',
        message: err.message,
      );
    }
  }
}
