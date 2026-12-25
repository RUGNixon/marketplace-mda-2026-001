import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_config.dart';
import '../../core/utils/formatters.dart';
import '../../models/customer_address_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/order_provider.dart';
import '../../services/order_service.dart';
import '../../widgets/airtel_collection_widget.dart';
import '../../widgets/auth_gate_view.dart';
import '../../widgets/momo_collection_widget.dart';
import '../orders/order_detail_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String? _selectedAddressId;
  String _paymentProvider = 'mtn_momo'; // 'mtn_momo' | 'airtel_money'

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    if (auth.addresses.isNotEmpty) {
      final def = auth.addresses.firstWhere(
        (a) => a.isDefault,
        orElse: () => auth.addresses.first,
      );
      _applyAddress(def);
    } else if (auth.user?.phoneNumber != null) {
      _phoneCtrl.text = auth.user!.phoneNumber!;
    }
  }

  void _applyAddress(CustomerAddressModel addr) {
    _selectedAddressId = addr.id;
    _addressCtrl.text = addr.formattedAddress;
    _phoneCtrl.text = addr.phoneNumber;
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitOrder() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final cart = context.read<CartProvider>();
    final orderProvider = context.read<OrderProvider>();
    final notifProvider = context.read<NotificationProvider>();
    final uid = auth.user?.id;
    if (uid == null) return;

    final result = await orderProvider.submitOrder(
      customerId: uid,
      deliveryAddress: _addressCtrl.text,
      deliveryPhone: _phoneCtrl.text,
      paymentProvider: _paymentProvider,
      notes: _notesCtrl.text,
      shippingAddressId: _selectedAddressId,
    );

    if (!mounted) return;
    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(orderProvider.error ?? 'Failed to submit order.'),
        ),
      );
      return;
    }

    await Future.wait([
      cart.loadCart(uid),
      notifProvider.loadNotifications(uid),
    ]);

    if (!mounted) return;
    if (_paymentProvider == 'mtn_momo' || _paymentProvider == 'airtel_money') {
      final phone = _phoneCtrl.text.trim();
      void handlePaymentResolved(MomoPaymentResult res) {
        notifProvider.notifyTransactionStatus(
          orderId: result.orderId,
          orderNumber: result.orderNumber,
          status: res.status,
          amount: result.totalAmount,
          currency: result.currency,
          provider: _paymentProvider,
        );
      }

      final sandboxRes = _paymentProvider == 'mtn_momo'
          ? await MomoCollectionSandboxSheet.show(
              context,
              orderId: result.orderId,
              orderNumber: result.orderNumber,
              amount: result.totalAmount,
              currency: result.currency,
              initialPhone: phone,
              onStatusResolved: handlePaymentResolved,
            )
          : await AirtelCollectionSandboxSheet.show(
              context,
              orderId: result.orderId,
              orderNumber: result.orderNumber,
              amount: result.totalAmount,
              currency: result.currency,
              initialPhone: phone,
              onStatusResolved: handlePaymentResolved,
            );
      if (!mounted) return;
      if (sandboxRes != null &&
          (sandboxRes.isSuccessful || sandboxRes.isFailed)) {
        handlePaymentResolved(sandboxRes);
      }
      await Future.wait([
        orderProvider.loadOrders(uid),
        notifProvider.loadNotifications(uid),
      ]);
      if (!mounted) return;
      if (sandboxRes != null && sandboxRes.message.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(sandboxRes.message)),
        );
      }
      final created = orderProvider.orders
          .where((o) => o.id == result.orderId)
          .firstOrNull;
      if (created != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => OrderDetailScreen(order: created),
          ),
        );
      } else {
        Navigator.of(context).pop();
      }
      return;
    }

    final providerLabel =
        _paymentProvider == 'mtn_momo' ? 'MTN Mobile Money' : 'Airtel Money';

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Order Submitted'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Order #${result.orderNumber} has been placed.'),
            const SizedBox(height: 8),
            Text(
              'Total: ${Formatters.currency(result.totalAmount, result.currency)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text('Payment Ref: ${result.paymentReference}'),
            const SizedBox(height: 10),
            Text(
              'Selected method: $providerLabel. You can trigger the payment request now or from your order details.',
              style: const TextStyle(fontSize: 13, color: AppTheme.muted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
            child: const Text('Done'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final msg = await orderProvider.makePaymentPlaceholder(
                orderId: result.orderId,
                provider: _paymentProvider,
                payerPhone: _phoneCtrl.text,
              );
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(msg)),
              );
              final created = orderProvider.orders
                  .where((o) => o.id == result.orderId)
                  .firstOrNull;
              if (created != null) {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => OrderDetailScreen(order: created),
                  ),
                );
              } else {
                Navigator.of(context).pop();
              }
            },
            icon: const Icon(Icons.payment),
            label: Text('Pay with $providerLabel'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final cart = context.watch<CartProvider>();
    final orders = context.watch<OrderProvider>();

    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const AuthGateView(
          icon: Icons.lock_outline,
          title: 'Sign in to check out',
          subtitle:
              'Sign in or create an account with a valid session to place orders and pay.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (auth.addresses.isNotEmpty) ...[
                      const Text(
                        'Saved Addresses',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: auth.addresses.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final addr = auth.addresses[idx];
                            return ChoiceChip(
                              label: Text(addr.label),
                              selected: _selectedAddressId == addr.id,
                              onSelected: (_) {
                                setState(() => _applyAddress(addr));
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Delivery Details',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _addressCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Delivery address',
                                hintText: 'District, Sector, Street, House/Landmark',
                                prefixIcon: Icon(Icons.location_on_outlined),
                              ),
                              onChanged: (_) => _selectedAddressId = null,
                              validator: (v) =>
                                  (v == null || v.trim().length < 4)
                                      ? 'Enter your delivery address'
                                      : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Delivery & Mobile Money phone',
                                hintText: '078xxxxxxx / 073xxxxxxx',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().length < 8)
                                      ? 'Enter a valid phone number'
                                      : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _notesCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Delivery notes (optional)',
                                prefixIcon: Icon(Icons.note_outlined),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Payment Method',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Choose your preferred mobile money provider.',
                              style: TextStyle(
                                  fontSize: 13, color: AppTheme.muted),
                            ),
                            const SizedBox(height: 12),
                            _PaymentOptionTile(
                              title: 'MTN Mobile Money',
                              subtitle: 'Pay with MTN MoMo (078 / 079)',
                              accent: AppTheme.momoGold,
                              selected: _paymentProvider == 'mtn_momo',
                              onTap: () =>
                                  setState(() => _paymentProvider = 'mtn_momo'),
                            ),
                            const SizedBox(height: 10),
                            _PaymentOptionTile(
                              title: 'Airtel Money',
                              subtitle: 'Pay with Airtel Money (072 / 073)',
                              accent: AppTheme.airtelRed,
                              selected: _paymentProvider == 'airtel_money',
                              onTap: () => setState(
                                  () => _paymentProvider = 'airtel_money'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Order Summary',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ...cart.items.map(
                              (item) => Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${item.quantity} × ${item.productName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      Formatters.currency(
                                          item.lineTotal, item.currency),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Divider(height: 22),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  Formatters.currency(
                                      cart.subtotal, cart.currency),
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primaryDark,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: orders.submitting || cart.items.isEmpty
                          ? null
                          : _submitOrder,
                      icon: orders.submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: Text(
                        orders.submitting
                            ? 'Submitting Order...'
                            : 'Submit Order & Make Payment',
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  const _PaymentOptionTile({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.border,
            width: selected ? 2 : 1,
          ),
          color: selected
              ? AppTheme.primary.withValues(alpha: 0.05)
              : AppTheme.surface,
        ),
        child: Row(
          children: [
            Container(
              width: 14,
              height: 38,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppTheme.primary : AppTheme.muted,
            ),
          ],
        ),
      ),
    );
  }
}

