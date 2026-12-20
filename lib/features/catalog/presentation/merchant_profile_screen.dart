import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/app_services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/centered_success_popup.dart';
import '../../auth/state/demo_session.dart';
import '../../cart/services/whatsapp_order_launcher.dart';
import '../../cart/state/cart_store.dart';
import '../data/sample_merchants.dart';
import '../data/sample_products.dart';
import '../models/discovery_models.dart';
import '../models/product.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image_box.dart';

/// Layar Profil UMKM (Customer Mobile / 06 · Profil UMKM).
class MerchantProfileScreen extends StatefulWidget {
  const MerchantProfileScreen({
    super.key,
    required this.merchantId,
  });

  final String merchantId;

  @override
  State<MerchantProfileScreen> createState() => _MerchantProfileScreenState();
}

class _MerchantProfileScreenState extends State<MerchantProfileScreen> {
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isNotFound = false;
  String? _errorMessage;
  MerchantContact? _remoteMerchant;
  List<Product> _remoteProducts = const <Product>[];
  PaginationMeta _paginationMeta = const PaginationMeta(
    page: 1,
    limit: 20,
    total: 0,
    totalPages: 0,
  );
  int _loadSeq = 0;

  bool get _isOnline =>
      AppServices.instance.isOnline &&
      AppServices.instance.discoveryRepository != null;

  MerchantContact? get _merchant =>
      _isOnline ? _remoteMerchant : SampleMerchants.findById(widget.merchantId);

  List<Product> get _products => _isOnline
      ? _remoteProducts
      : SampleProducts.findByMerchantId(widget.merchantId);

  @override
  void initState() {
    super.initState();
    if (_isOnline) {
      _loadMerchantData();
    }
  }

