/// Representasi terstruktur dari kesalahan HTTP, jaringan, maupun kontrak API LokalKita.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details = const <Map<String, dynamic>>[],
    this.updatedSummary,
    this.isNetworkError = false,
    this.isTimeout = false,
  });

  final int? statusCode;
  final String code;
  final String message;
  final List<Map<String, dynamic>> details;
  final Map<String, dynamic>? updatedSummary;
  final bool isNetworkError;
  final bool isTimeout;

  bool get isAuthExpired =>
      statusCode == 401 &&
      (code == 'UNAUTHORIZED' ||
          code == 'TOKEN_EXPIRED' ||
          code == 'ACCOUNT_INACTIVE');

  bool get isForbidden => statusCode == 403 || code == 'FORBIDDEN';

  bool get isNotFound => statusCode == 404 || code == 'NOT_FOUND';

  bool get isPriceChanged => statusCode == 409 && code == 'PRICE_CHANGED';

  bool get isServerError => statusCode != null && statusCode! >= 500;

  bool get isRecoverableInfrastructureError =>
      isNetworkError || isTimeout || isServerError;

  /// Mengambil pesan error spesifik pertama untuk nama field tertentu bila ada.
  String? fieldMessage(String fieldName) {
    for (final item in details) {
      if (item['field'] == fieldName && item['message'] is String) {
        final msg = (item['message'] as String).trim();
        if (msg.isNotEmpty) {
          return msg;
        }
      }
    }
    return null;
  }

  @override
  String toString() => 'ApiException(statusCode: $statusCode, code: $code, message: $message)';
}
