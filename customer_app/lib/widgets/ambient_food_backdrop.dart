import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Subtle, artistic, 60fps ambient background animation tailored for a food &
/// fresh-marketplace delivery app.
///
/// Features:
/// - Breathing dual radial aurora glows (Teal + Indigo/Warm Amber)
/// - Two parallax layers of slow-falling culinary & fresh-produce motifs
///   (delivery scooter, warm coffee, bakery croissant, burger/meal, fresh pizza,
///   organic basil leaves, and culinary sparkles) drifting gently with a
///   sinusoidal breeze and soft top/bottom edge dissolve.
/// - Isolated inside its own [RepaintBoundary] so foreground forms and text
///   fields never rebuild or repaint while typing.
/// - Respects OS Reduce Motion ([MediaQuery.maybeDisableAnimationsOf]) and
///   stays static under automated `TestWidgetsFlutterBinding` by default so
///   `pumpAndSettle()` never times out (set [forceAnimateInTests] to `true` to
///   drive and verify live frame progression in animation tests).
class AmbientFoodBackdrop extends StatefulWidget {
  const AmbientFoodBackdrop({
    super.key,
    required this.child,
    this.forceAnimateInTests = false,
  });

  final Widget child;
  final bool forceAnimateInTests;

  @override
  State<AmbientFoodBackdrop> createState() => _AmbientFoodBackdropState();
}

class _AmbientFoodBackdropState extends State<AmbientFoodBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _isAutomatedTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  bool _shouldAnimate(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) return false;
    if (_isAutomatedTestBinding && !widget.forceAnimateInTests) return false;
    return true;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 26),
      value: 0.22, // balanced initial composition when static
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AmbientFoodBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    if (_shouldAnimate(context)) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  key: const ValueKey<String>('ambient-food-canvas'),
                  painter: AmbientFoodPainter(
                    progress: _controller.value,
                    isDark: isDark,
                  ),
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

enum _MotifKind { glyph, leaf, sparkle, bokeh }

class _DriftingParticle {
  const _DriftingParticle({
    required this.xAnchor,
    required this.yPhase,
    required this.cyclesPerLoop,
    required this.swayFreq,
    required this.swayAmp,
    required this.rotBase,
    required this.rotAmp,
    required this.size,
    required this.opacityScale,
    required this.accentIndex,
    required this.kind,
    this.icon,
    this.bubble = false,
  });

  final double xAnchor;
  final double yPhase;
  final int cyclesPerLoop; // integer -> seamless 0..1 wrap
  final int swayFreq; // integer -> seamless 0..1 wrap
  final double swayAmp;
  final double rotBase;
  final double rotAmp;
  final double size;
  final double opacityScale;
  final int accentIndex; // 0 = teal, 1 = indigo, 2 = warm amber
  final _MotifKind kind;
  final IconData? icon;
  final bool bubble;
}

@visibleForTesting
class AmbientFoodPainter extends CustomPainter {
  const AmbientFoodPainter({
    required this.progress,
    required this.isDark,
  });

  final double progress;
  final bool isDark;

