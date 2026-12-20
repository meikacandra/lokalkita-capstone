import 'package:flutter/material.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/services/app_services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/centered_success_popup.dart';
import '../../../cart/models/cart_validation_models.dart';
import '../../../cart/services/cart_validation_service.dart';
import '../../../cart/services/whatsapp_order_launcher.dart';
import '../../../cart/state/cart_store.dart';
import '../../../catalog/models/product.dart';

/// Tab Keranjang Belanja yang mengelompokkan item per UMKM.
///
/// Pada Online Mode, setiap aksi Pesan via WhatsApp wajib melewati validasi
/// server (`POST /api/v1/cart/validate`) sebelum membuka WhatsApp Click to Chat.
class CartTab extends StatefulWidget {
  const CartTab({
    super.key,
    required this.onAddProducts,
  });

  final VoidCallback onAddProducts;

  @override
  State<CartTab> createState() => _CartTabState();
}

class _PendingWhatsAppCheckout {
  _PendingWhatsAppCheckout({
    required this.merchantId,
    required this.merchantName,
    required this.orderedQuantitiesByProductId,
  });

  final String merchantId;
  final String merchantName;
  final Map<String, int> orderedQuantitiesByProductId;
  bool isDialogVisible = false;
  bool isProcessed = false;
}

class _CartTabState extends State<CartTab> with WidgetsBindingObserver {
  final Set<String> _validatingMerchantIds = <String>{};
  _PendingWhatsAppCheckout? _pendingCheckout;

