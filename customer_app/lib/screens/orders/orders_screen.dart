import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../widgets/ambient_food_backdrop.dart';
import '../auth/login_screen.dart';
import '../auth/register_screen.dart';
import 'order_detail_screen.dart';
import 'widgets/orders_3d_widgets.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _filter = 'all'; // all | active | unpaid | delivered | cancelled

  bool _isActiveOrder(OrderModel o) {
    final s = o.overallStatus.toLowerCase();
    return s != 'delivered' && s != 'cancelled' && s != 'rejected';
  }

  bool _isUnpaidOrder(OrderModel o) {
    final s = o.overallStatus.toLowerCase();
    return o.paymentStatus.toLowerCase() != 'successful' &&
        s != 'cancelled' &&
        s != 'rejected';
  }

  bool _isDeliveredOrder(OrderModel o) =>
      o.overallStatus.toLowerCase() == 'delivered';

  bool _isCancelledOrder(OrderModel o) {
    final s = o.overallStatus.toLowerCase();
    return s == 'cancelled' || s == 'rejected';
  }

  List<OrderModel> _applyFilter(List<OrderModel> orders) {
    switch (_filter) {
      case 'active':
        return orders.where(_isActiveOrder).toList();
      case 'unpaid':
        return orders.where(_isUnpaidOrder).toList();
      case 'delivered':
        return orders.where(_isDeliveredOrder).toList();
      case 'cancelled':
        return orders.where(_isCancelledOrder).toList();
      default:
        return orders;
    }
  }

  Widget _buildGuestState(BuildContext context, OrdersPalette p) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Orders3DIllustration(
                mainIcon: Icons.receipt_long_rounded,
                leftBadgeIcon: Icons.local_shipping_outlined,
                rightBadgeIcon: Icons.verified_user_rounded,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: p.cardSurface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: p.border),
                  boxShadow: [
                    BoxShadow(
                      color: p.shadowColor,
                      blurRadius: 26,
                      offset: const Offset(0, 14),
                    ),
                    BoxShadow(
                      color: p.highlightEdge,
                      blurRadius: 0,
                      offset: const Offset(0, -1),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Sign in to track orders',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: p.ink,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign in or create an account to view your order history, supplier shipping progress, and payment status.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.8,
                        color: p.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),
                    OrdersTactileButton(
                      label: 'Sign In',
                      icon: Icons.login_rounded,
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RegisterScreen(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.ink,
                          backgroundColor: p.elevatedSurface,
                          side: BorderSide(color: p.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        icon: Icon(
                          Icons.person_add_alt_1_rounded,
                          size: 18,
                          color: p.primary,
                        ),
                        label: const Text(
                          'Create Account',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(
    OrdersPalette p,
    String message,
    VoidCallback onRetry,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Orders3DIllustration(
                mainIcon: Icons.cloud_off_rounded,
                leftBadgeIcon: Icons.receipt_long_rounded,
                rightBadgeIcon: Icons.refresh_rounded,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: p.cardSurface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: p.border),
                  boxShadow: [
                    BoxShadow(
                      color: p.shadowColor,
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Could not load orders',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.8,
                        color: p.muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    OrdersTactileButton(
                      label: 'Retry',
                      icon: Icons.refresh_rounded,
                      onPressed: onRetry,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyOrdersState(
    OrdersPalette p,
    Future<void> Function() onRefresh,
  ) {
    return RefreshIndicator(
      color: p.primary,
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - 40,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Orders3DIllustration(
                      mainIcon: Icons.shopping_bag_outlined,
                      leftBadgeIcon: Icons.auto_awesome_rounded,
                      rightBadgeIcon: Icons.local_shipping_outlined,
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: p.cardSurface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: p.border),
                        boxShadow: [
                          BoxShadow(
                            color: p.shadowColor,
                            blurRadius: 26,
                            offset: const Offset(0, 14),
                          ),
                          BoxShadow(
                            color: p.highlightEdge,
                            blurRadius: 0,
                            offset: const Offset(0, -1),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Text(
                            'No orders yet',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: p.ink,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Your submitted orders, live supplier shipment timelines, and Mobile Money receipts will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.8,
                              color: p.muted,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _OrdersFeaturePill(
                                icon: Icons.timeline_rounded,
                                label: 'Live Timelines',
                                palette: p,
                              ),
                              _OrdersFeaturePill(
                                icon: Icons.hub_outlined,
                                label: 'Multi-Supplier',
                                palette: p,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final orderProv = context.watch<OrderProvider>();
    final p = OrdersPalette.of(context);

    Widget content;

    if (!auth.isAuthenticated) {
      content = _buildGuestState(context, p);
    } else if (orderProv.loading && orderProv.orders.isEmpty) {
      content = Center(
        child: CircularProgressIndicator(color: p.primary),
      );
    } else if (orderProv.error != null && orderProv.orders.isEmpty) {
      content = _buildErrorState(
        p,
        orderProv.error!,
        () => orderProv.loadOrders(auth.user?.id),
      );
    } else if (orderProv.orders.isEmpty) {
      content = _buildEmptyOrdersState(
        p,
        () => orderProv.loadOrders(auth.user?.id),
      );
    } else {
      final all = orderProv.orders;
      final activeCount = all.where(_isActiveOrder).length;
      final unpaidCount = all.where(_isUnpaidOrder).length;
      final deliveredCount = all.where(_isDeliveredOrder).length;
      final cancelledCount = all.where(_isCancelledOrder).length;
      final filtered = _applyFilter(all);

      final filterOptions = [
        OrderFilterOption(id: 'all', label: 'All', count: all.length),
        OrderFilterOption(id: 'active', label: 'Active', count: activeCount),
        if (unpaidCount > 0 || _filter == 'unpaid')
          OrderFilterOption(id: 'unpaid', label: 'Unpaid', count: unpaidCount),
        OrderFilterOption(
          id: 'delivered',
          label: 'Delivered',
          count: deliveredCount,
        ),
        if (cancelledCount > 0 || _filter == 'cancelled')
          OrderFilterOption(
            id: 'cancelled',
            label: 'Cancelled',
            count: cancelledCount,
          ),
      ];

      content = RefreshIndicator(
        color: p.primary,
        onRefresh: () => orderProv.loadOrders(auth.user?.id),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
              children: [
                OrdersOverviewDashboard(
                  totalCount: all.length,
                  activeCount: activeCount,
                  deliveredCount: deliveredCount,
                ),
                const SizedBox(height: 14),
                OrdersFilterStrip(
                  options: filterOptions,
                  selectedId: _filter,
                  onSelected: (id) => setState(() => _filter = id),
                ),
                const SizedBox(height: 14),
                if (filtered.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: p.cardSurface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.filter_list_off_rounded,
                          size: 30,
                          color: p.muted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No matching orders',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: p.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'No orders currently match the selected filter.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: p.muted),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => setState(() => _filter = 'all'),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            foregroundColor: p.primary,
                          ),
                          child: const Text(
                            'Show All Orders',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (int i = 0; i < filtered.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    ArtisticOrderCard(
                      order: filtered[i],
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                OrderDetailScreen(order: filtered[i]),
                          ),
                        );
                      },
                    ),
                  ],
              ],
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.bgTop, p.bgBottom],
        ),
      ),
      child: !auth.isAuthenticated
          ? AmbientFoodBackdrop(child: content)
          : content,
    );
  }
}

class _OrdersFeaturePill extends StatelessWidget {
  const _OrdersFeaturePill({
    required this.icon,
    required this.label,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final OrdersPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: palette.elevatedSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: palette.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