  // Curated, deterministic layout concentrated gently along left/right edges
  // and top/bottom breathing zones so centered auth cards stay clean & legible.
  static const List<_DriftingParticle> _particles = [
    // Midground culinary & delivery glyphs inside soft translucent medallions
    _DriftingParticle(
      xAnchor: 0.11,
      yPhase: 0.08,
      cyclesPerLoop: 1,
      swayFreq: 1,
      swayAmp: 16,
      rotBase: -0.14,
      rotAmp: 0.18,
      size: 20,
      opacityScale: 1.0,
      accentIndex: 0,
      kind: _MotifKind.glyph,
      icon: Icons.delivery_dining_rounded,
      bubble: true,
    ),
    _DriftingParticle(
      xAnchor: 0.89,
      yPhase: 0.19,
      cyclesPerLoop: 1,
      swayFreq: 2,
      swayAmp: 14,
      rotBase: 0.16,
      rotAmp: 0.20,
      size: 19,
      opacityScale: 0.95,
      accentIndex: 2,
      kind: _MotifKind.glyph,
      icon: Icons.bakery_dining_rounded,
      bubble: true,
    ),
    _DriftingParticle(
      xAnchor: 0.16,
      yPhase: 0.44,
      cyclesPerLoop: 1,
      swayFreq: 2,
      swayAmp: 18,
      rotBase: 0.10,
      rotAmp: 0.16,
      size: 18,
      opacityScale: 0.92,
      accentIndex: 1,
      kind: _MotifKind.glyph,
      icon: Icons.coffee_rounded,
      bubble: true,
    ),
    _DriftingParticle(
      xAnchor: 0.85,
      yPhase: 0.56,
      cyclesPerLoop: 1,
      swayFreq: 1,
      swayAmp: 17,
      rotBase: -0.18,
      rotAmp: 0.18,
      size: 19,
      opacityScale: 0.95,
      accentIndex: 0,
      kind: _MotifKind.glyph,
      icon: Icons.lunch_dining_rounded,
      bubble: true,
    ),
    _DriftingParticle(
      xAnchor: 0.09,
      yPhase: 0.76,
      cyclesPerLoop: 1,
      swayFreq: 1,
      swayAmp: 15,
      rotBase: 0.20,
      rotAmp: 0.22,
      size: 18,
      opacityScale: 0.90,
      accentIndex: 2,
      kind: _MotifKind.glyph,
      icon: Icons.local_pizza_outlined,
      bubble: true,
    ),
    _DriftingParticle(
      xAnchor: 0.91,
      yPhase: 0.86,
      cyclesPerLoop: 1,
      swayFreq: 2,
      swayAmp: 14,
      rotBase: -0.12,
      rotAmp: 0.16,
      size: 18,
      opacityScale: 0.88,
      accentIndex: 1,
      kind: _MotifKind.glyph,
      icon: Icons.restaurant_rounded,
      bubble: true,
    ),
    _DriftingParticle(
      xAnchor: 0.30,
      yPhase: 0.14,
      cyclesPerLoop: 1,
      swayFreq: 1,
      swayAmp: 12,
      rotBase: -0.10,
      rotAmp: 0.15,
      size: 16,
      opacityScale: 0.65,
      accentIndex: 0,
      kind: _MotifKind.glyph,
      icon: Icons.shopping_bag_outlined,
      bubble: false,
    ),
    _DriftingParticle(
      xAnchor: 0.71,
      yPhase: 0.68,
      cyclesPerLoop: 1,
      swayFreq: 1,
      swayAmp: 13,
      rotBase: 0.14,
      rotAmp: 0.15,
      size: 16,
      opacityScale: 0.65,
      accentIndex: 2,
      kind: _MotifKind.glyph,
      icon: Icons.icecream_outlined,
      bubble: false,
    ),

    // Hand-crafted organic Bezier basil/produce leaves (slow snowflake-like drift)
    _DriftingParticle(
      xAnchor: 0.23,
      yPhase: 0.30,
      cyclesPerLoop: 2,
      swayFreq: 2,
      swayAmp: 20,
      rotBase: 0.45,
      rotAmp: 0.42,
      size: 16,
      opacityScale: 0.95,
      accentIndex: 0,
      kind: _MotifKind.leaf,
    ),
    _DriftingParticle(
      xAnchor: 0.78,
      yPhase: 0.37,
      cyclesPerLoop: 2,
      swayFreq: 1,
      swayAmp: 18,
      rotBase: -0.55,
      rotAmp: 0.38,
      size: 15,
      opacityScale: 0.90,
      accentIndex: 0,
      kind: _MotifKind.leaf,
    ),
    _DriftingParticle(
      xAnchor: 0.14,
      yPhase: 0.62,
      cyclesPerLoop: 2,
      swayFreq: 1,
      swayAmp: 19,
      rotBase: 0.80,
      rotAmp: 0.40,
      size: 14,
      opacityScale: 0.85,
      accentIndex: 0,
      kind: _MotifKind.leaf,
    ),
    _DriftingParticle(
      xAnchor: 0.83,
      yPhase: 0.04,
      cyclesPerLoop: 2,
      swayFreq: 2,
      swayAmp: 17,
      rotBase: -0.35,
      rotAmp: 0.44,
      size: 15,
      opacityScale: 0.88,
      accentIndex: 0,
      kind: _MotifKind.leaf,
    ),

    // Delicate 4-point freshness sparkles & soft bokeh dew orbs
    _DriftingParticle(
      xAnchor: 0.06,
      yPhase: 0.26,
      cyclesPerLoop: 2,
      swayFreq: 2,
      swayAmp: 10,
      rotBase: 0.0,
      rotAmp: 0.35,
      size: 8,
      opacityScale: 0.90,
      accentIndex: 2,
      kind: _MotifKind.sparkle,
    ),
    _DriftingParticle(
      xAnchor: 0.94,
      yPhase: 0.42,
      cyclesPerLoop: 2,
      swayFreq: 1,
      swayAmp: 11,
      rotBase: 0.2,
      rotAmp: 0.35,
      size: 9,
      opacityScale: 0.90,
      accentIndex: 1,
      kind: _MotifKind.sparkle,
    ),
    _DriftingParticle(
      xAnchor: 0.20,
      yPhase: 0.89,
      cyclesPerLoop: 2,
      swayFreq: 2,
      swayAmp: 9,
      rotBase: 0.1,
      rotAmp: 0.30,
      size: 7.5,
      opacityScale: 0.82,
      accentIndex: 0,
      kind: _MotifKind.sparkle,
    ),
    _DriftingParticle(
      xAnchor: 0.42,
      yPhase: 0.22,
      cyclesPerLoop: 1,
      swayFreq: 1,
      swayAmp: 18,
      rotBase: 0,
      rotAmp: 0,
      size: 22,
      opacityScale: 0.45,
      accentIndex: 0,
      kind: _MotifKind.bokeh,
    ),
    _DriftingParticle(
      xAnchor: 0.62,
      yPhase: 0.52,
      cyclesPerLoop: 1,
      swayFreq: 1,
      swayAmp: 20,
      rotBase: 0,
      rotAmp: 0,
      size: 26,
      opacityScale: 0.42,
      accentIndex: 1,
      kind: _MotifKind.bokeh,
    ),
    _DriftingParticle(
      xAnchor: 0.36,
      yPhase: 0.80,
      cyclesPerLoop: 1,
      swayFreq: 2,
      swayAmp: 16,
      rotBase: 0,
      rotAmp: 0,
      size: 18,
      opacityScale: 0.45,
      accentIndex: 2,
      kind: _MotifKind.bokeh,
    ),
  ];

