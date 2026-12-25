import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Cohesive 2-color accent palette (Teal + Indigo) over crisp neutral surfaces,
/// supporting both Light and Dark mode.
class AuthPalette {
  const AuthPalette._({
    required this.isDark,
    required this.bgTop,
    required this.bgBottom,
    required this.cardSurface,
    required this.inputSurface,
    required this.grooveSurface,
    required this.border,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.primaryDeep,
    required this.secondary,
    required this.secondarySoft,
    required this.error,
    required this.errorBg,
    required this.shadowColor,
    required this.highlightEdge,
  });

  final bool isDark;
  final Color bgTop;
  final Color bgBottom;
  final Color cardSurface;
  final Color inputSurface;
  final Color grooveSurface;
  final Color border;
  final Color ink;
  final Color muted;
  final Color primary;
  final Color primaryDeep;
  final Color secondary;
  final Color secondarySoft;
  final Color error;
  final Color errorBg;
  final Color shadowColor;
  final Color highlightEdge;

  factory AuthPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const AuthPalette._(
        isDark: true,
        bgTop: Color(0xFF17110D),
        bgBottom: Color(0xFF1F1611),
        cardSurface: Color(0xFF281D16),
        inputSurface: Color(0xFF211711),
        grooveSurface: Color(0xFF1A120D),
        border: Color(0xFF3E2F25),
        ink: Color(0xFFFAF6F0),
        muted: Color(0xFFB5A496),
        primary: Color(0xFFF26B21),
        primaryDeep: Color(0xFFC44D0E),
        secondary: Color(0xFFF59E0B),
        secondarySoft: Color(0xFF3A2411),
        error: Color(0xFFF87171),
        errorBg: Color(0xFF3B1219),
        shadowColor: Color(0x99000000),
        highlightEdge: Color(0x1FFFFFFF),
      );
    }
    return const AuthPalette._(
      isDark: false,
      bgTop: Color(0xFFFAF6F0),
      bgBottom: Color(0xFFFAF6F0),
      cardSurface: Color(0xFFFFFDFB),
      inputSurface: Color(0xFFFFFDFB),
      grooveSurface: Color(0xFFF3EBE0),
      border: Color(0xFFE9DED0),
      ink: Color(0xFF231811),
      muted: Color(0xFF786658),
      primary: Color(0xFFF26B21),
      primaryDeep: Color(0xFFC84E0E),
      secondary: Color(0xFFD97706),
      secondarySoft: Color(0xFFFFF3E6),
      error: Color(0xFFDC2626),
      errorBg: Color(0xFFFEF2F2),
      shadowColor: Color(0x16231811),
      highlightEdge: Color(0xDDFFFFFF),
    );
  }
}

/// Floating 3D isometric glassmorphic header illustration.
class Auth3DHeroHeader extends StatelessWidget {
  const Auth3DHeroHeader({
    super.key,
    required this.isSignUp,
    required this.title,
    required this.subtitle,
  });

