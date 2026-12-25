import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_config.dart';

class _PromoSlideData {
  const _PromoSlideData({
    required this.eyebrow,
    required this.headline,
    required this.subtitle,
    required this.ctaLabel,
    required this.assetPath,
    required this.gradientColors,
    required this.circularFrame,
  });

  final String eyebrow;
  final String headline;
  final String subtitle;
  final String ctaLabel;
  final String assetPath;
  final List<Color> gradientColors;
  final bool circularFrame;
}

/// 3-slide animated food-delivery advertisement carousel for the Home screen.
/// Uses the bundled culinary photographs with smooth parallax/scale motion,
/// auto-advance on devices, manual swipe, and tappable indicator pills.
class HomePromoCarousel extends StatefulWidget {
  const HomePromoCarousel({
    super.key,
    required this.onExploreTap,
    this.forceAutoPlayInTests = false,
  });

  final VoidCallback onExploreTap;
  final bool forceAutoPlayInTests;

  static const List<_PromoSlideData> _slides = [
    _PromoSlideData(
      eyebrow: 'FRESH & CRAFTED DAILY',
      headline: 'Crave-Worthy Meals, Delivered Fast',
      subtitle:
          'Order freshly grilled burgers and local favorites straight to your door.',
      ctaLabel: 'Order Now',
      assetPath: 'assets/images/promo_1.jpg',
      gradientColors: [
        Color(0xFF2E1308),
        Color(0xFF8C2D0F),
        Color(0xFFE65C17),
      ],
      circularFrame: true,
    ),
    _PromoSlideData(
      eyebrow: 'MULTI-VENDOR MARKETPLACE',
      headline: 'Build Your Feast in One Cart',
      subtitle:
          'Combine meals and fresh picks from verified kitchens in one checkout.',
      ctaLabel: 'Explore Menus',
      assetPath: 'assets/images/promo_2.jpg',
      gradientColors: [
        Color(0xFF28140C),
        Color(0xFF7C2D12),
        Color(0xFFC2410C),
      ],
      circularFrame: false,
    ),
    _PromoSlideData(
      eyebrow: 'VERIFIED LOCAL KITCHENS',
      headline: 'Hot, Fresh & Ready When You Are',
      subtitle:
          'Pay seamlessly with MTN MoMo or Airtel Money and track every step live.',
      ctaLabel: 'Browse Catalog',
      assetPath: 'assets/images/promo_3.jpg',
      gradientColors: [
        Color(0xFF3B190B),
        Color(0xFF9A3412),
        Color(0xFFF26B21),
      ],
      circularFrame: true,
    ),
  ];

  @override
  State<HomePromoCarousel> createState() => _HomePromoCarouselState();
}

class _HomePromoCarouselState extends State<HomePromoCarousel> {
  late final PageController _pageController;
  Timer? _autoPlayTimer;
  int _activeIndex = 0;

  bool get _isAutomatedTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 1.0);
    _startAutoPlayIfAllowed();
  }

  void _startAutoPlayIfAllowed() {
    if (_isAutomatedTestBinding && !widget.forceAutoPlayInTests) return;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final next = (_activeIndex + 1) % HomePromoCarousel._slides.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 620),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _jumpToSlide(int index) {
    if (!_pageController.hasClients) return;
    HapticFeedback.selectionClick();
    _autoPlayTimer?.cancel();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeOutCubic,
    );
    _startAutoPlayIfAllowed();
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const slides = HomePromoCarousel._slides;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 210,
          child: PageView.builder(
            controller: _pageController,
            itemCount: slides.length,
            onPageChanged: (idx) {
              if (mounted) {
                setState(() => _activeIndex = idx);
              }
            },
            itemBuilder: (context, index) {
              final slide = slides[index];
              return AnimatedBuilder(
                animation: _pageController,
                builder: (context, child) {
                  double page = _activeIndex.toDouble();
                  if (_pageController.hasClients &&
                      _pageController.position.haveDimensions) {
                    page = _pageController.page ?? _activeIndex.toDouble();
                  }
                  final delta = (index - page).abs().clamp(0.0, 1.0);
                  final scale = 1.0 - (delta * 0.06);
                  final opacity = 1.0 - (delta * 0.28);

                  return Transform.scale(
                    scale: scale,
                    child: Opacity(
                      opacity: opacity,
                      child: child,
                    ),
                  );
                },
                child: _PromoSlideCard(
                  slide: slide,
                  onTapCta: widget.onExploreTap,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(slides.length, (index) {
            final selected = index == _activeIndex;
            return GestureDetector(
              onTap: () => _jumpToSlide(index),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  width: selected ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: selected ? AppTheme.primary : AppTheme.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _PromoSlideCard extends StatelessWidget {
  const _PromoSlideCard({
    required this.slide,
    required this.onTapCta,
  });

  final _PromoSlideData slide;
  final VoidCallback onTapCta;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: slide.gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.24),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Soft radial ambient glow behind the food photograph
            Positioned(
              right: -28,
              top: -24,
              child: Container(
                width: 185,
                height: 185,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFDE68A).withValues(alpha: 0.34),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: -20,
              bottom: -36,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppTheme.primary.withValues(alpha: 0.28),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Editorial left column
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.26),
                            ),
                          ),
                          child: Text(
                            slide.eyebrow,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFFFEFE5),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          slide.headline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18.5,
                            fontWeight: FontWeight.w900,
                            height: 1.15,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          slide.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontSize: 12,
                            height: 1.32,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: onTapCta,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            iconColor: Colors.white,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.45),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                          iconAlignment: IconAlignment.end,
                          label: Text(slide.ctaLabel),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Right-side culinary visual showcase
                  _PromoFoodVisual(
                    assetPath: slide.assetPath,
                    circularFrame: slide.circularFrame,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromoFoodVisual extends StatelessWidget {
  const _PromoFoodVisual({
    required this.assetPath,
    required this.circularFrame,
  });

  final String assetPath;
  final bool circularFrame;

  @override
  Widget build(BuildContext context) {
    if (circularFrame) {
      return Container(
        width: 122,
        height: 122,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.surface,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.88),
            width: 2.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.30),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipOval(
          child: Image.asset(
            assetPath,
            fit: BoxFit.cover,
          ),
        ),
      );
    }

    return Transform.rotate(
      angle: 0.04,
      child: Container(
        width: 118,
        height: 142,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.72),
            width: 2.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.34),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.asset(
            assetPath,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}