  Color _accentColor(int index) {
    if (isDark) {
      return switch (index) {
        0 => const Color(0xFFFF8A4C), // Warm Culinary Orange
        1 => const Color(0xFFFBBF24), // Honey Amber
        _ => const Color(0xFF4ADE80), // Fresh Basil Green
      };
    }
    return switch (index) {
      0 => const Color(0xFFF26B21), // Warm Culinary Orange
      1 => const Color(0xFFD97706), // Honey Amber
      _ => const Color(0xFF4D7C0F), // Fresh Herb Green
    };
  }

  double _edgeFade(double yNorm) {
    const fadeZone = 0.12;
    if (yNorm < fadeZone) {
      final t = (yNorm / fadeZone).clamp(0.0, 1.0);
      return t * t * (3 - 2 * t);
    }
    if (yNorm > 1.0 - fadeZone) {
      final t = ((1.0 - yNorm) / fadeZone).clamp(0.0, 1.0);
      return t * t * (3 - 2 * t);
    }
    return 1.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final tau = progress * 2 * math.pi;

    // 1. Slow breathing atmospheric aurora orbs
    final tealOrbCenter = Offset(
      size.width * (0.16 + 0.06 * math.sin(tau)),
      size.height * (0.18 + 0.05 * math.cos(tau)),
    );
    final tealRadius = size.shortestSide * 0.56;
    canvas.drawCircle(
      tealOrbCenter,
      tealRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _accentColor(0).withValues(alpha: isDark ? 0.14 : 0.11),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: tealOrbCenter, radius: tealRadius),
        ),
    );

    final indigoOrbCenter = Offset(
      size.width * (0.84 + 0.05 * math.cos(tau)),
      size.height * (0.78 + 0.06 * math.sin(tau)),
    );
    final indigoRadius = size.shortestSide * 0.58;
    canvas.drawCircle(
      indigoOrbCenter,
      indigoRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _accentColor(1).withValues(alpha: isDark ? 0.15 : 0.09),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: indigoOrbCenter, radius: indigoRadius),
        ),
    );

    // 2. Drifting culinary, delivery & botanical motifs
    final baseAlpha = isDark ? 0.24 : 0.18;
    final verticalSpan = size.height + 96.0;

    for (final p in _particles) {
      final yNorm = (p.yPhase + progress * p.cyclesPerLoop) % 1.0;
      final fade = _edgeFade(yNorm);
      if (fade <= 0.01) continue;

      final phaseSeed = p.xAnchor * 11.3 + p.yPhase * 7.1;
      final dx = math.sin(tau * p.swayFreq + phaseSeed) * p.swayAmp;
      final x = p.xAnchor * size.width + dx;
      final y = -48.0 + yNorm * verticalSpan;
      final angle = p.rotBase + math.sin(tau * p.swayFreq + phaseSeed) * p.rotAmp;
      final alpha = (baseAlpha * p.opacityScale * fade).clamp(0.0, 1.0);
      final color = _accentColor(p.accentIndex);

      canvas.save();
      canvas.translate(x, y);
      if (angle != 0) {
        canvas.rotate(angle);
      }

      switch (p.kind) {
        case _MotifKind.bokeh:
          _paintBokeh(canvas, p.size, color, alpha);
        case _MotifKind.leaf:
          _paintOrganicLeaf(canvas, p.size, color, alpha);
        case _MotifKind.sparkle:
          _paintSparkle(canvas, p.size, color, alpha);
        case _MotifKind.glyph:
          _paintFoodGlyph(canvas, p.icon!, p.size, color, alpha, p.bubble);
      }

      canvas.restore();
    }
  }

  void _paintBokeh(Canvas canvas, double radius, Color color, double alpha) {
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha * 0.85),
            color.withValues(alpha: alpha * 0.18),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
    );
  }

  void _paintOrganicLeaf(
    Canvas canvas,
    double s,
    Color color,
    double alpha,
  ) {
    final path = Path()
      ..moveTo(0, -s)
      ..cubicTo(s * 0.82, -s * 0.55, s * 0.78, s * 0.52, 0, s)
      ..cubicTo(-s * 0.78, s * 0.52, -s * 0.82, -s * 0.55, 0, -s)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: alpha * 0.45)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25,
    );
    // Central leaf vein
    canvas.drawLine(
      Offset(0, -s * 0.72),
      Offset(0, s * 0.82),
      Paint()
        ..color = color.withValues(alpha: alpha * 0.85)
        ..strokeWidth = 1.0
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintSparkle(Canvas canvas, double r, Color color, double alpha) {
    final c = r * 0.26;
    final path = Path()
      ..moveTo(0, -r)
      ..quadraticBezierTo(c, -c, r, 0)
      ..quadraticBezierTo(c, c, 0, r)
      ..quadraticBezierTo(-c, c, -r, 0)
      ..quadraticBezierTo(-c, -c, 0, -r)
      ..close();

    canvas.drawPath(
      path,
      Paint()..color = color.withValues(alpha: alpha),
    );
  }

  void _paintFoodGlyph(
    Canvas canvas,
    IconData icon,
    double iconSize,
    Color color,
    double alpha,
    bool bubble,
  ) {
    if (bubble) {
      final boxRadius = iconSize * 0.96;
      final rect = Rect.fromCircle(center: Offset.zero, radius: boxRadius);
      final rrect = RRect.fromRectAndRadius(
        rect,
        Radius.circular(iconSize * 0.55),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = (isDark ? Colors.white : color)
              .withValues(alpha: alpha * (isDark ? 0.18 : 0.22)),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = color.withValues(alpha: alpha * 0.62)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
    }

    final tp = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: iconSize,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: color.withValues(alpha: (alpha * 1.35).clamp(0.0, 1.0)),
        ),
      ),
    )..layout();

    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant AmbientFoodPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isDark != isDark;
}

