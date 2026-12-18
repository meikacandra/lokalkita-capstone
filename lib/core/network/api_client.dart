import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'api_exception.dart';

typedef TokenProvider = Future<String?> Function();
typedef AuthExpiredCallback = Future<void> Function(String reason);

/// Klien HTTP terpusat untuk REST API LokalKita (`/api/v1`).
///
/// Tidak pernah mencatat header Authorization, access token, maupun kata sandi.
class ApiClient {
  ApiClient({
    required String baseUrl,
    http.Client? httpClient,
    this.tokenProvider,
    this.onAuthExpired,
    this.timeout = const Duration(seconds: 15),
  })  : baseUrl = AppConfig.normalizeApiBaseUrl(baseUrl),
        _httpClient = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _httpClient;
  final TokenProvider? tokenProvider;
  final AuthExpiredCallback? onAuthExpired;
  final Duration timeout;

  /// Membangun URI lengkap dengan encoding query parameter aman.
  Uri buildUri(String path, {Map<String, String>? queryParameters}) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse('$baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return base;
    }

    final cleanParams = <String, String>{};
    queryParameters.forEach((key, value) {
      if (value.isNotEmpty) {
        cleanParams[key] = value;
      }
    });

    if (cleanParams.isEmpty) {
      return base;
    }
    return base.replace(queryParameters: cleanParams);
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String>? queryParameters,
    bool requiresAuth = true,
    bool triggerAuthExpiredCallback = true,
  }) {
    return _sendRequest(
      method: 'GET',
      uri: buildUri(path, queryParameters: queryParameters),
      requiresAuth: requiresAuth,
      triggerAuthExpiredCallback: triggerAuthExpiredCallback,
    );
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    required Map<String, dynamic> body,
    bool requiresAuth = true,
    bool triggerAuthExpiredCallback = true,
  }) {
    return _sendRequest(
      method: 'POST',
      uri: buildUri(path),
      body: body,
      requiresAuth: requiresAuth,
      triggerAuthExpiredCallback: triggerAuthExpiredCallback,
    );
  }

  Future<Map<String, dynamic>> _sendRequest({
    required String method,
    required Uri uri,
    Map<String, dynamic>? body,
    required bool requiresAuth,
    required bool triggerAuthExpiredCallback,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
    };

    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }

    if (requiresAuth) {
      final token = await tokenProvider?.call();
      if (token == null || token.trim().isEmpty) {
        const exception = ApiException(
          statusCode: 401,
          code: 'UNAUTHORIZED',
          message: 'Sesi masuk tidak ditemukan. Silakan masuk kembali.',
        );
        if (triggerAuthExpiredCallback) {
          await onAuthExpired?.call(exception.message);
        }
        throw exception;
      }
      headers['Authorization'] = 'Bearer ${token.trim()}';
    }

    http.Response response;
    try {
      final future = switch (method) {
        'GET' => _httpClient.get(uri, headers: headers),
        'POST' => _httpClient.post(
            uri,
            headers: headers,
            body: jsonEncode(body ?? const <String, dynamic>{}),
          ),
        _ => throw UnsupportedError('Metode HTTP tidak didukung: $method'),
      };
      response = await future.timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        code: 'TIMEOUT',
        message: 'Koneksi ke server melebihi batas waktu. Periksa jaringan dan coba lagi.',
        isTimeout: true,
        isNetworkError: true,
      );
    } on SocketException {
      throw const ApiException(
        code: 'NETWORK_ERROR',
        message: 'Tidak dapat terhubung ke server LokalKita. Periksa koneksi internet Anda.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw const ApiException(
        code: 'NETWORK_ERROR',
        message: 'Gagal menghubungi server LokalKita. Pastikan koneksi jaringan stabil.',
        isNetworkError: true,
      );
    } catch (_) {
      throw const ApiException(
        code: 'NETWORK_ERROR',
        message: 'Terjadi gangguan koneksi ke server LokalKita.',
        isNetworkError: true,
      );
    }

    final decoded = _decodeJsonBody(response);

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decoded['success'] == true) {
      return decoded;
    }

    final apiError = _parseApiError(response.statusCode, decoded);

    // Hanya panggil callback session expired untuk 401 pada endpoint terproteksi.
    // Jangan campurkan 403 Forbidden atau error jaringan dengan sesi kedaluwarsa.
    if (requiresAuth && triggerAuthExpiredCallback && apiError.isAuthExpired) {
      await onAuthExpired?.call(apiError.message);
    }

    throw apiError;
  }

  Map<String, dynamic> _decodeJsonBody(http.Response response) {
    final rawBody = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
    if (rawBody.isEmpty) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        throw ApiException(
          statusCode: response.statusCode,
          code: 'MALFORMED_RESPONSE',
          message: 'Respons server kosong atau tidak valid.',
        );
      }
      return <String, dynamic>{};
    }

    try {
      final parsed = jsonDecode(rawBody);
      if (parsed is Map<String, dynamic>) {
        return parsed;
      }
    } on FormatException {
      // Ditangani di bawah.
    }

    throw ApiException(
      statusCode: response.statusCode,
      code: 'MALFORMED_RESPONSE',
      message: 'Format respons server tidak dikenali.',
    );
  }

  ApiException _parseApiError(int statusCode, Map<String, dynamic> decoded) {
    final rawError = decoded['error'];
    if (rawError is Map<String, dynamic>) {
      final code = rawError['code'] is String &&
              (rawError['code'] as String).trim().isNotEmpty
          ? (rawError['code'] as String).trim()
          : _defaultErrorCode(statusCode);
      final message = rawError['message'] is String &&
              (rawError['message'] as String).trim().isNotEmpty
          ? (rawError['message'] as String).trim()
          : _defaultErrorMessage(statusCode);

      final rawDetails = rawError['details'];
      final details = <Map<String, dynamic>>[];
      if (rawDetails is List) {
        for (final item in rawDetails) {
          if (item is Map<String, dynamic>) {
            details.add(item);
          }
        }
      }

      final rawUpdatedSummary = rawError['updatedSummary'];
      final updatedSummary = rawUpdatedSummary is Map<String, dynamic>
          ? rawUpdatedSummary
          : null;

      return ApiException(
        statusCode: statusCode,
        code: code,
        message: message,
        details: details,
        updatedSummary: updatedSummary,
      );
    }

    return ApiException(
      statusCode: statusCode,
      code: _defaultErrorCode(statusCode),
      message: _defaultErrorMessage(statusCode),
    );
  }

  static String _defaultErrorCode(int statusCode) {
    return switch (statusCode) {
      400 => 'VALIDATION_ERROR',
      401 => 'UNAUTHORIZED',
      403 => 'FORBIDDEN',
      404 => 'NOT_FOUND',
      409 => 'CONFLICT',
      422 => 'UNPROCESSABLE_ENTITY',
      429 => 'RATE_LIMITED',
      503 => 'SERVICE_UNAVAILABLE',
      _ => 'INTERNAL_ERROR',
    };
  }

  static String _defaultErrorMessage(int statusCode) {
    return switch (statusCode) {
      400 => 'Data yang dikirim tidak valid.',
      401 => 'Sesi Anda telah berakhir. Silakan masuk kembali.',
      403 => 'Anda tidak memiliki izin untuk mengakses fitur ini.',
      404 => 'Data tidak ditemukan.',
      409 => 'Terjadi konflik data. Silakan periksa kembali.',
      422 => 'Permintaan tidak dapat diproses.',
      429 => 'Terlalu banyak percobaan. Silakan tunggu beberapa saat.',
      503 => 'Server sedang tidak siap. Silakan coba lagi nanti.',
      _ => 'Terjadi kesalahan pada server LokalKita.',
    };
  }

  void close() {
    _httpClient.close();
  }
}
