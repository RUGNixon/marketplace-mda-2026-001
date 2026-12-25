import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_config.dart';
import '../../core/utils/formatters.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/quantity_stepper.dart';
import '../../widgets/star_rating_widgets.dart';
import '../auth/login_screen.dart';
import '../suppliers/supplier_page.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.productId,
    this.initialProduct,
  });

  final String productId;
  final ProductModel? initialProduct;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  ProductModel? _product;
  List<ProductRatingModel> _ratings = const [];
  ProductRatingEligibility _eligibility = const ProductRatingEligibility(
    authenticated: false,
    canRate: false,
    hasVerifiedPurchase: false,
  );
  bool _loading = true;
  bool _loadingRatings = true;
  int _quantity = 1;
  int _imageIndex = 0;

  @override
  void initState() {
    super.initState();
    _product = widget.initialProduct;
    _loading = widget.initialProduct == null;
    _fetchFresh();
  }

  Future<void> _fetchFresh() async {
    final catalog = context.read<CatalogProvider>();
    try {
      final results = await Future.wait([
        catalog.getProductDetail(widget.productId),
        catalog.getProductRatings(widget.productId),
        catalog.getRatingEligibility(widget.productId),
      ]);
      if (!mounted) return;
      final fresh = results[0] as ProductModel?;
      setState(() {
        if (fresh != null) _product = fresh;
        _ratings = results[1] as List<ProductRatingModel>;
        _eligibility = results[2] as ProductRatingEligibility;
        _loading = false;
        _loadingRatings = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingRatings = false;
        });
      }
    }
  }

  Future<void> _handleSignInForRating() async {
    final loggedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (loggedIn == true && mounted) {
      await _fetchFresh();
    }
  }

  Future<void> _handleSubmitRating(int rating, String? reviewText) async {
    final catalog = context.read<CatalogProvider>();
    await catalog.submitProductRating(
      productId: widget.productId,
      rating: rating,
      reviewText: reviewText,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Your $rating-star rating has been saved.'),
      ),
    );
    await _fetchFresh();
  }

  Future<void> _addToCart() async {
    final product = _product;
    if (product == null) return;

    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      final loggedIn = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      if (loggedIn != true || !mounted) return;
      await _fetchFresh();
    }

    if (!mounted) return;
    final uid = context.read<AuthProvider>().user?.id;
    if (uid == null) return;

    final cart = context.read<CartProvider>();
    final ok = await cart.addProduct(
      userId: uid,
      product: product,
      quantity: _quantity,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Added $_quantity × "${product.name}" to your cart.'
              : (cart.error ?? 'Unable to add item.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    final cartBusy = context.watch<CartProvider>().updating;

    return Scaffold(
      appBar: AppBar(title: Text(product?.name ?? 'Product Details')),
      body: _loading && product == null
          ? const Center(child: CircularProgressIndicator())
          : product == null
              ? const Center(child: Text('Product unavailable.'))
              : RefreshIndicator(
                  onRefresh: _fetchFresh,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 820),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AspectRatio(
                              aspectRatio: 1.2,
                              child: Stack(
                                children: [
                                  if (product.images.isNotEmpty)
                                    PageView.builder(
                                      itemCount: product.images.length,
                                      onPageChanged: (i) =>
                                          setState(() => _imageIndex = i),
                                      itemBuilder: (_, idx) =>
                                          CachedNetworkImage(
                                        imageUrl: product.images[idx].imageUrl,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 960,
                                        placeholder: (_, _) => Container(
                                          color: AppTheme.cream,
                                          child: const Center(
                                            child: CircularProgressIndicator(),
                                          ),
                                        ),
                                        errorWidget: (_, _, _) => Container(
                                          color: AppTheme.cream,
                                          child: const Icon(
                                            Icons.broken_image_outlined,
                                            size: 48,
                                            color: AppTheme.muted,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      color: AppTheme.cream,
                                      child: const Center(
                                        child: Icon(
                                          Icons.inventory_2_outlined,
                                          size: 64,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    ),
                                  if (product.images.length > 1)
                                    Positioned(
                                      bottom: 12,
                                      left: 0,
                                      right: 0,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: List.generate(
                                          product.images.length,
                                          (idx) => Container(
                                            width: idx == _imageIndex ? 18 : 8,
                                            height: 8,
                                            margin: const EdgeInsets.symmetric(
                                                horizontal: 3),
                                            decoration: BoxDecoration(
                                              color: idx == _imageIndex
                                                  ? AppTheme.primary
                                                  : Colors.white70,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (product.categoryName != null)
                                        Chip(
                                          avatar: const Icon(
                                              Icons.category_outlined,
                                              size: 16),
                                          label: Text(product.categoryName!),
                                        ),
                                      ActionChip(
                                        avatar: const Icon(Icons.storefront,
                                            size: 16),
                                        label: Text(product.supplierName ??
                                            'Verified Supplier'),
                                        onPressed: product.supplierId.isEmpty
                                            ? null
                                            : () {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        SupplierPage(
                                                      supplierId:
                                                          product.supplierId,
                                                      initialSupplierName:
                                                          product.supplierName,
                                                    ),
                                                  ),
                                                );
                                              },
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    product.name,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  StarRatingDisplay(
                                    rating: product.ratingAvg,
                                    count: product.ratingCount,
                                    starSize: 18,
                                    showEmptyLabel: true,
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Text(
                                        Formatters.currency(
                                            product.price, product.currency),
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.primaryDark,
                                        ),
                                      ),
                                      Text(
                                        ' / ${product.unit}',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: product.inStock
                                              ? const Color(0xFFDCFCE7)
                                              : const Color(0xFFFEE2E2),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          product.inStock
                                              ? '${product.stockQuantity} in stock'
                                              : 'Out of stock',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: product.inStock
                                                ? const Color(0xFF166534)
                                                : const Color(0xFF991B1B),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 18),
                                  const Text(
                                    'Product Description',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    product.description?.isNotEmpty == true
                                        ? product.description!
                                        : 'No additional description provided by the supplier.',
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      color: Color(0xFF334155),
                                      height: 1.5,
                                    ),
                                  ),
                                  if (product.supplierAddress != null &&
                                      product.supplierAddress!.isNotEmpty) ...[
                                    const SizedBox(height: 18),
                                    Card(
                                      clipBehavior: Clip.antiAlias,
                                      child: ListTile(
                                        leading: const Icon(
                                            Icons.storefront_outlined),
                                        title: Text(
                                          product.supplierName ?? 'Supplier',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700),
                                        ),
                                        subtitle:
                                            Text(product.supplierAddress!),
                                        trailing: const Icon(
                                            Icons.chevron_right_rounded),
                                        onTap: product.supplierId.isEmpty
                                            ? null
                                            : () {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        SupplierPage(
                                                      supplierId:
                                                          product.supplierId,
                                                      initialSupplierName:
                                                          product.supplierName,
                                                    ),
                                                  ),
                                                );
                                              },
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 24),
                                  const Text(
                                    'Customer Ratings & Reviews',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  ProductRatingBreakdownCard(product: product),
                                  const SizedBox(height: 12),
                                  InteractiveStarRatingComposer(
                                    eligibility: _eligibility,
                                    onSubmit: _handleSubmitRating,
                                    onSignInRequested: _handleSignInForRating,
                                  ),
                                  const SizedBox(height: 14),
                                  if (_loadingRatings)
                                    const Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 12),
                                      child: Center(
                                          child: CircularProgressIndicator()),
                                    )
                                  else if (_ratings.isEmpty)
                                    const Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 8),
                                      child: Text(
                                        'No verified customer reviews yet.',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    )
                                  else
                                    ..._ratings.map(
                                      (rev) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 10),
                                        child: ProductReviewTile(review: rev),
                                      ),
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
      bottomNavigationBar: product == null
          ? null
          : SafeArea(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: const BoxDecoration(
                  color: AppTheme.surface,
                  border: Border(top: BorderSide(color: AppTheme.border)),
                ),
                child: Row(
                  children: [
                    QuantityStepper(
                      quantity: _quantity,
                      maxQuantity: product.stockQuantity > 0
                          ? product.stockQuantity
                          : 1,
                      disabled: !product.inStock,
                      onChanged: (q) => setState(() => _quantity = q),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            !product.inStock || cartBusy ? null : _addToCart,
                        icon: const Icon(Icons.add_shopping_cart),
                        label: Text(
                          product.inStock
                              ? 'Add to Cart • ${Formatters.currency(product.price * _quantity, product.currency)}'
                              : 'Out of Stock',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
