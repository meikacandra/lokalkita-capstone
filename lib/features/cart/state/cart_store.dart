import 'package:flutter/foundation.dart';

import '../../catalog/models/product.dart';

/// Satu item produk yang tersimpan di keranjang belanja demo.
class CartItem {
  const CartItem({
    required this.product,
    required this.quantity,
  });

  final Product product;
  final int quantity;

  int get subtotal => product.price * quantity;

  String get formattedSubtotal => Product.formatRupiah(subtotal);

  CartItem copyWith({
    Product? product,
    int? quantity,
  }) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
    );
  }
}

/// Kelompok item keranjang berdasarkan satu UMKM.
class MerchantCartGroup {
  const MerchantCartGroup({
    required this.merchantId,
    required this.merchantName,
    required this.district,
    required this.items,
  });

  final String merchantId;
  final String merchantName;
  final String district;
  final List<CartItem> items;

  int get productCount => items.length;

  int get totalQuantity =>
      items.fold<int>(0, (sum, item) => sum + item.quantity);

  int get subtotal => items.fold<int>(0, (sum, item) => sum + item.subtotal);

  String get formattedSubtotal => Product.formatRupiah(subtotal);
}

/// State keranjang bersama di memori selama sesi demo berlangsung.
class CartStore extends ChangeNotifier {
  CartStore._();

  static final CartStore instance = CartStore._();

  static const int maxQuantityPerItem = 99;
  static const int maxItemsPerMerchant = 50;

  final Map<String, CartItem> _itemsById = <String, CartItem>{};
  String? _accountScope;

  String? get accountScope => _accountScope;

  /// Mengisolasi keranjang berdasarkan akun/mode aktif. Jika akun atau mode
  /// berubah, keranjang sebelumnya langsung dibersihkan.
  void switchAccountScope(String scope) {
    if (_accountScope != null && _accountScope != scope && _itemsById.isNotEmpty) {
      _itemsById.clear();
      _accountScope = scope;
      notifyListeners();
      return;
    }
    _accountScope = scope;
  }

  void resetAccountScope() {
    _accountScope = null;
  }

  bool get isEmpty => _itemsById.isEmpty;

  List<CartItem> get items => List<CartItem>.unmodifiable(_itemsById.values);

  int get itemCount => _itemsById.length;

  int get totalQuantity =>
      _itemsById.values.fold<int>(0, (sum, item) => sum + item.quantity);

  int quantityOf(String productId) => _itemsById[productId]?.quantity ?? 0;

  /// Mengelompokkan item keranjang berdasarkan `merchantId` dengan mempertahankan
  /// urutan UMKM pertama kali ditambahkan.
  List<MerchantCartGroup> get groupedByMerchant {
    final groupedItems = <String, List<CartItem>>{};
    for (final item in _itemsById.values) {
      groupedItems
          .putIfAbsent(item.product.merchantId, () => <CartItem>[])
          .add(item);
    }

    return groupedItems.entries.map((entry) {
      final firstProduct = entry.value.first.product;
      return MerchantCartGroup(
        merchantId: entry.key,
        merchantName: firstProduct.merchantName,
        district: firstProduct.district,
        items: List<CartItem>.unmodifiable(entry.value),
      );
    }).toList(growable: false);
  }

  /// Mengambil kelompok keranjang untuk satu UMKM tertentu jika masih ada.
  MerchantCartGroup? groupByMerchantId(String merchantId) {
    for (final group in groupedByMerchant) {
      if (group.merchantId == merchantId) {
        return group;
      }
    }
    return null;
  }

  /// Menghasilkan sidik snapshot deterministik untuk mendeteksi perubahan keranjang
  /// saat validasi server sedang berlangsung.
  String groupSignature(String merchantId) {
    final group = groupByMerchantId(merchantId);
    if (group == null) {
      return '';
    }
    return group.items
        .map((item) => '${item.product.id}:${item.quantity}:${item.product.price}')
        .join('|');
  }

