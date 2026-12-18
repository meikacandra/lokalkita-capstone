/// Mode operasi aplikasi LokalKita (Demo lokal vs Online REST API).
enum AppMode {
  demo,
  online;

  static AppMode parse(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'online') {
      return AppMode.online;
    }
    return AppMode.demo;
  }
}

/// Konfigurasi terpusat aplikasi LokalKita dari compile-time `--dart-define`.
///
/// Contoh menjalankan Online Mode:
/// - Emulator Android:
///   `flutter run --dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1`
/// - Perangkat fisik dengan `adb reverse tcp:3000 tcp:3000`:
///   `flutter run --dart-define=APP_MODE=online --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1`
class AppConfig {
  const AppConfig({
    required this.mode,
    required this.apiBaseUrl,
    this.requestTimeout = const Duration(seconds: 15),
  });

  static const String _rawAppMode = String.fromEnvironment(
    'APP_MODE',
    defaultValue: 'demo',
  );

  static const String _rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000/api/v1',
  );

  final AppMode mode;
  final String apiBaseUrl;
  final Duration requestTimeout;

  bool get isDemo => mode == AppMode.demo;
  bool get isOnline => mode == AppMode.online;

  factory AppConfig.fromEnvironment() {
    return AppConfig(
      mode: AppMode.parse(_rawAppMode),
      apiBaseUrl: normalizeApiBaseUrl(_rawApiBaseUrl),
    );
  }

  /// Menormalkan base URL agar selalu berakhir tepat satu kali dengan `/api/v1`
  /// tanpa slash ganda maupun duplikasi `/api/v1/api/v1`.
  static String normalizeApiBaseUrl(String rawUrl) {
    var trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      trimmed = 'http://10.0.2.2:3000/api/v1';
    }

    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }

    final parsed = Uri.tryParse(trimmed);
    if (parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        parsed.host.isEmpty) {
      throw FormatException(
        'API_BASE_URL tidak valid. Gunakan protokol http:// atau https://.',
      );
    }

    // Hilangkan duplikasi trailing /api/v1 bila pengguna tidak sengaja memasukkannya.
    while (trimmed.toLowerCase().endsWith('/api/v1/api/v1')) {
      trimmed = trimmed.substring(0, trimmed.length - '/api/v1'.length);
    }

    if (!trimmed.toLowerCase().endsWith('/api/v1')) {
      trimmed = '$trimmed/api/v1';
    }

    return trimmed;
  }
}
