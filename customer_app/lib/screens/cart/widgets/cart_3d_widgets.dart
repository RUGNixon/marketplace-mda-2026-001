import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../models/cart_item_model.dart';

/// Cohesive 2-color accent palette (Teal + Indigo) over crisp neutral surfaces,
/// supporting both Light and Dark mode for the Shopping Cart experience.
class CartPalette {
  const CartPalette._({
    required this.isDark,
    required this.bgTop,
    required this.bgBottom,
    required this.cardSurface,
    required this.elevatedSurface,
    required this.grooveSurface,
    required this.border,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.primaryDeep,
    required this.secondary,
    required this.secondarySoft,
    required this.danger,
    required this.dangerSoft,
    required this.amber,
    required this.amberSoft,
    required this.shadowColor,
    required this.highlightEdge,
  });

  final bool isDark;
  final Color bgTop;
  final Color bgBottom;
  final Color cardSurface;
  final Color elevatedSurface;
  final Color grooveSurface;
  final Color border;
  final Color ink;
  final Color muted;
  final Color primary;
  final Color primaryDeep;
  final Color secondary;
  final Color secondarySoft;
  final Color danger;
  final Color dangerSoft;
  final Color amber;
  final Color amberSoft;
  final Color shadowColor;
  final Color highlightEdge;

  factory CartPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const CartPalette._(
        isDark: true,
        bgTop: Color(0xFF17110D),
        bgBottom: Color(0xFF1F1611),
        cardSurface: Color(0xFF281D16),
        elevatedSurface: Color(0xFF31241C),
        grooveSurface: Color(0xFF1A120D),
        border: Color(0xFF3E2F25),
        ink: Color(0xFFFAF6F0),
        muted: Color(0xFFB5A496),
        primary: Color(0xFFF26B21),
        primaryDeep: Color(0xFFC44D0E),
        secondary: Color(0xFFF59E0B),
        secondarySoft: Color(0xFF3A2411),
        danger: Color(0xFFF87171),
        dangerSoft: Color(0xFF3B1219),
        amber: Color(0xFFFBBF24),
        amberSoft: Color(0xFF3B280B),
        shadowColor: Color(0x99000000),
        highlightEdge: Color(0x1FFFFFFF),
      );
    }
    return const CartPalette._(
      isDark: false,
      bgTop: Color(0xFFFAF6F0),
      bgBottom: Color(0xFFFAF6F0),
      cardSurface: Color(0xFFFFFDFB),
      elevatedSurface: Color(0xFFFFFDFB),
      grooveSurface: Color(0xFFF3EBE0),
      border: Color(0xFFE9DED0),
      ink: Color(0xFF231811),
      muted: Color(0xFF786658),
      primary: Color(0xFFF26B21),
      primaryDeep: Color(0xFFC84E0E),
      secondary: Color(0xFFD97706),
      secondarySoft: Color(0xFFFFF3E6),
      danger: Color(0xFFDC2626),
      dangerSoft: Color(0xFFFEF2F2),
      amber: Color(0xFFD97706),
      amberSoft: Color(0xFFFFFBEB),
      shadowColor: Color(0x16231811),
      highlightEdge: Color(0xDDFFFFFF),
    );
  }
}

/// Clean, artistic top bar with 48x48 tactile back button and live item badge.
class CartTopBar extends StatelessWidget {
  const CartTopBar({
    super.key,
    required this.itemCount,
    required this.isAuthenticated,
    required this.updating,
  });

  final int itemCount;
  final bool isAuthenticated;
  final bool updating;

