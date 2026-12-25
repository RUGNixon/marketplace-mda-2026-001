import 'package:dio/dio.dart';

import '../core/constants/app_config.dart';
import '../core/network/api_client.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/supplier_model.dart';

class CatalogService {
  CatalogService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  static const _productSelectFields =
      'id,supplier_id,category_id,name,description,price,currency,stock_quantity,unit,'
      'rating_avg,rating_count,rating_1_count,rating_2_count,rating_3_count,rating_4_count,rating_5_count,'
      'created_at,supplier:supplier_id(business_name,business_address),category:category_id(name),'
      'images:product_images(id,image_url,is_primary,sort_order)';

  static Options _publicOptions() => Options(extra: const {'skipAuth': true});

  Future<List<CategoryModel>> fetchCategories() async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>(
        '/categories',
        options: _publicOptions(),
      );
      final list = res.data?['categories'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(CategoryModel.fromJson)
          .toList();
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/categories',
      options: _publicOptions(),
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
        options: _publicOptions(),
        queryParameters: {
          if (categoryId != null && categoryId.isNotEmpty)
            'category_id': categoryId,
          if (searchQuery != null && searchQuery.trim().isNotEmpty)
            'q': searchQuery.trim(),
          'sort': sort,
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
      'rating_desc' => 'rating_avg.desc,rating_count.desc,created_at.desc',
      _ => 'created_at.desc',
    };

    final queryParams = <String, dynamic>{
      'select': _productSelectFields,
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
      options: _publicOptions(),
      queryParameters: queryParams,
    );

    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromJson)
        .toList();
  }

  Future<ProductModel?> fetchProductDetail(String productId) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>(
        '/products/$productId',
        options: _publicOptions(),
      );
      final raw = res.data?['product'];
      if (raw is Map<String, dynamic>) return ProductModel.fromJson(raw);
      return null;
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/products',
      options: _publicOptions(),
      queryParameters: {
        'id': 'eq.$productId',
        'select': _productSelectFields,
        'limit': '1',
      },
    );
    final list = res.data ?? const [];
    if (list.isEmpty) return null;
    return ProductModel.fromJson(list.first as Map<String, dynamic>);
  }

  Future<List<ProductRatingModel>> fetchProductRatings(String productId) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>(
        '/products/$productId/ratings',
        options: _publicOptions(),
      );
      final list = res.data?['ratings'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(ProductRatingModel.fromJson)
          .toList();
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/product_ratings',
      options: _publicOptions(),
      queryParameters: {
        'product_id': 'eq.$productId',
        'select':
            'id,product_id,customer_id,reviewer_name,rating,review_text,is_verified_purchase,created_at,updated_at',
        'order': 'created_at.desc',
        'limit': '50',
      },
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ProductRatingModel.fromJson)
        .toList();
  }

  Future<ProductRatingEligibility> fetchRatingEligibility(
    String productId,
  ) async {
    final token = await _api.tokenStorage.getAccessToken();
    if (token == null || token.isEmpty) {
      return const ProductRatingEligibility(
        authenticated: false,
        canRate: false,
        hasVerifiedPurchase: false,
      );
    }

    if (AppConfig.useExpressBackend) {
      final res = await _api.express
          .get<Map<String, dynamic>>('/products/$productId/ratings/eligibility');
      return ProductRatingEligibility.fromJson(res.data ?? const {});
    }

    final res = await _api.supabase.post<dynamic>(
      '/rest/v1/rpc/get_my_product_rating_eligibility',
      data: {'p_product_id': productId},
    );
    if (res.data is Map<String, dynamic>) {
      return ProductRatingEligibility.fromJson(
        res.data as Map<String, dynamic>,
      );
    }
    return const ProductRatingEligibility(
      authenticated: true,
      canRate: false,
      hasVerifiedPurchase: false,
    );
  }

  Future<ProductRatingModel> submitProductRating({
    required String productId,
    required int rating,
    String? reviewText,
  }) async {
    final cleanedReview =
        reviewText != null && reviewText.trim().isNotEmpty
            ? reviewText.trim()
            : null;

    if (AppConfig.useExpressBackend) {
      final res = await _api.express.post<Map<String, dynamic>>(
        '/products/$productId/ratings',
        data: {
          'rating': rating,
          'review_text': cleanedReview,
        },
      );
      final raw = res.data?['rating'];
      if (raw is Map<String, dynamic>) {
        return ProductRatingModel.fromJson(raw);
      }
      throw Exception('Failed to save rating');
    }

    final res = await _api.supabase.post<dynamic>(
      '/rest/v1/rpc/upsert_product_rating',
      data: {
        'p_product_id': productId,
        'p_rating': rating,
        'p_review_text': cleanedReview,
      },
    );
    if (res.data is Map<String, dynamic>) {
      return ProductRatingModel.fromJson(res.data as Map<String, dynamic>);
    }
    throw Exception('Failed to save rating');
  }

  List<ProductModel> _applyLocalSort(List<ProductModel> items, String sort) {
    if (sort == 'price_asc') {
      items.sort((a, b) => a.price.compareTo(b.price));
    } else if (sort == 'price_desc') {
      items.sort((a, b) => b.price.compareTo(a.price));
    } else if (sort == 'rating_desc') {
      items.sort((a, b) {
        final cmp = b.ratingAvg.compareTo(a.ratingAvg);
        if (cmp != 0) return cmp;
        return b.ratingCount.compareTo(a.ratingCount);
      });
    }
    return items;
  }

  Future<List<({String productId, int totalOrdered})>> fetchPopularProductIds({
    int limit = 10,
  }) async {
    try {
      if (AppConfig.useExpressBackend) {
        final res = await _api.express.get<Map<String, dynamic>>(
          '/products/popular',
          options: _publicOptions(),
          queryParameters: {'limit': limit},
        );
        final list = res.data?['products'] as List? ?? const [];
        return list
            .whereType<Map<String, dynamic>>()
            .map(
              (row) => (
                productId: (row['id'] ?? '').toString(),
                totalOrdered: (row['total_ordered'] as num?)?.toInt() ?? 0,
              ),
            )
            .where((e) => e.productId.isNotEmpty)
            .toList();
      }

      final res = await _api.supabase.post<List<dynamic>>(
        '/rest/v1/rpc/get_popular_products',
        options: _publicOptions(),
        data: {'p_limit': limit},
      );
      return (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (row) => (
              productId: (row['product_id'] ?? '').toString(),
              totalOrdered: (row['total_ordered'] as num?)?.toInt() ?? 0,
            ),
          )
          .where((e) => e.productId.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<SupplierModel>> fetchSuppliers() async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>(
        '/suppliers',
        options: _publicOptions(),
      );
      final list = res.data?['suppliers'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(SupplierModel.fromJson)
          .toList();
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/supplier_profiles',
      options: _publicOptions(),
      queryParameters: {
        'status': 'eq.approved',
        'select':
            'id,business_name,business_description,business_phone,business_email,logo_url,business_address,status,created_at',
        'order': 'business_name.asc',
      },
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(SupplierModel.fromJson)
        .toList();
  }

  Future<SupplierStorefrontData?> fetchSupplierStorefront(
    String supplierId,
  ) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>(
        '/suppliers/$supplierId',
        options: _publicOptions(),
      );
      final rawSup = res.data?['supplier'];
      if (rawSup is! Map<String, dynamic>) return null;
      final supplier = SupplierModel.fromJson(rawSup);
      final rawProducts = res.data?['products'] as List? ?? const [];
      final products = rawProducts
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
      return SupplierStorefrontData(
        supplier: supplier,
        products: products,
        ratingSummary: SupplierRatingSummary.fromProducts(products),
      );
    }

    final results = await Future.wait([
      _api.supabase.get<List<dynamic>>(
        '/rest/v1/supplier_profiles',
        options: _publicOptions(),
        queryParameters: {
          'id': 'eq.$supplierId',
          'status': 'eq.approved',
          'select':
              'id,business_name,business_description,business_phone,business_email,logo_url,business_address,status,created_at',
          'limit': '1',
        },
      ),
      _api.supabase.get<List<dynamic>>(
        '/rest/v1/products',
        options: _publicOptions(),
        queryParameters: {
          'supplier_id': 'eq.$supplierId',
          'status': 'eq.approved',
          'is_active': 'eq.true',
          'select': _productSelectFields,
          'order': 'created_at.desc',
        },
      ),
    ]);

    final supList = results[0].data ?? const [];
    if (supList.isEmpty) return null;
    final supplier =
        SupplierModel.fromJson(supList.first as Map<String, dynamic>);
    final products = (results[1].data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromJson)
        .toList();

    return SupplierStorefrontData(
      supplier: supplier,
      products: products,
      ratingSummary: SupplierRatingSummary.fromProducts(products),
    );
  }
}