  /// Memperbarui harga lokal item terkait HANYA setelah konsumen menyetujui
  /// perubahan harga terbaru dari server (`409 PRICE_CHANGED`).
  void updateItemPrices(Map<String, int> updatedPricesByProductId) {
    var changed = false;
    updatedPricesByProductId.forEach((productId, newPrice) {
      final existing = _itemsById[productId];
      if (existing != null && newPrice > 0 && existing.product.price != newPrice) {
        _itemsById[productId] = existing.copyWith(
          product: existing.product.copyWith(price: newPrice),
        );
        changed = true;
      }
    });
    if (changed) {
      notifyListeners();
    }
  }

  /// Menambahkan produk ke keranjang; mengakumulasi jumlah jika ID produk sama
  /// sambil menegakkan batas maksimal 99 unit/item dan 50 item unik/UMKM.
  bool addItem(Product product, {int quantity = 1}) {
    if (!product.stockStatus.isOrderable || quantity <= 0) {
      return false;
    }

    final existing = _itemsById[product.id];
    if (existing != null) {
      final nextQty = existing.quantity + quantity;
      if (nextQty > maxQuantityPerItem) {
        return false;
      }
      _itemsById[product.id] = existing.copyWith(
        product: product,
        quantity: nextQty,
      );
    } else {
      if (quantity > maxQuantityPerItem) {
        return false;
      }
      final currentMerchantItemCount = _itemsById.values
          .where((item) => item.product.merchantId == product.merchantId)
          .length;
      if (currentMerchantItemCount >= maxItemsPerMerchant) {
        return false;
      }
      _itemsById[product.id] = CartItem(
        product: product,
        quantity: quantity,
      );
    }

    notifyListeners();
    return true;
  }

  /// Menambah jumlah item sebesar 1 berdasarkan ID produk (maksimal 99).
  void incrementQuantity(String productId) {
    final existing = _itemsById[productId];
    if (existing == null || existing.quantity >= maxQuantityPerItem) {
      return;
    }
    _itemsById[productId] = existing.copyWith(quantity: existing.quantity + 1);
    notifyListeners();
  }

  /// Mengurangi jumlah item sebesar 1; tidak mengurangi jika jumlah sudah 1.
  void decrementQuantity(String productId) {
    final existing = _itemsById[productId];
    if (existing == null || existing.quantity <= 1) {
      return;
    }
    _itemsById[productId] = existing.copyWith(quantity: existing.quantity - 1);
    notifyListeners();
  }

  /// Menghapus produk dari keranjang; kelompok UMKM otomatis hilang bila kosong.
  void removeItem(String productId) {
    if (_itemsById.remove(productId) != null) {
      notifyListeners();
    }
  }

  /// Menghapus hanya item dan jumlah yang termasuk dalam snapshot checkout
  /// WhatsApp milik satu UMKM tertentu berdasarkan `merchantId` dan `productId`.
  ///
  /// Item milik UMKM lain (termasuk yang berbagi nomor WhatsApp sama) dan
  /// tambahan jumlah yang dimasukkan setelah snapshot checkout tetap dipertahankan.
  int removeOrderedSnapshot({
    required String merchantId,
    required Map<String, int> orderedQuantitiesByProductId,
  }) {
    if (orderedQuantitiesByProductId.isEmpty) {
      return 0;
    }

    var removedUnits = 0;
    for (final entry in orderedQuantitiesByProductId.entries) {
      final orderedQty = entry.value;
      if (orderedQty <= 0) {
        continue;
      }
      final existing = _itemsById[entry.key];
      if (existing == null || existing.product.merchantId != merchantId) {
        continue;
      }

      if (existing.quantity <= orderedQty) {
        _itemsById.remove(entry.key);
        removedUnits += existing.quantity;
      } else {
        _itemsById[entry.key] = existing.copyWith(
          quantity: existing.quantity - orderedQty,
        );
        removedUnits += orderedQty;
      }
    }

    if (removedUnits > 0) {
      notifyListeners();
    }
    return removedUnits;
  }

  /// Mengosongkan seluruh item di keranjang (misalnya saat sesi demo berakhir).
  void clear() {
    if (_itemsById.isEmpty) {
      return;
    }
    _itemsById.clear();
    notifyListeners();
  }
}