  bool get _isOnline =>
      AppServices.instance.isOnline &&
      AppServices.instance.cartValidationService != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _promptOrderSentConfirmation();
    }
  }

  void _recordPendingCheckout({
    required String merchantId,
    required String merchantName,
    required Map<String, int> orderedQuantitiesByProductId,
  }) {
    if (orderedQuantitiesByProductId.isEmpty) {
      return;
    }
    _pendingCheckout = _PendingWhatsAppCheckout(
      merchantId: merchantId,
      merchantName: merchantName,
      orderedQuantitiesByProductId: Map<String, int>.unmodifiable(
        orderedQuantitiesByProductId,
      ),
    );
  }

  bool _hasRemainingOrderedItems(_PendingWhatsAppCheckout pending) {
    final currentGroup =
        CartStore.instance.groupByMerchantId(pending.merchantId);
    if (currentGroup == null || currentGroup.items.isEmpty) {
      return false;
    }
    return currentGroup.items.any(
      (item) => pending.orderedQuantitiesByProductId.containsKey(
        item.product.id,
      ),
    );
  }

  Future<void> _promptOrderSentConfirmation() async {
    final pending = _pendingCheckout;
    if (!mounted ||
        pending == null ||
        pending.isDialogVisible ||
        pending.isProcessed) {
      return;
    }

    if (!_hasRemainingOrderedItems(pending)) {
      _pendingCheckout = null;
      return;
    }

    pending.isDialogVisible = true;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          key: const Key('wa_order_confirmation_dialog'),
          backgroundColor: AppColors.cardBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    color: AppColors.stockAvailableBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chat_rounded,
                    size: 28,
                    color: AppColors.brandGreen,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Sudah mengirim pesanan?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Konfirmasi untuk menghapus produk yang telah dipesan dari keranjang.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    key: const Key('wa_confirm_sent_button'),
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryButton,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Ya, sudah dikirim'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const Key('wa_confirm_not_yet_button'),
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.cardBorder),
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Belum'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (pending.isProcessed) {
      return;
    }
    pending.isProcessed = true;
    if (identical(_pendingCheckout, pending)) {
      _pendingCheckout = null;
    }

    if (confirmed != true) {
      return;
    }

    final removedUnits = CartStore.instance.removeOrderedSnapshot(
      merchantId: pending.merchantId,
      orderedQuantitiesByProductId: pending.orderedQuantitiesByProductId,
    );

    if (removedUnits > 0 && mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await CenteredSuccessPopup.show(
        context,
        title: 'Pesanan Selesai!',
        message: 'Produk yang telah dipesan dihapus dari keranjang.',
        dialogKey: const Key('order_cleanup_success_popup'),
      );
    }
  }

  Future<void> _handleWhatsAppOrder(MerchantCartGroup group) async {
    if (!_isOnline) {
      final orderedSnapshot = <String, int>{
        for (final item in group.items) item.product.id: item.quantity,
      };
      final result = await WhatsAppOrderLauncher.openOrderDraft(group);
      if (!mounted) {
        return;
      }
      if (result.isSuccess) {
        _recordPendingCheckout(
          merchantId: group.merchantId,
          merchantName: group.merchantName,
          orderedQuantitiesByProductId: orderedSnapshot,
        );
        return;
      }
      _showSnackBar(
        result.errorMessage ?? 'Gagal membuka WhatsApp.',
        backgroundColor: AppColors.error,
      );
      return;
    }

    if (_validatingMerchantIds.contains(group.merchantId)) {
      return;
    }

    await _runOnlineValidationFlow(group.merchantId);
  }

  Future<void> _runOnlineValidationFlow(String merchantId) async {
    final validator = AppServices.instance.cartValidationService;
    if (validator == null) {
      return;
    }

    setState(() {
      _validatingMerchantIds.add(merchantId);
    });

    try {
      while (mounted) {
        final currentGroup = CartStore.instance.groupByMerchantId(merchantId);
        if (currentGroup == null || currentGroup.items.isEmpty) {
          return;
        }

        final snapshotBeforeRequest =
            CartStore.instance.groupSignature(merchantId);

        try {
          final validated = await validator.validateMerchantGroup(currentGroup);
          if (!mounted) {
            return;
          }

          // Tolak respons validasi basi bila isi keranjang berubah saat request berjalan.
          if (CartStore.instance.groupSignature(merchantId) !=
              snapshotBeforeRequest) {
            _showSnackBar(
              'Isi keranjang berubah saat validasi berlangsung. Tekan Pesan via WhatsApp kembali.',
              backgroundColor: AppColors.error,
            );
            return;
          }

          final orderedSnapshot = <String, int>{
            for (final item in currentGroup.items)
              item.product.id: item.quantity,
          };
          final launchResult =
              await WhatsAppOrderLauncher.openVerifiedOrderDraft(validated);
          if (!mounted) {
            return;
          }
          if (launchResult.isSuccess) {
            _recordPendingCheckout(
              merchantId: currentGroup.merchantId,
              merchantName: currentGroup.merchantName,
              orderedQuantitiesByProductId: orderedSnapshot,
            );
          } else {
            _showSnackBar(
              launchResult.errorMessage ?? 'Gagal membuka WhatsApp.',
              backgroundColor: AppColors.error,
            );
          }
          return;
        } on ApiException catch (err) {
          if (!mounted) {
            return;
          }

          if (err.isPriceChanged) {
            final conflict =
                CartValidationService.parsePriceChangedConflict(err);
            if (conflict == null) {
              _showSnackBar(err.message, backgroundColor: AppColors.error);
              return;
            }

            if (CartStore.instance.groupSignature(merchantId) !=
                snapshotBeforeRequest) {
              _showSnackBar(
                'Isi keranjang berubah saat validasi berlangsung. Tekan Pesan via WhatsApp kembali.',
                backgroundColor: AppColors.error,
              );
              return;
            }

            setState(() {
              _validatingMerchantIds.remove(merchantId);
            });

            final approved = await _showPriceChangedDialog(
              previousSubtotal: currentGroup.subtotal,
              conflict: conflict,
            );
            if (!mounted || approved != true) {
              return;
            }

            // Pastikan keranjang belum dimodifikasi saat dialog terbuka.
            if (CartStore.instance.groupSignature(merchantId) !=
                snapshotBeforeRequest) {
              _showSnackBar(
                'Isi keranjang berubah. Silakan ulangi pemesanan.',
                backgroundColor: AppColors.error,
              );
              return;
            }

            setState(() {
              _validatingMerchantIds.add(merchantId);
            });
            CartStore.instance.updateItemPrices(conflict.updatedPricesByProductId);
            // Lanjutkan iterasi untuk validasi ulang eksplisit dengan harga terbaru.
            continue;
          }

          _showSnackBar(
            _formatValidationErrorMessage(err),
            backgroundColor: AppColors.error,
          );
          return;
        } catch (_) {
          if (!mounted) {
            return;
          }
          _showSnackBar(
            'Gagal memvalidasi keranjang ke server. Periksa koneksi Anda dan coba lagi.',
            backgroundColor: AppColors.error,
          );
          return;
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _validatingMerchantIds.remove(merchantId);
        });
      }
    }
  }

  String _formatValidationErrorMessage(ApiException err) {
    final affectedNames = <String>[];
    for (final detail in err.details) {
      final name = detail['productName'];
      if (name is String && name.trim().isNotEmpty) {
        affectedNames.add(name.trim());
      }
    }
    if (affectedNames.isNotEmpty) {
      return '${err.message} (${affectedNames.join(', ')})';
    }
    return err.message;
  }

  Future<bool?> _showPriceChangedDialog({
    required int previousSubtotal,
    required PriceChangedConflict conflict,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('price_changed_dialog'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Harga Produk Diperbarui',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conflict.message,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                for (final item in conflict.items) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.inputBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productName,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sebelumnya: ${Product.formatRupiah(item.displayedUnitPrice)}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          'Terbaru: ${Product.formatRupiah(item.currentUnitPrice)} (x${item.quantity} = ${Product.formatRupiah(item.updatedLineSubtotal)})',
                          style: const TextStyle(
                            color: AppColors.brandGreen,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const Divider(),
                const SizedBox(height: 8),
                Text(
                  'Subtotal sebelumnya: ${Product.formatRupiah(previousSubtotal)}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Subtotal terbaru: ${Product.formatRupiah(conflict.updatedMerchantSubtotal)}',
                  style: const TextStyle(
                    color: AppColors.brandGreen,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('price_changed_cancel_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ElevatedButton(
              key: const Key('price_changed_accept_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: const Text('Setujui Harga Terbaru'),
            ),
          ],
        );
      },
    );
  }

  void _showSnackBar(String message, {required Color backgroundColor}) {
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
                    onTap: widget.onAddProducts,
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
                          _MerchantCartCard(
                            group: groups[i],
                            isValidating: _validatingMerchantIds
                                .contains(groups[i].merchantId),
                            onOrderViaWhatsApp: () =>
                                _handleWhatsAppOrder(groups[i]),
                          ),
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
  const _MerchantCartCard({
    required this.group,
    required this.isValidating,
    required this.onOrderViaWhatsApp,
  });

  final MerchantCartGroup group;
  final bool isValidating;
  final VoidCallback onOrderViaWhatsApp;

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
            onPressed: isValidating ? null : onOrderViaWhatsApp,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1D7A44),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF1D7A44).withValues(alpha: 0.6),
              disabledForegroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: isValidating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.chat_bubble_outline_rounded, size: 18),
            label: Text(
              isValidating ? 'Memvalidasi pesanan...' : 'Pesan via WhatsApp',
            ),
          ),
        ],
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
    final canIncrement = item.quantity < CartStore.maxQuantityPerItem;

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
                      onPressed: canIncrement
                          ? () =>
                              CartStore.instance.incrementQuantity(product.id)
                          : null,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 36,
                      ),
                      icon: Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: canIncrement
                            ? AppColors.textPrimary
                            : AppColors.iconMuted.withValues(alpha: 0.45),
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
