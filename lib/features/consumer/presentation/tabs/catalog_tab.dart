import 'package:flutter/material.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../catalog/data/sample_products.dart';
import '../../../catalog/models/product.dart';
import '../../../catalog/state/catalog_filter_controller.dart';
import '../../../catalog/widgets/product_card.dart';

/// Tab Katalog dengan pencarian, filter kecamatan & kategori, tombol Reset,
/// dan grid produk dua kolom.
class CatalogTab extends StatefulWidget {
  const CatalogTab({
    super.key,
    this.products = SampleProducts.items,
    this.filterController,
  });

  final List<Product> products;
  final CatalogFilterController? filterController;

  @override
  State<CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<CatalogTab> {
  final TextEditingController _searchController = TextEditingController();
  CatalogFilterController? _ownedController;

  CatalogFilterController get _controller =>
      widget.filterController ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    if (widget.filterController == null) {
      _ownedController = CatalogFilterController();
    }
    _searchController.text = _controller.query;
    _controller.addListener(_onFilterChanged);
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
    _controller.removeListener(_onFilterChanged);
    _ownedController?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onFilterChanged() {
    _syncSearchText();
    if (mounted) {
      setState(() {});
    }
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
    final values = widget.products.map((item) => item.district).toSet();
    final selected = _controller.district;
    if (selected != null) {
      values.add(selected);
    }
    return values.toList()..sort();
  }

  List<String> get _categoryOptions {
    final values = widget.products.map((item) => item.category).toSet();
    final selected = _controller.category;
    if (selected != null) {
      values.add(selected);
    }
    return values.toList()..sort();
  }

  List<Product> get _filteredProducts {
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

  void _handleReset() {
    FocusScope.of(context).unfocus();
    _controller.reset();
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
    final filteredProducts = _filteredProducts;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final cardExtent = 258 * textScale.clamp(1.0, 1.35);

    return CustomScrollView(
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
        if (filteredProducts.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverToBoxAdapter(
              child: _EmptyCatalogState(onReset: _handleReset),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: cardExtent,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final product = filteredProducts[index];
                  return ProductCard(
                    key: Key('product_card_${product.id}'),
                    product: product,
                    onTap: () => _openProductDetail(product.id),
                  );
                },
                childCount: filteredProducts.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSearchField() {
    return TextField(
      key: const Key('catalog_search_field'),
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: _controller.setQuery,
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
                onPressed: () => _controller.setQuery(''),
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
      onChanged: _controller.setCategory,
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
