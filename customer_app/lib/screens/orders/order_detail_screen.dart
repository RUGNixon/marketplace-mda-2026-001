import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_config.dart';
import '../../core/utils/formatters.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/order_provider.dart';
import '../../services/order_service.dart';
import '../../widgets/airtel_collection_widget.dart';
import '../../widgets/momo_collection_widget.dart';
import '../../widgets/status_badge.dart';
import '../products/product_detail_screen.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.order});

  final OrderModel order;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  String _selectedProvider = 'mtn_momo';

  @override
  void initState() {
    super.initState();
    final p = widget.order.paymentProvider;
    if (p == 'airtel_money' || p == 'mtn_momo') {
      _selectedProvider = p!;
    }
  }

  Future<void> _handleMakePayment() async {
    final orderProvider = context.read<OrderProvider>();
    final notifProvider = context.read<NotificationProvider>();
    final uid = context.read<AuthProvider>().user?.id;

    void handlePaymentResolved(MomoPaymentResult res) {
      notifProvider.notifyTransactionStatus(
        orderId: widget.order.id,
        orderNumber: widget.order.orderNumber,
        status: res.status,
        amount: widget.order.totalAmount,
        currency: widget.order.currency,
        provider: _selectedProvider,
      );
    }

    final sandboxRes = _selectedProvider == 'mtn_momo'
        ? await MomoCollectionSandboxSheet.show(
            context,
            orderId: widget.order.id,
            orderNumber: widget.order.orderNumber,
            amount: widget.order.totalAmount,
            currency: widget.order.currency,
            initialPhone: widget.order.deliveryPhone,
            onStatusResolved: handlePaymentResolved,
          )
        : await AirtelCollectionSandboxSheet.show(
            context,
            orderId: widget.order.id,
            orderNumber: widget.order.orderNumber,
            amount: widget.order.totalAmount,
            currency: widget.order.currency,
            initialPhone: widget.order.deliveryPhone,
            onStatusResolved: handlePaymentResolved,
          );

    if (!mounted) return;
    if (sandboxRes != null &&
        (sandboxRes.isSuccessful || sandboxRes.isFailed)) {
      handlePaymentResolved(sandboxRes);
    }
    if (uid != null) {
      await Future.wait([
        orderProvider.loadOrders(uid),
        notifProvider.loadNotifications(uid),
      ]);
    }
    if (!mounted) return;
    if (sandboxRes != null && sandboxRes.message.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sandboxRes.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = context
            .watch<OrderProvider>()
            .orders
            .where((o) => o.id == widget.order.id)
            .firstOrNull ??
        widget.order;
    final canPay = order.paymentStatus != 'successful' &&
        order.overallStatus != 'cancelled';

    return Scaffold(
      appBar: AppBar(title: Text(order.orderNumber)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                order.orderNumber,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              StatusBadge(status: order.overallStatus),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Placed on ${Formatters.dateTime(order.createdAt)}',
                            style: const TextStyle(
                                color: AppTheme.muted, fontSize: 13),
                          ),
                          const Divider(height: 22),
                          _DetailRow(
                            label: 'Delivery address',
                            value: order.deliveryAddress,
                          ),
                          const SizedBox(height: 6),
                          _DetailRow(
                            label: 'Contact phone',
                            value: order.deliveryPhone,
                          ),
                          if (order.notes != null &&
                              order.notes!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            _DetailRow(label: 'Notes', value: order.notes!),
                          ],
                          const Divider(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Order Total',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                Formatters.currency(
                                    order.totalAmount, order.currency),
                                style: const TextStyle(
                                  fontSize: 18,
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
                  const SizedBox(height: 16),

                  // Payment card + Make Payment button
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Payment',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700),
                              ),
                              StatusBadge(status: order.paymentStatus),
                            ],
                          ),
                          if (order.payments.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Ref: ${order.payments.first.internalReference}',
                              style: const TextStyle(
                                  fontSize: 13, color: AppTheme.muted),
                            ),
                          ],
                          if (canPay) ...[
                            const SizedBox(height: 12),
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(
                                  value: 'mtn_momo',
                                  label: Text('MTN MoMo'),
                                ),
                                ButtonSegment(
                                  value: 'airtel_money',
                                  label: Text('Airtel Money'),
                                ),
                              ],
                              selected: {_selectedProvider},
                              onSelectionChanged: (sel) => setState(
                                  () => _selectedProvider = sel.first),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: _handleMakePayment,
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    _selectedProvider == 'mtn_momo'
                                        ? AppTheme.momoGold
                                        : AppTheme.airtelRed,
                                foregroundColor:
                                    _selectedProvider == 'mtn_momo'
                                        ? AppTheme.ink
                                        : Colors.white,
                              ),
                              icon: const Icon(Icons.payments_outlined),
                              label: Text(
                                _selectedProvider == 'mtn_momo'
                                    ? 'Make Payment • MTN MoMo'
                                    : 'Make Payment • Airtel Money',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'Supplier Shipments',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  ...order.subOrders.map(
                    (so) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          so.supplierName ?? 'Supplier',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                        Text(
                                          so.subOrderNumber,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge(status: so.status),
                                ],
                              ),
                              if (so.trackingNumber != null &&
                                  so.trackingNumber!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Tracking: ${so.trackingNumber}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.primaryDark,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              const Divider(height: 18),
                              ...so.items.map(
                                (item) => Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 5),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: SizedBox(
                                          width: 44,
                                          height: 44,
                                          child: item.productImageSnapshot !=
                                                  null
                                              ? CachedNetworkImage(
                                                  imageUrl:
                                                      item.productImageSnapshot!,
                                                  fit: BoxFit.cover,
                                                  memCacheWidth: 160,
                                                )
                                              : Container(
                                                  color:
                                                      const Color(0xFFF1F5F9),
                                                  child: const Icon(
                                                    Icons.inventory_2_outlined,
                                                    size: 18,
                                                    color: AppTheme.muted,
                                                  ),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.productNameSnapshot,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w600),
                                            ),
                                            Text(
                                              '${item.quantity} × ${Formatters.currency(item.unitPrice, order.currency)}',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color: AppTheme.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            Formatters.currency(
                                                item.lineTotal, order.currency),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700),
                                          ),
                                          if (item.productId != null &&
                                              so.status != 'cancelled' &&
                                              (order.paymentStatus ==
                                                      'successful' ||
                                                  so.status == 'delivered'))
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 0),
                                                minimumSize: const Size(0, 26),
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                              ),
                                              onPressed: () {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        ProductDetailScreen(
                                                      productId:
                                                          item.productId!,
                                                    ),
                                                  ),
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.star_rounded,
                                                size: 15,
                                                color: Color(0xFFF59E0B),
                                              ),
                                              label: const Text(
                                                'Rate',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const Divider(height: 18),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Shipment subtotal',
                                    style: TextStyle(color: AppTheme.muted),
                                  ),
                                  Text(
                                    Formatters.currency(
                                        so.subtotal, order.currency),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(color: AppTheme.muted, fontSize: 13.5),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
        ),
      ],
    );
  }
}

