import 'package:flutter/foundation.dart';

import '../core/utils/formatters.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/supplier_model.dart';
import '../services/catalog_service.dart';

class CatalogProvider extends ChangeNotifier {
  CatalogProvider({required this._catalogService});

  final CatalogService _catalogService;

  List<CategoryModel> _categories = const [];
  List<ProductModel> _products = const [];
  List<ProductModel> _newArrivals = const [];
  List<ProductModel> _mostRated = const [];
  List<ProductModel> _popularProducts = const [];
  Map<String, int> _popularOrderCounts = const {};
  List<SupplierModel> _suppliers = const [];
  List<ProductModel> _searchResults = const [];

  String? _selectedCategoryId;
  String _sort = 'newest';
  bool _loading = false;
  bool _searching = false;
  String? _error;

  List<CategoryModel> get categories => _categories;
  List<ProductModel> get products => _products;
  List<ProductModel> get newArrivals => _newArrivals;
  List<ProductModel> get mostRated => _mostRated;
  List<ProductModel> get popularProducts => _popularProducts;
  int orderCountFor(String productId) => _popularOrderCounts[productId] ?? 0;
  List<SupplierModel> get suppliers => _suppliers;
  List<ProductModel> get searchResults => _searchResults;
  String? get selectedCategoryId => _selectedCategoryId;
  String get sort => _sort;
  bool get loading => _loading;
  bool get searching => _searching;
  String? get error => _error;

  Future<void> loadHome() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _catalogService.fetchCategories(),
        _catalogService.fetchProducts(
          categoryId: _selectedCategoryId,
          sort: _sort,
        ),
        _catalogService.fetchSuppliers(),
        _catalogService.fetchPopularProductIds(limit: 10),
      ]);
      _categories = results[0] as List<CategoryModel>;
      _products = results[1] as List<ProductModel>;
      _suppliers = results[2] as List<SupplierModel>;
      final popularRows =
          results[3] as List<({String productId, int totalOrdered})>;

      final allProducts = (_selectedCategoryId == null && _sort == 'newest')
          ? _products
          : await _catalogService.fetchProducts(sort: 'newest');

      _newArrivals = allProducts.take(8).toList();

      // Most Rated: products with ratings between 4.0 and 5.0
      final highRated = allProducts
          .where((p) =>
              p.ratingCount > 0 && p.ratingAvg >= 4.0 && p.ratingAvg <= 5.0)
          .toList()
        ..sort((a, b) {
          final cmp = b.ratingAvg.compareTo(a.ratingAvg);
          if (cmp != 0) return cmp;
          return b.ratingCount.compareTo(a.ratingCount);
        });
      _mostRated = highRated.take(10).toList();

      // Popular Products: most ordered products in descending order
      final byId = {for (final p in allProducts) p.id: p};
      final counts = <String, int>{};
      final popular = <ProductModel>[];
      for (final row in popularRows) {
        final match = byId[row.productId];
        if (match != null) {
          popular.add(match);
          counts[row.productId] = row.totalOrdered;
        }
      }
      _popularProducts = popular;
      _popularOrderCounts = counts;
    } catch (e) {
      _error = Formatters.extractError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> selectCategory(String? categoryId) async {
    _selectedCategoryId = categoryId;
    await refreshCatalog();
  }

  Future<void> setSort(String nextSort) async {
    _sort = nextSort;
    await refreshCatalog();
  }

  Future<void> refreshCatalog() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _products = await _catalogService.fetchProducts(
        categoryId: _selectedCategoryId,
        sort: _sort,
      );
    } catch (e) {
      _error = Formatters.extractError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> search(String query, {String? categoryId}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty && (categoryId == null || categoryId.isEmpty)) {
      _searchResults = const [];
      notifyListeners();
      return;
    }

    _searching = true;
    _error = null;
    notifyListeners();
    try {
      _searchResults = await _catalogService.fetchProducts(
        searchQuery: trimmed,
        categoryId: categoryId,
        sort: _sort,
      );
    } catch (e) {
      _error = Formatters.extractError(e);
    } finally {
      _searching = false;
      notifyListeners();
    }
  }

  Future<ProductModel?> getProductDetail(String productId) {
    return _catalogService.fetchProductDetail(productId);
  }

  Future<List<ProductRatingModel>> getProductRatings(String productId) {
    return _catalogService.fetchProductRatings(productId);
  }

  Future<ProductRatingEligibility> getRatingEligibility(String productId) {
    return _catalogService.fetchRatingEligibility(productId);
  }

  Future<ProductRatingModel> submitProductRating({
    required String productId,
    required int rating,
    String? reviewText,
  }) async {
    final saved = await _catalogService.submitProductRating(
      productId: productId,
      rating: rating,
      reviewText: reviewText,
    );
    await loadHome();
    return saved;
  }

  Future<SupplierStorefrontData?> getSupplierStorefront(String supplierId) {
    return _catalogService.fetchSupplierStorefront(supplierId);
  }
}

