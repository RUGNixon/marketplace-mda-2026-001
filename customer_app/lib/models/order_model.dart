class OrderItemModel {
  const OrderItemModel({
    required this.id,
    this.productId,
    required this.productNameSnapshot,
    this.productImageSnapshot,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
  });

  final String id;
  final String? productId;
  final String productNameSnapshot;
  final String? productImageSnapshot;
  final double unitPrice;
  final int quantity;
  final double lineTotal;

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      id: (json['id'] ?? '').toString(),
      productId: json['product_id']?.toString(),
      productNameSnapshot:
          (json['product_name_snapshot'] ?? 'Item').toString(),
      productImageSnapshot: json['product_image_snapshot']?.toString(),
      unitPrice: (json['unit_price'] as num?)?.toDouble() ??
          double.tryParse((json['unit_price'] ?? '0').toString()) ??
          0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      lineTotal: (json['line_total'] as num?)?.toDouble() ??
          double.tryParse((json['line_total'] ?? '0').toString()) ??
          0,
    );
  }
}

class SubOrderModel {
  const SubOrderModel({
    required this.id,
    required this.subOrderNumber,
    required this.supplierId,
    this.supplierName,
    required this.subtotal,
    required this.status,
    this.trackingNumber,
    this.items = const [],
  });

  final String id;
  final String subOrderNumber;
  final String supplierId;
  final String? supplierName;
  final double subtotal;
  final String status;
  final String? trackingNumber;
  final List<OrderItemModel> items;

  factory SubOrderModel.fromJson(Map<String, dynamic> json) {
    final supplier = json['supplier'] as Map<String, dynamic>?;
    final rawItems = (json['items'] as List?) ??
        (json['order_items'] as List?) ??
        const [];

    return SubOrderModel(
      id: (json['id'] ?? '').toString(),
      subOrderNumber: (json['sub_order_number'] ?? '').toString(),
      supplierId: (json['supplier_id'] ?? '').toString(),
      supplierName: json['supplier_name']?.toString() ??
          supplier?['business_name']?.toString(),
      subtotal: (json['subtotal'] as num?)?.toDouble() ??
          double.tryParse((json['subtotal'] ?? '0').toString()) ??
          0,
      status: (json['status'] ?? 'pending').toString(),
      trackingNumber: json['tracking_number']?.toString(),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(OrderItemModel.fromJson)
          .toList(),
    );
  }
}

class PaymentModel {
  const PaymentModel({
    required this.id,
    required this.internalReference,
    required this.provider,
    required this.amount,
    this.currency = 'RWF',
    required this.status,
    this.payerPhone,
  });

  final String id;
  final String internalReference;
  final String provider;
  final double amount;
  final String currency;
  final String status;
  final String? payerPhone;

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    return PaymentModel(
      id: (json['id'] ?? '').toString(),
      internalReference: (json['internal_reference'] ?? '').toString(),
      provider: (json['provider'] ?? 'mock').toString(),
      amount: (json['amount'] as num?)?.toDouble() ??
          double.tryParse((json['amount'] ?? '0').toString()) ??
          0,
      currency: (json['currency'] ?? 'RWF').toString(),
      status: (json['status'] ?? 'pending').toString(),
      payerPhone: json['payer_phone']?.toString(),
    );
  }
}

class OrderModel {
  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.totalAmount,
    this.currency = 'RWF',
    required this.deliveryAddress,
    required this.deliveryPhone,
    required this.overallStatus,
    required this.paymentStatus,
    this.paymentProvider,
    this.notes,
    this.createdAt,
    this.subOrders = const [],
    this.payments = const [],
  });

  final String id;
  final String orderNumber;
  final double totalAmount;
  final String currency;
  final String deliveryAddress;
  final String deliveryPhone;
  final String overallStatus;
  final String paymentStatus;
  final String? paymentProvider;
  final String? notes;
  final DateTime? createdAt;
  final List<SubOrderModel> subOrders;
  final List<PaymentModel> payments;

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawSubs = (json['sub_orders'] as List?) ?? const [];
    final rawPayments = (json['payments'] as List?) ?? const [];

    return OrderModel(
      id: (json['id'] ?? '').toString(),
      orderNumber: (json['order_number'] ?? '').toString(),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ??
          double.tryParse((json['total_amount'] ?? '0').toString()) ??
          0,
      currency: (json['currency'] ?? 'RWF').toString(),
      deliveryAddress: (json['delivery_address'] ?? '').toString(),
      deliveryPhone: (json['delivery_phone'] ?? '').toString(),
      overallStatus: (json['overall_status'] ?? 'pending').toString(),
      paymentStatus: (json['payment_status'] ?? 'pending').toString(),
      paymentProvider: json['payment_provider']?.toString(),
      notes: json['notes']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      subOrders: rawSubs
          .whereType<Map<String, dynamic>>()
          .map(SubOrderModel.fromJson)
          .toList(),
      payments: rawPayments
          .whereType<Map<String, dynamic>>()
          .map(PaymentModel.fromJson)
          .toList(),
    );
  }
}

