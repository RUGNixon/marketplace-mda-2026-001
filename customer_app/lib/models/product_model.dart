class ProductImageModel {
  const ProductImageModel({
    required this.id,
    required this.imageUrl,
    required this.isPrimary,
    required this.sortOrder,
  });

  final String id;
  final String imageUrl;
  final bool isPrimary;
  final int sortOrder;

  factory ProductImageModel.fromJson(Map<String, dynamic> json) {
    return ProductImageModel(
      id: (json['id'] ?? '').toString(),
      imageUrl: (json['image_url'] ?? '').toString(),
      isPrimary: json['is_primary'] as bool? ?? false,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}

class ProductRatingModel {
  const ProductRatingModel({
    required this.id,
    required this.productId,
    required this.customerId,
    required this.reviewerName,
    required this.rating,
    this.reviewText,
    this.isVerifiedPurchase = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String productId;
  final String customerId;
  final String reviewerName;
  final int rating;
  final String? reviewText;
  final bool isVerifiedPurchase;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ProductRatingModel.fromJson(Map<String, dynamic> json) {
    return ProductRatingModel(
      id: (json['id'] ?? '').toString(),
      productId: (json['product_id'] ?? '').toString(),
      customerId: (json['customer_id'] ?? '').toString(),
      reviewerName: (json['reviewer_name'] ?? 'Verified Buyer').toString(),
      rating: ((json['rating'] as num?)?.toInt() ?? 5).clamp(1, 5),
      reviewText: json['review_text']?.toString(),
      isVerifiedPurchase: json['is_verified_purchase'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }
}

class ProductRatingEligibility {
  const ProductRatingEligibility({
    required this.authenticated,
    required this.canRate,
    required this.hasVerifiedPurchase,
    this.isOwnProduct = false,
    this.myRating,
  });

  final bool authenticated;
  final bool canRate;
  final bool hasVerifiedPurchase;
  final bool isOwnProduct;
  final ProductRatingModel? myRating;

  factory ProductRatingEligibility.fromJson(Map<String, dynamic> json) {
    final rawMine = json['my_rating'];
    return ProductRatingEligibility(
      authenticated: json['authenticated'] as bool? ?? false,
      canRate: json['can_rate'] as bool? ?? false,
      hasVerifiedPurchase: json['has_verified_purchase'] as bool? ?? false,
      isOwnProduct: json['is_own_product'] as bool? ?? false,
      myRating: rawMine is Map<String, dynamic>
          ? ProductRatingModel.fromJson(rawMine)
          : null,
    );
  }
}

class ProductModel {
  const ProductModel({
    required this.id,
    required this.supplierId,
    this.categoryId,
    required this.name,
    this.description,
    required this.price,
    this.currency = 'RWF',
    required this.stockQuantity,
    this.unit = 'piece',
    this.supplierName,
    this.supplierAddress,
    this.categoryName,
    this.images = const [],
    this.ratingAvg = 0.0,
    this.ratingCount = 0,
    this.rating1Count = 0,
    this.rating2Count = 0,
    this.rating3Count = 0,
    this.rating4Count = 0,
    this.rating5Count = 0,
    this.createdAt,
  });

  final String id;
  final String supplierId;
  final String? categoryId;
  final String name;
  final String? description;
  final double price;
  final String currency;
  final int stockQuantity;
  final String unit;
  final String? supplierName;
  final String? supplierAddress;
  final String? categoryName;
  final List<ProductImageModel> images;
  final double ratingAvg;
  final int ratingCount;
  final int rating1Count;
  final int rating2Count;
  final int rating3Count;
  final int rating4Count;
  final int rating5Count;
  final DateTime? createdAt;

  /// Method A arithmetic mean from frequency counts:
  /// (5*n5 + 4*n4 + 3*n3 + 2*n2 + 1*n1) / (n5 + n4 + n3 + n2 + n1)
  static double computeAverageFromCounts({
    required int n1,
    required int n2,
    required int n3,
    required int n4,
    required int n5,
  }) {
    final total = n1 + n2 + n3 + n4 + n5;
    if (total <= 0) return 0.0;
    final sum = (5 * n5) + (4 * n4) + (3 * n3) + (2 * n2) + (1 * n1);
    return double.parse((sum / total).toStringAsFixed(2));
  }

  int countForStar(int star) {
    return switch (star) {
      5 => rating5Count,
      4 => rating4Count,
      3 => rating3Count,
      2 => rating2Count,
      1 => rating1Count,
      _ => 0,
    };
  }

  String? get primaryImageUrl {
    if (images.isEmpty) return null;
    for (final img in images) {
      if (img.isPrimary && img.imageUrl.isNotEmpty) return img.imageUrl;
    }
    return images.first.imageUrl.isNotEmpty ? images.first.imageUrl : null;
  }

  bool get inStock => stockQuantity > 0;

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final supplier = json['supplier'] as Map<String, dynamic>?;
    final category = json['category'] as Map<String, dynamic>?;
    final rawImages = (json['images'] as List?) ??
        (json['product_images'] as List?) ??
        const [];

    final parsedImages = rawImages
        .whereType<Map<String, dynamic>>()
        .map(ProductImageModel.fromJson)
        .toList()
      ..sort((a, b) {
        if (a.isPrimary != b.isPrimary) return a.isPrimary ? -1 : 1;
        return a.sortOrder.compareTo(b.sortOrder);
      });

    final n1 = (json['rating_1_count'] as num?)?.toInt() ?? 0;
    final n2 = (json['rating_2_count'] as num?)?.toInt() ?? 0;
    final n3 = (json['rating_3_count'] as num?)?.toInt() ?? 0;
    final n4 = (json['rating_4_count'] as num?)?.toInt() ?? 0;
    final n5 = (json['rating_5_count'] as num?)?.toInt() ?? 0;
    final count =
        (json['rating_count'] as num?)?.toInt() ?? (n1 + n2 + n3 + n4 + n5);
    final avg = (json['rating_avg'] as num?)?.toDouble() ??
        double.tryParse((json['rating_avg'] ?? '').toString()) ??
        computeAverageFromCounts(n1: n1, n2: n2, n3: n3, n4: n4, n5: n5);

    return ProductModel(
      id: (json['id'] ?? '').toString(),
      supplierId: (json['supplier_id'] ?? '').toString(),
      categoryId: json['category_id']?.toString(),
      name: (json['name'] ?? '').toString(),
      description: json['description']?.toString(),
      price: (json['price'] as num?)?.toDouble() ??
          double.tryParse((json['price'] ?? '0').toString()) ??
          0,
      currency: (json['currency'] ?? 'RWF').toString(),
      stockQuantity: (json['stock_quantity'] as num?)?.toInt() ?? 0,
      unit: (json['unit'] ?? 'piece').toString(),
      supplierName: json['supplier_name']?.toString() ??
          supplier?['business_name']?.toString(),
      supplierAddress: json['supplier_address']?.toString() ??
          supplier?['business_address']?.toString(),
      categoryName:
          json['category_name']?.toString() ?? category?['name']?.toString(),
      images: parsedImages,
      ratingAvg: avg,
      ratingCount: count,
      rating1Count: n1,
      rating2Count: n2,
      rating3Count: n3,
      rating4Count: n4,
      rating5Count: n5,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}
