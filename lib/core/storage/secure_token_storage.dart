import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraksi penyimpanan aman untuk access token JWT.
///
/// Tidak pernah menyimpan kata sandi plaintext atau mencetak nilai token.
abstract class TokenStorage {
  Future<String?> readAccessToken();
  Future<void> writeAccessToken(String token);
  Future<void> deleteAccessToken();
}

/// Implementasi produksi menggunakan `flutter_secure_storage` (EncryptedSharedPreferences di Android).
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static const String _accessTokenKey = 'lokalkita_access_token_v1';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readAccessToken() async {
    try {
      final token = await _storage.read(key: _accessTokenKey);
      if (token == null || token.trim().isEmpty) {
        return null;
      }
      return token.trim();
    } catch (_) {
      // Jangan crash jika keystore korup setelah backup/restore; anggap sesi perlu login ulang.
      return null;
    }
  }

  @override
  Future<void> writeAccessToken(String token) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      throw StateError('Access token kosong tidak boleh disimpan.');
    }
    await _storage.write(key: _accessTokenKey, value: trimmed);
  }

  @override
  Future<void> deleteAccessToken() async {
    try {
      await _storage.delete(key: _accessTokenKey);
    } catch (_) {
      // Abaikan kegagalan hapus saat storage kosong/tidak tersedia agar logout tetap tuntas.
    }
  }
}

/// Implementasi in-memory untuk pengujian otomatis dan isolasi Demo Mode.
class InMemoryTokenStorage implements TokenStorage {
  String? _token;
  bool throwOnWrite = false;

  @override
  Future<String?> readAccessToken() async => _token;

  @override
  Future<void> writeAccessToken(String token) async {
    if (throwOnWrite) {
      throw StateError('Simulasi kegagalan penyimpanan aman.');
    }
    _token = token.trim();
  }

  @override
  Future<void> deleteAccessToken() async {
    _token = null;
  }
}
