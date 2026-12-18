import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/storage/secure_token_storage.dart';
import '../../cart/state/cart_store.dart';
import '../data/auth_repository.dart';
import '../models/auth_models.dart';
import 'demo_session.dart';

/// Status siklus hidup sesi Online Mode.
enum SessionStatus {
  unauthenticated,
  restoring,
  authenticated,
  restoreError,
}

/// Pengendali sesi autentikasi Online Mode dengan isolasi keranjang antar akun.
///
/// Catatan keamanan:
/// - JWT bersifat stateless; logout menghapus token dari penyimpanan aman lokal
///   dan membersihkan state memori, namun token lama tetap aktif hingga `exp`
///   kecuali ditolak oleh pemeriksaan status akun di server.
class SessionController extends ChangeNotifier {
  SessionController({
    required this.tokenStorage,
    required this.authRepository,
  });

  final TokenStorage tokenStorage;
  final AuthRepository authRepository;

  SessionStatus _status = SessionStatus.unauthenticated;
  AuthUser? _currentUser;
  String? _restoreErrorMessage;
  String? _sessionExpiredNotice;
  int _sessionGeneration = 0;
  bool _isHandlingExpiration = false;

  SessionStatus get status => _status;
  AuthUser? get currentUser => _currentUser;
  bool get isAuthenticated =>
      _status == SessionStatus.authenticated && _currentUser != null;
  String? get restoreErrorMessage => _restoreErrorMessage;
  String? get sessionExpiredNotice => _sessionExpiredNotice;

  String? consumeSessionExpiredNotice() {
    final notice = _sessionExpiredNotice;
    _sessionExpiredNotice = null;
    return notice;
  }

  /// Memulihkan sesi saat startup Online Mode melalui `GET /api/v1/auth/me`.
  Future<void> restoreSession() async {
    final generation = ++_sessionGeneration;
    _status = SessionStatus.restoring;
    _restoreErrorMessage = null;
    notifyListeners();

    final storedToken = await tokenStorage.readAccessToken();
    if (generation != _sessionGeneration) {
      return;
    }

    if (storedToken == null || storedToken.isEmpty) {
      _currentUser = null;
      _status = SessionStatus.unauthenticated;
      notifyListeners();
      return;
    }

    try {
      final user = await authRepository.getMe(triggerAuthExpiredCallback: false);
      if (generation != _sessionGeneration) {
        return;
      }

      if (!user.isCustomer) {
        await _clearLocalSession();
        _status = SessionStatus.unauthenticated;
        notifyListeners();
        return;
      }

      DemoSession.clearWithoutCartReset();
      CartStore.instance.switchAccountScope('online:${user.id}');
      _currentUser = user;
      _status = SessionStatus.authenticated;
      notifyListeners();
    } on ApiException catch (err) {
      if (generation != _sessionGeneration) {
        return;
      }

      if (err.isAuthExpired || err.isForbidden) {
        await _clearLocalSession();
        _sessionExpiredNotice = err.message;
        _status = SessionStatus.unauthenticated;
        notifyListeners();
        return;
      }

      // Kegagalan jaringan/5xx bersifat sementara: pertahankan token tersimpan
      // dan tampilkan opsi Coba Lagi agar pengguna tidak ter-logout paksa.
      _currentUser = null;
      _restoreErrorMessage = err.message;
      _status = SessionStatus.restoreError;
      notifyListeners();
    } catch (_) {
      if (generation != _sessionGeneration) {
        return;
      }
      _currentUser = null;
      _restoreErrorMessage =
          'Gagal memeriksa sesi masuk. Periksa koneksi Anda dan coba lagi.';
      _status = SessionStatus.restoreError;
      notifyListeners();
    }
  }

  /// Melakukan login konsumen ke backend, menyimpan token aman, dan mengisolasi keranjang.
  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    final generation = ++_sessionGeneration;
    final result = await authRepository.login(
      email: email,
      password: password,
    );

    if (generation != _sessionGeneration) {
      throw const ApiException(
        code: 'SESSION_CANCELLED',
        message: 'Proses masuk dibatalkan.',
      );
    }

    try {
      await tokenStorage.writeAccessToken(result.accessToken);
    } catch (_) {
      await tokenStorage.deleteAccessToken();
      _currentUser = null;
      _status = SessionStatus.unauthenticated;
      notifyListeners();
      throw const ApiException(
        code: 'STORAGE_ERROR',
        message: 'Gagal menyimpan sesi secara aman di perangkat. Silakan coba lagi.',
      );
    }

    DemoSession.clearWithoutCartReset();
    CartStore.instance.switchAccountScope('online:${result.user.id}');
    _currentUser = result.user;
    _restoreErrorMessage = null;
    _sessionExpiredNotice = null;
    _status = SessionStatus.authenticated;
    notifyListeners();
    return result.user;
  }

  /// Keluar secara eksplisit dan bersihkan token, sesi, serta keranjang lokal.
  Future<void> logout() async {
    _sessionGeneration++;
    await _clearLocalSession();
    _restoreErrorMessage = null;
    _sessionExpiredNotice = null;
    _status = SessionStatus.unauthenticated;
    notifyListeners();
  }

  /// Menangani 401 pada endpoint terproteksi tanpa memicu logout ganda bersamaan.
  Future<bool> handleSessionExpired(String reason) async {
    if (_isHandlingExpiration) {
      return false;
    }
    _isHandlingExpiration = true;
    try {
      _sessionGeneration++;
      await _clearLocalSession();
      _restoreErrorMessage = null;
      _sessionExpiredNotice = reason;
      _status = SessionStatus.unauthenticated;
      notifyListeners();
      return true;
    } finally {
      _isHandlingExpiration = false;
    }
  }

  Future<void> _clearLocalSession() async {
    await tokenStorage.deleteAccessToken();
    _currentUser = null;
    CartStore.instance.clear();
    CartStore.instance.resetAccountScope();
  }
}
