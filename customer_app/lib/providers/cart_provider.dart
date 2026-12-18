import 'package:flutter/foundation.dart';

import '../core/utils/formatters.dart';
import '../models/cart_item_model.dart';
import '../models/product_model.dart';
import '../services/cart_service.dart';

class CartProvider extends ChangeNotifier {
  CartProvider({required this._cartService});

  final CartService _cartService;

  List<CartItemModel> _items = const [];
  bool _loading = false;
  bool _updating = false;
  String? _error;

  List<CartItemModel> get items => _items;
  bool get loading => _loading;
  bool get updating => _updating;
  String? get error => _error;

  int get totalCount => _items.fold(0, (sum, i) => sum + i.quantity);
  double get subtotal => _items.fold(0, (sum, i) => sum + i.lineTotal);
  String get currency => _items.isNotEmpty ? _items.first.currency : 'RWF';

  Future<void> loadCart(String? userId) async {
    if (userId == null) {
      _items = const [];
      notifyListeners();
      return;
    }
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _cartService.fetchCartItems(userId);
    } catch (e) {
      _error = Formatters.extractError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> addProduct({
    required String userId,
    required ProductModel product,
    int quantity = 1,
  }) async {
    _updating = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _cartService.addToCart(
        userId: userId,
        productId: product.id,
        quantity: quantity,
        availableStock: product.stockQuantity,
      );
      return true;
    } catch (e) {
      _error = Formatters.extractError(e);
      return false;
    } finally {
      _updating = false;
      notifyListeners();
    }
  }

  Future<void> updateQuantity({
    required String userId,
    required CartItemModel item,
    required int nextQuantity,
  }) async {
    if (nextQuantity > item.stockQuantity) {
      _error = 'Only ${item.stockQuantity} unit(s) available in stock.';
      notifyListeners();
      return;
    }
    _updating = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _cartService.updateQuantity(
        userId: userId,
        itemId: item.id,
        quantity: nextQuantity,
      );
    } catch (e) {
      _error = Formatters.extractError(e);
    } finally {
      _updating = false;
      notifyListeners();
    }
  }

  Future<void> removeItem({
    required String userId,
    required String itemId,
  }) async {
    _updating = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _cartService.removeItem(userId: userId, itemId: itemId);
    } catch (e) {
      _error = Formatters.extractError(e);
    } finally {
      _updating = false;
      notifyListeners();
    }
  }

  void clearLocal() {
    _items = const [];
    _error = null;
    notifyListeners();
  }
}

