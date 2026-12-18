import '../../../core/theme/app_colors.dart';
import '../models/product.dart';

/// Satu sumber data contoh produk UMKM Kota Padang untuk mode demo.
abstract final class SampleProducts {
  static const List<Product> items = <Product>[
    Product(
      id: 'prod-brownies-uni-rani',
      name: 'Brownies Cokelat Panggang',
      price: 45000,
      merchantId: 'umkm-dapur-uni-rani',
      merchantName: 'Dapur Uni Rani',
      merchantInitials: 'UR',
      district: 'Pauh',
      category: 'Kue & Roti',
      stockStatus: ProductStockStatus.available,
      updatedAt: '7 Des 2026, 08:00 WIB',
      description:
          'Brownies panggang cokelat pekat ukuran 20×10 cm dengan taburan almond panggang dan choco chips. Dipanggang setiap pagi tanpa bahan pengawet.',
      imageAsset: 'assets/images/products/brownies-cokelat-panggang.webp',
      placeholderColor: AppColors.placeholderSage,
    ),
    Product(
      id: 'prod-bolu-pisang-uni-rani',
      name: 'Bolu Pisang Raja Lembut',
      price: 35000,
      merchantId: 'umkm-dapur-uni-rani',
      merchantName: 'Dapur Uni Rani',
      merchantInitials: 'UR',
      district: 'Pauh',
      category: 'Kue & Roti',
      stockStatus: ProductStockStatus.limited,
      updatedAt: '7 Des 2026, 09:15 WIB',
      description:
          'Bolu pisang raja asli yang lembut, harum, dan manis pas. Dipanggang segar setiap pagi, cocok untuk teman minum teh sore maupun hantaran keluarga.',
      imageAsset: 'assets/images/products/bolu-pisang-raja-lembut.webp',
      placeholderColor: AppColors.placeholderCream,
    ),
    Product(
      id: 'prod-kopi-susu-gula-aren',
      name: 'Kopi Susu Gula Aren Minang',
      price: 22000,
      merchantId: 'umkm-kopi-ranah-minang',
      merchantName: 'Kopi Ranah Minang',
      merchantInitials: 'KR',
      district: 'Padang Barat',
      category: 'Minuman',
      stockStatus: ProductStockStatus.available,
      updatedAt: '7 Des 2026, 10:00 WIB',
      description:
          'Perpaduan espresso biji kopi pilihan Sumatera Barat, susu segar creamy, dan gula aren organik asli dalam kemasan botol 250 ml siap minum.',
      imageAsset: 'assets/images/products/kopi-susu-gula-aren-minang.webp',
      placeholderColor: AppColors.placeholderSage,
    ),
    Product(
      id: 'prod-keripik-sanjai-balado',
      name: 'Keripik Sanjai Balado Crisp',
      price: 28000,
      merchantId: 'umkm-sanjai-kriya-uni-eli',
      merchantName: 'Sanjai & Kriya Uni Eli',
      merchantInitials: 'UE',
      district: 'Padang Utara',
      category: 'Oleh-oleh',
      stockStatus: ProductStockStatus.outOfStock,
      updatedAt: '7 Des 2026, 11:00 WIB',
      description:
          'Keripik singkong iris tipis renyah berbalut bumbu cabai merah balado khas Minang kemasan 200 gram. Gurih, pedas manis, dan cocok untuk oleh-oleh.',
      imageAsset: 'assets/images/products/keripik-sanjai-balado-crisp.webp',
      placeholderColor: AppColors.placeholderMist,
    ),
  ];

  /// Mengambil produk berdasarkan ID dari daftar contoh.
  static Product? findById(String id) {
    for (final product in items) {
      if (product.id == id) {
        return product;
      }
    }
    return null;
  }

  /// Mengambil daftar produk milik satu UMKM berdasarkan ID UMKM.
  static List<Product> findByMerchantId(String merchantId) {
    return items
        .where((product) => product.merchantId == merchantId)
        .toList(growable: false);
  }
}
