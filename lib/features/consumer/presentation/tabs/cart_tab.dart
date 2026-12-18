import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../cart/services/whatsapp_order_launcher.dart';
import '../../../cart/state/cart_store.dart';
import '../../../catalog/models/product.dart';

/// Tab Keranjang Belanja yang mengelompokkan item per UMKM.
class CartTab extends StatelessWidget {
  const CartTab({
    super.key,
    required this.onAddProducts,
  });

  final VoidCallback onAddProducts;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CartStore.instance,
      builder: (context, _) {
        final groups = CartStore.instance.groupedByMerchant;

        return SingleChildScrollView(
          key: const Key('cart_scroll_view'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Keranjang Belanja',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pemesanan dikirim terpisah per UMKM langsung ke WhatsApp penjual.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    key: const Key('cart_add_product_link'),
                    onTap: onAddProducts,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: AppColors.brandGreen,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Tambah produk',
                            style: TextStyle(
                              color: AppColors.brandGreen,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (groups.isEmpty)
                    const _EmptyCartCard()
                  else
                    Column(
                      children: [
                        for (var i = 0; i < groups.length; i++) ...[
                          if (i > 0) const SizedBox(height: 16),
                          _MerchantCartCard(group: groups[i]),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyCartCard extends StatelessWidget {
  const _EmptyCartCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(
              color: AppColors.bannerBackground,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.shopping_cart_outlined,
              size: 28,
              color: AppColors.brandGreen,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Keranjang masih kosong',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pilih produk dari Katalog untuk mulai mengisi keranjang belanja Anda.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _MerchantCartCard extends StatelessWidget {
  const _MerchantCartCard({required this.group});

  final MerchantCartGroup group;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('cart_group_${group.merchantId}'),
      width: double.infinity,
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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.bannerBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.storefront_outlined,
                  size: 20,
                  color: AppColors.brandGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.merchantName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Kec. ${group.district}, Padang',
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
              Text(
                '${group.productCount} produk',
                style: const TextStyle(
                  color: AppColors.brandGreen,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          for (var i = 0; i < group.items.length; i++) ...[
            if (i > 0) const Divider(),
            _CartItemRow(item: group.items[i]),
          ],
          const Divider(),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Subtotal ${group.merchantName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                group.formattedSubtotal,
                key: Key('cart_group_subtotal_${group.merchantId}'),
                style: const TextStyle(
                  color: AppColors.brandGreen,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            key: Key('cart_whatsapp_button_${group.merchantId}'),
            onPressed: () => _handleWhatsAppOrder(context, group),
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
            label: const Text('Pesan via WhatsApp'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleWhatsAppOrder(
    BuildContext context,
    MerchantCartGroup group,
  ) async {
    final result = await WhatsAppOrderLauncher.openOrderDraft(group);
    if (!context.mounted || result.isSuccess) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result.errorMessage ?? 'Gagal membuka WhatsApp.',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          backgroundColor: AppColors.error,
        ),
      );
  }
}

class _CartItemRow extends StatelessWidget {
  const _CartItemRow({required this.item});

  final CartItem item;

  @override
  Widget build(BuildContext context) {
    final product = item.product;
    final canDecrement = item.quantity > 1;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            product.name,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                product.formattedPrice,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              _CartStockBadge(status: product.stockStatus),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.inputBorder, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: Key('cart_item_minus_${product.id}'),
                      tooltip: 'Kurangi jumlah ${product.name}',
                      onPressed: canDecrement
                          ? () => CartStore.instance.decrementQuantity(
                                product.id,
                              )
                          : null,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 36,
                      ),
                      icon: Icon(
                        Icons.remove_rounded,
                        size: 16,
                        color: canDecrement
                            ? AppColors.textPrimary
                            : AppColors.iconMuted.withValues(alpha: 0.45),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 24),
                      child: Text(
                        '${item.quantity}',
                        key: Key('cart_item_qty_${product.id}'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      key: Key('cart_item_plus_${product.id}'),
                      tooltip: 'Tambah jumlah ${product.name}',
                      onPressed: () =>
                          CartStore.instance.incrementQuantity(product.id),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 36,
                      ),
                      icon: const Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.formattedSubtotal,
                  key: Key('cart_item_total_${product.id}'),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              TextButton(
                key: Key('cart_item_delete_${product.id}'),
                onPressed: () => CartStore.instance.removeItem(product.id),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.error,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartStockBadge extends StatelessWidget {
  const _CartStockBadge({required this.status});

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
      ProductStockStatus.outOfStock => (
          AppColors.stockEmptyBg,
          AppColors.stockEmptyText,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: fg,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
