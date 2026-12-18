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

  final Map<String, CartItem> _itemsById = <String, CartItem>{};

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

  /// Menambahkan produk ke keranjang; mengakumulasi jumlah jika ID produk sama.
  bool addItem(Product product, {int quantity = 1}) {
    if (product.stockStatus == ProductStockStatus.outOfStock || quantity <= 0) {
      return false;
    }

    final existing = _itemsById[product.id];
    if (existing != null) {
      _itemsById[product.id] = existing.copyWith(
        quantity: existing.quantity + quantity,
      );
    } else {
      _itemsById[product.id] = CartItem(
        product: product,
        quantity: quantity,
      );
    }

    notifyListeners();
    return true;
  }

  /// Menambah jumlah item sebesar 1 berdasarkan ID produk.
  void incrementQuantity(String productId) {
    final existing = _itemsById[productId];
    if (existing == null) {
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

  /// Mengosongkan seluruh item di keranjang (misalnya saat sesi demo berakhir).
  void clear() {
    if (_itemsById.isEmpty) {
      return;
    }
    _itemsById.clear();
    notifyListeners();
  }
}
