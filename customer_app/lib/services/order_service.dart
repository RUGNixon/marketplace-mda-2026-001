import '../core/constants/app_config.dart';
import '../core/network/api_client.dart';
import '../models/order_model.dart';

class MomoPaymentResult {
  const MomoPaymentResult({
    this.provider = 'mtn_momo',
    required this.mode,
    required this.status,
    required this.orderNumber,
    required this.amount,
    required this.currency,
    required this.payerPhone,
    required this.internalReference,
    required this.message,
    this.externalReference,
  });

  factory MomoPaymentResult.fromJson(Map<String, dynamic> json) {
    return MomoPaymentResult(
      provider: json['provider']?.toString() ?? 'mtn_momo',
      mode: json['mode']?.toString() ?? 'sandbox_simulator',
      status: json['status']?.toString() ?? 'waiting_for_approval',
      orderNumber: json['order_number']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      currency: json['currency']?.toString() ?? 'RWF',
      payerPhone: json['payer_phone']?.toString() ?? '',
      internalReference: json['internal_reference']?.toString() ?? '',
      externalReference: json['external_reference']?.toString(),
      message: json['message']?.toString() ?? '',
    );
  }

  final String provider;
  final String mode;
  final String status;
  final String orderNumber;
  final double amount;
  final String currency;
  final String payerPhone;
  final String internalReference;
  final String? externalReference;
  final String message;

  bool get isAirtel => provider == 'airtel_money';
  bool get isSuccessful => status == 'successful';
  bool get isFailed => status == 'failed';
  bool get isWaiting => status == 'waiting_for_approval' || status == 'pending';
  bool get isSimulator => mode == 'sandbox_simulator';
}

class CheckoutResult {
  const CheckoutResult({
    required this.orderId,
    required this.orderNumber,
    required this.paymentReference,
    required this.totalAmount,
    required this.currency,
  });

  final String orderId;
  final String orderNumber;
  final String paymentReference;
  final double totalAmount;
  final String currency;

  factory CheckoutResult.fromJson(Map<String, dynamic> json) {
    return CheckoutResult(
      orderId: (json['order_id'] ?? '').toString(),
      orderNumber: (json['order_number'] ?? '').toString(),
      paymentReference: (json['payment_reference'] ?? '').toString(),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      currency: (json['currency'] ?? 'RWF').toString(),
    );
  }
}

class OrderService {
  OrderService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<CheckoutResult> checkoutFromCart({
    required String customerId,
    required String deliveryAddress,
    required String deliveryPhone,
    required String paymentProvider,
    String? notes,
    String? shippingAddressId,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.post<Map<String, dynamic>>(
        '/orders/checkout',
        data: {
          'delivery_address': deliveryAddress.trim(),
          'delivery_phone': deliveryPhone.trim(),
          'payment_provider': paymentProvider,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          'shipping_address_id': ?shippingAddressId,
        },
      );
      return CheckoutResult.fromJson(res.data!);
    }

    final res = await _api.supabase.post<Map<String, dynamic>>(
      '/rest/v1/rpc/checkout_from_cart',
      data: {
        'p_customer_id': customerId,
        'p_delivery_address': deliveryAddress.trim(),
        'p_delivery_phone': deliveryPhone.trim(),
        'p_payment_provider': paymentProvider,
        'p_notes': notes?.trim().isEmpty ?? true ? null : notes!.trim(),
        'p_shipping_address_id': shippingAddressId,
      },
    );
    return CheckoutResult.fromJson(res.data!);
  }

  Future<List<OrderModel>> fetchOrders(String customerId) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>('/orders/me');
      final list = res.data?['orders'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(OrderModel.fromJson)
          .toList();
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/orders',
      queryParameters: {
        'customer_id': 'eq.$customerId',
        'select':
            'id,order_number,total_amount,currency,delivery_address,delivery_phone,overall_status,payment_status,payment_provider,notes,created_at,sub_orders(id,sub_order_number,supplier_id,subtotal,status,tracking_number,supplier:supplier_id(business_name),order_items(id,product_id,product_name_snapshot,product_image_snapshot,unit_price,quantity,line_total)),payments(id,internal_reference,provider,amount,currency,status,payer_phone)',
        'order': 'created_at.desc',
      },
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(OrderModel.fromJson)
        .toList();
  }

