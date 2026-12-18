import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_config.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/status_badge.dart';
import '../auth/login_screen.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final orderProv = context.watch<OrderProvider>();

    if (!auth.isAuthenticated) {
      return EmptyStateView(
        icon: Icons.receipt_long_outlined,
        title: 'Sign in to track orders',
        subtitle:
            'View your order history, supplier shipping progress, and payment status.',
        actionLabel: 'Sign In',
        onAction: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          );
        },
      );
    }

    if (orderProv.loading && orderProv.orders.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (orderProv.error != null && orderProv.orders.isEmpty) {
      return EmptyStateView(
        icon: Icons.error_outline,
        title: 'Could not load orders',
        subtitle: orderProv.error!,
        actionLabel: 'Retry',
        onAction: () => orderProv.loadOrders(auth.user?.id),
      );
    }

    if (orderProv.orders.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => orderProv.loadOrders(auth.user?.id),
        child: ListView(
          children: const [
            SizedBox(height: 120),
            EmptyStateView(
              icon: Icons.shopping_bag_outlined,
              title: 'No orders yet',
              subtitle: 'Your submitted orders and delivery statuses will appear here.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => orderProv.loadOrders(auth.user?.id),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orderProv.orders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = orderProv.orders[index];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => OrderDetailScreen(order: order),
                      ),
                    );
                  },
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
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            StatusBadge(status: order.overallStatus),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          Formatters.dateTime(order.createdAt),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.muted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${order.subOrders.length} supplier shipment(s)',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppTheme.muted,
                              ),
                            ),
                            Text(
                              Formatters.currency(
                                  order.totalAmount, order.currency),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.primaryDark,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'Payment: ',
                                  style: TextStyle(
                                      fontSize: 13, color: AppTheme.muted),
                                ),
                                StatusBadge(status: order.paymentStatus),
                              ],
                            ),
                            const Row(
                              children: [
                                Text(
                                  'View details',
                                  style: TextStyle(
                                    color: AppTheme.primaryDark,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(Icons.chevron_right,
                                    size: 18, color: AppTheme.primaryDark),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

