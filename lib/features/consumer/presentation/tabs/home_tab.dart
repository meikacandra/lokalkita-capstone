import 'package:flutter/material.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/app_services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../cart/state/cart_store.dart';
import '../../../catalog/data/sample_products.dart';
import '../../../catalog/models/discovery_models.dart';
import '../../../catalog/models/product.dart';
import '../../../catalog/widgets/product_card.dart';

typedef HomeCategorySelectionCallback = void Function(
  String category, {
  String? categoryId,
});

class _HomeCategoryItem {
  const _HomeCategoryItem({
    this.id,
    required this.label,
    required this.icon,
    this.highlighted = false,
  });

  final String? id;
  final String label;
  final IconData icon;
  final bool highlighted;
}

/// Tab Beranda (Customer Mobile / 03 · Beranda).
///
/// Demo Mode menggunakan data contoh lokal; Online Mode mengambil data
/// deterministik dari `GET /api/v1/home`.
class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.onOpenCatalog,
    required this.onSearchSubmitted,
    required this.onCategorySelected,
    required this.onDistrictSelected,
    this.products = SampleProducts.items,
  });

  final VoidCallback onOpenCatalog;
  final ValueChanged<String> onSearchSubmitted;
  final HomeCategorySelectionCallback onCategorySelected;
  final ValueChanged<String> onDistrictSelected;
  final List<Product> products;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  static const List<_HomeCategoryItem> _demoCategories = <_HomeCategoryItem>[
    _HomeCategoryItem(
      label: 'Makanan',
      icon: Icons.restaurant_outlined,
      highlighted: true,
    ),
    _HomeCategoryItem(
      label: 'Kue & Roti',
      icon: Icons.cake_outlined,
    ),
    _HomeCategoryItem(
      label: 'Minuman',
      icon: Icons.local_cafe_outlined,
    ),
    _HomeCategoryItem(
      label: 'Oleh-oleh',
      icon: Icons.card_giftcard_outlined,
    ),
    _HomeCategoryItem(
      label: 'Kerajinan',
      icon: Icons.shopping_bag_outlined,
    ),
  ];

  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  HomeData? _homeData;
  int _loadSeq = 0;

  bool get _isOnline =>
      AppServices.instance.isOnline &&
      AppServices.instance.discoveryRepository != null;

  @override
  void initState() {
    super.initState();
    if (_isOnline) {
      _loadHomeData();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHomeData() async {
    final repo = AppServices.instance.discoveryRepository;
    if (repo == null) {
      return;
    }

    final seq = ++_loadSeq;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await repo.getHome(featuredLimit: 6);
      if (!mounted || seq != _loadSeq) {
        return;
      }
      setState(() {
        _homeData = data;
        _isLoading = false;
        _errorMessage = null;
      });
    } on ApiException catch (err) {
      if (!mounted || seq != _loadSeq) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = err.message;
      });
    } catch (_) {
      if (!mounted || seq != _loadSeq) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat Beranda. Periksa koneksi Anda dan coba lagi.';
      });
    }
  }

  static IconData _iconForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('makanan')) {
      return Icons.restaurant_outlined;
    }
    if (lower.contains('kue') || lower.contains('roti')) {
      return Icons.cake_outlined;
    }
    if (lower.contains('minuman') || lower.contains('kopi')) {
      return Icons.local_cafe_outlined;
    }
    if (lower.contains('oleh')) {
      return Icons.card_giftcard_outlined;
    }
    if (lower.contains('kerajinan') || lower.contains('kriya')) {
      return Icons.shopping_bag_outlined;
    }
    return Icons.category_outlined;
  }

  List<_HomeCategoryItem> get _activeCategories {
    if (!_isOnline) {
      return _demoCategories;
    }
    final categories = _homeData?.categories ?? const <CategorySummary>[];
    return [
      for (var i = 0; i < categories.length; i++)
        _HomeCategoryItem(
          id: categories[i].id,
          label: categories[i].name,
          icon: _iconForCategory(categories[i].name),
          highlighted: i == 0,
        ),
    ];
  }

  List<Product> get _activeProducts {
    if (!_isOnline) {
      return widget.products;
    }
    return _homeData?.featuredProducts ?? const <Product>[];
  }

  void _submitSearch([String? rawValue]) {
    final query = (rawValue ?? _searchController.text).trim();
    FocusScope.of(context).unfocus();
    widget.onSearchSubmitted(query);
  }

  void _openProductDetail(Product product) {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pushNamed(
      AppRoutes.productDetail,
      arguments: product.id,
    );
  }

  void _openMerchantProfile(String merchantId) {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pushNamed(
      AppRoutes.merchantProfile,
      arguments: merchantId,
    );
  }

  void _handleQuickAdd(Product product) {
    final added = CartStore.instance.addItem(product, quantity: 1);
    if (!added) {
      return;
    }
    final total = CartStore.instance.quantityOf(product.id);
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '1 ${product.name} ditambahkan ke keranjang (Total: $total).',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          backgroundColor: AppColors.primaryButton,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final cardExtent = 266 * textScale.clamp(1.0, 1.35);
    final categories = _activeCategories;
    final products = _activeProducts;

    final scrollView = CustomScrollView(
      key: const Key('home_scroll_view'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HeroSection(
                  searchController: _searchController,
                  onSearchChanged: () => setState(() {}),
                  onSearchSubmitted: _submitSearch,
                ),
                if (_isOnline && _isLoading && _homeData == null) ...[
                  const SizedBox(height: 28),
                  const Center(
                    child: CircularProgressIndicator(
                      key: Key('home_loading_indicator'),
                      color: AppColors.brandGreen,
                    ),
                  ),
                ] else if (_isOnline &&
                    _errorMessage != null &&
                    _homeData == null) ...[
                  const SizedBox(height: 18),
                  _HomeErrorCard(
                    message: _errorMessage!,
                    onRetry: _loadHomeData,
                  ),
                ] else ...[
                  if (_buildHighlightsSection() case final highlights?) ...[
                    const SizedBox(height: 14),
                    highlights,
                  ],
                  if (categories.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _SectionHeader(
                      title: 'Kategori',
                      actionLabel: 'Lihat semua',
                      actionKey: const Key('home_see_all_categories_button'),
                      onActionTap: widget.onOpenCatalog,
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < categories.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            _CategoryTile(
                              item: categories[i],
                              onTap: () => widget.onCategorySelected(
                                categories[i].label,
                                categoryId: categories[i].id,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _SectionHeader(
                    title: 'Produk UMKM Pilihan',
                    actionLabel: 'Buka Katalog',
                    actionKey: const Key('home_open_catalog_button'),
                    onActionTap: widget.onOpenCatalog,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (!(_isOnline && _isLoading && _homeData == null) &&
            !(_isOnline && _errorMessage != null && _homeData == null))
          if (products.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
              sliver: SliverToBoxAdapter(
                child: _HomeEmptyProductsCard(),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: cardExtent,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final product = products[index];
                    return ProductCard(
                      key: Key('home_product_card_${product.id}'),
                      product: product,
                      showAddButton: true,
                      onTap: () => _openProductDetail(product),
                      onAddToCart: () => _handleQuickAdd(product),
                    );
                  },
                  childCount: products.length,
                ),
              ),
            ),
      ],
    );

    if (_isOnline) {
      return RefreshIndicator(
        color: AppColors.brandGreen,
        onRefresh: _loadHomeData,
        child: scrollView,
      );
    }

    return scrollView;
  }

  Widget? _buildHighlightsSection() {
    if (!_isOnline) {
      return _HighlightsRow(
        districtTitle: 'Kecamatan Pauh',
        districtSubtitle: 'Lihat produk UMKM sekitar Unand',
        onDistrictTap: () => widget.onDistrictSelected('Pauh'),
        merchantTitle: 'Dapur Uni Rani',
        merchantSubtitle: 'Lihat cerita & katalog usaha',
        onMerchantTap: () => _openMerchantProfile('umkm-dapur-uni-rani'),
      );
    }

    final featuredDistrict = _homeData?.featuredDistrict;
    final featuredMerchant = _homeData?.featuredMerchant;
    if (featuredDistrict == null && featuredMerchant == null) {
      return null;
    }

    return _HighlightsRow(
      districtTitle: featuredDistrict != null
          ? 'Kecamatan ${featuredDistrict.name}'
          : null,
      districtSubtitle: featuredDistrict != null
          ? '${featuredDistrict.activeProductCount} produk · ${featuredDistrict.activeMerchantCount} UMKM aktif'
          : null,
      onDistrictTap: featuredDistrict != null
          ? () => widget.onDistrictSelected(featuredDistrict.name)
          : null,
      merchantTitle: featuredMerchant?.name,
      merchantSubtitle: featuredMerchant != null
          ? 'Kec. ${featuredMerchant.district} · ${featuredMerchant.activeProductCount} produk'
          : null,
      onMerchantTap: featuredMerchant != null
          ? () => _openMerchantProfile(featuredMerchant.id)
          : null,
    );
  }
}

class _HomeErrorCard extends StatelessWidget {
  const _HomeErrorCard({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 32, color: AppColors.error),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            key: const Key('home_retry_button'),
            onPressed: onRetry,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.brandGreen,
              side: const BorderSide(color: AppColors.brandGreen, width: 1.2),
            ),
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

class _HomeEmptyProductsCard extends StatelessWidget {
  const _HomeEmptyProductsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.storefront_outlined,
            size: 28,
            color: AppColors.brandGreen,
          ),
          SizedBox(height: 10),
          Text(
            'Belum ada produk UMKM tersedia',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Produk UMKM Kota Padang yang aktif akan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroSection extends StatelessWidget {
  const _HeroSection({
    required this.searchController,
    required this.onSearchChanged,
    required this.onSearchSubmitted,
  });

  final TextEditingController searchController;
  final VoidCallback onSearchChanged;
  final ValueChanged<String> onSearchSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.heroGreen,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: CustomPaint(
          painter: _HeroRingsPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Discover Nearby, Support Local',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text.rich(
                  TextSpan(
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      letterSpacing: -0.3,
                    ),
                    children: [
                      TextSpan(text: 'Karya Lokal Kota Padang,\nLangsung dari '),
                      TextSpan(
                        text: 'Tangan Pertama.',
                        style: TextStyle(
                          color: AppColors.heroAccentGold,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const Key('home_search_field'),
                  controller: searchController,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => onSearchChanged(),
                  onSubmitted: onSearchSubmitted,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.cardBackground,
                    hintText: 'Cari produk atau nama UMKM Padang...',
                    hintStyle: const TextStyle(
                      color: AppColors.textHint,
                      fontSize: 13,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.brandGreenBright,
                        width: 1.5,
                      ),
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: AppColors.brandGreen,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 42,
                      minHeight: 42,
                    ),
                    suffixIcon: searchController.text.trim().isNotEmpty
                        ? IconButton(
                            key: const Key('home_search_submit_button'),
                            tooltip: 'Cari di Katalog',
                            onPressed: () =>
                                onSearchSubmitted(searchController.text),
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: AppColors.brandGreen,
                            ),
                          )
                        : null,
                    suffixIconConstraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightsRow extends StatelessWidget {
  const _HighlightsRow({
    this.districtTitle,
    this.districtSubtitle,
    this.onDistrictTap,
    this.merchantTitle,
    this.merchantSubtitle,
    this.onMerchantTap,
  });

  final String? districtTitle;
  final String? districtSubtitle;
  final VoidCallback? onDistrictTap;
  final String? merchantTitle;
  final String? merchantSubtitle;
  final VoidCallback? onMerchantTap;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (districtTitle != null)
            Expanded(
              child: Material(
                color: AppColors.darkCardSurface,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: const Key('home_popular_district_card'),
                  onTap: onDistrictTap,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Wilayah Populer',
                                style: TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.location_on_outlined,
                              size: 16,
                              color: AppColors.brandGreenBright,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          districtTitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          districtSubtitle ?? '',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (districtTitle != null && merchantTitle != null)
            const SizedBox(width: 12),
          if (merchantTitle != null)
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder, width: 1),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    key: const Key('home_featured_merchant_card'),
                    onTap: onMerchantTap,
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Profil UMKM',
                                  style: TextStyle(
                                    color: AppColors.brandGreen,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.storefront_outlined,
                                size: 16,
                                color: AppColors.brandGreen,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            merchantTitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            merchantSubtitle ?? '',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.actionKey,
    required this.onActionTap,
  });

  final String title;
  final String actionLabel;
  final Key actionKey;
  final VoidCallback onActionTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          key: actionKey,
          onTap: onActionTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              actionLabel,
              style: const TextStyle(
                color: AppColors.brandGreen,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.item,
    required this.onTap,
  });

  final _HomeCategoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final backgroundColor = item.highlighted
        ? AppColors.bannerBackground
        : AppColors.cardBackground;
    final borderColor =
        item.highlighted ? AppColors.bannerAccentRing : AppColors.cardBorder;
    final foregroundColor =
        item.highlighted ? AppColors.brandGreen : AppColors.textPrimary;

    return Container(
      width: 74,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: Key('home_category_${item.label}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  item.icon,
                  size: 20,
                  color: foregroundColor,
                ),
                const SizedBox(height: 6),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: foregroundColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroRingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final ringPaint = Paint()
      ..color = AppColors.heroGreenRing
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    final center = Offset(size.width * 0.92, size.height * 0.14);
    const radii = <double>[44, 72, 100, 128, 156];
    for (final radius in radii) {
      canvas.drawCircle(center, radius, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