  Future<void> _loadMerchantData() async {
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
      final results = await Future.wait<dynamic>([
        repo.getMerchantProfile(widget.merchantId),
        repo.getMerchantProducts(widget.merchantId, page: 1, limit: 20),
      ]);
      if (!mounted || seq != _loadSeq) {
        return;
      }
      final merchant = results[0] as MerchantContact;
      final productsPage = results[1] as PaginatedProducts;
      setState(() {
        _remoteMerchant = merchant;
        _remoteProducts = productsPage.items;
        _paginationMeta = productsPage.meta;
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
            'Gagal memuat profil UMKM. Periksa koneksi Anda dan coba lagi.';
      });
    }
  }

  Future<void> _loadMoreProducts() async {
    final repo = AppServices.instance.discoveryRepository;
    if (repo == null || _isLoadingMore || !_paginationMeta.hasNextPage) {
      return;
    }

    final seq = _loadSeq;
    setState(() {
      _isLoadingMore = true;
    });

    try {
      final nextPage = await repo.getMerchantProducts(
        widget.merchantId,
        page: _paginationMeta.page + 1,
        limit: 20,
      );
      if (!mounted || seq != _loadSeq) {
        return;
      }
      final seen = _remoteProducts.map((p) => p.id).toSet();
      setState(() {
        _remoteProducts = <Product>[
          ..._remoteProducts,
          for (final item in nextPage.items)
            if (seen.add(item.id)) item,
        ];
        _paginationMeta = nextPage.meta;
        _isLoadingMore = false;
      });
    } on ApiException catch (err) {
      if (!mounted || seq != _loadSeq) {
        return;
      }
      setState(() {
        _isLoadingMore = false;
      });
      _showSnackBar(message: err.message, backgroundColor: AppColors.error);
    } catch (_) {
      if (!mounted || seq != _loadSeq) {
        return;
      }
      setState(() {
        _isLoadingMore = false;
      });
    }
  }

  Future<void> _handleChatWhatsApp(MerchantContact merchant) async {
    final result = await WhatsAppOrderLauncher.openGeneralChat(
      merchantId: merchant.id,
      merchantName: merchant.name,
      directPhoneNumber: _isOnline ? merchant.whatsappNumber : null,
    );
    if (!mounted || result.isSuccess) {
      return;
    }

    _showSnackBar(
      message: result.errorMessage ?? 'Gagal membuka WhatsApp.',
      backgroundColor: AppColors.error,
    );
  }

  bool _isAddingProduct = false;

  Future<void> _handleAddProduct(Product product) async {
    if (_isAddingProduct) {
      return;
    }
    final added = CartStore.instance.addItem(product, quantity: 1);
    if (!added) {
      return;
    }
    _isAddingProduct = true;
    try {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await CenteredSuccessPopup.show(
        context,
        title: 'Berhasil Ditambahkan!',
        message: 'Produk telah masuk ke keranjang belanja.',
        dialogKey: const Key('add_to_cart_success_popup'),
      );
    } finally {
      _isAddingProduct = false;
    }
  }

  void _handleOpenProductDetail(Product product) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pushNamed(
      AppRoutes.productDetail,
      arguments: product.id,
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
    final merchant = _merchant;
    final products = _products;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightSystemUiOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        body: SafeArea(
          child: Column(
            children: [
              _ProfileHeader(
                onBack: () {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  Navigator.of(context).pop();
                },
                onLogout: _handleLogout,
              ),
              Expanded(child: _buildBody(merchant, products)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(MerchantContact? merchant, List<Product> products) {
    if (_isOnline && _isLoading && merchant == null) {
      return const Center(
        child: CircularProgressIndicator(
          key: Key('merchant_profile_loading_indicator'),
          color: AppColors.brandGreen,
        ),
      );
    }

    if (_isOnline && _errorMessage != null && merchant == null) {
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
                key: const Key('merchant_profile_retry_button'),
                onPressed: _loadMerchantData,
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

    if (merchant == null || _isNotFound) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Profil UMKM tidak ditemukan atau sudah tidak aktif.',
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

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final cardExtent = 266 * textScale.clamp(1.0, 1.35);
    final totalProductCount = _isOnline
        ? (_paginationMeta.total > 0
            ? _paginationMeta.total
            : products.length)
        : products.length;

    final scrollView = CustomScrollView(
      key: const Key('merchant_profile_scroll_view'),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MerchantIdentityCard(
                  merchant: merchant,
                  onChatWhatsApp: () => _handleChatWhatsApp(merchant),
                ),
                const SizedBox(height: 14),
                _MerchantStoryCard(story: merchant.story),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Katalog ${merchant.name}',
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
                    Text(
                      '$totalProductCount produk',
                      style: const TextStyle(
                        color: AppColors.brandGreen,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (products.isEmpty)
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Belum ada produk yang ditampilkan untuk UMKM ini.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                ),
              ),
            ),
          )
        else ...[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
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
                    key: Key('merchant_product_card_${product.id}'),
                    product: product,
                    showAddButton: true,
                    onTap: () => _handleOpenProductDetail(product),
                    onAddToCart: () => _handleAddProduct(product),
                  );
                },
                childCount: products.length,
              ),
            ),
          ),
          if (_isOnline && _paginationMeta.hasNextPage)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverToBoxAdapter(
                child: OutlinedButton(
                  key: const Key('merchant_products_load_more_button'),
                  onPressed: _isLoadingMore ? null : _loadMoreProducts,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.brandGreen,
                    side: const BorderSide(
                      color: AppColors.brandGreen,
                      width: 1.2,
                    ),
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoadingMore
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.brandGreen,
                          ),
                        )
                      : const Text('Muat Lebih Banyak'),
                ),
              ),
            ),
        ],
      ],
    );

    if (_isOnline) {
      return RefreshIndicator(
        color: AppColors.brandGreen,
        onRefresh: _loadMerchantData,
        child: scrollView,
      );
    }

    return scrollView;
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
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
              key: const Key('merchant_profile_back_button'),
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
              'Profil UMKM',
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
              key: const Key('merchant_profile_logout_button'),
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

class _MerchantIdentityCard extends StatelessWidget {
  const _MerchantIdentityCard({
    required this.merchant,
    required this.onChatWhatsApp,
  });

  final MerchantContact merchant;
  final VoidCallback onChatWhatsApp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MerchantAvatarBox(
                size: 56,
                borderRadius: 14,
                initials: merchant.initials,
                fontSize: 20,
                logoUrl: merchant.logoUrl,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      merchant.name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.stockAvailableBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Kec. ${merchant.district}, Padang',
                        style: const TextStyle(
                          color: AppColors.brandGreen,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.location_on_outlined,
            text: merchant.address,
          ),
          const SizedBox(height: 8),
          _InfoRow(
            icon: Icons.phone_outlined,
            text: merchant.formattedWhatsapp,
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            key: const Key('merchant_profile_chat_wa_button'),
            onPressed: onChatWhatsApp,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1D7A44),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
            label: const Text('Chat WhatsApp'),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            icon,
            size: 17,
            color: AppColors.brandGreen,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _MerchantStoryCard extends StatelessWidget {
  const _MerchantStoryCard({required this.story});

  final String story;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cerita Usaha',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            story,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
