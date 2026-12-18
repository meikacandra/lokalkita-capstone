import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/wib_date_formatter.dart';

/// Status ketersediaan stok produk UMKM sesuai kontrak REST API LokalKita.
enum ProductStockStatus {
  available('Tersedia'),
  limited('Stok Terbatas'),
  preOrder('Pre-order'),
  outOfStock('Habis'),
  unknown('Tidak Tersedia');

  const ProductStockStatus(this.label);

  final String label;

  /// Hanya READY_STOCK, LIMITED_STOCK, dan PRE_ORDER yang boleh ditambahkan ke keranjang.
  bool get isOrderable =>
      this == ProductStockStatus.available ||
      this == ProductStockStatus.limited ||
      this == ProductStockStatus.preOrder;

  static ProductStockStatus fromApiStatus(String? rawStatus) {
    return switch (rawStatus?.trim().toUpperCase()) {
      'READY_STOCK' => ProductStockStatus.available,
      'LIMITED_STOCK' => ProductStockStatus.limited,
      'PRE_ORDER' => ProductStockStatus.preOrder,
      'OUT_OF_STOCK' => ProductStockStatus.outOfStock,
      _ => ProductStockStatus.unknown,
    };
  }
}

/// Model data produk UMKM Kota Padang (kompatibel dengan Demo Mode dan Online Mode).
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    required this.merchantId,
    required this.merchantName,
    required this.merchantInitials,
    required this.district,
    required this.category,
    required this.stockStatus,
    required this.updatedAt,
    required this.description,
    required this.placeholderColor,
    this.unit = 'pcs',
    this.categoryId,
    this.imageAsset,
    this.imageUrl,
    this.availabilityUpdatedAt,
    this.merchantLogoUrl,
  });

  final String id;
  final String name;
  final int price;
  final String unit;
  final String merchantId;
  final String merchantName;
  final String merchantInitials;
  final String? merchantLogoUrl;
  final String district;
  final String? categoryId;
  final String category;
  final ProductStockStatus stockStatus;
  final String updatedAt;
  final DateTime? availabilityUpdatedAt;
  final String description;
  final Color placeholderColor;
  final String? imageAsset;
  final String? imageUrl;

  Product copyWith({
    int? price,
    String? unit,
    ProductStockStatus? stockStatus,
    String? updatedAt,
    DateTime? availabilityUpdatedAt,
    String? description,
    String? imageUrl,
  }) {
    return Product(
      id: id,
      name: name,
      price: price ?? this.price,
      unit: unit ?? this.unit,
      merchantId: merchantId,
      merchantName: merchantName,
      merchantInitials: merchantInitials,
      merchantLogoUrl: merchantLogoUrl,
      district: district,
      categoryId: categoryId,
      category: category,
      stockStatus: stockStatus ?? this.stockStatus,
      updatedAt: updatedAt ?? this.updatedAt,
      availabilityUpdatedAt:
          availabilityUpdatedAt ?? this.availabilityUpdatedAt,
      description: description ?? this.description,
      placeholderColor: placeholderColor,
      imageAsset: imageAsset,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }

  /// Parsing JSON produk dari `GET /home`, `GET /products`, `GET /products/:id`,
  /// dan `GET /umkm/:id/products`.
  factory Product.fromApiJson(Map<String, dynamic> json) {
    final id = _requireString(json, 'id');
    final name = _requireString(json, 'name');
    final rawPrice = json['price'];
    if (rawPrice is! int || rawPrice <= 0) {
      throw const FormatException('Harga produk dari server tidak valid.');
    }

    final rawCategory = json['category'];
    if (rawCategory is! Map<String, dynamic>) {
      throw const FormatException('Informasi kategori produk tidak valid.');
    }
    final categoryId = _requireString(rawCategory, 'id');
    final categoryName = _requireString(rawCategory, 'name');

    final rawMerchant = json['merchant'];
    if (rawMerchant is! Map<String, dynamic>) {
      throw const FormatException('Informasi UMKM produk tidak valid.');
    }
    final merchantId = _requireString(rawMerchant, 'id');
    final merchantName = _requireString(rawMerchant, 'name');
    final district = _requireString(rawMerchant, 'district');
    final rawInitials = (rawMerchant['initials'] as String? ?? '').trim();
    final rawMerchantLogo = rawMerchant['logoUrl'];

    final rawUnit = (json['unit'] as String? ?? '').trim();
    final unit = rawUnit.isNotEmpty ? rawUnit : 'pcs';
    final rawImageUrl = json['imageUrl'];
    final imageUrl = rawImageUrl is String && rawImageUrl.trim().isNotEmpty
        ? rawImageUrl.trim()
        : null;
    final status =
        ProductStockStatus.fromApiStatus(json['availabilityStatus'] as String?);
    final rawIso = json['availabilityUpdatedAt'] as String?;
    final parsedDate = rawIso != null ? DateTime.tryParse(rawIso) : null;
    final formattedWib = parsedDate != null
        ? WibDateFormatter.formatFromDateTime(parsedDate)
        : '-';
    final description = (json['description'] as String? ?? '').trim();

    return Product(
      id: id,
      name: name,
      price: rawPrice,
      unit: unit,
      merchantId: merchantId,
      merchantName: merchantName,
      merchantInitials: rawInitials.isNotEmpty
          ? rawInitials
          : _deriveInitials(merchantName),
      merchantLogoUrl:
          rawMerchantLogo is String && rawMerchantLogo.trim().isNotEmpty
              ? rawMerchantLogo.trim()
              : null,
      district: district,
      categoryId: categoryId,
      category: categoryName,
      stockStatus: status,
      updatedAt: formattedWib,
      availabilityUpdatedAt: parsedDate,
      description: description,
      placeholderColor: _placeholderForStatus(status),
      imageUrl: imageUrl,
    );
  }

  /// Memformat nominal integer menjadi format Rupiah tanpa desimal (mis. Rp45.000).
  static String formatRupiah(int amount) {
    final isNegative = amount < 0;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final positionFromRight = digits.length - i;
      buffer.write(digits[i]);
      if (positionFromRight > 1 && positionFromRight % 3 == 1) {
        buffer.write('.');
      }
    }
    return isNegative ? '-Rp$buffer' : 'Rp$buffer';
  }

  String get formattedPrice => formatRupiah(price);

  static Color _placeholderForStatus(ProductStockStatus status) {
    return switch (status) {
      ProductStockStatus.available => AppColors.placeholderSage,
      ProductStockStatus.limited => AppColors.placeholderCream,
      ProductStockStatus.preOrder => AppColors.placeholderMist,
      ProductStockStatus.outOfStock ||
      ProductStockStatus.unknown =>
        AppColors.placeholderMist,
    };
  }

  static String _requireString(Map<String, dynamic> map, String key) {
    final val = map[key];
    if (val is! String || val.trim().isEmpty) {
      throw FormatException('Field "$key" wajib ada pada data produk.');
    }
    return val.trim();
  }

  static String _deriveInitials(String merchantName) {
    final words = merchantName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    if (words.length == 1) {
      return words[0].substring(0, words[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'UM';
  }
}
