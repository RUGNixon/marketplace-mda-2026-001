import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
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
import '../../widgets/auth_gate_view.dart';
import '../../widgets/momo_collection_widget.dart';
import '../products/product_detail_screen.dart';
import '../suppliers/supplier_page.dart';
import 'widgets/orders_3d_widgets.dart';

const _heroStart = Color(0xFF3B190B);
const _heroMiddle = Color(0xFF9A3412);
const _heroEnd = Color(0xFFF26B21);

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

  Future<void> _copyToClipboard(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard.')),
    );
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

  String _statusNarrative(String rawStatus) {
    switch (rawStatus.toLowerCase()) {
      case 'delivered':
        return 'All items have been delivered. Enjoy your purchase!';
      case 'shipped':
        return 'Your supplier shipments are on the way to your address.';
      case 'confirmed':
      case 'processing':
        return 'Confirmed — suppliers are preparing and packing your items.';
      case 'cancelled':
      case 'rejected':
        return 'This order is no longer active.';
      default:
        return 'Order received and queued for supplier confirmation.';
    }
  }

  IconData _heroStatusIcon(String rawStatus) {
    switch (rawStatus.toLowerCase()) {
      case 'delivered':
        return Icons.verified_rounded;
      case 'shipped':
        return Icons.local_shipping_rounded;
      case 'confirmed':
      case 'processing':
        return Icons.inventory_2_rounded;
      case 'cancelled':
      case 'rejected':
        return Icons.cancel_outlined;
      default:
        return Icons.receipt_long_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final p = OrdersPalette.of(context);

    if (!auth.isAuthenticated) {
      return Scaffold(
        backgroundColor: p.bgBottom,
        appBar: AppBar(title: const Text('Order Details')),
        body: const AuthGateView(
          icon: Icons.receipt_long_outlined,
          title: 'Sign in to view order details',
          subtitle:
              'Sign in or create an account to view your order status and payment details.',
        ),
      );
    }

    final order = context
            .watch<OrderProvider>()
            .orders
            .where((o) => o.id == widget.order.id)
            .firstOrNull ??
        widget.order;
    final canPay = order.paymentStatus != 'successful' &&
        order.overallStatus != 'cancelled';
    final totalUnits = order.subOrders.fold<int>(
      0,
      (sum, so) => sum + so.items.fold<int>(0, (s, i) => s + i.quantity),
    );
    final topPadding = MediaQuery.paddingOf(context).top;
    const expandedHeight = 224.0;

    return Scaffold(
      backgroundColor: p.bgBottom,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.bgTop, p.bgBottom],
          ),
        ),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. Collapsible 3D Geometric Order Hero Stage
            SliverAppBar(
              pinned: true,
              stretch: true,
              expandedHeight: expandedHeight,
              elevation: 0,
              scrolledUnderElevation: 2,
              backgroundColor: _heroStart,
              surfaceTintColor: Colors.transparent,
              leadingWidth: 62,
              leading: Padding(
                padding: const EdgeInsets.only(left: 14, top: 6, bottom: 6),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.30),
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(context).maybePop(),
                    child: const Center(
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ),
              flexibleSpace: LayoutBuilder(
                builder: (context, constraints) {
                  final minH = kToolbarHeight + topPadding;
                  final maxH = expandedHeight + topPadding;
                  final collapse = ((maxH - constraints.maxHeight) /
                          (maxH - minH).clamp(1.0, double.infinity))
                      .clamp(0.0, 1.0);
                  final expandedOpacity =
                      (1.0 - collapse * 1.45).clamp(0.0, 1.0);
                  final collapsedOpacity =
                      ((collapse - 0.55) / 0.45).clamp(0.0, 1.0);

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [_heroStart, _heroMiddle, _heroEnd],
                          ),
                        ),
                      ),
                      const CustomPaint(painter: _OrderHero3DPainter()),

                      // Rounded bottom lip blending into page canvas
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -1,
                        child: Container(
                          height: 24,
                          decoration: BoxDecoration(
                            color: p.bgTop,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(28),
                            ),
                          ),
                        ),
                      ),

                      // Expanded 3D hero content
                      if (expandedOpacity > 0.01)
                        Positioned(
                          left: 18,
                          right: 18,
                          bottom: 30,
                          child: Opacity(
                            opacity: expandedOpacity,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    // 3D floating glass medallion
                                    Container(
                                      width: 62,
                                      height: 62,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Colors.white.withValues(alpha: 0.26),
                                            Colors.white.withValues(alpha: 0.10),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.45),
                                          width: 1.4,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.28),
                                            blurRadius: 18,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        _heroStatusIcon(order.overallStatus),
                                        color: Colors.white,
                                        size: 30,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                order.orderNumber,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: -0.4,
                                                ),
                                              ),
                                              InkWell(
                                                onTap: () => _copyToClipboard(
                                                  order.orderNumber,
                                                  'Order number',
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white
                                                        .withValues(
                                                      alpha: 0.16,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      999,
                                                    ),
                                                    border: Border.all(
                                                      color: Colors.white
                                                          .withValues(
                                                        alpha: 0.28,
                                                      ),
                                                    ),
                                                  ),
                                                  child: const Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.copy_rounded,
                                                        size: 11,
                                                        color: Colors.white,
                                                      ),
                                                      SizedBox(width: 4),
                                                      Text(
                                                        'Copy',
                                                        style: TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Placed on ${Formatters.dateTime(order.createdAt)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.82),
                                              fontSize: 12.2,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                // Glassmorphic hero summary pill strip
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.24),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Order Total',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.78),
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 1),
                                            Text(
                                              Formatters.currency(
                                                order.totalAmount,
                                                order.currency,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 18.5,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: -0.3,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      OrderStatusPill(
                                        status: order.overallStatus,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Collapsed sticky title bar
                      if (collapsedOpacity > 0.01)
                        Positioned(
                          left: 68,
                          right: 16,
                          bottom: 12,
                          child: Opacity(
                            opacity: collapsedOpacity,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    order.orderNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OrderStatusPill(status: order.overallStatus),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),

            // 2. Main 3D Detail Cards Body
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // A. Live Fulfillment Timeline Card
                        _DetailSurface3D(
                          palette: p,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: p.primary.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      Icons.timeline_rounded,
                                      size: 18,
                                      color: p.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Fulfillment Status',
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w900,
                                            color: p.ink,
                                          ),
                                        ),
                                        Text(
                                          _statusNarrative(order.overallStatus),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: p.muted,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              OrderProgressTrack(
                                overallStatus: order.overallStatus,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // B. Fintech-style 3D Payment & Mobile Money Vault Card
                        _DetailSurface3D(
                          palette: p,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color:
                                          p.secondary.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      Icons.account_balance_wallet_outlined,
                                      size: 18,
                                      color: p.secondary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Payment',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        color: p.ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OrderStatusPill(status: order.paymentStatus),
                                ],
                              ),
                              if (order.payments.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.elevatedSurface,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(color: p.border),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.tag_rounded,
                                        size: 15,
                                        color: p.muted,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Ref: ${order.payments.first.internalReference}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.2,
                                            fontWeight: FontWeight.w700,
                                            color: p.ink,
                                          ),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => _copyToClipboard(
                                          order.payments.first.internalReference,
                                          'Payment reference',
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: Icon(
                                            Icons.copy_rounded,
                                            size: 15,
                                            color: p.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (!canPay &&
                                  order.paymentStatus == 'successful') ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.emeraldSoft,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: p.emerald.withValues(alpha: 0.30),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.verified_rounded,
                                        size: 18,
                                        color: p.emerald,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Mobile Money payment verified & settled.',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: p.emerald,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (canPay) ...[
                                const SizedBox(height: 14),
                                Text(
                                  'Choose Mobile Money network',
                                  style: TextStyle(
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w700,
                                    color: p.muted,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _ProviderTile3D(
                                        label: 'MTN MoMo',
                                        accent: AppTheme.momoGold,
                                        darkTextOnAccent: true,
                                        selected:
                                            _selectedProvider == 'mtn_momo',
                                        palette: p,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          setState(
                                            () =>
                                                _selectedProvider = 'mtn_momo',
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _ProviderTile3D(
                                        label: 'Airtel Money',
                                        accent: AppTheme.airtelRed,
                                        darkTextOnAccent: false,
                                        selected:
                                            _selectedProvider == 'airtel_money',
                                        palette: p,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          setState(
                                            () => _selectedProvider =
                                                'airtel_money',
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                _ProviderPayButton3D(
                                  isMomo: _selectedProvider == 'mtn_momo',
                                  label: _selectedProvider == 'mtn_momo'
                                      ? 'Make Payment • MTN MoMo'
                                      : 'Make Payment • Airtel Money',
                                  onPressed: _handleMakePayment,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // C. Delivery Destination & Contact Card
                        _DetailSurface3D(
                          palette: p,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: p.primary.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      Icons.place_outlined,
                                      size: 18,
                                      color: p.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Delivery Destination',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        color: p.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _DestinationCapsule(
                                icon: Icons.location_on_rounded,
                                label: 'Delivery address',
                                value: order.deliveryAddress,
                                palette: p,
                              ),
                              const SizedBox(height: 10),
                              _DestinationCapsule(
                                icon: Icons.phone_rounded,
                                label: 'Contact phone',
                                value: order.deliveryPhone,
                                palette: p,
                              ),
                              if (order.notes != null &&
                                  order.notes!.trim().isNotEmpty) ...[
                                const SizedBox(height: 10),
                                _DestinationCapsule(
                                  icon: Icons.sticky_note_2_outlined,
                                  label: 'Delivery notes',
                                  value: order.notes!.trim(),
                                  palette: p,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // D. Multi-Vendor Supplier Shipments Header
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Supplier Shipments',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: p.ink,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: p.cardSurface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: p.border),
                              ),
                              child: Text(
                                '${order.subOrders.length} ${order.subOrders.length == 1 ? 'package' : 'packages'}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // E. Supplier Shipment 3D Cards
                        ...order.subOrders.map(
                          (so) => Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _SupplierShipmentCard3D(
                              order: order,
                              subOrder: so,
                              palette: p,
                              onCopyTracking: (trk) =>
                                  _copyToClipboard(trk, 'Tracking number'),
                            ),
                          ),
                        ),

                        // F. Receipt Summary Card
                        _DetailSurface3D(
                          palette: p,
                          child: Column(
                            children: [
                              _ReceiptSummaryRow(
                                label: 'Supplier shipments',
                                value: '${order.subOrders.length}',
                                palette: p,
                              ),
                              const SizedBox(height: 8),
                              _ReceiptSummaryRow(
                                label: 'Total units ordered',
                                value: '$totalUnits',
                                palette: p,
                              ),
                              const SizedBox(height: 10),
                              Divider(height: 1, color: p.border),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Grand Total',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        color: p.ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      Formatters.currency(
                                        order.totalAmount,
                                        order.currency,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 19.5,
                                        fontWeight: FontWeight.w900,
                                        color: p.primary,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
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
    );
  }
}

class _OrderHero3DPainter extends CustomPainter {
  const _OrderHero3DPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final orb1 = Offset(size.width * 0.86, size.height * 0.22);
    canvas.drawCircle(
      orb1,
      125,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDBA74).withValues(alpha: 0.34),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: orb1, radius: 125)),
    );

    final orb2 = Offset(size.width * 0.16, size.height * 0.84);
    canvas.drawCircle(
      orb2,
      110,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDE68A).withValues(alpha: 0.24),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: orb2, radius: 110)),
    );

    canvas.save();
    canvas.translate(size.width * 0.82, size.height * 0.50);
    canvas.rotate(-0.26);
    final rrect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-56, -40, 130, 88),
      const Radius.circular(22),
    );
    canvas.drawRRect(
      rrect,
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    canvas.restore();

    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.07);
    for (double x = 20; x < size.width; x += 28) {
      for (double y = 20; y < size.height; y += 28) {
        final d =
            (Offset(x, y) - Offset(size.width * 0.84, size.height * 0.24))
                .distance;
        canvas.drawCircle(Offset(x, y), math.max(0.7, 1.7 - d / 260), dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DetailSurface3D extends StatelessWidget {
  const _DetailSurface3D({
    required this.palette,
    required this.child,
  });

  final OrdersPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: palette.highlightEdge,
            blurRadius: 0,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ProviderTile3D extends StatelessWidget {
  const _ProviderTile3D({
    required this.label,
    required this.accent,
    required this.darkTextOnAccent,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final Color accent;
  final bool darkTextOnAccent;
  final bool selected;
  final OrdersPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: palette.isDark ? 0.20 : 0.14)
                : palette.elevatedSurface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? accent : palette.border,
              width: selected ? 1.8 : 1.0,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: palette.ink,
                  ),
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_circle_rounded,
                  size: 16,
                  color: darkTextOnAccent && !palette.isDark
                      ? const Color(0xFFB45309)
                      : accent,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderPayButton3D extends StatefulWidget {
  const _ProviderPayButton3D({
    required this.isMomo,
    required this.label,
    required this.onPressed,
  });

  final bool isMomo;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_ProviderPayButton3D> createState() => _ProviderPayButton3DState();
}

class _ProviderPayButton3DState extends State<_ProviderPayButton3D> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.isMomo ? AppTheme.momoGold : AppTheme.airtelRed;
    final lipColor =
        widget.isMomo ? const Color(0xFFB45309) : const Color(0xFF9F1239);
    final fg = widget.isMomo ? AppTheme.ink : Colors.white;
    final lip = _pressed ? 1.0 : 5.0;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onPressed();
      },
      child: Semantics(
        button: true,
        label: widget.label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          height: 54,
          transform: Matrix4.translationValues(0, _pressed ? 4 : 0, 0),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
            ),
            boxShadow: [
              BoxShadow(
                color: lipColor.withValues(alpha: 0.65),
                blurRadius: 0,
                offset: Offset(0, lip),
              ),
              if (!_pressed)
                BoxShadow(
                  color: bg.withValues(alpha: 0.34),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.payments_outlined, color: fg, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DestinationCapsule extends StatelessWidget {
  const _DestinationCapsule({
    required this.icon,
    required this.label,
    required this.value,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final String value;
  final OrdersPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.elevatedSurface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: palette.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color: palette.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SupplierShipmentCard3D extends StatelessWidget {
  const _SupplierShipmentCard3D({
    required this.order,
    required this.subOrder,
    required this.palette,
    required this.onCopyTracking,
  });

  final OrderModel order;
  final SubOrderModel subOrder;
  final OrdersPalette palette;
  final ValueChanged<String> onCopyTracking;

  @override
  Widget build(BuildContext context) {
    final canOpenStore = subOrder.supplierId.trim().isNotEmpty;

    return _DetailSurface3D(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Clickable supplier header pill (48dp touch height)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: !canOpenStore
                  ? null
                  : () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SupplierPage(
                            supplierId: subOrder.supplierId,
                            initialSupplierName: subOrder.supplierName,
                          ),
                        ),
                      );
                    },
              borderRadius: BorderRadius.circular(14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: palette.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.storefront_rounded,
                        size: 19,
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  subOrder.supplierName ?? 'Verified Supplier',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                    color: canOpenStore
                                        ? palette.primary
                                        : palette.ink,
                                  ),
                                ),
                              ),
                              if (canOpenStore)
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: palette.primary,
                                ),
                            ],
                          ),
                          Text(
                            subOrder.subOrderNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OrderStatusPill(status: subOrder.status),
                  ],
                ),
              ),
            ),
          ),

          if (subOrder.trackingNumber != null &&
              subOrder.trackingNumber!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: palette.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: palette.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.local_shipping_outlined,
                    size: 15,
                    color: palette.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tracking: ${subOrder.trackingNumber!.trim()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: palette.primary,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () =>
                        onCopyTracking(subOrder.trackingNumber!.trim()),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.copy_rounded,
                        size: 14,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 10),

          // Shipment items
          for (int idx = 0; idx < subOrder.items.length; idx++) ...[
            if (idx > 0) const SizedBox(height: 10),
            _ShipmentItemTile(
              item: subOrder.items[idx],
              currency: order.currency,
              canRate: subOrder.items[idx].productId != null &&
                  subOrder.status != 'cancelled' &&
                  (order.paymentStatus == 'successful' ||
                      subOrder.status == 'delivered'),
              palette: palette,
            ),
          ],

          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.elevatedSurface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Shipment subtotal',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 12.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    Formatters.currency(subOrder.subtotal, order.currency),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: palette.ink,
                      fontSize: 14.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShipmentItemTile extends StatelessWidget {
  const _ShipmentItemTile({
    required this.item,
    required this.currency,
    required this.canRate,
    required this.palette,
  });

  final OrderItemModel item;
  final String currency;
  final bool canRate;
  final OrdersPalette palette;

  void _openProduct(BuildContext context) {
    if (item.productId == null || item.productId!.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(productId: item.productId!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = item.productImageSnapshot != null &&
        item.productImageSnapshot!.trim().isNotEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () => _openProduct(context),
          child: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: palette.elevatedSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: hasImage
                  ? CachedNetworkImage(
                      imageUrl: item.productImageSnapshot!,
                      fit: BoxFit.cover,
                      memCacheWidth: 180,
                      placeholder: (_, _) => _fallback(),
                      errorWidget: (_, _, _) => _fallback(),
                    )
                  : _fallback(),
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openProduct(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productNameSnapshot,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: palette.ink,
                    fontSize: 13.8,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.quantity} × ${Formatters.currency(item.unitPrice, currency)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              Formatters.currency(item.lineTotal, currency),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: palette.ink,
                fontSize: 13.5,
              ),
            ),
            if (canRate) ...[
              const SizedBox(height: 4),
              InkWell(
                onTap: () => _openProduct(context),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.amberSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: palette.amber.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: 13,
                        color: palette.amber,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'Rate',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: palette.amber,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _fallback() {
    return Container(
      color: palette.grooveSurface,
      child: Icon(
        Icons.inventory_2_outlined,
        size: 20,
        color: palette.primary,
      ),
    );
  }
}

class _ReceiptSummaryRow extends StatelessWidget {
  const _ReceiptSummaryRow({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final OrdersPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: palette.ink,
          ),
        ),
      ],
    );
  }
}
