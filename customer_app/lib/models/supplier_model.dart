import 'product_model.dart';

class SupplierRatingSummary {
  const SupplierRatingSummary({
    required this.average,
    required this.totalRatings,
    required this.n1,
    required this.n2,
    required this.n3,
    required this.n4,
    required this.n5,
  });

  final double average;
  final int totalRatings;
  final int n1;
  final int n2;
  final int n3;
  final int n4;
  final int n5;

  int countForStar(int star) {
    return switch (star) {
      5 => n5,
      4 => n4,
      3 => n3,
      2 => n2,
      1 => n1,
      _ => 0,
    };
  }

  /// Exact Method A arithmetic average across all products belonging to a supplier.
  factory SupplierRatingSummary.fromProducts(List<ProductModel> products) {
    var n1 = 0;
    var n2 = 0;
    var n3 = 0;
    var n4 = 0;
    var n5 = 0;

    for (final p in products) {
      n1 += p.rating1Count;
      n2 += p.rating2Count;
      n3 += p.rating3Count;
      n4 += p.rating4Count;
      n5 += p.rating5Count;
    }

    final total = n1 + n2 + n3 + n4 + n5;
    final avg = ProductModel.computeAverageFromCounts(
      n1: n1,
      n2: n2,
      n3: n3,
      n4: n4,
      n5: n5,
    );

    return SupplierRatingSummary(
      average: avg,
      totalRatings: total,
      n1: n1,
      n2: n2,
      n3: n3,
      n4: n4,
      n5: n5,
    );
  }
}

class SupplierModel {
  const SupplierModel({
    required this.id,
    required this.businessName,
    this.businessDescription,
    this.businessPhone,
    this.businessEmail,
    this.logoUrl,
    this.businessAddress,
    this.status = 'approved',
    this.createdAt,
  });

  final String id;
  final String businessName;
  final String? businessDescription;
  final String? businessPhone;
  final String? businessEmail;
  final String? logoUrl;
  final String? businessAddress;
  final String status;
  final DateTime? createdAt;

  factory SupplierModel.fromJson(Map<String, dynamic> json) {
    return SupplierModel(
      id: (json['id'] ?? '').toString(),
      businessName: (json['business_name'] ?? 'Supplier').toString(),
      businessDescription: json['business_description']?.toString(),
      businessPhone: json['business_phone']?.toString(),
      businessEmail: json['business_email']?.toString(),
      logoUrl: json['logo_url']?.toString(),
      businessAddress: json['business_address']?.toString(),
      status: (json['status'] ?? 'approved').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class SupplierStorefrontData {
  const SupplierStorefrontData({
    required this.supplier,
    required this.products,
    required this.ratingSummary,
  });

  final SupplierModel supplier;
  final List<ProductModel> products;
  final SupplierRatingSummary ratingSummary;
}