  final bool isSignUp;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);

    return Column(
      children: [
        // 3D floating isometric badge stage
        SizedBox(
          height: 118,
          width: double.infinity,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Ambient glow behind 3D prism stack
              Positioned.fill(
                child: CustomPaint(
                  painter: _HeroGlowPainter(
                    primary: p.primary,
                    secondary: p.secondary,
                    isDark: p.isDark,
                  ),
                ),
              ),
              // Tilted back glassmorphic plate (left depth layer)
              Transform.translate(
                offset: const Offset(-42, 6),
                child: Transform.rotate(
                  angle: -0.22,
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          p.secondary.withValues(alpha: p.isDark ? 0.36 : 0.22),
                          p.secondary.withValues(alpha: p.isDark ? 0.14 : 0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: p.isDark ? 0.22 : 0.72),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: p.secondary.withValues(alpha: 0.24),
                          blurRadius: 16,
                          offset: const Offset(-4, 8),
                        ),
                      ],
                    ),
                    child: Icon(
                      isSignUp
                          ? Icons.auto_awesome_rounded
                          : Icons.verified_user_rounded,
                      color: p.isDark ? Colors.white : p.secondary,
                      size: 24,
                    ),
                  ),
                ),
              ),
              // Tilted back glassmorphic plate (right depth layer)
              Transform.translate(
                offset: const Offset(44, -8),
                child: Transform.rotate(
                  angle: 0.24,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          p.primary.withValues(alpha: p.isDark ? 0.42 : 0.26),
                          p.primary.withValues(alpha: p.isDark ? 0.16 : 0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: p.isDark ? 0.24 : 0.76),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: p.primary.withValues(alpha: 0.26),
                          blurRadius: 14,
                          offset: const Offset(4, 8),
                        ),
                      ],
                    ),
                    child: Icon(
                      isSignUp ? Icons.shield_outlined : Icons.key_rounded,
                      color: p.isDark ? Colors.white : p.primaryDeep,
                      size: 22,
                    ),
                  ),
                ),
              ),
              // Foreground floating 3D primary medallion
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                transitionBuilder: (child, anim) => ScaleTransition(
                  scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: Container(
                  key: ValueKey<bool>(isSignUp),
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [p.primary, p.secondary],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.55),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: p.primaryDeep.withValues(alpha: 0.38),
                        blurRadius: 0,
                        offset: const Offset(0, 6),
                      ),
                      BoxShadow(
                        color: p.secondary.withValues(alpha: 0.30),
                        blurRadius: 24,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // Soft inner top sheen highlight
                      Positioned(
                        top: 2,
                        left: 6,
                        right: 6,
                        height: 28,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white.withValues(alpha: 0.35),
                                Colors.white.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: Icon(
                          isSignUp
                              ? Icons.person_add_alt_1_rounded
                              : Icons.lock_open_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: Column(
            key: ValueKey<String>(title),
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  color: p.ink,
                  letterSpacing: -0.5,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.8,
                  color: p.muted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroGlowPainter extends CustomPainter {
  const _HeroGlowPainter({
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
      ).createShader(Rect.fromCircle(center: c.translate(-30, 0), radius: 85));
    canvas.drawCircle(c.translate(-30, 0), 85, p1);

    final p2 = Paint()
      ..shader = RadialGradient(
        colors: [
          secondary.withValues(alpha: isDark ? 0.28 : 0.18),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: c.translate(34, -4), radius: 82));
    canvas.drawCircle(c.translate(34, -4), 82, p2);
  }

  @override
  bool shouldRepaint(covariant _HeroGlowPainter old) =>
      old.primary != primary || old.secondary != secondary || old.isDark != isDark;
}

/// Smooth tactile 3D segmented toggle switching between Sign In and Sign Up.
class AuthSegmentedToggle extends StatelessWidget {
  const AuthSegmentedToggle({
    super.key,
    required this.isSignUp,
    required this.onChanged,
  });

  final bool isSignUp;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);

    return Container(
      height: 54,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: p.grooveSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / 2;
          return Stack(
            children: [
              // Raised sliding 3D thumb
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: isSignUp ? tabWidth : 0,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.highlightEdge),
                    boxShadow: [
                      BoxShadow(
                        color: p.shadowColor,
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _SegmentButton(
                      label: 'Sign In',
                      selected: !isSignUp,
                      palette: p,
                      onTap: () => onChanged(false),
                    ),
                  ),
                  Expanded(
                    child: _SegmentButton(
                      label: 'Sign Up',
                      selected: isSignUp,
                      palette: p,
                      onTap: () => onChanged(true),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AuthPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 48,
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? palette.ink : palette.muted,
              ),
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clean modern input field with 48dp+ touch targets, soft 3D surface styling,
/// focus ring, optional eye toggle, and plain-language inline error banner
/// (red border highlight + warning icon + helper message directly beneath).
class AuthTextField extends StatefulWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.hint,
    required this.prefixIcon,
    this.errorText,
    this.obscureText = false,
    this.showPasswordToggle = false,
    this.onToggleObscure,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final String hint;
  final IconData prefixIcon;
  final String? errorText;
  final bool obscureText;
  final bool showPasswordToggle;
  final VoidCallback? onToggleObscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focused = widget.focusNode.hasFocus;
    widget.focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant AuthTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocusChange);
      _focused = widget.focusNode.hasFocus;
      widget.focusNode.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChange);
    super.dispose();
  }

  void _onFocusChange() {
    if (!mounted) return;
    setState(() => _focused = widget.focusNode.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;

    final borderColor = hasError
        ? p.error
        : _focused
            ? p.primary
            : p.border;
    final borderWidth = hasError || _focused ? 1.8 : 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: hasError ? p.error : p.ink,
            ),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 52),
          decoration: BoxDecoration(
            color: p.inputSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: borderWidth),
            boxShadow: _focused
                ? [
                    BoxShadow(
                      color: (hasError ? p.error : p.primary)
                          .withValues(alpha: p.isDark ? 0.28 : 0.16),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: p.shadowColor.withValues(alpha: 0.03),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Row(
            children: [
              const SizedBox(width: 14),
              Icon(
                widget.prefixIcon,
                size: 20,
                color: hasError
                    ? p.error
                    : _focused
                        ? p.primary
                        : p.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: widget.focusNode,
                  obscureText: widget.obscureText,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  autofillHints: widget.autofillHints,
                  textCapitalization: widget.textCapitalization,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.ink,
                  ),
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    hintStyle: TextStyle(
                      color: p.muted.withValues(alpha: 0.78),
                      fontWeight: FontWeight.w400,
                      fontSize: 14.2,
                    ),
                    isDense: false,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              if (widget.showPasswordToggle)
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    tooltip: widget.obscureText ? 'Show password' : 'Hide password',
                    onPressed: widget.onToggleObscure,
                    icon: Icon(
                      widget.obscureText
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: p.muted,
                    ),
                  ),
                )
              else
                const SizedBox(width: 14),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: hasError
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1.5),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          size: 15,
                          color: p.error,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.errorText!,
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w600,
                            color: p.error,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// Primary 3D tactile CTA button with depth lip, inner top highlight sheen,
/// and push-down micro-interaction.
class Tactile3DButton extends StatefulWidget {
  const Tactile3DButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.disabled = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool disabled;
  final IconData? icon;

  @override
  State<Tactile3DButton> createState() => _Tactile3DButtonState();
}

class _Tactile3DButtonState extends State<Tactile3DButton> {
  bool _pressed = false;

  bool get _interactive => !widget.loading && widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final isMutedLook = widget.disabled || widget.onPressed == null;
    final depth = _pressed ? 1.0 : 5.0;

    return GestureDetector(
      onTapDown: _interactive ? (_) => setState(() => _pressed = true) : null,
      onTapUp: _interactive ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: _interactive ? () => setState(() => _pressed = false) : null,
      onTap: _interactive ? widget.onPressed : null,
      child: Semantics(
        button: true,
        enabled: !isMutedLook && !widget.loading,
        label: widget.label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          height: 54,
          transform: Matrix4.translationValues(0, _pressed ? 4 : 0, 0),
          decoration: BoxDecoration(
            gradient: isMutedLook
                ? LinearGradient(
                    colors: [
                      p.muted.withValues(alpha: 0.45),
                      p.muted.withValues(alpha: 0.35),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [p.primary, const Color(0xFFE55D14)],
                  ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: isMutedLook ? 0.14 : 0.32),
            ),
            boxShadow: isMutedLook
                ? null
                : [
                    BoxShadow(
                      color: p.primaryDeep.withValues(alpha: 0.52),
                      blurRadius: 0,
                      offset: Offset(0, depth),
                    ),
                    if (!_pressed)
                      BoxShadow(
                        color: p.primary.withValues(alpha: 0.32),
                        blurRadius: 18,
                        offset: const Offset(0, 10),
                      ),
                  ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Subtle top inner sheen
              if (!isMutedLook)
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
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon, color: Colors.white, size: 19),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      widget.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Triggers a crisp one-shot horizontal shake whenever [shakeCount] increments.
/// Safe for widget tests (never loops infinitely).
class ShakeWidget extends StatefulWidget {
  const ShakeWidget({
    super.key,
    required this.shakeCount,
    required this.child,
  });

  final int shakeCount;
  final Widget child;

  @override
  State<ShakeWidget> createState() => _ShakeWidgetState();
}

class _ShakeWidgetState extends State<ShakeWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
  }

  @override
  void didUpdateWidget(covariant ShakeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shakeCount != oldWidget.shakeCount && widget.shakeCount > 0) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        final dx = t == 0 || t == 1 ? 0.0 : math.sin(t * math.pi * 6) * 8 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Clean divider + tactile 3D "Continue with Google" and "Continue with Apple" buttons.
class SocialAuthSection extends StatelessWidget {
  const SocialAuthSection({
    super.key,
    required this.onGooglePressed,
    required this.onApplePressed,
    this.loadingGoogle = false,
    this.loadingApple = false,
    this.disabled = false,
  });

  final VoidCallback onGooglePressed;
  final VoidCallback onApplePressed;
  final bool loadingGoogle;
  final bool loadingApple;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final appleBg = p.isDark ? const Color(0xFFFAF6F0) : const Color(0xFF1A1411);
    final appleFg = p.isDark ? const Color(0xFF1A1411) : Colors.white;
    final appleLip =
        p.isDark ? const Color(0xFFD6CBBF) : const Color(0xFF090706);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Divider(color: p.border, thickness: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'or continue with',
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w700,
                  color: p.muted,
                  letterSpacing: 0.15,
                ),
              ),
            ),
            Expanded(child: Divider(color: p.border, thickness: 1)),
          ],
        ),
        const SizedBox(height: 14),
        _TactileSocialButton(
          key: const Key('social_google_button'),
          label: 'Continue with Google',
          backgroundColor: p.inputSurface,
          foregroundColor: p.ink,
          borderColor: p.border,
          lipColor: p.isDark ? const Color(0xFF140D09) : const Color(0xFFDFD3C3),
          loading: loadingGoogle,
          disabled: disabled,
          leading: const _GoogleLogoMark(size: 20),
          onPressed: onGooglePressed,
        ),
        const SizedBox(height: 11),
        _TactileSocialButton(
          key: const Key('social_apple_button'),
          label: 'Continue with Apple',
          backgroundColor: appleBg,
          foregroundColor: appleFg,
          borderColor: p.isDark ? p.border : const Color(0xFF2D241F),
          lipColor: appleLip,
          loading: loadingApple,
          disabled: disabled,
          leading: Icon(Icons.apple, size: 22, color: appleFg),
          onPressed: onApplePressed,
        ),
      ],
    );
  }
}

class _TactileSocialButton extends StatefulWidget {
  const _TactileSocialButton({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderColor,
    required this.lipColor,
    required this.leading,
    required this.onPressed,
    this.loading = false,
    this.disabled = false,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;
  final Color lipColor;
  final Widget leading;
  final VoidCallback onPressed;
  final bool loading;
  final bool disabled;

  @override
  State<_TactileSocialButton> createState() => _TactileSocialButtonState();
}

class _TactileSocialButtonState extends State<_TactileSocialButton> {
  bool _pressed = false;

  bool get _interactive => !widget.loading && !widget.disabled;

  @override
  Widget build(BuildContext context) {
    final depth = _pressed ? 1.0 : 3.5;

    return GestureDetector(
      onTapDown: _interactive ? (_) => setState(() => _pressed = true) : null,
      onTapUp: _interactive ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: _interactive ? () => setState(() => _pressed = false) : null,
      onTap: _interactive ? widget.onPressed : null,
      child: Semantics(
        button: true,
        enabled: _interactive,
        label: widget.label,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: widget.disabled && !widget.loading ? 0.58 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            height: 50,
            transform: Matrix4.translationValues(0, _pressed ? 2.5 : 0, 0),
            decoration: BoxDecoration(
              color: widget.backgroundColor,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: widget.borderColor, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: widget.lipColor,
                  blurRadius: 0,
                  offset: Offset(0, depth),
                ),
              ],
            ),
            child: Center(
              child: widget.loading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.3,
                        color: widget.foregroundColor,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        widget.leading,
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            widget.label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: widget.foregroundColor,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Crisp vector-painted 4-color Google "G" mark.
class _GoogleLogoMark extends StatelessWidget {
  const _GoogleLogoMark({this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.21;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top arc
    canvas.drawArc(rect, -math.pi * 0.78, math.pi * 0.56, false,
        arcPaint(const Color(0xFFEA4335)));
    // Yellow left arc
    canvas.drawArc(rect, math.pi * 0.78, math.pi * 0.44, false,
        arcPaint(const Color(0xFFFBBC05)));
    // Green bottom arc
    canvas.drawArc(rect, math.pi * 0.22, math.pi * 0.56, false,
        arcPaint(const Color(0xFF34A853)));
    // Blue right/lower-right arc
    canvas.drawArc(rect, -math.pi * 0.04, math.pi * 0.29, false,
        arcPaint(const Color(0xFF4285F4)));

    // Blue horizontal crossbar of the "G"
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    final barTop = size.height * 0.5 - stroke * 0.46;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.50,
          barTop,
          size.width * 0.46,
          stroke * 0.92,
        ),
        Radius.circular(stroke * 0.18),
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

