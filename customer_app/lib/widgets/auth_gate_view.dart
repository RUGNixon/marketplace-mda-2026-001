import 'package:material_ui/material_ui.dart';

import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/widgets/auth_3d_widgets.dart';
import 'ambient_food_backdrop.dart';

/// Shared access gate for protected customer screens (Checkout, Order Details, etc.).
/// Prompts guests (or sessions missing a valid JWT token) to sign in or create an account
/// over the animated culinary & fresh-market ambient backdrop.
class AuthGateView extends StatelessWidget {
  const AuthGateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  void _openLogin(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  void _openRegister(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.bgTop, p.bgBottom],
        ),
      ),
      child: AmbientFoodBackdrop(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: p.cardSurface.withValues(alpha: p.isDark ? 0.94 : 0.96),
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
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [p.primary, p.secondary],
                          ),
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: p.primaryDeep.withValues(alpha: 0.36),
                              blurRadius: 0,
                              offset: const Offset(0, 5),
                            ),
                            BoxShadow(
                              color: p.primary.withValues(alpha: 0.26),
                              blurRadius: 18,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Icon(icon, size: 34, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      title,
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
                      subtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.8,
                        color: p.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Tactile3DButton(
                      label: 'Sign In',
                      icon: Icons.login_rounded,
                      onPressed: () => _openLogin(context),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () => _openRegister(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.ink,
                          backgroundColor: p.inputSurface,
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
            ),
          ),
        ),
      ),
    );
  }
}
