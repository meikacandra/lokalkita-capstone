import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/app_services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/centered_success_popup.dart';
import '../../auth/state/demo_session.dart';
import '../../cart/state/cart_store.dart';
import '../../consumer/presentation/consumer_main_screen.dart';
import '../data/sample_products.dart';
import '../models/product.dart';
import '../widgets/product_image_box.dart';

/// Layar Detail Produk (Customer Mobile / 05 · Detail Produk).
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.productId,
  });

  final String productId;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _quantity = 1;
  bool _isAddingToCart = false;
  bool _isLoading = false;
  bool _isNotFound = false;
  String? _errorMessage;
  Product? _remoteProduct;
  int _loadSeq = 0;

  bool get _isOnline =>
      AppServices.instance.isOnline &&
      AppServices.instance.discoveryRepository != null;

  Product? get _product =>
      _isOnline ? _remoteProduct : SampleProducts.findById(widget.productId);

  @override
  void initState() {
    super.initState();
    if (_isOnline) {
      _loadProductDetail();
    }
  }

  Future<void> _loadProductDetail() async {
    final repo = AppServices.instance.discoveryRepository;
    if (repo == null) {
      return;
    }

    final seq = ++_loadSeq;
    setState(() {
      _isLoading = true;
      _isNotFound = false;
      _errorMessage = null;
    });

    try {
      final product = await repo.getProductDetail(widget.productId);
      if (!mounted || seq != _loadSeq) {
        return;
      }
      setState(() {
        _remoteProduct = product;
        _isLoading = false;
        _isNotFound = false;
        _errorMessage = null;
      });
    } on ApiException catch (err) {
      if (!mounted || seq != _loadSeq) {
        return;
      }
      setState(() {
        _isLoading = false;
        _isNotFound = err.isNotFound;
        _errorMessage = err.isNotFound ? null : err.message;
      });
    } catch (_) {
      if (!mounted || seq != _loadSeq) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Gagal memuat detail produk. Periksa koneksi Anda dan coba lagi.';
      });
    }
  }

  void _decrementQuantity() {
    if (_quantity <= 1) {
      return;
    }
    setState(() {
      _quantity--;
    });
  }

  void _incrementQuantity() {
    if (_quantity >= CartStore.maxQuantityPerItem) {
      return;
    }
    setState(() {
      _quantity++;
    });
  }

  Future<void> _handleAddToCart(Product product) async {
    if (_isAddingToCart) {
      return;
    }
    setState(() {
      _isAddingToCart = true;
    });

    final addedQuantity = _quantity;
    final added = CartStore.instance.addItem(
      product,
      quantity: addedQuantity,
    );
    if (!added) {
      if (mounted) {
        setState(() {
          _isAddingToCart = false;
        });
        _showSnackBar(
          message:
              'Jumlah item telah mencapai batas maksimum atau produk tidak tersedia.',
          backgroundColor: AppColors.error,
        );
      }
      return;
    }

    if (mounted) {
      setState(() {
        _quantity = 1;
      });
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await CenteredSuccessPopup.show(
      context,
      title: 'Berhasil Ditambahkan!',
      message: 'Produk telah masuk ke keranjang belanja.',
      supportingText: 'Kembali ke katalog...',
      dialogKey: const Key('add_to_cart_success_popup'),
    );

    if (!mounted) {
      return;
    }

    ConsumerMainScreen.requestCatalogTab();
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.popUntil(
        (route) => route.settings.name == AppRoutes.home || route.isFirst,
      );
    }

    if (mounted) {
      setState(() {
        _isAddingToCart = false;
      });
    }
  }

  void _handleMerchantProfileTap(Product product) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pushNamed(
      AppRoutes.merchantProfile,
      arguments: product.merchantId,
    );
  }

  Future<void> _handleLogout() async {
    await AppServices.instance.sessionController?.logout();
    DemoSession.clear();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (_) => false,
    );
  }

  void _showSnackBar({
    required String message,
    required Color backgroundColor,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          backgroundColor: backgroundColor,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightSystemUiOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        body: SafeArea(
          bottom: product == null,
          child: Column(
            children: [
              _DetailHeader(
                onBack: () => Navigator.of(context).pop(),
                onLogout: _handleLogout,
              ),
              Expanded(child: _buildBody(product)),
            ],
          ),
        ),
        bottomNavigationBar: product == null ? null : _buildBottomBar(product),
      ),
    );
  }

  Widget _buildBody(Product? product) {
    if (_isOnline && _isLoading && product == null) {
      return const Center(
        child: CircularProgressIndicator(
          key: Key('product_detail_loading_indicator'),
          color: AppColors.brandGreen,
        ),
      );
    }

    if (_isOnline && _errorMessage != null && product == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 36, color: AppColors.error),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                key: const Key('product_detail_retry_button'),
                onPressed: _loadProductDetail,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.brandGreen,
                  side: const BorderSide(color: AppColors.brandGreen, width: 1.2),
                ),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (product == null || _isNotFound) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Produk tidak ditemukan atau sudah tidak tersedia.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final content = _buildProductContent(product);
    if (_isOnline) {
      return RefreshIndicator(
        color: AppColors.brandGreen,
        onRefresh: _loadProductDetail,
        child: content,
      );
    }
    return content;
  }

  Widget _buildProductContent(Product product) {
    final isUnavailable = !product.stockStatus.isOrderable;

    return SingleChildScrollView(
      key: const Key('product_detail_scroll_view'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DetailPhoto(product: product),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetaPill(label: product.category),
                  _MetaPill(label: 'Kec. ${product.district}, Padang'),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                product.name,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    product.formattedPrice,
                    style: TextStyle(
                      color: isUnavailable
                          ? AppColors.stockEmptyText
                          : AppColors.brandGreen,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (_isOnline)
                    Text(
                      '/ ${product.unit}',
                      key: const Key('product_detail_unit_text'),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _DetailStockBadge(status: product.stockStatus),
                  Text(
                    'Diperbarui: ${product.updatedAt}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              const Text(
                'Deskripsi',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                product.description,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              _MerchantSummaryCard(
                product: product,
                onProfileTap: () => _handleMerchantProfileTap(product),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(Product product) {
    final isUnavailable = !product.stockStatus.isOrderable;
    final canDecrement = !isUnavailable && _quantity > 1;
    final canIncrement =
        !isUnavailable && _quantity < CartStore.maxQuantityPerItem;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.cardBackground,
        border: Border(
          top: BorderSide(color: AppColors.cardBorder, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: isUnavailable
                      ? AppColors.stockEmptyBg
                      : AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.inputBorder, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: const Key('detail_qty_minus_button'),
                      tooltip: 'Kurangi jumlah',
                      onPressed: canDecrement ? _decrementQuantity : null,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 38,
                        minHeight: 44,
                      ),
                      icon: Icon(
                        Icons.remove_rounded,
                        size: 18,
                        color: canDecrement
                            ? AppColors.textPrimary
                            : AppColors.iconMuted.withValues(alpha: 0.45),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 26),
                      child: Text(
                        '$_quantity',
                        key: const Key('detail_qty_value'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isUnavailable
                              ? AppColors.stockEmptyText
                              : AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('detail_qty_plus_button'),
                      tooltip: 'Tambah jumlah',
                      onPressed: canIncrement ? _incrementQuantity : null,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 38,
                        minHeight: 44,
                      ),
                      icon: Icon(
                        Icons.add_rounded,
                        size: 18,
                        color: canIncrement
                            ? AppColors.textPrimary
                            : AppColors.iconMuted.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  key: const Key('detail_add_to_cart_button'),
                  onPressed: (isUnavailable || _isAddingToCart)
                      ? null
                      : () => _handleAddToCart(product),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryButton,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.stockEmptyBg,
                    disabledForegroundColor: AppColors.stockEmptyText,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text(
                    'Tambah ke Keranjang',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({
    required this.onBack,
    required this.onLogout,
  });

  final VoidCallback onBack;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.cardBackground,
        border: Border(
          bottom: BorderSide(color: AppColors.divider, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Material(
            color: AppColors.stockEmptyBg,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: const Key('product_detail_back_button'),
              onTap: onBack,
              borderRadius: BorderRadius.circular(12),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.chevron_left_rounded,
                  size: 24,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Detail Produk',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: AppColors.errorSurface,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              key: const Key('product_detail_logout_button'),
              onTap: onLogout,
              borderRadius: BorderRadius.circular(10),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      size: 16,
                      color: AppColors.error,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Keluar',
                      style: TextStyle(
                        color: AppColors.error,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailPhoto extends StatelessWidget {
  const _DetailPhoto({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return ProductImageBox(
      height: 215,
      borderRadius: 18,
      placeholderColor: product.placeholderColor,
      imageUrl: product.imageUrl,
      imageAsset: product.imageAsset,
      iconSize: 36,
      labelFontSize: 13,
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.stockAvailableBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.brandGreen,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DetailStockBadge extends StatelessWidget {
  const _DetailStockBadge({required this.status});

  final ProductStockStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      ProductStockStatus.available => (
          AppColors.stockAvailableBg,
          AppColors.stockAvailableText,
        ),
      ProductStockStatus.limited => (
          AppColors.stockLimitedBg,
          AppColors.stockLimitedText,
        ),
      ProductStockStatus.preOrder => (
          AppColors.stockPreOrderBg,
          AppColors.stockPreOrderText,
        ),
      ProductStockStatus.outOfStock || ProductStockStatus.unknown => (
          AppColors.stockEmptyBg,
          AppColors.stockEmptyText,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: fg,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MerchantSummaryCard extends StatelessWidget {
  const _MerchantSummaryCard({
    required this.product,
    required this.onProfileTap,
  });

  final Product product;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Row(
        children: [
          MerchantAvatarBox(
            size: 44,
            borderRadius: 12,
            initials: product.merchantInitials,
            fontSize: 15,
            logoUrl: product.merchantLogoUrl,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.merchantName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Kec. ${product.district}, Kota Padang',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: const Key('product_detail_merchant_profile_button'),
            onPressed: onProfileTap,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.brandGreen,
              side: const BorderSide(color: AppColors.brandGreen, width: 1.2),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Profil UMKM'),
          ),
        ],
      ),
    );
  }
}
