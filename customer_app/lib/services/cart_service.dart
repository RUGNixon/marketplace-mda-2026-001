import 'package:dio/dio.dart';

import '../core/constants/app_config.dart';
import '../core/network/api_client.dart';
import '../models/cart_item_model.dart';

class CartService {
  CartService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<String> _getOrCreateCartId(String userId) async {
    final existing = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/carts',
      queryParameters: {'customer_id': 'eq.$userId', 'select': 'id', 'limit': '1'},
    );
    if ((existing.data ?? const []).isNotEmpty) {
      return (existing.data!.first as Map<String, dynamic>)['id'].toString();
    }

    final created = await _api.supabase.post<List<dynamic>>(
      '/rest/v1/carts',
      options: Options(headers: {'Prefer': 'return=representation'}),
      data: {'customer_id': userId},
    );
    return (created.data!.first as Map<String, dynamic>)['id'].toString();
  }

  Future<List<CartItemModel>> fetchCartItems(String userId) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>('/cart');
      final list = res.data?['items'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(CartItemModel.fromJson)
          .toList();
    }

    final cartId = await _getOrCreateCartId(userId);
    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/cart_items',
      queryParameters: {
        'cart_id': 'eq.$cartId',
        'select':
            'id,product_id,quantity,added_at,product:product_id(id,name,price,currency,stock_quantity,unit,supplier:supplier_id(id,business_name),images:product_images(image_url,is_primary,sort_order))',
        'order': 'added_at.desc',
      },
    );

    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(CartItemModel.fromJson)
        .toList();
  }

  Future<List<CartItemModel>> addToCart({
    required String userId,
    required String productId,
    int quantity = 1,
    required int availableStock,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.post<Map<String, dynamic>>(
        '/cart/items',
        data: {'product_id': productId, 'quantity': quantity},
      );
      final list = res.data?['items'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(CartItemModel.fromJson)
          .toList();
    }

    final cartId = await _getOrCreateCartId(userId);
    final existingRes = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/cart_items',
      queryParameters: {
        'cart_id': 'eq.$cartId',
        'product_id': 'eq.$productId',
        'select': 'id,quantity',
        'limit': '1',
      },
    );

    final existing = existingRes.data ?? const [];
    if (existing.isNotEmpty) {
      final row = existing.first as Map<String, dynamic>;
      final nextQty = (row['quantity'] as num).toInt() + quantity;
      if (nextQty > availableStock) {
        throw Exception('Only $availableStock unit(s) available in stock.');
      }
      await _api.supabase.patch<void>(
        '/rest/v1/cart_items',
        queryParameters: {'id': 'eq.${row['id']}'},
        data: {'quantity': nextQty},
      );
    } else {
      if (quantity > availableStock) {
        throw Exception('Only $availableStock unit(s) available in stock.');
      }
      await _api.supabase.post<void>(
        '/rest/v1/cart_items',
        data: {
          'cart_id': cartId,
          'product_id': productId,
          'quantity': quantity,
        },
      );
    }

    return fetchCartItems(userId);
  }

  Future<List<CartItemModel>> updateQuantity({
    required String userId,
    required String itemId,
    required int quantity,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.patch<Map<String, dynamic>>(
        '/cart/items/$itemId',
        data: {'quantity': quantity},
      );
      final list = res.data?['items'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(CartItemModel.fromJson)
          .toList();
    }

    if (quantity <= 0) {
      return removeItem(userId: userId, itemId: itemId);
    }

    await _api.supabase.patch<void>(
      '/rest/v1/cart_items',
      queryParameters: {'id': 'eq.$itemId'},
      data: {'quantity': quantity},
    );
    return fetchCartItems(userId);
  }

  Future<List<CartItemModel>> removeItem({
    required String userId,
    required String itemId,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.delete<Map<String, dynamic>>(
        '/cart/items/$itemId',
      );
      final list = res.data?['items'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(CartItemModel.fromJson)
          .toList();
    }

    await _api.supabase.delete<void>(
      '/rest/v1/cart_items',
      queryParameters: {'id': 'eq.$itemId'},
    );
    return fetchCartItems(userId);
  }
}

