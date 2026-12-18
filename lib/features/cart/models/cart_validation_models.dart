import '../../catalog/models/product.dart';

/// Ringkasan UMKM terverifikasi dari respons `200 OK` `POST /api/v1/cart/validate`.
class ValidatedCartMerchant {
  const ValidatedCartMerchant({
    required this.id,
    required this.name,
    required this.district,
    required this.whatsappNumber,
  });

  final String id;
  final String name;
  final String district;
  final String whatsappNumber;

  factory ValidatedCartMerchant.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final name = (json['name'] as String? ?? '').trim();
    final district = (json['district'] as String? ?? '').trim();
    final whatsappNumber = (json['whatsappNumber'] as String? ?? '').trim();
    if (id.isEmpty || name.isEmpty || whatsappNumber.isEmpty) {
      throw const FormatException('Data UMKM tervalidasi tidak lengkap.');
    }
    return ValidatedCartMerchant(
      id: id,
      name: name,
      district: district,
      whatsappNumber: whatsappNumber,
    );
  }
}

/// Satu item terverifikasi dari respons `200 OK` `POST /api/v1/cart/validate`.
class ValidatedCartItem {
  const ValidatedCartItem({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.lineSubtotal,
    required this.availabilityStatus,
    this.availabilityUpdatedAt,
  });

  final String productId;
  final String name;
  final int quantity;
  final String unit;
  final int unitPrice;
  final int lineSubtotal;
  final ProductStockStatus availabilityStatus;
  final DateTime? availabilityUpdatedAt;

  factory ValidatedCartItem.fromJson(Map<String, dynamic> json) {
    final productId = (json['productId'] as String? ?? '').trim();
    final name = (json['name'] as String? ?? '').trim();
    final quantity = json['quantity'];
    final unit = (json['unit'] as String? ?? 'pcs').trim();
    final unitPrice = json['unitPrice'];
    final lineSubtotal = json['lineSubtotal'];
    if (productId.isEmpty ||
        name.isEmpty ||
        quantity is! int ||
        unitPrice is! int ||
        lineSubtotal is! int) {
      throw const FormatException('Item keranjang tervalidasi tidak valid.');
    }
    final rawIso = json['availabilityUpdatedAt'] as String?;
    return ValidatedCartItem(
      productId: productId,
      name: name,
      quantity: quantity,
      unit: unit.isNotEmpty ? unit : 'pcs',
      unitPrice: unitPrice,
      lineSubtotal: lineSubtotal,
      availabilityStatus: ProductStockStatus.fromApiStatus(
        json['availabilityStatus'] as String?,
      ),
      availabilityUpdatedAt: rawIso != null ? DateTime.tryParse(rawIso) : null,
    );
  }
}

/// Respons lengkap `200 OK` `POST /api/v1/cart/validate`.
class ValidatedCartResponse {
  const ValidatedCartResponse({
    required this.validatedAt,
    required this.merchant,
    required this.items,
    required this.merchantSubtotal,
  });

  final DateTime? validatedAt;
  final ValidatedCartMerchant merchant;
  final List<ValidatedCartItem> items;
  final int merchantSubtotal;

  factory ValidatedCartResponse.fromJson(Map<String, dynamic> json) {
    final rawMerchant = json['merchant'];
    final rawItems = json['items'];
    final rawSubtotal = json['merchantSubtotal'];
    if (rawMerchant is! Map<String, dynamic> ||
        rawItems is! List ||
        rawSubtotal is! int) {
      throw const FormatException('Respons validasi keranjang tidak valid.');
    }
    final rawValidatedAt = json['validatedAt'] as String?;
    return ValidatedCartResponse(
      validatedAt:
          rawValidatedAt != null ? DateTime.tryParse(rawValidatedAt) : null,
      merchant: ValidatedCartMerchant.fromJson(rawMerchant),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(ValidatedCartItem.fromJson)
          .toList(growable: false),
      merchantSubtotal: rawSubtotal,
    );
  }
}

/// Detail satu produk yang berubah harga pada `409 PRICE_CHANGED`.
class PriceChangedItemDetail {
  const PriceChangedItemDetail({
    required this.productId,
    required this.productName,
    required this.displayedUnitPrice,
    required this.currentUnitPrice,
    required this.quantity,
    required this.updatedLineSubtotal,
  });

  final String productId;
  final String productName;
  final int displayedUnitPrice;
  final int currentUnitPrice;
  final int quantity;
  final int updatedLineSubtotal;

  factory PriceChangedItemDetail.fromJson(Map<String, dynamic> json) {
    final productId = (json['productId'] as String? ?? '').trim();
    final productName = (json['productName'] as String? ?? 'Produk').trim();
    final displayed = json['displayedUnitPrice'];
    final current = json['currentUnitPrice'];
    final qty = json['quantity'];
    final updatedLine = json['updatedLineSubtotal'];
    if (productId.isEmpty ||
        displayed is! int ||
        current is! int ||
        qty is! int ||
        updatedLine is! int) {
      throw const FormatException('Detail perubahan harga dari server tidak valid.');
    }
    return PriceChangedItemDetail(
      productId: productId,
      productName: productName,
      displayedUnitPrice: displayed,
      currentUnitPrice: current,
      quantity: qty,
      updatedLineSubtotal: updatedLine,
    );
  }
}

/// Struktur lengkap konflik `409 PRICE_CHANGED` untuk dialog konfirmasi konsumen.
class PriceChangedConflict {
  const PriceChangedConflict({
    required this.message,
    required this.items,
    required this.merchantId,
    required this.updatedMerchantSubtotal,
  });

  final String message;
  final List<PriceChangedItemDetail> items;
  final String merchantId;
  final int updatedMerchantSubtotal;

  Map<String, int> get updatedPricesByProductId => <String, int>{
        for (final item in items) item.productId: item.currentUnitPrice,
      };
}
