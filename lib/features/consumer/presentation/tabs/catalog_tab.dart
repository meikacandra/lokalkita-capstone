import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/app_services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../catalog/data/sample_products.dart';
import '../../../catalog/models/discovery_models.dart';
import '../../../catalog/models/product.dart';
import '../../../catalog/state/catalog_filter_controller.dart';
import '../../../catalog/widgets/product_card.dart';

/// Tab Katalog dengan pencarian, filter kecamatan & kategori, tombol Reset,
/// dan grid produk dua kolom (mendukung Demo Mode lokal dan Online Mode API).
class CatalogTab extends StatefulWidget {
  const CatalogTab({
    super.key,
    this.products = SampleProducts.items,
    this.filterController,
    this.pageLimit = 20,
    this.searchDebounce = const Duration(milliseconds: 350),
  });

  final List<Product> products;
  final CatalogFilterController? filterController;
  final int pageLimit;
  final Duration searchDebounce;

  @override
  State<CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<CatalogTab> {
  final TextEditingController _searchController = TextEditingController();
  CatalogFilterController? _ownedController;

  Timer? _debounceTimer;
  int _requestSeq = 0;

  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _errorMessage;
  List<Product> _remoteProducts = const <Product>[];
  PaginationMeta _paginationMeta = const PaginationMeta(
    page: 1,
    limit: 20,
    total: 0,
    totalPages: 0,
  );
  List<CategorySummary> _remoteCategories = const <CategorySummary>[];
  List<DistrictSummary> _remoteDistricts = const <DistrictSummary>[];

  String _lastRequestedQuery = '';
  String? _lastRequestedDistrict;
  String? _lastRequestedCategoryId;

  CatalogFilterController get _controller =>
      widget.filterController ?? _ownedController!;

  bool get _isOnline =>
      AppServices.instance.isOnline &&
      AppServices.instance.discoveryRepository != null;

  @override
  void initState() {
    super.initState();
    if (widget.filterController == null) {
      _ownedController = CatalogFilterController();
    }
    _searchController.text = _controller.query;
    _controller.addListener(_onFilterChanged);
    if (_isOnline) {
      _loadFilterMetadata();
      _fetchProducts(page: 1, append: false);
    }
  }

  @override
  void didUpdateWidget(covariant CatalogTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterController != widget.filterController) {
      (oldWidget.filterController ?? _ownedController)
          ?.removeListener(_onFilterChanged);
      if (widget.filterController == null && _ownedController == null) {
        _ownedController = CatalogFilterController();
      }
      _syncSearchText();
      _controller.addListener(_onFilterChanged);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _controller.removeListener(_onFilterChanged);
    _ownedController?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onFilterChanged() {
    _syncSearchText();
    if (!_isOnline) {
      if (mounted) {
        setState(() {});
      }
      return;
    }

    final currentQuery = _controller.query.trim();
    final currentDistrict = _controller.district;
    final currentCategoryId = _resolveSelectedCategoryId();

    final queryChanged = currentQuery != _lastRequestedQuery;
    final filterChanged = currentDistrict != _lastRequestedDistrict ||
        currentCategoryId != _lastRequestedCategoryId;

    if (!queryChanged && !filterChanged) {
      if (mounted) {
        setState(() {});
      }
      return;
    }

    _debounceTimer?.cancel();
    if (filterChanged) {
      _fetchProducts(page: 1, append: false);
    } else {
      _debounceTimer = Timer(widget.searchDebounce, () {
        if (mounted) {
          _fetchProducts(page: 1, append: false);
        }
      });
      if (mounted) {
        setState(() {});
      }
    }
  }

  String? _resolveSelectedCategoryId() {
    if (_controller.categoryId != null &&
        _controller.categoryId!.trim().isNotEmpty) {
      return _controller.categoryId!.trim();
    }
    final selectedName = _controller.category;
    if (selectedName == null) {
      return null;
    }
    for (final cat in _remoteCategories) {
      if (cat.name == selectedName) {
        return cat.id;
      }
    }
    return null;
  }

  Future<void> _loadFilterMetadata() async {
    final repo = AppServices.instance.discoveryRepository;
    if (repo == null) {
      return;
    }
    try {
      final results = await Future.wait<dynamic>([
        repo.getCategories(),
        repo.getDistricts(onlyWithProducts: false),
      ]);
      if (!mounted) {
        return;
      }
      final cats = results[0] as List<CategorySummary>;
      final dists = results[1] as List<DistrictSummary>;
      final hadPendingCategoryName =
          _controller.category != null && _controller.categoryId == null;
      setState(() {
        _remoteCategories = cats;
        _remoteDistricts = dists;
      });
      if (hadPendingCategoryName) {
        final resolvedId = _resolveSelectedCategoryId();
        if (resolvedId != null) {
          _fetchProducts(page: 1, append: false);
        }
      }
    } catch (_) {
      // Metadata filter akan dicoba ulang saat refresh.
    }
  }

  Future<void> _fetchProducts({
    required int page,
    required bool append,
  }) async {
    final repo = AppServices.instance.discoveryRepository;
    if (repo == null) {
      return;
    }

    final query = _controller.query.trim();
    final district = _controller.district;
    final categoryId = _resolveSelectedCategoryId();

    _lastRequestedQuery = query;
    _lastRequestedDistrict = district;
    _lastRequestedCategoryId = categoryId;

    final seq = ++_requestSeq;
    setState(() {
      if (append) {
        _isLoadingMore = true;
      } else {
        _isLoading = true;
        _errorMessage = null;
      }
    });

    try {
      final result = await repo.getProducts(
        search: query.isEmpty ? null : query,
        district: district,
        categoryId: categoryId,
        page: page,
        limit: widget.pageLimit,
      );
      if (!mounted || seq != _requestSeq) {
        return;
      }

      List<Product> nextList;
      if (append) {
        final seen = _remoteProducts.map((p) => p.id).toSet();
        nextList = <Product>[
          ..._remoteProducts,
          for (final item in result.items)
            if (seen.add(item.id)) item,
        ];
      } else {
        nextList = result.items;
      }

      setState(() {
        _remoteProducts = nextList;
        _paginationMeta = result.meta;
        _isLoading = false;
        _isLoadingMore = false;
        _errorMessage = null;
      });
    } on ApiException catch (err) {
      if (!mounted || seq != _requestSeq) {
        return;
      }
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        if (!append) {
          _errorMessage = err.message;
        }
      });
      if (append && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(err.message),
              backgroundColor: AppColors.error,
            ),
          );
      }
    } catch (_) {
      if (!mounted || seq != _requestSeq) {
        return;
      }
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        if (!append) {
          _errorMessage =
              'Gagal memuat katalog produk. Periksa koneksi Anda dan coba lagi.';
        }
      });
    }
  }

  Future<void> _handleRefresh() async {
    if (!_isOnline) {
      return;
    }
    if (_remoteCategories.isEmpty || _remoteDistricts.isEmpty) {
      await _loadFilterMetadata();
    }
    await _fetchProducts(page: 1, append: false);
  }

  void _syncSearchText() {
    if (_searchController.text != _controller.query) {
      _searchController.value = TextEditingValue(
        text: _controller.query,
        selection: TextSelection.collapsed(offset: _controller.query.length),
      );
    }
  }

  List<String> get _districtOptions {
    if (_isOnline) {
      final values = _remoteDistricts.map((d) => d.name).toList();
      final selected = _controller.district;
      if (selected != null && !values.contains(selected)) {
        values.add(selected);
        values.sort();
      }
      return values;
    }
    final values = widget.products.map((item) => item.district).toSet();
    final selected = _controller.district;
    if (selected != null) {
      values.add(selected);
    }
    return values.toList()..sort();
  }

  List<String> get _categoryOptions {
    if (_isOnline) {
      final values = _remoteCategories.map((c) => c.name).toList();
      final selected = _controller.category;
      if (selected != null && !values.contains(selected)) {
        values.add(selected);
      }
      return values;
    }
    final values = widget.products.map((item) => item.category).toSet();
    final selected = _controller.category;
    if (selected != null) {
      values.add(selected);
    }
    return values.toList()..sort();
  }

  List<Product> get _visibleProducts {
    if (_isOnline) {
      return _remoteProducts;
    }

    final normalizedQuery = _controller.query.trim().toLowerCase();
    final selectedDistrict = _controller.district;
    final selectedCategory = _controller.category;

    return widget.products.where((product) {
      final matchesQuery = normalizedQuery.isEmpty ||
          product.name.toLowerCase().contains(normalizedQuery) ||
          product.merchantName.toLowerCase().contains(normalizedQuery);
      final matchesDistrict =
          selectedDistrict == null || product.district == selectedDistrict;
      final matchesCategory =
          selectedCategory == null || product.category == selectedCategory;

      return matchesQuery && matchesDistrict && matchesCategory;
    }).toList();
  }

  void _handleCategorySelected(String? categoryName) {
    if (categoryName == null) {
      _controller.setCategory(null, categoryId: null);
      return;
    }
    String? matchedId;
    if (_isOnline) {
      for (final cat in _remoteCategories) {
        if (cat.name == categoryName) {
          matchedId = cat.id;
          break;
        }
      }
    }
    _controller.setCategory(categoryName, categoryId: matchedId);
  }

  void _handleReset() {
    FocusScope.of(context).unfocus();
    _debounceTimer?.cancel();
    final wasActive = _controller.hasActiveFilters || _controller.query.isNotEmpty;
    _controller.reset();
    if (_isOnline && !wasActive) {
      _fetchProducts(page: 1, append: false);
    }
  }

  void _openProductDetail(String productId) {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pushNamed(
      AppRoutes.productDetail,
      arguments: productId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleProducts = _visibleProducts;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final cardExtent = 258 * textScale.clamp(1.0, 1.35);

    final scrollView = CustomScrollView(
      key: const Key('catalog_scroll_view'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Katalog Produk UMKM',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.35,
                  ),
                ),
                const SizedBox(height: 12),
                _buildSearchField(),
                const SizedBox(height: 10),
                _buildFilterControls(),
              ],
            ),
          ),
        ),
        if (_isOnline && _isLoading && visibleProducts.isEmpty)
          const SliverPadding(
            padding: EdgeInsets.symmetric(vertical: 40),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: CircularProgressIndicator(
                  key: Key('catalog_loading_indicator'),
                  color: AppColors.brandGreen,
                ),
              ),
            ),
          )
        else if (_isOnline && _errorMessage != null && visibleProducts.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverToBoxAdapter(
              child: _CatalogErrorState(
                message: _errorMessage!,
                onRetry: () => _fetchProducts(page: 1, append: false),
              ),
            ),
          )
        else if (visibleProducts.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverToBoxAdapter(
              child: _EmptyCatalogState(onReset: _handleReset),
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
                  final product = visibleProducts[index];
                  return ProductCard(
                    key: Key('product_card_${product.id}'),
                    product: product,
                    onTap: () => _openProductDetail(product.id),
                  );
                },
                childCount: visibleProducts.length,
              ),
            ),
          ),
          if (_isOnline && _paginationMeta.hasNextPage)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverToBoxAdapter(
                child: OutlinedButton(
                  key: const Key('catalog_load_more_button'),
                  onPressed: _isLoadingMore
                      ? null
                      : () => _fetchProducts(
                            page: _paginationMeta.page + 1,
                            append: true,
                          ),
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
        onRefresh: _handleRefresh,
        child: scrollView,
      );
    }

    return scrollView;
  }

  Widget _buildSearchField() {
    return TextField(
      key: const Key('catalog_search_field'),
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: _controller.setQuery,
      onSubmitted: (_) {
        if (_isOnline) {
          _debounceTimer?.cancel();
          _fetchProducts(page: 1, append: false);
        }
      },
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.cardBackground,
        hintText: 'Cari produk atau nama UMKM...',
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 20,
          color: AppColors.brandGreen,
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 44,
          minHeight: 44,
        ),
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                key: const Key('catalog_search_clear_button'),
                tooltip: 'Hapus pencarian',
                onPressed: () {
                  _debounceTimer?.cancel();
                  _controller.setQuery('');
                  if (_isOnline) {
                    _fetchProducts(page: 1, append: false);
                  }
                },
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.iconMuted,
                ),
              )
            : null,
        suffixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
      ),
    );
  }

  Widget _buildFilterControls() {
    final districtDropdown = _FilterDropdown(
      dropdownKey: const Key('catalog_district_dropdown'),
      allLabel: 'Semua Kecamatan',
      value: _controller.district,
      options: _districtOptions,
      onChanged: _controller.setDistrict,
    );

    final categoryDropdown = _FilterDropdown(
      dropdownKey: const Key('catalog_category_dropdown'),
      allLabel: 'Semua Kategori',
      value: _controller.category,
      options: _categoryOptions,
      onChanged: _handleCategorySelected,
    );

    final resetButton = _ResetFilterButton(
      buttonKey: const Key('catalog_reset_button'),
      isHighlighted: _controller.hasActiveFilters,
      onPressed: _handleReset,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactWidth = constraints.maxWidth < 340;

        if (isCompactWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: districtDropdown),
                  const SizedBox(width: 8),
                  Expanded(child: categoryDropdown),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: resetButton,
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(flex: 11, child: districtDropdown),
            const SizedBox(width: 6),
            Expanded(flex: 10, child: categoryDropdown),
            const SizedBox(width: 6),
            resetButton,
          ],
        );
      },
    );
  }
}

