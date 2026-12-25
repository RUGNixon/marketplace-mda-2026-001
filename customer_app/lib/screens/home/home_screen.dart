import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_config.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/product_card.dart';
import '../auth/login_screen.dart';
import '../products/product_detail_screen.dart';
import '../products/search_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onBrowseCategory,
    required this.onOpenBrowseAll,
  });

  final ValueChanged<String?> onBrowseCategory;
  final VoidCallback onOpenBrowseAll;

  Future<void> _quickAddToCart(
    BuildContext context,
    ProductModel product,
  ) async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      return;
    }

    final cart = context.read<CartProvider>();
    final ok = await cart.addProduct(userId: auth.user!.id, product: product);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Added "${product.name}" to your cart.'
              : (cart.error ?? 'Could not add item.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();

    if (catalog.loading && catalog.products.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (catalog.error != null && catalog.products.isEmpty) {
      return EmptyStateView(
        icon: Icons.cloud_off_outlined,
        title: 'Unable to load marketplace',
        subtitle: catalog.error!,
        actionLabel: 'Retry',
        onAction: catalog.loadHome,
      );
    }

    return RefreshIndicator(
      onRefresh: catalog.loadHome,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            sliver: SliverList.list(
              children: [
                // Search entry bar
                InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SearchScreen()),
                    );
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 13),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.search, color: AppTheme.muted),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Search products, brands, or suppliers...',
                            style: TextStyle(color: AppTheme.muted, fontSize: 14.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Hero banner
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF3B190B), Color(0xFF9A3412), Color(0xFFF26B21)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primary.withValues(alpha: 0.22),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'MULTI-VENDOR MARKETPLACE',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Shop Verified Suppliers in One Cart',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Fresh arrivals, transparent prices in RWF, and Mobile Money checkout.',
                              style: TextStyle(
                                color: Color(0xFFFFEFE5),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: onOpenBrowseAll,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.primary,
                                foregroundColor: Colors.white,
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.45),
                                ),
                                minimumSize: const Size(0, 42),
                              ),
                              child: const Text('Explore Catalog'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Categories strip
                if (catalog.categories.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Categories',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      TextButton(
                        onPressed: onOpenBrowseAll,
                        child: const Text('See all'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: catalog.categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = catalog.categories[index];
                        return ActionChip(
                          avatar: const Icon(Icons.category_outlined, size: 16),
                          label: Text(cat.name),
                          onPressed: () => onBrowseCategory(cat.id),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // New Arrivals horizontal shelf
                if (catalog.newArrivals.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'New Arrivals',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      TextButton(
                        onPressed: onOpenBrowseAll,
                        child: const Text('Browse'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 265,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: catalog.newArrivals.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final product = catalog.newArrivals[index];
                        return SizedBox(
                          width: 172,
                          child: ProductCard(
                            product: product,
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
                            onAddToCart: () =>
                                _quickAddToCart(context, product),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 22),
                ],

                const Text(
                  'Featured Products',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
          if (catalog.products.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyStateView(
                icon: Icons.storefront_outlined,
                title: 'No products available yet',
                subtitle:
                    'Approved supplier products will appear here as soon as they are published.',
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.66,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final product = catalog.products[index];
                    return ProductCard(
                      product: product,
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
                      onAddToCart: () => _quickAddToCart(context, product),
                    );
                  },
                  childCount: catalog.products.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