  @override
  Widget build(BuildContext context) {
    final p = CartPalette.of(context);
    final canPop = Navigator.of(context).canPop();

    final badgeLabel = !isAuthenticated
        ? 'Guest'
        : itemCount == 0
            ? 'Empty'
            : '$itemCount ${itemCount == 1 ? 'item' : 'items'}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
      child: Row(
        children: [
          if (canPop) ...[
            SizedBox(
              width: 48,
              height: 48,
              child: Material(
                color: p.cardSurface.withValues(alpha: 0.92),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: p.border),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: p.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              'Shopping Cart',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: p.ink,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(width: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: itemCount > 0 && isAuthenticated
                  ? LinearGradient(
                      colors: [
                        p.primary.withValues(alpha: p.isDark ? 0.28 : 0.14),
                        p.secondary.withValues(alpha: p.isDark ? 0.26 : 0.12),
                      ],
                    )
                  : null,
              color: itemCount > 0 && isAuthenticated
                  ? null
                  : p.cardSurface.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: itemCount > 0 && isAuthenticated
                    ? p.primary.withValues(alpha: 0.35)
                    : p.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (updating) ...[
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.primary,
                    ),
                  ),
                  const SizedBox(width: 6),
                ] else ...[
                  Icon(
                    Icons.shopping_bag_outlined,
                    size: 14,
                    color: itemCount > 0 && isAuthenticated
                        ? p.primary
                        : p.muted,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: itemCount > 0 && isAuthenticated ? p.ink : p.muted,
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

/// Floating 3D isometric glassmorphic illustration used for empty & guest states.
class Cart3DIllustration extends StatelessWidget {
  const Cart3DIllustration({
    super.key,
    required this.mainIcon,
    required this.leftBadgeIcon,
    required this.rightBadgeIcon,
  });

  final IconData mainIcon;
  final IconData leftBadgeIcon;
  final IconData rightBadgeIcon;

  @override
  Widget build(BuildContext context) {
    final p = CartPalette.of(context);

    return SizedBox(
      height: 136,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _CartAuraPainter(
                primary: p.primary,
                secondary: p.secondary,
                isDark: p.isDark,
              ),
            ),
          ),
          // Left tilted glass prism card
          Transform.translate(
            offset: const Offset(-48, 10),
            child: Transform.rotate(
              angle: -0.22,
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      p.secondary.withValues(alpha: p.isDark ? 0.36 : 0.20),
                      p.secondary.withValues(alpha: p.isDark ? 0.14 : 0.06),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color:
                        Colors.white.withValues(alpha: p.isDark ? 0.22 : 0.78),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: p.secondary.withValues(alpha: 0.22),
                      blurRadius: 16,
                      offset: const Offset(-4, 8),
                    ),
                  ],
                ),
                child: Icon(
                  leftBadgeIcon,
                  color: p.isDark ? Colors.white : p.secondary,
                  size: 25,
                ),
              ),
            ),
          ),
          // Right tilted glass prism card
          Transform.translate(
            offset: const Offset(50, -10),
            child: Transform.rotate(
              angle: 0.24,
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      p.primary.withValues(alpha: p.isDark ? 0.40 : 0.24),
                      p.primary.withValues(alpha: p.isDark ? 0.14 : 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                    color:
                        Colors.white.withValues(alpha: p.isDark ? 0.24 : 0.80),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: p.primary.withValues(alpha: 0.24),
                      blurRadius: 14,
                      offset: const Offset(4, 8),
                    ),
                  ],
                ),
                child: Icon(
                  rightBadgeIcon,
                  color: p.isDark ? Colors.white : p.primaryDeep,
                  size: 23,
                ),
              ),
            ),
          ),
          // Center floating 3D medallion
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.primary, p.secondary],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.58),
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: p.primaryDeep.withValues(alpha: 0.42),
                  blurRadius: 0,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: p.secondary.withValues(alpha: 0.30),
                  blurRadius: 26,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  top: 3,
                  left: 7,
                  right: 7,
                  height: 30,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.36),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
                Center(
                  child: Icon(
                    mainIcon,
                    color: Colors.white,
                    size: 38,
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

class _CartAuraPainter extends CustomPainter {
  const _CartAuraPainter({
    required this.primary,
    required this.secondary,
    required this.isDark,
  });

  final Color primary;
  final Color secondary;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final p1 = Paint()
      ..shader = RadialGradient(
        colors: [
          primary.withValues(alpha: isDark ? 0.30 : 0.22),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: c.translate(-34, 2), radius: 92));
    canvas.drawCircle(c.translate(-34, 2), 92, p1);

    final p2 = Paint()
      ..shader = RadialGradient(
        colors: [
          secondary.withValues(alpha: isDark ? 0.28 : 0.18),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: c.translate(36, -6), radius: 88));
    canvas.drawCircle(c.translate(36, -6), 88, p2);
  }

  @override
  bool shouldRepaint(covariant _CartAuraPainter old) =>
      old.primary != primary ||
      old.secondary != secondary ||
      old.isDark != isDark;
}

/// Tactile 3D primary CTA button with push-down micro-interaction.
class CartTactileButton extends StatefulWidget {
  const CartTactileButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool loading;

  @override
  State<CartTactileButton> createState() => _CartTactileButtonState();
}

class _CartTactileButtonState extends State<CartTactileButton> {
  bool _pressed = false;

  bool get _enabled => !widget.loading && widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final p = CartPalette.of(context);
    final mutedLook = widget.onPressed == null;
    final lip = _pressed ? 1.0 : 5.0;

    return GestureDetector(
      onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
      onTap: _enabled
          ? () {
              HapticFeedback.lightImpact();
              widget.onPressed?.call();
            }
          : null,
      child: Semantics(
        button: true,
        enabled: _enabled,
        label: widget.label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          height: 54,
          transform: Matrix4.translationValues(0, _pressed ? 4 : 0, 0),
          decoration: BoxDecoration(
            gradient: mutedLook
                ? LinearGradient(
                    colors: [
                      p.muted.withValues(alpha: 0.42),
                      p.muted.withValues(alpha: 0.32),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [p.primary, const Color(0xFFE55D14)],
                  ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: mutedLook ? 0.14 : 0.34),
            ),
            boxShadow: mutedLook
                ? null
                : [
                    BoxShadow(
                      color: p.primaryDeep.withValues(alpha: 0.52),
                      blurRadius: 0,
                      offset: Offset(0, lip),
                    ),
                    if (!_pressed)
                      BoxShadow(
                        color: p.primary.withValues(alpha: 0.30),
                        blurRadius: 18,
                        offset: const Offset(0, 10),
                      ),
                  ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!mutedLook)
                Positioned(
                  top: 2,
                  left: 10,
                  right: 10,
                  height: 20,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.28),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              if (widget.loading)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(widget.icon, color: Colors.white, size: 19),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                      if (widget.trailingIcon != null) ...[
                        const SizedBox(width: 8),
                        Icon(
                          widget.trailingIcon,
                          color: Colors.white,
                          size: 19,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Editorial multi-vendor fulfillment banner shown above the grouped items.
class CartOverviewBanner extends StatelessWidget {
  const CartOverviewBanner({
    super.key,
    required this.supplierCount,
    required this.totalUnits,
  });

  final int supplierCount;
  final int totalUnits;

  @override
  Widget build(BuildContext context) {
    final p = CartPalette.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            p.primary.withValues(alpha: p.isDark ? 0.20 : 0.10),
            p.secondary.withValues(alpha: p.isDark ? 0.18 : 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: p.primary.withValues(alpha: p.isDark ? 0.34 : 0.22),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.primary, p.secondary],
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: p.primary.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.hub_outlined,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$supplierCount Verified ${supplierCount == 1 ? 'Supplier' : 'Suppliers'} • $totalUnits ${totalUnits == 1 ? 'Unit' : 'Units'}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Grouped by store for transparent tracking & single checkout.',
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
    );
  }
}

/// Tactile 3D quantity stepper with 48x48 touch targets and animated counter.
class CartQuantityStepper extends StatelessWidget {
  const CartQuantityStepper({
    super.key,
    required this.quantity,
    required this.maxQuantity,
    required this.disabled,
    required this.onChanged,
  });

  final int quantity;
  final int maxQuantity;
  final bool disabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = CartPalette.of(context);
    final canDecrease = !disabled && quantity > 1;
    final canIncrease = !disabled && quantity < maxQuantity;

    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: p.grooveSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepperActionButton(
            icon: Icons.remove_rounded,
            tooltip: 'Decrease quantity',
            enabled: canDecrease,
            palette: p,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(quantity - 1);
            },
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 34),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                transitionBuilder: (child, anim) => ScaleTransition(
                  scale: anim,
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: Text(
                  '$quantity',
                  key: ValueKey<int>(quantity),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
              ),
            ),
          ),
          _StepperActionButton(
            icon: Icons.add_rounded,
            tooltip: 'Increase quantity',
            enabled: canIncrease,
            isPrimary: true,
            palette: p,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(quantity + 1);
            },
          ),
        ],
      ),
    );
  }
}