  Future<MomoPaymentResult> _initiateSandbox({
    required String provider,
    required String edgeFunctionName,
    required String orderId,
    required String payerPhone,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.post<Map<String, dynamic>>(
        '/orders/me/$orderId/pay',
        data: {'provider': provider, 'payer_phone': payerPhone.trim()},
      );
      return MomoPaymentResult.fromJson({
        'provider': provider,
        ...?res.data,
      });
    }

    final res = await _api.supabase.post<Map<String, dynamic>>(
      '${AppConfig.supabaseUrl}/functions/v1/$edgeFunctionName',
      data: {
        'action': 'initiate',
        'order_id': orderId,
        'payer_phone': payerPhone.trim(),
      },
    );
    return MomoPaymentResult.fromJson({
      'provider': provider,
      ...?res.data,
    });
  }

  Future<MomoPaymentResult> _checkSandboxStatus({
    required String provider,
    required String edgeFunctionName,
    required String orderId,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>(
        '/orders/me/$orderId/pay/status',
        queryParameters: {'provider': provider},
      );
      return MomoPaymentResult.fromJson({
        'provider': provider,
        ...?res.data,
      });
    }

    final res = await _api.supabase.post<Map<String, dynamic>>(
      '${AppConfig.supabaseUrl}/functions/v1/$edgeFunctionName',
      data: {
        'action': 'status',
        'order_id': orderId,
      },
    );
    return MomoPaymentResult.fromJson({
      'provider': provider,
      ...?res.data,
    });
  }

  Future<MomoPaymentResult> _simulateSandboxOutcome({
    required String provider,
    required String edgeFunctionName,
    required String orderId,
    required String outcome,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.post<Map<String, dynamic>>(
        '/orders/me/$orderId/pay/simulate',
        data: {'provider': provider, 'outcome': outcome},
      );
      return MomoPaymentResult.fromJson({
        'provider': provider,
        ...?res.data,
      });
    }

    final res = await _api.supabase.post<Map<String, dynamic>>(
      '${AppConfig.supabaseUrl}/functions/v1/$edgeFunctionName',
      data: {
        'action': 'simulate_confirm',
        'order_id': orderId,
        'outcome': outcome,
      },
    );
    return MomoPaymentResult.fromJson({
      'provider': provider,
      ...?res.data,
    });
  }

  Future<MomoPaymentResult> initiateMomoSandbox({
    required String orderId,
    required String payerPhone,
  }) {
    return _initiateSandbox(
      provider: 'mtn_momo',
      edgeFunctionName: 'momo-collection-sandbox',
      orderId: orderId,
      payerPhone: payerPhone,
    );
  }

  Future<MomoPaymentResult> checkMomoSandboxStatus({
    required String orderId,
  }) {
    return _checkSandboxStatus(
      provider: 'mtn_momo',
      edgeFunctionName: 'momo-collection-sandbox',
      orderId: orderId,
    );
  }

  Future<MomoPaymentResult> simulateMomoSandboxOutcome({
    required String orderId,
    required String outcome,
  }) {
    return _simulateSandboxOutcome(
      provider: 'mtn_momo',
      edgeFunctionName: 'momo-collection-sandbox',
      orderId: orderId,
      outcome: outcome,
    );
  }

  Future<MomoPaymentResult> initiateAirtelSandbox({
    required String orderId,
    required String payerPhone,
  }) {
    return _initiateSandbox(
      provider: 'airtel_money',
      edgeFunctionName: 'airtel-collection-sandbox',
      orderId: orderId,
      payerPhone: payerPhone,
    );
  }

  Future<MomoPaymentResult> checkAirtelSandboxStatus({
    required String orderId,
  }) {
    return _checkSandboxStatus(
      provider: 'airtel_money',
      edgeFunctionName: 'airtel-collection-sandbox',
      orderId: orderId,
    );
  }

  Future<MomoPaymentResult> simulateAirtelSandboxOutcome({
    required String orderId,
    required String outcome,
  }) {
    return _simulateSandboxOutcome(
      provider: 'airtel_money',
      edgeFunctionName: 'airtel-collection-sandbox',
      orderId: orderId,
      outcome: outcome,
    );
  }

  Future<String> triggerPaymentPlaceholder({
    required String orderId,
    required String provider,
    required String payerPhone,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.post<Map<String, dynamic>>(
        '/orders/me/$orderId/pay',
        data: {'provider': provider, 'payer_phone': payerPhone.trim()},
      );
      return res.data?['message']?.toString() ??
          'Payment request prepared for $provider.';
    }

    final label =
        provider == 'mtn_momo' ? 'MTN Mobile Money' : 'Airtel Money';
    return '$label payment prompt ready for $payerPhone. Live gateway integration will be connected next.';
  }
}

