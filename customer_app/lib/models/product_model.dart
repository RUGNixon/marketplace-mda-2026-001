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
  final DateTime? createdAt;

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
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

