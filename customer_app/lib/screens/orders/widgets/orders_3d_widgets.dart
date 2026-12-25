import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../models/order_model.dart';

/// Cohesive 2-color accent palette (Teal + Indigo) over crisp neutral surfaces,
/// supporting both Light and Dark mode for the Orders experience.
class OrdersPalette {
  const OrdersPalette._({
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
    required this.emerald,
    required this.emeraldSoft,
    required this.amber,
    required this.amberSoft,
    required this.blue,
    required this.blueSoft,
    required this.danger,
    required this.dangerSoft,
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
  final Color emerald;
  final Color emeraldSoft;
  final Color amber;
  final Color amberSoft;
  final Color blue;
  final Color blueSoft;
  final Color danger;
  final Color dangerSoft;
  final Color shadowColor;
  final Color highlightEdge;

  factory OrdersPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const OrdersPalette._(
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
        emerald: Color(0xFF34D399),
        emeraldSoft: Color(0xFF063326),
        amber: Color(0xFFFBBF24),
        amberSoft: Color(0xFF3B280B),
        blue: Color(0xFF60A5FA),
        blueSoft: Color(0xFF172554),
        danger: Color(0xFFF87171),
        dangerSoft: Color(0xFF3B1219),
        shadowColor: Color(0x99000000),
        highlightEdge: Color(0x1FFFFFFF),
      );
    }
    return const OrdersPalette._(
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
      emerald: Color(0xFF2E7D32),
      emeraldSoft: Color(0xFFEAF7EC),
      amber: Color(0xFFD97706),
      amberSoft: Color(0xFFFFFBEB),
      blue: Color(0xFFC2410C),
      blueSoft: Color(0xFFFFEFE5),
      danger: Color(0xFFDC2626),
      dangerSoft: Color(0xFFFEF2F2),
      shadowColor: Color(0x16231811),
      highlightEdge: Color(0xDDFFFFFF),
    );
  }
}

