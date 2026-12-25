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
  List<ProductModel> _searchResults = const [];

  String? _selectedCategoryId;
  String _sort = 'newest';
  bool _loading = false;
  bool _searching = false;
  String? _error;

  List<CategoryModel> get categories => _categories;
  List<ProductModel> get products => _products;
  List<ProductModel> get newArrivals => _newArrivals;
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
      ]);
      _categories = results[0] as List<CategoryModel>;
      _products = results[1] as List<ProductModel>;
      if (_selectedCategoryId == null && _sort == 'newest') {
        _newArrivals = _products.take(8).toList();
      } else if (_newArrivals.isEmpty) {
        _newArrivals =
            (await _catalogService.fetchProducts(sort: 'newest')).take(8).toList();
      }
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

