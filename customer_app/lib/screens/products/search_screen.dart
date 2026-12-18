import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_config.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/product_card.dart';
import '../auth/login_screen.dart';
import 'product_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  String? _categoryId;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      context.read<CatalogProvider>().search(value, categoryId: _categoryId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextField(
            controller: _searchCtrl,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _onQueryChanged,
            onSubmitted: (v) =>
                catalog.search(v, categoryId: _categoryId),
            decoration: InputDecoration(
              hintText: 'Search products by name or keyword...',
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        catalog.search('', categoryId: _categoryId);
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (catalog.categories.isNotEmpty)
            Container(
              color: AppTheme.surface,
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ChoiceChip(
                    label: const Text('All Categories'),
                    selected: _categoryId == null,
                    onSelected: (_) {
                      setState(() => _categoryId = null);
                      catalog.search(_searchCtrl.text, categoryId: null);
                    },
                  ),
                  const SizedBox(width: 8),
                  ...catalog.categories.map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c.name),
                        selected: _categoryId == c.id,
                        onSelected: (_) {
                          setState(() => _categoryId = c.id);
                          catalog.search(_searchCtrl.text, categoryId: c.id);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: catalog.searching
                ? const Center(child: CircularProgressIndicator())
                : _searchCtrl.text.trim().isEmpty && _categoryId == null
                    ? const EmptyStateView(
                        icon: Icons.manage_search,
                        title: 'Search the marketplace',
                        subtitle:
                            'Type a product name or pick a category filter above.',
                      )
                    : catalog.searchResults.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.search_off,
                            title: 'No matching products',
                            subtitle: 'Try a different keyword or category.',
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.all(16),
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 220,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.66,
                            ),
                            itemCount: catalog.searchResults.length,
                            itemBuilder: (context, index) {
                              final product = catalog.searchResults[index];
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
                                onAddToCart: () async {
                                  final auth = context.read<AuthProvider>();
                                  if (!auth.isAuthenticated) {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute(
                                          builder: (_) => const LoginScreen()),
                                    );
                                    return;
                                  }
                                  final cart = context.read<CartProvider>();
                                  final ok = await cart.addProduct(
                                    userId: auth.user!.id,
                                    product: product,
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? 'Added "${product.name}" to cart.'
                                            : (cart.error ?? 'Error adding item'),
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

