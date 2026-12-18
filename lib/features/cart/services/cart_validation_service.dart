import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/cart_validation_models.dart';
import '../state/cart_store.dart';

/// Layanan validasi keranjang sisi server (`POST /api/v1/cart/validate`).
///
/// Hanya memvalidasi satu kelompok UMKM per permintaan dan tidak pernah
/// mengirim total lokal sebagai nilai otoritatif.
class CartValidationService {
  CartValidationService({required this.apiClient});

  final ApiClient apiClient;

  Future<ValidatedCartResponse> validateMerchantGroup(
    MerchantCartGroup group,
  ) async {
    final response = await apiClient.postJson(
      '/cart/validate',
      requiresAuth: true,
      body: <String, dynamic>{
        'merchantId': group.merchantId,
        'items': [
          for (final item in group.items)
            <String, dynamic>{
              'productId': item.product.id,
              'quantity': item.quantity,
              'displayedUnitPrice': item.product.price,
            },
        ],
      },
    );

    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Respons validasi keranjang dari server tidak valid.',
      );
    }

    try {
      return ValidatedCartResponse.fromJson(data);
    } on FormatException catch (err) {
      throw ApiException(code: 'MALFORMED_RESPONSE', message: err.message);
    }
  }

  /// Mengekstrak struktur `PriceChangedConflict` dari `ApiException` `409 PRICE_CHANGED`.
  static PriceChangedConflict? parsePriceChangedConflict(ApiException err) {
    if (!err.isPriceChanged) {
      return null;
    }

    final summary = err.updatedSummary;
    final merchantId = (summary?['merchantId'] as String? ?? '').trim();
    final updatedSubtotal = summary?['merchantSubtotal'];
    if (merchantId.isEmpty || updatedSubtotal is! int) {
      return null;
    }

    final parsedItems = <PriceChangedItemDetail>[];
    for (final detail in err.details) {
      try {
        parsedItems.add(PriceChangedItemDetail.fromJson(detail));
      } on FormatException {
        // Lewati entri tidak lengkap.
      }
    }
    if (parsedItems.isEmpty) {
      return null;
    }

    return PriceChangedConflict(
      message: err.message,
      items: parsedItems,
      merchantId: merchantId,
      updatedMerchantSubtotal: updatedSubtotal,
    );
  }
}
