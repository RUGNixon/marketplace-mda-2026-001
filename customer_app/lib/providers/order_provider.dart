import 'package:flutter/foundation.dart';

import '../core/utils/formatters.dart';
import '../models/order_model.dart';
import '../services/order_service.dart';

class OrderProvider extends ChangeNotifier {
  OrderProvider({required this._orderService});

  final OrderService _orderService;

  List<OrderModel> _orders = const [];
  bool _loading = false;
  bool _submitting = false;
  String? _error;

  List<OrderModel> get orders => _orders;
  bool get loading => _loading;
  bool get submitting => _submitting;
  String? get error => _error;

  Future<void> loadOrders(String? userId) async {
    if (userId == null) {
      _orders = const [];
      notifyListeners();
      return;
    }
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _orders = await _orderService.fetchOrders(userId);
    } catch (e) {
      _error = Formatters.extractError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<CheckoutResult?> submitOrder({
    required String customerId,
    required String deliveryAddress,
    required String deliveryPhone,
    required String paymentProvider,
    String? notes,
    String? shippingAddressId,
  }) async {
    _submitting = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _orderService.checkoutFromCart(
        customerId: customerId,
        deliveryAddress: deliveryAddress,
        deliveryPhone: deliveryPhone,
        paymentProvider: paymentProvider,
        notes: notes,
        shippingAddressId: shippingAddressId,
      );
      await loadOrders(customerId);
      return result;
    } catch (e) {
      _error = Formatters.extractError(e);
      return null;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }

  Future<MomoPaymentResult> initiateMomoSandbox({
    required String orderId,
    required String payerPhone,
  }) {
    return _orderService.initiateMomoSandbox(
      orderId: orderId,
      payerPhone: payerPhone,
    );
  }

  Future<MomoPaymentResult> checkMomoSandboxStatus({
    required String orderId,
  }) {
    return _orderService.checkMomoSandboxStatus(orderId: orderId);
  }

  Future<MomoPaymentResult> simulateMomoSandboxOutcome({
    required String orderId,
    required String outcome,
  }) {
    return _orderService.simulateMomoSandboxOutcome(
      orderId: orderId,
      outcome: outcome,
    );
  }

  Future<MomoPaymentResult> initiateAirtelSandbox({
    required String orderId,
    required String payerPhone,
  }) {
    return _orderService.initiateAirtelSandbox(
      orderId: orderId,
      payerPhone: payerPhone,
    );
  }

  Future<MomoPaymentResult> checkAirtelSandboxStatus({
    required String orderId,
  }) {
    return _orderService.checkAirtelSandboxStatus(orderId: orderId);
  }

  Future<MomoPaymentResult> simulateAirtelSandboxOutcome({
    required String orderId,
    required String outcome,
  }) {
    return _orderService.simulateAirtelSandboxOutcome(
      orderId: orderId,
      outcome: outcome,
    );
  }

  Future<String> makePaymentPlaceholder({
    required String orderId,
    required String provider,
    required String payerPhone,
  }) {
    return _orderService.triggerPaymentPlaceholder(
      orderId: orderId,
      provider: provider,
      payerPhone: payerPhone,
    );
  }

  void clearLocal() {
    _orders = const [];
    _error = null;
    notifyListeners();
  }
}