/// Floating 3D isometric glassmorphic illustration for guest, empty, and error states.
class Orders3DIllustration extends StatelessWidget {
  const Orders3DIllustration({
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
    final p = OrdersPalette.of(context);

    return SizedBox(
      height: 136,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _OrdersAuraPainter(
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

class _OrdersAuraPainter extends CustomPainter {
  const _OrdersAuraPainter({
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
  bool shouldRepaint(covariant _OrdersAuraPainter old) =>
      old.primary != primary ||
      old.secondary != secondary ||
      old.isDark != isDark;
}

/// Tactile 3D primary CTA button with push-down micro-interaction.
class OrdersTactileButton extends StatefulWidget {
  const OrdersTactileButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  State<OrdersTactileButton> createState() => _OrdersTactileButtonState();
}

class _OrdersTactileButtonState extends State<OrdersTactileButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final p = OrdersPalette.of(context);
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
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [p.primary, const Color(0xFFE55D14)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.34),
            ),
            boxShadow: [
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

/// Top 3D overview dashboard showing Total, In Progress, and Delivered counts.
class OrdersOverviewDashboard extends StatelessWidget {
  const OrdersOverviewDashboard({
    super.key,
    required this.totalCount,
    required this.activeCount,
    required this.deliveredCount,
  });

  final int totalCount;
  final int activeCount;
  final int deliveredCount;

  @override
  Widget build(BuildContext context) {
    final p = OrdersPalette.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.shadowColor,
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: p.highlightEdge,
            blurRadius: 0,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _SummaryMetricTile(
              icon: Icons.receipt_long_rounded,
              value: '$totalCount',
              label: 'Total',
              accent: p.secondary,
              softBg: p.secondarySoft,
              palette: p,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _SummaryMetricTile(
              icon: Icons.local_shipping_outlined,
              value: '$activeCount',
              label: 'In Progress',
              accent: p.primary,
              softBg: p.primary.withValues(alpha: p.isDark ? 0.18 : 0.10),
              palette: p,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _SummaryMetricTile(
              icon: Icons.verified_rounded,
              value: '$deliveredCount',
              label: 'Delivered',
              accent: p.emerald,
              softBg: p.emeraldSoft,
              palette: p,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.accent,
    required this.softBg,
    required this.palette,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color accent;
  final Color softBg;
  final OrdersPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      decoration: BoxDecoration(
        color: palette.elevatedSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: softBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: accent),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: palette.ink,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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

class OrderFilterOption {
  const OrderFilterOption({
    required this.id,
    required this.label,
    required this.count,
  });

  final String id;
  final String label;
  final int count;
}

/// Horizontal 48dp-tall filter pills for slicing customer orders.
class OrdersFilterStrip extends StatelessWidget {
  const OrdersFilterStrip({
    super.key,
    required this.options,
    required this.selectedId,
    required this.onSelected,
  });

  final List<OrderFilterOption> options;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = OrdersPalette.of(context);

    return SizedBox(
      height: 48,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (int index = 0; index < options.length; index++) ...[
              if (index > 0) const SizedBox(width: 8),
              Builder(
                builder: (context) {
                  final opt = options[index];
                  final selected = opt.id == selectedId;

                  return Semantics(
                    button: true,
                    selected: selected,
                    label: opt.label,
                    child: Material(
                      key: ValueKey<String>('order-filter-${opt.id}'),
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onSelected(opt.id);
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            gradient: selected
                                ? LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [p.primary, p.secondary],
                                  )
                                : null,
                            color: selected ? null : p.cardSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? Colors.white.withValues(alpha: 0.30)
                                  : p.border,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: p.primary.withValues(alpha: 0.28),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                opt.label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? Colors.white : p.ink,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? Colors.white.withValues(alpha: 0.22)
                                      : p.grooveSurface,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${opt.count}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: selected ? Colors.white : p.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Adaptive Light/Dark status pill for order & payment statuses.
class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill({
    super.key,
    required this.status,
    this.customLabel,
  });

  final String status;
  final String? customLabel;

  @override
  Widget build(BuildContext context) {
    final p = OrdersPalette.of(context);
    final normalized = status.toLowerCase();

    final (bg, fg, icon) = switch (normalized) {
      'approved' || 'successful' || 'delivered' => (
          p.emeraldSoft,
          p.emerald,
          Icons.check_circle_rounded,
        ),
      'pending' || 'waiting_for_approval' => (
          p.amberSoft,
          p.amber,
          Icons.schedule_rounded,
        ),
      'confirmed' || 'processing' || 'shipped' || 'refunded' => (
          p.blueSoft,
          p.blue,
          normalized == 'shipped'
              ? Icons.local_shipping_rounded
              : Icons.autorenew_rounded,
        ),
      'rejected' || 'cancelled' || 'failed' => (
          p.dangerSoft,
          p.danger,
          Icons.cancel_rounded,
        ),
      _ => (
          p.grooveSurface,
          p.muted,
          Icons.info_outline_rounded,
        ),
    };

    final display = customLabel ?? _pretty(normalized);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              display,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _pretty(String raw) {
    return raw
        .split('_')
        .where((s) => s.isNotEmpty)
        .map((s) => '${s[0].toUpperCase()}${s.substring(1)}')
        .join(' ');
  }
}

/// Visual 4-step fulfillment progress tracker inside each order card.
class OrderProgressTrack extends StatelessWidget {
  const OrderProgressTrack({
    super.key,
    required this.overallStatus,
  });

  final String overallStatus;

  static const _steps = ['Placed', 'Confirmed', 'Shipped', 'Delivered'];

  int _activeStage(String raw) {
    switch (raw.toLowerCase()) {
      case 'delivered':
        return 3;
      case 'shipped':
        return 2;
      case 'confirmed':
      case 'processing':
        return 1;
      case 'pending':
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = OrdersPalette.of(context);
    final normalized = overallStatus.toLowerCase();

    if (normalized == 'cancelled' || normalized == 'rejected') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: p.dangerSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.danger.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Icon(Icons.remove_circle_outline_rounded, size: 16, color: p.danger),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'This order was cancelled',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.danger,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final stage = _activeStage(normalized);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.elevatedSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          Row(
            children: List.generate(_steps.length * 2 - 1, (idx) {
              if (idx.isOdd) {
                final leftStep = idx ~/ 2;
                final completed = leftStep < stage;
                return Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: completed ? p.primary : p.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                );
              }
              final stepIndex = idx ~/ 2;
              final reached = stepIndex <= stage;
              final isCurrent = stepIndex == stage;
              return Container(
                width: isCurrent ? 20 : 16,
                height: isCurrent ? 20 : 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: reached
                      ? LinearGradient(
                          colors: [p.primary, p.secondary],
                        )
                      : null,
                  color: reached ? null : p.grooveSurface,
                  border: Border.all(
                    color: reached ? Colors.white.withValues(alpha: 0.7) : p.border,
                    width: 1.4,
                  ),
                  boxShadow: isCurrent
                      ? [
                          BoxShadow(
                            color: p.primary.withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: reached
                    ? const Icon(
                        Icons.check_rounded,
                        size: 10,
                        color: Colors.white,
                      )
                    : null,
              );
            }),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(_steps.length, (i) {
              final reached = i <= stage;
              return Flexible(
                child: Text(
                  _steps[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: reached ? FontWeight.w800 : FontWeight.w600,
                    color: reached ? p.ink : p.muted,
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Artistic 3D order card with shipment timeline, product snapshot strip,
/// supplier summary, payment status badge, and 48dp details CTA.
class ArtisticOrderCard extends StatelessWidget {
  const ArtisticOrderCard({
    super.key,
    required this.order,
    required this.onTap,
  });

  final OrderModel order;
  final VoidCallback onTap;

  List<OrderItemModel> _collectItems() {
    final all = <OrderItemModel>[];
    for (final sub in order.subOrders) {
      all.addAll(sub.items);
    }
    return all;
  }

  String _supplierSummary() {
    final names = <String>[];
    for (final sub in order.subOrders) {
      final n = sub.supplierName?.trim();
      if (n != null && n.isNotEmpty && !names.contains(n)) {
        names.add(n);
      }
    }
    final shipmentCount = order.subOrders.length;
    final shipmentText =
        '$shipmentCount supplier ${shipmentCount == 1 ? 'shipment' : 'shipments'}';
    if (names.isEmpty) return shipmentText;
    if (names.length == 1) return '${names.first} • $shipmentText';
    return '${names.first} +${names.length - 1} more • $shipmentText';
  }

  (String, Color) _providerMeta() {
    final raw = (order.paymentProvider ??
            (order.payments.isNotEmpty ? order.payments.first.provider : ''))
        .toLowerCase();
    if (raw == 'mtn_momo') {
      return ('MTN MoMo', const Color(0xFFFFCC00));
    }
    if (raw == 'airtel_money') {
      return ('Airtel Money', const Color(0xFFE11D48));
    }
    return ('Payment', const Color(0xFF14B8A6));
  }

  @override
  Widget build(BuildContext context) {
    final p = OrdersPalette.of(context);
    final items = _collectItems();
    final totalUnits = items.fold<int>(0, (sum, i) => sum + i.quantity);
    final previewItems = items.take(3).toList();
    final extraCount = items.length - previewItems.length;
    final (providerName, providerDot) = _providerMeta();
    final needsPayment = order.paymentStatus != 'successful' &&
        order.overallStatus != 'cancelled';

    return Container(
      decoration: BoxDecoration(
        color: p.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.shadowColor,
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: p.highlightEdge,
            blurRadius: 0,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Header: Order number + Date + Overall status pill
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            p.primary.withValues(alpha: p.isDark ? 0.28 : 0.14),
                            p.secondary.withValues(alpha: p.isDark ? 0.24 : 0.12),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: p.primary.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Icon(
                        Icons.inventory_2_outlined,
                        size: 20,
                        color: p.primary,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.orderNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: p.ink,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            Formatters.dateTime(order.createdAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OrderStatusPill(status: order.overallStatus),
                  ],
                ),

                const SizedBox(height: 14),

                // 2. 4-step fulfillment progress track
                OrderProgressTrack(overallStatus: order.overallStatus),

                const SizedBox(height: 12),

                // 3. Product snapshots + supplier shipments summary
                Row(
                  children: [
                    if (previewItems.isNotEmpty) ...[
                      SizedBox(
                        height: 40,
                        width: 40.0 +
                            (previewItems.length - 1) * 26.0 +
                            (extraCount > 0 ? 26.0 : 0.0),
                        child: Stack(
                          children: [
                            for (int i = 0; i < previewItems.length; i++)
                              Positioned(
                                left: i * 26.0,
                                child: _MiniProductThumb(
                                  imageUrl:
                                      previewItems[i].productImageSnapshot,
                                  palette: p,
                                ),
                              ),
                            if (extraCount > 0)
                              Positioned(
                                left: previewItems.length * 26.0,
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.secondarySoft,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: p.cardSurface,
                                      width: 2,
                                    ),
                                  ),
                                  child: Text(
                                    '+$extraCount',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      color: p.secondary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _supplierSummary(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                          if (totalUnits > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              '$totalUnits ${totalUnits == 1 ? 'item' : 'items'} • ${order.deliveryAddress}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.8,
                                color: p.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),
                Divider(height: 1, color: p.border),
                const SizedBox(height: 12),

                // 4. Footer: Payment badge + Total amount + 48dp View details pill
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: providerDot,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      providerName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              OrderStatusPill(status: order.paymentStatus),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            Formatters.currency(
                              order.totalAmount,
                              order.currency,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: p.ink,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        gradient: needsPayment
                            ? LinearGradient(
                                colors: [p.primary, p.secondary],
                              )
                            : null,
                        color: needsPayment ? null : p.elevatedSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: needsPayment
                              ? Colors.white.withValues(alpha: 0.28)
                              : p.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View details',
                            style: TextStyle(
                              color: needsPayment ? Colors.white : p.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.8,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 13,
                            color: needsPayment ? Colors.white : p.primary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniProductThumb extends StatelessWidget {
  const _MiniProductThumb({
    required this.imageUrl,
    required this.palette,
  });

  final String? imageUrl;
  final OrdersPalette palette;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: palette.elevatedSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.cardSurface, width: 2),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor.withValues(alpha: 0.12),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: hasImage
            ? CachedNetworkImage(
                imageUrl: imageUrl!,
                fit: BoxFit.cover,
                memCacheWidth: 120,
                placeholder: (_, _) => _fallback(),
                errorWidget: (_, _, _) => _fallback(),
              )
            : _fallback(),
      ),
    );
  }

  Widget _fallback() {
    return Container(
      color: palette.grooveSurface,
      child: Icon(
        Icons.shopping_bag_outlined,
        size: 17,
        color: palette.primary,
      ),
    );
  }
}