class _StepperActionButton extends StatelessWidget {
  const _StepperActionButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.palette,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final CartPalette palette;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final bg = !enabled
        ? Colors.transparent
        : isPrimary
            ? palette.primary
            : palette.cardSurface;
    final fg = !enabled
        ? palette.muted.withValues(alpha: 0.45)
        : isPrimary
            ? Colors.white
            : palette.ink;

    return SizedBox(
      width: 48,
      height: 48,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: enabled ? onTap : null,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border: enabled && !isPrimary
                      ? Border.all(color: palette.border)
                      : null,
                  boxShadow: enabled
                      ? [
                          BoxShadow(
                            color: isPrimary
                                ? palette.primary.withValues(alpha: 0.30)
                                : palette.shadowColor.withValues(alpha: 0.08),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Icon(icon, size: 18, color: fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Artistic 3D cart item tile with framed product pedestal, stock indicator,
/// swipe-to-delete, 48x48 remove button, line total, and tactile stepper.
class ArtisticCartItemTile extends StatelessWidget {
  const ArtisticCartItemTile({
    super.key,
    required this.item,
    required this.updating,
    required this.onOpenProduct,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  final CartItemModel item;
  final bool updating;
  final VoidCallback onOpenProduct;
  final ValueChanged<int> onQuantityChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = CartPalette.of(context);
    final lowStock = item.stockQuantity > 0 && item.stockQuantity <= 5;
    final outOfStock = item.stockQuantity <= 0;

    return Dismissible(
      key: ValueKey<String>('cart-item-${item.id}'),
      direction:
          updating ? DismissDirection.none : DismissDirection.endToStart,
      onDismissed: (_) {
        HapticFeedback.mediumImpact();
        onRemove();
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: BoxDecoration(
          color: p.dangerSoft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.danger.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_sweep_rounded, color: p.danger, size: 22),
            const SizedBox(width: 6),
            Text(
              'Remove',
              style: TextStyle(
                color: p.danger,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.elevatedSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
          boxShadow: [
            BoxShadow(
              color: p.shadowColor.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Clean 84x84 framed product image pedestal
                GestureDetector(
                  onTap: onOpenProduct,
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: p.cardSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                      boxShadow: [
                        BoxShadow(
                          color: p.shadowColor.withValues(alpha: 0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: (item.imageUrl != null &&
                              item.imageUrl!.trim().isNotEmpty)
                          ? CachedNetworkImage(
                              imageUrl: item.imageUrl!,
                              fit: BoxFit.cover,
                              memCacheWidth: 260,
                              placeholder: (_, _) => _ImageFallback(palette: p),
                              errorWidget: (_, _, _) =>
                                  _ImageFallback(palette: p),
                            )
                          : _ImageFallback(palette: p),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Product title, unit price, and stock badge
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onOpenProduct,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2),
                        Text(
                          item.productName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: p.ink,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${Formatters.currency(item.price, item.currency)} / ${item.unit}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: p.muted,
                          ),
                        ),
                        if (outOfStock || lowStock) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: outOfStock ? p.dangerSoft : p.amberSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              outOfStock
                                  ? 'Out of stock'
                                  : 'Only ${item.stockQuantity} left',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: outOfStock ? p.danger : p.amber,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // 48x48 tactile remove button
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    tooltip: 'Remove item',
                    onPressed: updating
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            onRemove();
                          },
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: updating
                          ? p.muted.withValues(alpha: 0.4)
                          : p.danger,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Divider(height: 1, color: p.border),
            const SizedBox(height: 10),

            // Bottom row: Line total on left + tactile stepper on right
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Item subtotal',
                        style: TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w600,
                          color: p.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        Formatters.currency(item.lineTotal, item.currency),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          color: p.primary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CartQuantityStepper(
                  quantity: item.quantity,
                  maxQuantity: item.stockQuantity > 0 ? item.stockQuantity : 1,
                  disabled: updating,
                  onChanged: onQuantityChanged,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback({required this.palette});

  final CartPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.primary.withValues(alpha: 0.12),
            palette.secondary.withValues(alpha: 0.08),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.inventory_2_outlined,
          color: palette.primary,
          size: 28,
        ),
      ),
    );
  }
}

/// Elevated 3D card grouping all cart items from a single supplier.
class SupplierCartGroupCard extends StatelessWidget {
  const SupplierCartGroupCard({
    super.key,
    required this.supplierId,
    required this.supplierName,
    required this.items,
    required this.currency,
    required this.updating,
    required this.onOpenSupplier,
    required this.onOpenProduct,
    required this.onQuantityChanged,
    required this.onRemoveItem,
  });

  final String? supplierId;
  final String supplierName;
  final List<CartItemModel> items;
  final String currency;
  final bool updating;
  final VoidCallback? onOpenSupplier;
  final ValueChanged<CartItemModel> onOpenProduct;
  final void Function(CartItemModel item, int nextQty) onQuantityChanged;
  final ValueChanged<CartItemModel> onRemoveItem;

  @override
  Widget build(BuildContext context) {
    final p = CartPalette.of(context);
    final groupTotal = items.fold<double>(0, (sum, i) => sum + i.lineTotal);
    final hasLink = onOpenSupplier != null;

    return Container(
      padding: const EdgeInsets.all(14),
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
          // Clickable supplier header pill (48dp touch height)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onOpenSupplier,
              borderRadius: BorderRadius.circular(14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: p.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          Icons.storefront_rounded,
                          size: 18,
                          color: p.primary,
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
                                    supplierName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: hasLink ? p.primary : p.ink,
                                    ),
                                  ),
                                ),
                                if (hasLink) ...[
                                  const SizedBox(width: 3),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: p.primary,
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              '${items.length} ${items.length == 1 ? 'product' : 'products'} • ${Formatters.currency(groupTotal, currency)}',
                              style: TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w600,
                                color: p.muted,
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
          const SizedBox(height: 10),
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            ArtisticCartItemTile(
              item: items[i],
              updating: updating,
              onOpenProduct: () => onOpenProduct(items[i]),
              onQuantityChanged: (nextQty) =>
                  onQuantityChanged(items[i], nextQty),
              onRemove: () => onRemoveItem(items[i]),
            ),
          ],
        ],
      ),
    );
  }
}

/// Thumb-friendly lower-zone 3D checkout dock with subtotal summary,
/// Mobile Money badges, and tactile push-down checkout CTA.
class CartCheckoutDock extends StatelessWidget {
  const CartCheckoutDock({
    super.key,
    required this.totalCount,
    required this.supplierCount,
    required this.subtotal,
    required this.currency,
    required this.updating,
    required this.onCheckout,
  });

  final int totalCount;
  final int supplierCount;
  final double subtotal;
  final String currency;
  final bool updating;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final p = CartPalette.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: BoxDecoration(
        color: p.cardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: p.border),
        ),
        boxShadow: [
          BoxShadow(
            color: p.shadowColor,
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Subtle Mobile Money readiness & shipment count strip
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _PaymentDotChip(
                            label: 'MTN MoMo',
                            dotColor: const Color(0xFFFFCC00),
                            palette: p,
                          ),
                          _PaymentDotChip(
                            label: 'Airtel Money',
                            dotColor: const Color(0xFFE11D48),
                            palette: p,
                          ),
                        ],
                      ),
                      Text(
                        '$supplierCount ${supplierCount == 1 ? 'shipment' : 'shipments'}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Subtotal ($totalCount ${totalCount == 1 ? 'item' : 'items'})',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: p.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Delivery details at next step',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: p.muted.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Text(
                          Formatters.currency(subtotal, currency),
                          key: ValueKey<double>(subtotal),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: p.ink,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: CartTactileButton(
                    label: 'Proceed to Checkout',
                    icon: Icons.lock_outline_rounded,
                    trailingIcon: Icons.arrow_forward_rounded,
                    loading: updating,
                    onPressed: updating ? null : onCheckout,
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

class _PaymentDotChip extends StatelessWidget {
  const _PaymentDotChip({
    required this.label,
    required this.dotColor,
    required this.palette,
  });

  final String label;
  final Color dotColor;
  final CartPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: palette.elevatedSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

