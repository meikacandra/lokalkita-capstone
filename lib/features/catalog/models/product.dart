import 'package:flutter/material.dart';

/// Status ketersediaan stok produk UMKM.
enum ProductStockStatus {
  available('Tersedia'),
  limited('Stok Terbatas'),
  outOfStock('Habis');

  const ProductStockStatus(this.label);

  final String label;
}

/// Model data produk UMKM Kota Padang.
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
    this.imageAsset,
  });

  final String id;
  final String name;
  final int price;
  final String merchantId;
  final String merchantName;
  final String merchantInitials;
  final String district;
  final String category;
  final ProductStockStatus stockStatus;
  final String updatedAt;
  final String description;
  final Color placeholderColor;
  final String? imageAsset;

  /// Memformat nominal integer menjadi format Rupiah tanpa desimal (mis. Rp45.000).
  static String formatRupiah(int amount) {
    final digits = amount.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final positionFromRight = digits.length - i;
      buffer.write(digits[i]);
      if (positionFromRight > 1 && positionFromRight % 3 == 1) {
        buffer.write('.');
      }
    }
    return 'Rp$buffer';
  }

  String get formattedPrice => formatRupiah(price);
}
