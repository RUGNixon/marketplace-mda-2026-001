import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_config.dart';
import '../../core/utils/formatters.dart';
import '../../models/product_model.dart';
import '../../models/supplier_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/product_card.dart';
import '../../widgets/star_rating_widgets.dart';
import '../auth/login_screen.dart';
import '../products/product_detail_screen.dart';

const _pageCanvas = AppTheme.canvas;
const _heroDeep = Color(0xFF3B190B);
const _heroMid = Color(0xFF9A3412);
const _heroBright = AppTheme.primary;
const _heroAccent = Color(0xFFFDE68A);
const _amberStart = Color(0xFFF59E0B);
const _amberEnd = Color(0xFFFBBF24);

class SupplierPage extends StatefulWidget {
  const SupplierPage({
    super.key,
    required this.supplierId,
    this.initialSupplierName,
    this.initialData,
  });

  final String supplierId;
  final String? initialSupplierName;
  final SupplierStorefrontData? initialData;

  @override
  State<SupplierPage> createState() => _SupplierPageState();
}

class _SupplierPageState extends State<SupplierPage>
    with SingleTickerProviderStateMixin {
  SupplierStorefrontData? _store;
  bool _loading = true;
  String? _error;

  String? _selectedCategoryId; // null => All
  String _sort = 'newest'; // newest | rating_desc | price_asc | price_desc

  late final AnimationController _entranceController;
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _slideUp;

  static const _sortLabels = {
    'newest': 'Newest',
    'rating_desc': 'Top Rated',
    'price_asc': 'Price: Low to High',
    'price_desc': 'Price: High to Low',
  };

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _fadeIn = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(_fadeIn);

    _store = widget.initialData;
    _loading = widget.initialData == null;
    if (widget.initialData == null) {
      _loadStorefront();
    } else {
      _entranceController.forward();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _loadStorefront() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context
          .read<CatalogProvider>()
          .getSupplierStorefront(widget.supplierId);
      if (!mounted) return;
      setState(() {
        _store = data;
        _loading = false;
      });
      _entranceController.forward(from: 0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = Formatters.extractError(e);
        _loading = false;
      });
    }
  }

  Future<void> _quickAddToCart(ProductModel product) async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      return;
    }

    final cart = context.read<CartProvider>();
    final ok = await cart.addProduct(userId: auth.user!.id, product: product);
    if (!mounted) return;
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

  void _openProduct(ProductModel product) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          productId: product.id,
          initialProduct: product,
        ),
      ),
    );
  }

  void _openLogoPreview(SupplierModel supplier) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.78),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 320, maxHeight: 320),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.9),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _heroBright.withValues(alpha: 0.25),
                    blurRadius: 36,
                    offset: const Offset(0, 14),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: AspectRatio(
                aspectRatio: 1,
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 3,
                  child: (supplier.logoUrl != null &&
                          supplier.logoUrl!.isNotEmpty)
                      ? CachedNetworkImage(
                          imageUrl: supplier.logoUrl!,
                          fit: BoxFit.contain,
                          errorWidget: (_, _, _) => const _CleanLogoFallback(
                            iconSize: 80,
                          ),
                        )
                      : const _CleanLogoFallback(iconSize: 80),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              supplier.businessName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            IconButton.filledTonal(
              onPressed: () => Navigator.of(ctx).pop(),
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.close_rounded),
              tooltip: 'Close logo preview',
            ),
          ],
        ),
      ),
    );
  }

  List<({String id, String name})> _extractCategories(
    List<ProductModel> products,
  ) {
    final map = <String, String>{};
    for (final p in products) {
      if (p.categoryId != null &&
          p.categoryId!.isNotEmpty &&
          p.categoryName != null &&
          p.categoryName!.isNotEmpty) {
        map[p.categoryId!] = p.categoryName!;
      }
    }
    final entries = map.entries
        .map((e) => (id: e.key, name: e.value))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return entries;
  }

  List<ProductModel> _mostRatedProducts(List<ProductModel> products) {
    final rated = products.where((p) => p.ratingCount > 0).toList()
      ..sort((a, b) {
        final cmp = b.ratingAvg.compareTo(a.ratingAvg);
        if (cmp != 0) return cmp;
        return b.ratingCount.compareTo(a.ratingCount);
      });
    return rated.take(10).toList();
  }

  List<ProductModel> _filteredAndSortedProducts(List<ProductModel> products) {
    final list = _selectedCategoryId == null
        ? List<ProductModel>.from(products)
        : products.where((p) => p.categoryId == _selectedCategoryId).toList();

    switch (_sort) {
      case 'rating_desc':
        list.sort((a, b) {
          final cmp = b.ratingAvg.compareTo(a.ratingAvg);
          if (cmp != 0) return cmp;
          return b.ratingCount.compareTo(a.ratingCount);
        });
        break;
      case 'price_asc':
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'price_desc':
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      default:
        list.sort((a, b) {
          final ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bd.compareTo(ad);
        });
    }
    return list;
  }

  String _formatMemberSince(DateTime? dt) {
    if (dt == null) return '';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = dt.toLocal();
    return 'Since ${months[local.month - 1]} ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    final title = store?.supplier.businessName ??
        widget.initialSupplierName ??
        'Supplier Store';

    if (_loading && store == null) {
      return Scaffold(
        backgroundColor: _pageCanvas,
        appBar: AppBar(title: Text(title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null && store == null) {
      return Scaffold(
        backgroundColor: _pageCanvas,
        appBar: AppBar(title: Text(title)),
        body: EmptyStateView(
          icon: Icons.storefront_outlined,
          title: 'Could not load store',
          subtitle: _error!,
          actionLabel: 'Retry',
          onAction: _loadStorefront,
        ),
      );
    }

    if (store == null) {
      return Scaffold(
        backgroundColor: _pageCanvas,
        appBar: AppBar(title: Text(title)),
        body: const EmptyStateView(
          icon: Icons.store_mall_directory_outlined,
          title: 'Supplier unavailable',
          subtitle:
              'This supplier store is currently unavailable or not approved.',
        ),
      );
    }

    return Scaffold(
      backgroundColor: _pageCanvas,
      body: _buildStoreBody(store),
    );
  }

  Widget _buildStoreBody(SupplierStorefrontData store) {
    final supplier = store.supplier;
    final products = store.products;
    final ratingSummary = store.ratingSummary;
    final categories = _extractCategories(products);
    final mostRated = _mostRatedProducts(products);
    final filtered = _filteredAndSortedProducts(products);
    final memberSince = _formatMemberSince(supplier.createdAt);

    final screenWidth = MediaQuery.sizeOf(context).width;
    final crossAxisCount = screenWidth >= 900
        ? 4
        : screenWidth >= 600
            ? 3
            : 2;
    final topPadding = MediaQuery.paddingOf(context).top;
    const expandedHeight = 204.0;
    final filterBarHeight = categories.isNotEmpty ? 114.0 : 62.0;

    return RefreshIndicator(
      color: AppTheme.primaryDark,
      onRefresh: _loadStorefront,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // 1. Collapsible 3D Gradient Hero Banner with Clean Logo Pedestal
          SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: expandedHeight,
            elevation: 0,
            scrolledUnderElevation: 2,
            backgroundColor: _heroDeep,
            surfaceTintColor: Colors.transparent,
            leadingWidth: 60,
            leading: Padding(
              padding: const EdgeInsets.only(left: 12, top: 8, bottom: 8),
              child: Material(
                color: Colors.white.withValues(alpha: 0.16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.28),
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
                final minHeight = kToolbarHeight + topPadding;
                final maxHeight = expandedHeight + topPadding;
                final collapseRatio = ((maxHeight - constraints.maxHeight) /
                        (maxHeight - minHeight).clamp(1.0, double.infinity))
                    .clamp(0.0, 1.0);
                final heroOpacity = (1.0 - collapseRatio * 1.45).clamp(0.0, 1.0);
                final collapsedTitleOpacity =
                    ((collapseRatio - 0.55) / 0.45).clamp(0.0, 1.0);

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // 3D layered geometric teal gradient backdrop
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_heroDeep, _heroMid, _heroBright],
                        ),
                      ),
                    ),
                    const CustomPaint(
                      painter: _Hero3DBackdropPainter(),
                    ),

                    // Rounded bottom lip blending cleanly into the 3D canvas
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -1,
                      child: Container(
                        height: 24,
                        decoration: const BoxDecoration(
                          color: _pageCanvas,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                        ),
                      ),
                    ),

                    // Expanded 3D logo pedestal + subtle headline
                    if (heroOpacity > 0.01)
                      Positioned(
                        left: 20,
                        right: 20,
                        bottom: 30,
                        child: Opacity(
                          opacity: heroOpacity,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _HeroLogoPedestal(
                                logoUrl: supplier.logoUrl,
                                onTap: () => _openLogoPreview(supplier),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.16),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.30),
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.verified_rounded,
                                              size: 13,
                                              color: _heroAccent,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Verified Supplier',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                                letterSpacing: 0.2,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        supplier.businessName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                          height: 1.12,
                                          letterSpacing: -0.4,
                                          shadows: [
                                            Shadow(
                                              color: Color(0x44000000),
                                              blurRadius: 12,
                                              offset: Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Collapsed app bar title + mini crisp logo
                    if (collapsedTitleOpacity > 0.01)
                      Positioned(
                        left: 68,
                        right: 16,
                        bottom: 10,
                        child: Opacity(
                          opacity: collapsedTitleOpacity,
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.22),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: (supplier.logoUrl != null &&
                                        supplier.logoUrl!.isNotEmpty)
                                    ? CachedNetworkImage(
                                        imageUrl: supplier.logoUrl!,
                                        fit: BoxFit.contain,
                                        memCacheWidth: 96,
                                        errorWidget: (_, _, _) =>
                                            const _CleanLogoFallback(
                                          iconSize: 18,
                                        ),
                                      )
                                    : const _CleanLogoFallback(iconSize: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  supplier.businessName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),

          // 2. Elevated 3D Store Identity Card + Rating Breakdown Card
          SliverToBoxAdapter(
            child: FadeTransition(
              opacity: _fadeIn,
              child: SlideTransition(
                position: _slideUp,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                  child: Column(
                    children: [
                      _SupplierIdentityCard(
                        supplier: supplier,
                        productCount: products.length,
                        ratingSummary: ratingSummary,
                        memberSinceLabel: memberSince,
                      ),
                      const SizedBox(height: 14),
                      _RatingBreakdownCard(
                        ratingSummary: ratingSummary,
                        productCount: products.length,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Most Rated Products — Horizontal 3D Carousel
          if (mostRated.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_amberEnd, _amberStart],
                        ),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: [
                          BoxShadow(
                            color: _amberStart.withValues(alpha: 0.36),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.star_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Most Rated Products',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.ink,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppTheme.border),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0F172A)
                                .withValues(alpha: 0.05),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        '${mostRated.length} top',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 274,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  itemCount: mostRated.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (_, idx) {
                    final product = mostRated[idx];
                    return SizedBox(
                      width: 176,
                      child: _RankedProductFrame(
                        rank: idx + 1,
                        child: ProductCard(
                          product: product,
                          enableSupplierLink: false,
                          onTap: () => _openProduct(product),
                          onAddToCart: () => _quickAddToCart(product),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],

          // 4. Sticky Frosted Sort & Category Filter Bar
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyFilterHeaderDelegate(
              height: filterBarHeight,
              productCount: filtered.length,
              sortLabel: _sortLabels[_sort] ?? 'Sort',
              selectedSort: _sort,
              onSortSelected: (val) => setState(() => _sort = val),
              categories: categories,
              selectedCategoryId: _selectedCategoryId,
              onCategorySelected: (id) =>
                  setState(() => _selectedCategoryId = id),
            ),
          ),

          // 5. All Products Vertical 3D Grid
          if (filtered.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyStateView(
                icon: Icons.inventory_2_outlined,
                title: 'No products found',
                subtitle:
                    'No approved products match the selected category right now.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final product = filtered[index];
                    return _DepthCardFrame(
                      child: ProductCard(
                        product: product,
                        enableSupplierLink: false,
                        onTap: () => _openProduct(product),
                        onAddToCart: () => _quickAddToCart(product),
                      ),
                    );
                  },
                  childCount: filtered.length,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.68,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Pure-vector layered 3D geometric backdrop for the collapsible hero banner.
class _Hero3DBackdropPainter extends CustomPainter {
  const _Hero3DBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Soft glowing orb (top right)
    final orb1Center = Offset(size.width * 0.88, size.height * 0.22);
    final orb1Paint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFDBA74).withValues(alpha: 0.36),
          const Color(0xFFF26B21).withValues(alpha: 0.10),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: orb1Center, radius: 130));
    canvas.drawCircle(orb1Center, 130, orb1Paint);

    // Subtle warm honey glow (bottom left)
    final orb2Center = Offset(size.width * 0.14, size.height * 0.88);
    final orb2Paint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFDE68A).withValues(alpha: 0.22),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: orb2Center, radius: 110));
    canvas.drawCircle(orb2Center, 110, orb2Paint);

    // Subtle tilted translucent glass cards for 3D depth
    canvas.save();
    canvas.translate(size.width * 0.78, size.height * 0.56);
    canvas.rotate(-0.24);
    final glassRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-64, -46, 148, 100),
      const Radius.circular(24),
    );
    canvas.drawRRect(
      glassRect,
      Paint()..color = Colors.white.withValues(alpha: 0.07),
    );
    canvas.drawRRect(
      glassRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.restore();

    // Second angled glass shard
    canvas.save();
    canvas.translate(size.width * 0.60, size.height * 0.16);
    canvas.rotate(0.32);
    final shard = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-36, -24, 72, 48),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      shard,
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    canvas.drawRRect(
      shard,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.restore();

    // Subtle dotted perspective grid accent
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.08);
    for (double x = 18; x < size.width; x += 28) {
      for (double y = 18; y < size.height; y += 28) {
        final dist = (Offset(x, y) - Offset(size.width * 0.82, size.height * 0.25))
            .distance;
        final radius = math.max(0.7, 1.8 - dist / 260);
        canvas.drawCircle(Offset(x, y), radius, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Prominent, ultra-clean white 3D pedestal that displays the supplier logo
/// completely uncropped using BoxFit.contain, with a subtle tilted backing plate.
class _HeroLogoPedestal extends StatelessWidget {
  const _HeroLogoPedestal({
    required this.logoUrl,
    required this.onTap,
  });

  final String? logoUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasLogo = logoUrl != null && logoUrl!.trim().isNotEmpty;

    return Tooltip(
      message: 'Tap to inspect store logo',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 102,
          height: 102,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Subtle 3D tilted glass backing card
              Positioned.fill(
                child: Transform.rotate(
                  angle: -0.09,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
              // Clean foreground white pedestal holding the full logo
              Positioned.fill(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppTheme.surface,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF3B190B).withValues(alpha: 0.36),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                      BoxShadow(
                        color: _heroAccent.withValues(alpha: 0.24),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: hasLogo
                      ? CachedNetworkImage(
                          imageUrl: logoUrl!,
                          fit: BoxFit.contain,
                          memCacheWidth: 320,
                          placeholder: (_, _) => const _CleanLogoFallback(
                            iconSize: 36,
                          ),
                          errorWidget: (_, _, _) => const _CleanLogoFallback(
                            iconSize: 36,
                          ),
                        )
                      : const _CleanLogoFallback(iconSize: 40),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CleanLogoFallback extends StatelessWidget {
  const _CleanLogoFallback({this.iconSize = 34});

  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.primary.withValues(alpha: 0.14),
            AppTheme.primaryDark.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Icon(
          Icons.storefront_rounded,
          color: AppTheme.primaryDark,
          size: iconSize,
        ),
      ),
    );
  }
}

/// Tactile 3D store identity card with stacked shadow depth, stat tiles,
/// description, and contact capsules.
class _SupplierIdentityCard extends StatelessWidget {
  const _SupplierIdentityCard({
    required this.supplier,
    required this.productCount,
    required this.ratingSummary,
    required this.memberSinceLabel,
  });

  final SupplierModel supplier;
  final int productCount;
  final SupplierRatingSummary ratingSummary;
  final String memberSinceLabel;

  @override
  Widget build(BuildContext context) {
    final totalRatings = ratingSummary.totalRatings;
    final avg = ratingSummary.average.clamp(0.0, 5.0);
    final hasDescription = supplier.businessDescription != null &&
        supplier.businessDescription!.trim().isNotEmpty;
    final hasAddress = supplier.businessAddress != null &&
        supplier.businessAddress!.trim().isNotEmpty;
    final hasPhone = supplier.businessPhone != null &&
        supplier.businessPhone!.trim().isNotEmpty;
    final hasEmail = supplier.businessEmail != null &&
        supplier.businessEmail!.trim().isNotEmpty;
    final hasContacts = hasAddress || hasPhone || hasEmail;

    return _ThreeDSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: section label & member since tag
          Row(
            children: [
              const Icon(
                Icons.store_mall_directory_rounded,
                size: 17,
                color: AppTheme.primaryDark,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'Store Overview',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              if (memberSinceLabel.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.cream,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 11.5,
                        color: AppTheme.muted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        memberSinceLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          if (hasDescription) ...[
            const SizedBox(height: 10),
            Text(
              supplier.businessDescription!.trim(),
              style: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF334155),
                height: 1.48,
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Three tactile 3D stat tiles
          Row(
            children: [
              Expanded(
                child: _MetricTile3D(
                  icon: Icons.star_rounded,
                  label: 'Rating',
                  value: totalRatings > 0 ? avg.toStringAsFixed(1) : 'New',
                  accent: _amberStart,
                  tintBg: const Color(0xFFFFFBEB),
                  tintBorder: const Color(0xFFFDE68A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile3D(
                  icon: Icons.reviews_rounded,
                  label: 'Reviews',
                  value: '$totalRatings',
                  accent: AppTheme.primary,
                  tintBg: AppTheme.peachTint,
                  tintBorder: const Color(0xFFFED7AA),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile3D(
                  icon: Icons.inventory_2_rounded,
                  label: 'Products',
                  value: '$productCount',
                  accent: AppTheme.herbGreen,
                  tintBg: const Color(0xFFEAF7EC),
                  tintBorder: const Color(0xFFBBF7D0),
                ),
              ),
            ],
          ),

          if (hasContacts) ...[
            const SizedBox(height: 16),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (hasAddress)
                  _ContactCapsule(
                    icon: Icons.location_on_rounded,
                    text: supplier.businessAddress!.trim(),
                    iconColor: const Color(0xFFE11D48),
                    iconBg: const Color(0xFFFFF1F2),
                  ),
                if (hasPhone)
                  _ContactCapsule(
                    icon: Icons.phone_rounded,
                    text: supplier.businessPhone!.trim(),
                    iconColor: AppTheme.primaryDark,
                    iconBg: const Color(0xFFF0FDFA),
                  ),
                if (hasEmail)
                  _ContactCapsule(
                    icon: Icons.email_rounded,
                    text: supplier.businessEmail!.trim(),
                    iconColor: const Color(0xFF2563EB),
                    iconBg: const Color(0xFFEFF6FF),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricTile3D extends StatelessWidget {
  const _MetricTile3D({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    required this.tintBg,
    required this.tintBorder,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final Color tintBg;
  final Color tintBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, tintBg],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tintBorder),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.9),
            blurRadius: 2,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: accent),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
              color: AppTheme.ink,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactCapsule extends StatelessWidget {
  const _ContactCapsule({
    required this.icon,
    required this.text,
    required this.iconColor,
    required this.iconBg,
  });

  final IconData icon;
  final String text;
  final Color iconColor;
  final Color iconBg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 11, 5),
      decoration: BoxDecoration(
        color: AppTheme.canvas,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 13.5, color: iconColor),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.2,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Elevated 3D rating summary and 5★–1★ distribution bar card.
class _RatingBreakdownCard extends StatelessWidget {
  const _RatingBreakdownCard({
    required this.ratingSummary,
    required this.productCount,
  });

  final SupplierRatingSummary ratingSummary;
  final int productCount;

  @override
  Widget build(BuildContext context) {
    final totalRatings = ratingSummary.totalRatings;
    final avg = ratingSummary.average.clamp(0.0, 5.0);

    return _ThreeDSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 112,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFDE68A)),
              boxShadow: [
                BoxShadow(
                  color: _amberStart.withValues(alpha: 0.16),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  totalRatings > 0 ? avg.toStringAsFixed(1) : '0.0',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.ink,
                    height: 1.0,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: StarRatingDisplay(
                    rating: avg,
                    starSize: 15,
                    showNumeric: false,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  totalRatings == 0
                      ? 'No ratings yet'
                      : '$totalRatings ${totalRatings == 1 ? 'review' : 'reviews'}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF92400E),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$productCount ${productCount == 1 ? 'product' : 'products'}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              children: [5, 4, 3, 2, 1].map((star) {
                final count = ratingSummary.countForStar(star);
                final ratio = totalRatings > 0
                    ? (count / totalRatings).clamp(0.0, 1.0)
                    : 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '$star ★',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: ratio,
                              child: Container(
                                height: 8,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [_amberStart, _amberEnd],
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: ratio > 0
                                      ? [
                                          BoxShadow(
                                            color: _amberStart
                                                .withValues(alpha: 0.35),
                                            blurRadius: 4,
                                            offset: const Offset(0, 1),
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 24,
                        child: Text(
                          '$count',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable tactile 3D surface card with soft multi-layer drop shadows
/// and subtle rim highlight.
class _ThreeDSurfaceCard extends StatelessWidget {
  const _ThreeDSurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppTheme.border.withValues(alpha: 0.9),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.ink.withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: AppTheme.ink.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Soft 3D elevation frame around product cards in the grid.
class _DepthCardFrame extends StatelessWidget {
  const _DepthCardFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Ranked 3D wrapper for the horizontal Most Rated Products carousel.
class _RankedProductFrame extends StatelessWidget {
  const _RankedProductFrame({
    required this.rank,
    required this.child,
  });

  final int rank;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gradient = switch (rank) {
      1 => const [Color(0xFFFBBF24), Color(0xFFD97706)],
      2 => const [Color(0xFFE2E8F0), Color(0xFF64748B)],
      3 => const [Color(0xFFFDBA74), Color(0xFFC2410C)],
      _ => const [Color(0xFF334155), Color(0xFF0F172A)],
    };

    return _DepthCardFrame(
      child: Stack(
        children: [
          Positioned.fill(child: child),
          Positioned(
            top: 8,
            left: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradient,
                  ),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.85),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  '#$rank',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pinned sticky header containing the "All Products (N)" heading,
/// sort dropdown pill, and horizontal category ChoiceChips.
class _StickyFilterHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _StickyFilterHeaderDelegate({
    required this.height,
    required this.productCount,
    required this.sortLabel,
    required this.selectedSort,
    required this.onSortSelected,
    required this.categories,
    required this.selectedCategoryId,
    required this.onCategorySelected,
  });

  final double height;
  final int productCount;
  final String sortLabel;
  final String selectedSort;
  final ValueChanged<String> onSortSelected;
  final List<({String id, String name})> categories;
  final String? selectedCategoryId;
  final ValueChanged<String?> onCategorySelected;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final elevated = overlapsContent || shrinkOffset > 4;

    return Container(
      height: height,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      decoration: BoxDecoration(
        color: elevated
            ? AppTheme.surface.withValues(alpha: 0.96)
            : _pageCanvas,
        border: Border(
          bottom: BorderSide(
            color: elevated ? AppTheme.border : Colors.transparent,
          ),
        ),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'All Products ($productCount)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.ink,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                initialValue: selectedSort,
                tooltip: 'Sort supplier products',
                onSelected: onSortSelected,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'newest',
                    child: Text('Newest'),
                  ),
                  PopupMenuItem(
                    value: 'rating_desc',
                    child: Text('Top Rated'),
                  ),
                  PopupMenuItem(
                    value: 'price_asc',
                    child: Text('Price: Low to High'),
                  ),
                  PopupMenuItem(
                    value: 'price_desc',
                    child: Text('Price: High to Low'),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.border),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.sort_rounded,
                        size: 16,
                        color: AppTheme.primaryDark,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        sortLabel,
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: AppTheme.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('All'),
                      selected: selectedCategoryId == null,
                      selectedColor: AppTheme.primary,
                      backgroundColor: AppTheme.surface,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: selectedCategoryId == null
                            ? Colors.white
                            : AppTheme.ink,
                      ),
                      side: BorderSide(
                        color: selectedCategoryId == null
                            ? AppTheme.primary
                            : AppTheme.border,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      checkmarkColor: Colors.white,
                      onSelected: (_) => onCategorySelected(null),
                    ),
                  ),
                  ...categories.map((cat) {
                    final selected = selectedCategoryId == cat.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat.name),
                        selected: selected,
                        selectedColor: AppTheme.primary,
                        backgroundColor: AppTheme.surface,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : AppTheme.ink,
                        ),
                        side: BorderSide(
                          color:
                              selected ? AppTheme.primary : AppTheme.border,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        checkmarkColor: Colors.white,
                        onSelected: (_) => onCategorySelected(cat.id),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyFilterHeaderDelegate oldDelegate) {
    return oldDelegate.height != height ||
        oldDelegate.productCount != productCount ||
        oldDelegate.sortLabel != sortLabel ||
        oldDelegate.selectedSort != selectedSort ||
        oldDelegate.selectedCategoryId != selectedCategoryId ||
        oldDelegate.categories != categories;
  }
}
