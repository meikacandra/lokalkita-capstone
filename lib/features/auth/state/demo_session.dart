import '../../cart/state/cart_store.dart';

/// Sesi sementara di memori untuk mode demo konsumen LokalKita.
///
/// Sesi ini tidak disimpan ke penyimpanan lokal dan langsung dibersihkan
/// ketika pengguna menekan tombol Keluar.
abstract final class DemoSession {
  static bool _isActive = false;
  static String? _email;

  static bool get isActive => _isActive;
  static String? get email => _email;

  static void start({required String email}) {
    _isActive = true;
    _email = email;
    CartStore.instance.switchAccountScope('demo:${email.trim().toLowerCase()}');
  }

  static void clear() {
    _isActive = false;
    _email = null;
    CartStore.instance.clear();
    CartStore.instance.resetAccountScope();
  }

  /// Membersihkan penanda Demo Mode tanpa menghapus keranjang milik akun Online aktif.
  static void clearWithoutCartReset() {
    _isActive = false;
    _email = null;
  }
}
