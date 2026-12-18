import '../core/constants/app_config.dart';
import '../core/network/api_client.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';

class CatalogService {
  CatalogService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<List<CategoryModel>> fetchCategories() async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>('/categories');
      final list = res.data?['categories'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(CategoryModel.fromJson)
          .toList();
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/categories',
      queryParameters: {
        'select': 'id,name,slug,description,parent_id,image_url,sort_order',
        'is_active': 'eq.true',
        'order': 'sort_order.asc,name.asc',
      },
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(CategoryModel.fromJson)
        .toList();
  }

  Future<List<ProductModel>> fetchProducts({
    String? categoryId,
    String? searchQuery,
    String sort = 'newest',
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>(
        '/products',
        queryParameters: {
          if (categoryId != null && categoryId.isNotEmpty)
            'category_id': categoryId,
          if (searchQuery != null && searchQuery.trim().isNotEmpty)
            'q': searchQuery.trim(),
        },
      );
      final list = res.data?['products'] as List? ?? const [];
      final parsed = list
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
      return _applyLocalSort(parsed, sort);
    }

    final orderParam = switch (sort) {
      'price_asc' => 'price.asc,created_at.desc',
      'price_desc' => 'price.desc,created_at.desc',
      _ => 'created_at.desc',
    };

    final queryParams = <String, dynamic>{
      'select':
          'id,supplier_id,category_id,name,description,price,currency,stock_quantity,unit,created_at,supplier:supplier_id(business_name,business_address),category:category_id(name),images:product_images(id,image_url,is_primary,sort_order)',
      'status': 'eq.approved',
      'is_active': 'eq.true',
      'order': orderParam,
    };

    if (categoryId != null && categoryId.isNotEmpty) {
      queryParams['category_id'] = 'eq.$categoryId';
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.trim().replaceAll(',', ' ');
      queryParams['or'] = '(name.ilike.*$q*,description.ilike.*$q*)';
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/products',
      queryParameters: queryParams,
    );

    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromJson)
        .toList();
  }

  Future<ProductModel?> fetchProductDetail(String productId) async {
    if (AppConfig.useExpressBackend) {
      final res =
          await _api.express.get<Map<String, dynamic>>('/products/$productId');
      final raw = res.data?['product'];
      if (raw is Map<String, dynamic>) return ProductModel.fromJson(raw);
      return null;
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/products',
      queryParameters: {
        'id': 'eq.$productId',
        'select':
            'id,supplier_id,category_id,name,description,price,currency,stock_quantity,unit,created_at,supplier:supplier_id(business_name,business_address),category:category_id(name),images:product_images(id,image_url,is_primary,sort_order)',
        'limit': '1',
      },
    );
    final list = res.data ?? const [];
    if (list.isEmpty) return null;
    return ProductModel.fromJson(list.first as Map<String, dynamic>);
  }

  List<ProductModel> _applyLocalSort(List<ProductModel> items, String sort) {
    if (sort == 'price_asc') {
      items.sort((a, b) => a.price.compareTo(b.price));
    } else if (sort == 'price_desc') {
      items.sort((a, b) => b.price.compareTo(a.price));
    }
    return items;
  }
}

