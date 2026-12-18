import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/product.dart';

/// Kartu produk UMKM yang dapat dipakai ulang pada grid Katalog maupun Profil UMKM.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
    this.showAddButton = false,
    this.onAddToCart,
  });

  final Product product;
  final VoidCallback? onTap;
  final bool showAddButton;
  final VoidCallback? onAddToCart;

  @override
  Widget build(BuildContext context) {
    final isOutOfStock = product.stockStatus == ProductStockStatus.outOfStock;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ProductPhoto(product: product),
                const SizedBox(height: 8),
                _StockStatusBadge(status: product.stockStatus),
                const SizedBox(height: 6),
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${product.merchantName} · ${product.district}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    height: 1.3,
                  ),
                ),
                const Spacer(),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        product.formattedPrice,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isOutOfStock
                              ? AppColors.stockEmptyText
                              : AppColors.brandGreen,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (showAddButton) ...[
                      const SizedBox(width: 6),
                      _QuickAddButton(
                        buttonKey: Key('product_card_add_${product.id}'),
                        enabled: !isOutOfStock,
                        onPressed: isOutOfStock ? null : onAddToCart,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAddButton extends StatelessWidget {
  const _QuickAddButton({
    required this.buttonKey,
    required this.enabled,
    required this.onPressed,
  });

  final Key buttonKey;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: IconButton(
        key: buttonKey,
        tooltip: enabled ? 'Tambah ke keranjang' : 'Stok habis',
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          backgroundColor:
              enabled ? AppColors.primaryButton : AppColors.stockEmptyBg,
          disabledBackgroundColor: AppColors.stockEmptyBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: Icon(
          Icons.add_rounded,
          size: 18,
          color: enabled ? Colors.white : AppColors.stockEmptyText,
        ),
      ),
    );
  }
}

class _ProductPhoto extends StatelessWidget {
  const _ProductPhoto({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final imageAsset = product.imageAsset;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 100,
        width: double.infinity,
        color: product.placeholderColor,
        child: imageAsset != null
            ? Image.asset(
                imageAsset,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const _PhotoPlaceholderContent(),
              )
            : const _PhotoPlaceholderContent(),
      ),
    );
  }
}

class _PhotoPlaceholderContent extends StatelessWidget {
  const _PhotoPlaceholderContent();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.image_outlined,
          size: 24,
          color: AppColors.iconMuted,
        ),
        SizedBox(height: 4),
        Text(
          'Foto Produk',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _StockStatusBadge extends StatelessWidget {
  const _StockStatusBadge({required this.status});

  final ProductStockStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color backgroundColor, Color textColor) = switch (status) {
      ProductStockStatus.available => (
          AppColors.stockAvailableBg,
          AppColors.stockAvailableText,
        ),
      ProductStockStatus.limited => (
          AppColors.stockLimitedBg,
          AppColors.stockLimitedText,
        ),
      ProductStockStatus.outOfStock => (
          AppColors.stockEmptyBg,
          AppColors.stockEmptyText,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: textColor,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
