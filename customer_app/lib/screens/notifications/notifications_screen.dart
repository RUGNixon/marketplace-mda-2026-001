import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_config.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../products/product_detail_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final notifs = context.watch<NotificationProvider>();
    final catalog = context.watch<CatalogProvider>();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Notifications & Updates'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Account Alerts'),
              Tab(text: 'New Arrivals'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Tab 1: Personal order/account notifications
            !auth.isAuthenticated
                ? const EmptyStateView(
                    icon: Icons.notifications_none,
                    title: 'Sign in for order alerts',
                    subtitle:
                        'Order confirmations and shipping updates appear here once signed in.',
                  )
                : notifs.loading && notifs.notifications.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : notifs.notifications.isEmpty
                        ? RefreshIndicator(
                            onRefresh: () =>
                                notifs.loadNotifications(auth.user?.id),
                            child: ListView(
                              children: const [
                                SizedBox(height: 120),
                                EmptyStateView(
                                  icon: Icons.notifications_outlined,
                                  title: 'All caught up',
                                  subtitle:
                                      'No personal notifications yet. Check New Arrivals for fresh products!',
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () =>
                                notifs.loadNotifications(auth.user?.id),
                            child: ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: notifs.notifications.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final n = notifs.notifications[index];
                                return Card(
                                  color: n.isRead
                                      ? AppTheme.surface
                                      : AppTheme.primary.withValues(alpha: 0.06),
                                  child: ListTile(
                                    leading: Icon(
                                      n.isRead
                                          ? Icons.notifications_none
                                          : Icons.notifications_active,
                                      color: n.isRead
                                          ? AppTheme.muted
                                          : AppTheme.primaryDark,
                                    ),
                                    title: Text(
                                      n.title,
                                      style: TextStyle(
                                        fontWeight: n.isRead
                                            ? FontWeight.w600
                                            : FontWeight.w800,
                                      ),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const SizedBox(height: 4),
                                        Text(n.message),
                                        const SizedBox(height: 4),
                                        Text(
                                          Formatters.dateTime(n.createdAt),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppTheme.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    onTap: n.isRead
                                        ? null
                                        : () => notifs.markAsRead(n.id),
                                  ),
                                );
                              },
                            ),
                          ),

            // Tab 2: New product arrivals on the marketplace
            catalog.newArrivals.isEmpty
                ? const EmptyStateView(
                    icon: Icons.new_releases_outlined,
                    title: 'No new arrivals yet',
                    subtitle:
                        'New approved supplier products will be announced here.',
                  )
                : RefreshIndicator(
                    onRefresh: catalog.loadHome,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: catalog.newArrivals.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final product = catalog.newArrivals[index];
                        return Card(
                          child: ListTile(
                            leading: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.fiber_new_outlined,
                                color: AppTheme.primaryDark,
                              ),
                            ),
                            title: Text(
                              'New arrival: ${product.name}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${product.supplierName ?? 'Verified Supplier'} • ${Formatters.currency(product.price, product.currency)}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ProductDetailScreen(
                                    productId: product.id,
                                    initialProduct: product,
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

