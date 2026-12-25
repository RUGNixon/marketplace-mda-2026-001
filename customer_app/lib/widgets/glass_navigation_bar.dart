import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_config.dart';

/// Frosted glassmorphism bottom navigation bar wrapping Material 3's
/// [NavigationBar] so native pressed ripples, pill indicator transitions, and
/// high-contrast active/clicked button color changes remain crystal clear.
class GlassNavigationBar extends StatelessWidget {
  const GlassNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final activeColor =
        isDark ? const Color(0xFFFF8A4C) : AppTheme.primaryDark;
    final inactiveColor =
        isDark ? const Color(0xFFB5A496) : AppTheme.muted;
    final indicatorFill = isDark
        ? const Color(0xFFF26B21).withValues(alpha: 0.28)
        : AppTheme.primary.withValues(alpha: 0.18);
    final indicatorBorder = isDark
        ? const Color(0xFFFF8A4C).withValues(alpha: 0.52)
        : AppTheme.primary.withValues(alpha: 0.42);
    final pressedOverlay = isDark
        ? const Color(0xFFF26B21).withValues(alpha: 0.24)
        : AppTheme.primary.withValues(alpha: 0.18);

    final glassTop = isDark
        ? const Color(0xFF281D16).withValues(alpha: 0.80)
        : AppTheme.surface.withValues(alpha: 0.82);
    final glassBottom = isDark
        ? const Color(0xFF1A120D).withValues(alpha: 0.68)
        : AppTheme.canvas.withValues(alpha: 0.68);
    final rimBorder = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.82);
    final outerHairline = isDark
        ? const Color(0xFF3E2F25).withValues(alpha: 0.75)
        : AppTheme.border.withValues(alpha: 0.85);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: outerHairline, width: 0.9),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.black : const Color(0xFF0F172A))
                  .withValues(alpha: isDark ? 0.46 : 0.12),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: isDark ? 0.12 : 0.07),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [glassTop, glassBottom],
                ),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: rimBorder, width: 1.2),
              ),
              child: Stack(
                children: [
                  // Top specular glass highlight sheen
                  Positioned(
                    top: 0,
                    left: 18,
                    right: 18,
                    height: 18,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white
                                  .withValues(alpha: isDark ? 0.14 : 0.52),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  NavigationBarTheme(
                    data: NavigationBarThemeData(
                      height: 68,
                      backgroundColor: Colors.transparent,
                      surfaceTintColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      elevation: 0,
                      indicatorColor: indicatorFill,
                      indicatorShape: StadiumBorder(
                        side: BorderSide(color: indicatorBorder, width: 1.15),
                      ),
                      overlayColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.pressed)) {
                          return pressedOverlay;
                        }
                        if (states.contains(WidgetState.hovered) ||
                            states.contains(WidgetState.focused)) {
                          return pressedOverlay.withValues(alpha: 0.10);
                        }
                        return Colors.transparent;
                      }),
                      iconTheme: WidgetStateProperty.resolveWith((states) {
                        final active = states.contains(WidgetState.selected) ||
                            states.contains(WidgetState.pressed);
                        return IconThemeData(
                          size: active ? 24.5 : 22.5,
                          color: active ? activeColor : inactiveColor,
                        );
                      }),
                      labelTextStyle: WidgetStateProperty.resolveWith((states) {
                        final active = states.contains(WidgetState.selected) ||
                            states.contains(WidgetState.pressed);
                        return TextStyle(
                          fontSize: 12,
                          fontWeight:
                              active ? FontWeight.w800 : FontWeight.w600,
                          color: active ? activeColor : inactiveColor,
                          letterSpacing: active ? -0.1 : 0,
                        );
                      }),
                    ),
                    child: NavigationBar(
                      backgroundColor: Colors.transparent,
                      surfaceTintColor: Colors.transparent,
                      elevation: 0,
                      selectedIndex: selectedIndex,
                      onDestinationSelected: (index) {
                        if (index != selectedIndex) {
                          HapticFeedback.selectionClick();
                        }
                        onDestinationSelected(index);
                      },
                      destinations: destinations,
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

/// Matching frosted glassmorphism [NavigationRail] for wide tablet/desktop viewports,
/// maintaining clear pressed & selected color states.
class GlassNavigationRail extends StatelessWidget {
  const GlassNavigationRail({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationRailDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final activeColor =
        isDark ? const Color(0xFFFF8A4C) : AppTheme.primaryDark;
    final inactiveColor =
        isDark ? const Color(0xFFB5A496) : AppTheme.muted;
    final indicatorFill = isDark
        ? const Color(0xFFF26B21).withValues(alpha: 0.28)
        : AppTheme.primary.withValues(alpha: 0.18);
    final indicatorBorder = isDark
        ? const Color(0xFFFF8A4C).withValues(alpha: 0.52)
        : AppTheme.primary.withValues(alpha: 0.42);
    final glassTop = isDark
        ? const Color(0xFF281D16).withValues(alpha: 0.80)
        : AppTheme.surface.withValues(alpha: 0.82);
    final glassBottom = isDark
        ? const Color(0xFF1A120D).withValues(alpha: 0.70)
        : AppTheme.canvas.withValues(alpha: 0.70);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : AppTheme.border.withValues(alpha: 0.90);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [glassTop, glassBottom],
            ),
            border: Border(right: BorderSide(color: border)),
          ),
          child: NavigationRailTheme(
            data: NavigationRailThemeData(
              backgroundColor: Colors.transparent,
              useIndicator: true,
              indicatorColor: indicatorFill,
              indicatorShape: StadiumBorder(
                side: BorderSide(color: indicatorBorder, width: 1.15),
              ),
              selectedIconTheme: IconThemeData(
                color: activeColor,
                size: 24.5,
              ),
              unselectedIconTheme: IconThemeData(
                color: inactiveColor,
                size: 22.5,
              ),
              selectedLabelTextStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: activeColor,
              ),
              unselectedLabelTextStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: inactiveColor,
              ),
            ),
            child: NavigationRail(
              backgroundColor: Colors.transparent,
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) {
                if (index != selectedIndex) {
                  HapticFeedback.selectionClick();
                }
                onDestinationSelected(index);
              },
              labelType: NavigationRailLabelType.all,
              destinations: destinations,
            ),
          ),
        ),
      ),
    );
  }
}

