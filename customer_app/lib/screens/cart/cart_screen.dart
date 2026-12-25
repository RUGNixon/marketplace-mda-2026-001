import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/cart_item_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../widgets/ambient_food_backdrop.dart';
import '../auth/login_screen.dart';
import '../auth/register_screen.dart';
import '../checkout/checkout_screen.dart';
import '../products/product_detail_screen.dart';
import '../suppliers/supplier_page.dart';
import 'widgets/cart_3d_widgets.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({
    super.key,
    required this.onBrowseCatalog,
    this.showAppBar = false,
  });

  final VoidCallback onBrowseCatalog;
  final bool showAppBar;

  List<({String key, String? supplierId, String supplierName, List<CartItemModel> items})>
      _groupBySupplier(List<CartItemModel> items) {
    final order = <String>[];
    final grouped = <String, List<CartItemModel>>{};
    final meta = <String, ({String? id, String name})>{};

    for (final item in items) {
      final hasId = item.supplierId != null && item.supplierId!.trim().isNotEmpty;
      final name = (item.supplierName != null && item.supplierName!.trim().isNotEmpty)
          ? item.supplierName!.trim()
          : 'Verified Supplier';
      final key = hasId ? 'id:${item.supplierId!.trim()}' : 'name:$name';

      if (!grouped.containsKey(key)) {
        order.add(key);
        grouped[key] = <CartItemModel>[];
        meta[key] = (id: hasId ? item.supplierId!.trim() : null, name: name);
      }
      grouped[key]!.add(item);
    }

    return order
        .map(
          (k) => (
            key: k,
            supplierId: meta[k]!.id,
            supplierName: meta[k]!.name,
            items: grouped[k]!,
          ),
        )
        .toList();
  }

  Widget _buildGuestState(BuildContext context, CartPalette p) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Cart3DIllustration(
                mainIcon: Icons.shopping_cart_outlined,
                leftBadgeIcon: Icons.verified_user_rounded,
                rightBadgeIcon: Icons.key_rounded,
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
                      'Sign in to view your cart',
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
                      'Sign in or create an account to save items across verified suppliers and check out seamlessly.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.8,
                        color: p.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),
                    CartTactileButton(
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

  Widget _buildEmptyCartState(BuildContext context, CartPalette p) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Cart3DIllustration(
                mainIcon: Icons.shopping_bag_outlined,
                leftBadgeIcon: Icons.auto_awesome_rounded,
                rightBadgeIcon: Icons.storefront_rounded,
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
                      'Your cart is empty',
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
                      'Discover fresh arrivals from verified suppliers across Rwanda and add your favorites here.',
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
                        _FeaturePill(
                          icon: Icons.verified_outlined,
                          label: 'Verified Stores',
                          palette: p,
                        ),
                        _FeaturePill(
                          icon: Icons.phone_android_rounded,
                          label: 'Mobile Money',
                          palette: p,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    CartTactileButton(
                      label: 'Browse Products',
                      icon: Icons.explore_outlined,
                      trailingIcon: Icons.arrow_forward_rounded,
                      onPressed: onBrowseCatalog,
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

  Widget _buildPopulatedCart(
    BuildContext context, {
    required String userId,
    required CartProvider cart,
    required CartPalette p,
  }) {
    final groups = _groupBySupplier(cart.items);

    return Column(
      children: [
        if (cart.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.dangerSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.danger.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: p.danger,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          cart.error!,
                          style: TextStyle(
                            color: p.danger,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            color: p.primary,
            onRefresh: () => cart.loadCart(userId),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  children: [
                    CartOverviewBanner(
                      supplierCount: groups.length,
                      totalUnits: cart.totalCount,
                    ),
                    const SizedBox(height: 14),
                    for (int idx = 0; idx < groups.length; idx++) ...[
                      if (idx > 0) const SizedBox(height: 14),
                      SupplierCartGroupCard(
                        supplierId: groups[idx].supplierId,
                        supplierName: groups[idx].supplierName,
                        items: groups[idx].items,
                        currency: cart.currency,
                        updating: cart.updating,
                        onOpenSupplier: groups[idx].supplierId == null
                            ? null
                            : () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => SupplierPage(
                                      supplierId: groups[idx].supplierId!,
                                      initialSupplierName:
                                          groups[idx].supplierName,
                                    ),
                                  ),
                                );
                              },
                        onOpenProduct: (item) {
                          if (item.productId.isEmpty) return;
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ProductDetailScreen(
                                productId: item.productId,
                              ),
                            ),
                          );
                        },
                        onQuantityChanged: (item, nextQty) =>
                            cart.updateQuantity(
                          userId: userId,
                          item: item,
                          nextQuantity: nextQty,
                        ),
                        onRemoveItem: (item) => cart.removeItem(
                          userId: userId,
                          itemId: item.id,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Center(
                      child: TextButton.icon(
                        onPressed: onBrowseCatalog,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          foregroundColor: p.primary,
                        ),
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                        label: const Text(
                          'Continue Shopping',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        CartCheckoutDock(
          totalCount: cart.totalCount,
          supplierCount: groups.length,
          subtotal: cart.subtotal,
          currency: cart.currency,
          updating: cart.updating,
          onCheckout: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CheckoutScreen()),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final cart = context.watch<CartProvider>();
    final p = CartPalette.of(context);

    Widget content;
    if (!auth.isAuthenticated) {
      content = _buildGuestState(context, p);
    } else if (cart.loading && cart.items.isEmpty) {
      content = Center(
        child: CircularProgressIndicator(color: p.primary),
      );
    } else if (cart.items.isEmpty) {
      content = _buildEmptyCartState(context, p);
    } else {
      content = _buildPopulatedCart(
        context,
        userId: auth.user!.id,
        cart: cart,
        p: p,
      );
    }

    final innerLayout = showAppBar
        ? SafeArea(
            bottom: false,
            child: Column(
              children: [
                CartTopBar(
                  itemCount: cart.totalCount,
                  isAuthenticated: auth.isAuthenticated,
                  updating: cart.updating,
                ),
                Expanded(child: content),
              ],
            ),
          )
        : content;

    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.bgTop, p.bgBottom],
        ),
      ),
      child: !auth.isAuthenticated
          ? AmbientFoodBackdrop(child: innerLayout)
          : innerLayout,
    );

    if (!showAppBar) return decorated;

    return Scaffold(
      backgroundColor: p.bgBottom,
      body: decorated,
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({
    required this.icon,
    required this.label,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final CartPalette palette;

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
