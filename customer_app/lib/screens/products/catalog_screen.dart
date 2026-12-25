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
import 'product_detail_screen.dart';
import 'search_screen.dart';

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key});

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

    return Column(
      children: [
        Container(
          color: AppTheme.surface,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SearchScreen(),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.canvas,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.search, size: 18, color: AppTheme.muted),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Search products...',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: AppTheme.muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    initialValue: catalog.sort,
                    tooltip: 'Sort products',
                    onSelected: catalog.setSort,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'newest', child: Text('Newest')),
                      PopupMenuItem(
                          value: 'rating_desc', child: Text('Top Rated')),
                      PopupMenuItem(
                          value: 'price_asc',
                          child: Text('Price: Low to High')),
                      PopupMenuItem(
                          value: 'price_desc',
                          child: Text('Price: High to Low')),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.sort, size: 18),
                          SizedBox(width: 4),
                          Text('Sort',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: catalog.selectedCategoryId == null,
                      onSelected: (_) => catalog.selectCategory(null),
                    ),
                    const SizedBox(width: 8),
                    ...catalog.categories.map(
                      (cat) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat.name),
                          selected: catalog.selectedCategoryId == cat.id,
                          onSelected: (_) => catalog.selectCategory(cat.id),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: catalog.loading
              ? const Center(child: CircularProgressIndicator())
              : catalog.error != null
                  ? EmptyStateView(
                      icon: Icons.error_outline,
                      title: 'Could not load products',
                      subtitle: catalog.error!,
                      actionLabel: 'Retry',
                      onAction: catalog.refreshCatalog,
                    )
                  : catalog.products.isEmpty
                      ? const EmptyStateView(
                          icon: Icons.search_off_outlined,
                          title: 'No products in this category',
                          subtitle:
                              'Try choosing another category or check back later.',
                        )
                      : RefreshIndicator(
                          onRefresh: catalog.refreshCatalog,
                          child: GridView.builder(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              16,
                              16,
                              16 + MediaQuery.paddingOf(context).bottom,
                            ),
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 220,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.66,
                            ),
                            itemCount: catalog.products.length,
                            itemBuilder: (context, index) {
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
                                onAddToCart: () =>
                                    _quickAddToCart(context, product),
                              );
                            },
                          ),
                        ),
        ),
      ],
    );
  }
}