class _CatalogErrorState extends StatelessWidget {
  const _CatalogErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 32, color: AppColors.error),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('catalog_retry_button'),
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

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.dropdownKey,
    required this.allLabel,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final Key dropdownKey;
  final String allLabel;
  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final isSelected = value != null;
    final items = <DropdownMenuItem<String?>>[
      DropdownMenuItem<String?>(
        value: null,
        child: Text(
          allLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      for (final option in options)
        DropdownMenuItem<String?>(
          value: option,
          child: Text(
            option,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];

    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.bannerBackground.withValues(alpha: 0.65)
            : AppColors.cardBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? AppColors.brandGreen : AppColors.inputBorder,
          width: 1,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          key: dropdownKey,
          value: value,
          isExpanded: true,
          isDense: true,
          borderRadius: BorderRadius.circular(12),
          dropdownColor: AppColors.cardBackground,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: isSelected ? AppColors.brandGreen : AppColors.iconMuted,
          ),
          style: TextStyle(
            color: isSelected ? AppColors.brandGreen : AppColors.textPrimary,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
          selectedItemBuilder: (context) {
            final labels = <String>[allLabel, ...options];
            return labels
                .map(
                  (label) => Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList();
          },
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _ResetFilterButton extends StatelessWidget {
  const _ResetFilterButton({
    required this.buttonKey,
    required this.isHighlighted,
    required this.onPressed,
  });

  final Key buttonKey;
  final bool isHighlighted;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: OutlinedButton(
        key: buttonKey,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: isHighlighted
              ? AppColors.bannerBackground.withValues(alpha: 0.7)
              : AppColors.cardBackground,
          foregroundColor:
              isHighlighted ? AppColors.brandGreen : AppColors.textPrimary,
          side: BorderSide(
            color:
                isHighlighted ? AppColors.brandGreen : AppColors.inputBorder,
            width: 1,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, 40),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: const Text('Reset'),
      ),
    );
  }
}

class _EmptyCatalogState extends StatelessWidget {
  const _EmptyCatalogState({required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.bannerBackground,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off_rounded,
              size: 26,
              color: AppColors.brandGreen,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Produk tidak ditemukan',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Ubah kata kunci pencarian atau kembalikan filter untuk melihat semua produk.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('catalog_empty_reset_button'),
            onPressed: onReset,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.brandGreen,
              side: const BorderSide(color: AppColors.brandGreen, width: 1.2),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Reset Filter'),
          ),
        ],
      ),
    );
  }
}
