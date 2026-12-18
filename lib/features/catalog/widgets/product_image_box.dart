import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Widget foto produk yang mendukung `imageUrl` (Online Mode) dan `imageAsset` (Demo Mode)
/// dengan loading indicator dan fallback placeholder yang aman tanpa crash.
class ProductImageBox extends StatelessWidget {
  const ProductImageBox({
    super.key,
    required this.height,
    required this.borderRadius,
    required this.placeholderColor,
    this.imageUrl,
    this.imageAsset,
    this.iconSize = 24,
    this.labelFontSize = 11,
  });

  final double height;
  final double borderRadius;
  final Color placeholderColor;
  final String? imageUrl;
  final String? imageAsset;
  final double iconSize;
  final double labelFontSize;

  @override
  Widget build(BuildContext context) {
    final normalizedUrl = imageUrl?.trim();
    final hasValidUrl = normalizedUrl != null &&
        (normalizedUrl.startsWith('http://') ||
            normalizedUrl.startsWith('https://'));

    Widget content;
    if (hasValidUrl) {
      content = Image.network(
        normalizedUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) {
            return child;
          }
          return Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.brandGreen.withValues(alpha: 0.7),
              ),
            ),
          );
        },
        errorBuilder: (_, _, _) => _PlaceholderContent(
          iconSize: iconSize,
          labelFontSize: labelFontSize,
        ),
      );
    } else if (imageAsset != null && imageAsset!.trim().isNotEmpty) {
      content = Image.asset(
        imageAsset!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
        errorBuilder: (_, _, _) => _PlaceholderContent(
          iconSize: iconSize,
          labelFontSize: labelFontSize,
        ),
      );
    } else {
      content = _PlaceholderContent(
        iconSize: iconSize,
        labelFontSize: labelFontSize,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        height: height,
        width: double.infinity,
        color: placeholderColor,
        child: content,
      ),
    );
  }
}

/// Avatar UMKM yang mendukung `logoUrl` (Online Mode) dengan fallback inisial.
class MerchantAvatarBox extends StatelessWidget {
  const MerchantAvatarBox({
    super.key,
    required this.size,
    required this.borderRadius,
    required this.initials,
    required this.fontSize,
    this.logoUrl,
  });

  final double size;
  final double borderRadius;
  final String initials;
  final double fontSize;
  final String? logoUrl;

  @override
  Widget build(BuildContext context) {
    final normalizedUrl = logoUrl?.trim();
    final hasValidUrl = normalizedUrl != null &&
        (normalizedUrl.startsWith('http://') ||
            normalizedUrl.startsWith('https://'));

    final fallback = Center(
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: size,
        height: size,
        color: AppColors.heroGreen,
        child: hasValidUrl
            ? Image.network(
                normalizedUrl,
                fit: BoxFit.cover,
                width: size,
                height: size,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );
  }
}

class _PlaceholderContent extends StatelessWidget {
  const _PlaceholderContent({
    required this.iconSize,
    required this.labelFontSize,
  });

  final double iconSize;
  final double labelFontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.image_outlined,
          size: iconSize,
          color: AppColors.iconMuted,
        ),
        SizedBox(height: iconSize >= 32 ? 8 : 4),
        Text(
          'Foto Produk',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: labelFontSize,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
