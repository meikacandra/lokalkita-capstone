import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../data/sample_merchants.dart';
import '../models/discovery_models.dart';
import '../models/product.dart';

/// Repository discovery & profil UMKM untuk Online Mode (`/home`, `/products`, `/categories`, `/districts`, `/umkm`).
class DiscoveryRepository {
  DiscoveryRepository({required this.apiClient});

  final ApiClient apiClient;

  Future<HomeData> getHome({int featuredLimit = 6}) async {
    final response = await apiClient.getJson(
      '/home',
      queryParameters: <String, String>{
        'featuredLimit': '$featuredLimit',
      },
    );

    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Data beranda dari server tidak valid.',
      );
    }

    try {
      return HomeData.fromJson(data);
    } on FormatException catch (err) {
      throw ApiException(code: 'MALFORMED_RESPONSE', message: err.message);
    }
  }

  Future<List<CategorySummary>> getCategories() async {
    final response = await apiClient.getJson('/categories');
    final data = response['data'];
    if (data is! List) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Daftar kategori dari server tidak valid.',
      );
    }

    try {
      return data
          .whereType<Map<String, dynamic>>()
          .map(CategorySummary.fromJson)
          .toList(growable: false);
    } on FormatException catch (err) {
      throw ApiException(code: 'MALFORMED_RESPONSE', message: err.message);
    }
  }

  Future<List<DistrictSummary>> getDistricts({
    bool onlyWithProducts = false,
  }) async {
    final response = await apiClient.getJson(
      '/districts',
      queryParameters: <String, String>{
        'onlyWithProducts': onlyWithProducts ? 'true' : 'false',
      },
    );
    final data = response['data'];
    if (data is! List) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Daftar kecamatan dari server tidak valid.',
      );
    }

    try {
      return data
          .whereType<Map<String, dynamic>>()
          .map(DistrictSummary.fromJson)
          .toList(growable: false);
    } on FormatException catch (err) {
      throw ApiException(code: 'MALFORMED_RESPONSE', message: err.message);
    }
  }

  Future<PaginatedProducts> getProducts({
    String? search,
    String? district,
    String? categoryId,
    int page = 1,
    int limit = 20,
  }) async {
    final params = <String, String>{
      'page': '$page',
      'limit': '$limit',
    };
    final trimmedSearch = search?.trim() ?? '';
    if (trimmedSearch.isNotEmpty) {
      params['search'] = trimmedSearch;
    }
    if (district != null && district.trim().isNotEmpty) {
      params['district'] = district.trim();
    }
    if (categoryId != null && categoryId.trim().isNotEmpty) {
      params['categoryId'] = categoryId.trim();
    }

    final response = await apiClient.getJson(
      '/products',
      queryParameters: params,
    );

    final data = response['data'];
    if (data is! List) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Daftar produk dari server tidak valid.',
      );
    }

    final rawMeta = response['meta'];
    try {
      return PaginatedProducts(
        items: data
            .whereType<Map<String, dynamic>>()
            .map(Product.fromApiJson)
            .toList(growable: false),
        meta: PaginationMeta.fromJson(
          rawMeta is Map<String, dynamic> ? rawMeta : null,
        ),
      );
    } on FormatException catch (err) {
      throw ApiException(code: 'MALFORMED_RESPONSE', message: err.message);
    }
  }

  Future<Product> getProductDetail(String productId) async {
    final response = await apiClient.getJson('/products/$productId');
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Detail produk dari server tidak valid.',
      );
    }

    try {
      return Product.fromApiJson(data);
    } on FormatException catch (err) {
      throw ApiException(code: 'MALFORMED_RESPONSE', message: err.message);
    }
  }

  Future<MerchantContact> getMerchantProfile(String merchantId) async {
    final response = await apiClient.getJson('/umkm/$merchantId');
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Profil UMKM dari server tidak valid.',
      );
    }

    try {
      return MerchantContact.fromApiJson(data);
    } on FormatException catch (err) {
      throw ApiException(code: 'MALFORMED_RESPONSE', message: err.message);
    }
  }

  Future<PaginatedProducts> getMerchantProducts(
    String merchantId, {
    int page = 1,
    int limit = 20,
  }) async {
    final response = await apiClient.getJson(
      '/umkm/$merchantId/products',
      queryParameters: <String, String>{
        'page': '$page',
        'limit': '$limit',
      },
    );

    final data = response['data'];
    if (data is! List) {
      throw const ApiException(
        code: 'MALFORMED_RESPONSE',
        message: 'Katalog produk UMKM dari server tidak valid.',
      );
    }

    final rawMeta = response['meta'];
    try {
      return PaginatedProducts(
        items: data
            .whereType<Map<String, dynamic>>()
            .map(Product.fromApiJson)
            .toList(growable: false),
        meta: PaginationMeta.fromJson(
          rawMeta is Map<String, dynamic> ? rawMeta : null,
        ),
      );
    } on FormatException catch (err) {
      throw ApiException(code: 'MALFORMED_RESPONSE', message: err.message);
    }
  }
}
