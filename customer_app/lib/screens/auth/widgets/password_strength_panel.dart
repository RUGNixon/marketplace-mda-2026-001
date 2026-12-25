import 'package:material_ui/material_ui.dart';

import '../auth_validators.dart';
import 'auth_3d_widgets.dart';

/// Interactive Password Strength & Guidance Panel displayed below the
/// Sign Up password input once the user focuses on or edits the field.
class PasswordStrengthPanel extends StatelessWidget {
  const PasswordStrengthPanel({
    super.key,
    required this.evaluation,
    required this.visible,
  });

  final PasswordEvaluation evaluation;
  final bool visible;

  Color _levelColor(PasswordStrengthLevel level, AuthPalette p) {
    switch (level) {
      case PasswordStrengthLevel.weak:
        return const Color(0xFFEF4444); // Red
      case PasswordStrengthLevel.fair:
        return const Color(0xFFF59E0B); // Amber
      case PasswordStrengthLevel.good:
        return const Color(0xFF3B82F6); // Blue
      case PasswordStrengthLevel.strong:
        return const Color(0xFF10B981); // Emerald
      case PasswordStrengthLevel.none:
        return p.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final activeColor = _levelColor(evaluation.level, p);
    final inactiveTrack = p.isDark
        ? const Color(0xFF3E2F25)
        : const Color(0xFFE9DED0);
    final checklist = evaluation.checklist;

    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: visible
          ? Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.isDark
                      ? const Color(0xFF211711)
                      : const Color(0xFFFFFDFB),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: evaluation.isStrong
                        ? const Color(0xFF10B981).withValues(alpha: 0.55)
                        : p.border,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: p.shadowColor.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Strength header + animated label
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Password strength',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            evaluation.label.isEmpty
                                ? 'Not started'
                                : evaluation.label,
                            key: ValueKey<String>(evaluation.label),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: activeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Animated 4-segment progress meter
                    Row(
                      children: List.generate(4, (index) {
                        final filled = index < evaluation.activeSegments;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(right: index < 3 ? 6 : 0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              height: 7,
                              decoration: BoxDecoration(
                                color: filled ? activeColor : inactiveTrack,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: filled
                                    ? [
                                        BoxShadow(
                                          color: activeColor
                                              .withValues(alpha: 0.35),
                                          blurRadius: 6,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),

                    // Live requirement checklist
                    _ChecklistRow(
                      label: 'At least 8 characters long',
                      satisfied: checklist.hasMinLength,
                      palette: p,
                    ),
                    const SizedBox(height: 6),
                    _ChecklistRow(
                      label: 'Contains at least 1 uppercase letter (A–Z)',
                      satisfied: checklist.hasUppercase,
                      palette: p,
                    ),
                    const SizedBox(height: 6),
                    _ChecklistRow(
                      label: 'Contains at least 1 lowercase letter (a–z)',
                      satisfied: checklist.hasLowercase,
                      palette: p,
                    ),
                    const SizedBox(height: 6),
                    _ChecklistRow(
                      label: 'Contains at least 1 number (0–9)',
                      satisfied: checklist.hasNumber,
                      palette: p,
                    ),
                    const SizedBox(height: 6),
                    _ChecklistRow(
                      label: 'Contains at least 1 special character (!@#\$%^&*)',
                      satisfied: checklist.hasSpecialChar,
                      palette: p,
                    ),

                    // Smart tip (hidden smoothly once Strong is reached)
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: evaluation.showTip
                          ? Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: p.secondarySoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: p.secondary.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.lightbulb_outline_rounded,
                                      size: 16,
                                      color: p.secondary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        PasswordEvaluation.smartTip,
                                        style: TextStyle(
                                          fontSize: 11.8,
                                          height: 1.38,
                                          color: p.isDark
                                              ? const Color(0xFFFFEFE5)
                                              : const Color(0xFF7C2D12),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({
    required this.label,
    required this.satisfied,
    required this.palette,
  });

  final String label;
  final bool satisfied;
  final AuthPalette palette;

  static const _emerald = Color(0xFF10B981);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: satisfied
                ? _emerald
                : (palette.isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFE2E8F0)),
            shape: BoxShape.circle,
          ),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            scale: satisfied ? 1.0 : 0.65,
            child: Icon(
              satisfied ? Icons.check_rounded : Icons.circle,
              size: satisfied ? 12 : 5,
              color: satisfied ? Colors.white : palette.muted,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: satisfied ? FontWeight.w700 : FontWeight.w500,
              color: satisfied
                  ? (palette.isDark
                      ? const Color(0xFF6EE7B7)
                      : const Color(0xFF047857))
                  : palette.muted,
            ),
            child: Text(label),
          ),
        ),
      ],
    );
  }
}

