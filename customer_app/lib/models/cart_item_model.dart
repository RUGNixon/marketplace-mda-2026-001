class CartItemModel {
  const CartItemModel({
    required this.id,
    required this.productId,
    required this.productName,
    required this.price,
    this.currency = 'RWF',
    required this.quantity,
    required this.stockQuantity,
    this.unit = 'piece',
    this.supplierId,
    this.supplierName,
    this.imageUrl,
  });

  final String id;
  final String productId;
  final String productName;
  final double price;
  final String currency;
  final int quantity;
  final int stockQuantity;
  final String unit;
  final String? supplierId;
  final String? supplierName;
  final String? imageUrl;

  double get lineTotal => price * quantity;

  factory CartItemModel.fromJson(Map<String, dynamic> json) {
    final product = json['product'] as Map<String, dynamic>?;
    final supplier = product?['supplier'] as Map<String, dynamic>?;
    final rawImages = (product?['images'] as List?) ?? const [];

    String? resolvedImage = json['image_url']?.toString();
    if (resolvedImage == null && rawImages.isNotEmpty) {
      final sorted = rawImages.whereType<Map<String, dynamic>>().toList()
        ..sort((a, b) {
          final ap = a['is_primary'] == true ? 0 : 1;
          final bp = b['is_primary'] == true ? 0 : 1;
          return ap.compareTo(bp);
        });
      resolvedImage = sorted.first['image_url']?.toString();
    }

    final rawPrice = json['price'] ?? product?['price'] ?? 0;

    return CartItemModel(
      id: (json['id'] ?? '').toString(),
      productId: (json['product_id'] ?? product?['id'] ?? '').toString(),
      productName:
          (json['product_name'] ?? product?['name'] ?? 'Product').toString(),
      price: (rawPrice as num?)?.toDouble() ??
          double.tryParse(rawPrice.toString()) ??
          0,
      currency:
          (json['currency'] ?? product?['currency'] ?? 'RWF').toString(),
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      stockQuantity: (json['stock_quantity'] as num?)?.toInt() ??
          (product?['stock_quantity'] as num?)?.toInt() ??
          0,
      unit: (json['unit'] ?? product?['unit'] ?? 'piece').toString(),
      supplierId: json['supplier_id']?.toString() ??
          supplier?['id']?.toString(),
      supplierName: json['supplier_name']?.toString() ??
          supplier?['business_name']?.toString(),
      imageUrl: resolvedImage,
    );
  }
}

