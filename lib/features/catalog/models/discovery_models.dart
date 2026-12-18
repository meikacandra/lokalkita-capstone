import 'product.dart';

/// Ringkasan kategori aktif dari `GET /api/v1/categories` dan `GET /api/v1/home`.
class CategorySummary {
  const CategorySummary({
    required this.id,
    required this.name,
    this.activeProductCount = 0,
  });

  final String id;
  final String name;
  final int activeProductCount;

  factory CategorySummary.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final name = (json['name'] as String? ?? '').trim();
    if (id.isEmpty || name.isEmpty) {
      throw const FormatException('Data kategori dari server tidak valid.');
    }
    final rawCount = json['activeProductCount'];
    final count = rawCount is int
        ? rawCount
        : (rawCount is num ? rawCount.toInt() : 0);
    return CategorySummary(
      id: id,
      name: name,
      activeProductCount: count,
    );
  }
}

/// Ringkasan kecamatan Kota Padang dari `GET /api/v1/districts` dan `GET /api/v1/home`.
class DistrictSummary {
  const DistrictSummary({
    required this.name,
    this.activeMerchantCount = 0,
    this.activeProductCount = 0,
  });

  final String name;
  final int activeMerchantCount;
  final int activeProductCount;

  factory DistrictSummary.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] as String? ?? '').trim();
    if (name.isEmpty) {
      throw const FormatException('Nama kecamatan dari server tidak valid.');
    }
    return DistrictSummary(
      name: name,
      activeMerchantCount: _asInt(json['activeMerchantCount']),
      activeProductCount: _asInt(json['activeProductCount']),
    );
  }
}

/// Ringkasan UMKM unggulan pada `GET /api/v1/home`.
class FeaturedMerchantSummary {
  const FeaturedMerchantSummary({
    required this.id,
    required this.name,
    required this.initials,
    required this.district,
    this.logoUrl,
    this.activeProductCount = 0,
  });

  final String id;
  final String name;
  final String initials;
  final String district;
  final String? logoUrl;
  final int activeProductCount;

  factory FeaturedMerchantSummary.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final name = (json['name'] as String? ?? '').trim();
    final district = (json['district'] as String? ?? '').trim();
    if (id.isEmpty || name.isEmpty || district.isEmpty) {
      throw const FormatException('Data UMKM unggulan dari server tidak valid.');
    }
    final rawInitials = (json['initials'] as String? ?? '').trim();
    final rawLogo = json['logoUrl'];
    return FeaturedMerchantSummary(
      id: id,
      name: name,
      initials: rawInitials.isNotEmpty ? rawInitials : _fallbackInitials(name),
      district: district,
      logoUrl: rawLogo is String && rawLogo.trim().isNotEmpty
          ? rawLogo.trim()
          : null,
      activeProductCount: _asInt(json['activeProductCount']),
    );
  }
}

/// Payload lengkap respons `GET /api/v1/home`.
class HomeData {
  const HomeData({
    required this.featuredDistrict,
    required this.featuredMerchant,
    required this.categories,
    required this.featuredProducts,
  });

  final DistrictSummary? featuredDistrict;
  final FeaturedMerchantSummary? featuredMerchant;
  final List<CategorySummary> categories;
  final List<Product> featuredProducts;

  factory HomeData.fromJson(Map<String, dynamic> json) {
    final rawDistrict = json['featuredDistrict'];
    final rawMerchant = json['featuredMerchant'];
    final rawCategories = json['categories'];
    final rawProducts = json['featuredProducts'];

    return HomeData(
      featuredDistrict: rawDistrict is Map<String, dynamic>
          ? DistrictSummary.fromJson(rawDistrict)
          : null,
      featuredMerchant: rawMerchant is Map<String, dynamic>
          ? FeaturedMerchantSummary.fromJson(rawMerchant)
          : null,
      categories: rawCategories is List
          ? rawCategories
              .whereType<Map<String, dynamic>>()
              .map(CategorySummary.fromJson)
              .toList(growable: false)
          : const <CategorySummary>[],
      featuredProducts: rawProducts is List
          ? rawProducts
              .whereType<Map<String, dynamic>>()
              .map(Product.fromApiJson)
              .toList(growable: false)
          : const <Product>[],
    );
  }
}

/// Metadata paginasi standar REST API LokalKita.
class PaginationMeta {
  const PaginationMeta({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  final int page;
  final int limit;
  final int total;
  final int totalPages;

  bool get hasNextPage => page < totalPages;

  factory PaginationMeta.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const PaginationMeta(page: 1, limit: 20, total: 0, totalPages: 0);
    }
    return PaginationMeta(
      page: _asInt(json['page'], fallback: 1),
      limit: _asInt(json['limit'], fallback: 20),
      total: _asInt(json['total']),
      totalPages: _asInt(json['totalPages']),
    );
  }
}

/// Hasil daftar produk terpaginasi (`GET /api/v1/products`, `GET /api/v1/umkm/:id/products`).
class PaginatedProducts {
  const PaginatedProducts({
    required this.items,
    required this.meta,
  });

  final List<Product> items;
  final PaginationMeta meta;
}

int _asInt(dynamic value, {int fallback = 0}) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return fallback;
}

String _fallbackInitials(String name) {
  final words = name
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
