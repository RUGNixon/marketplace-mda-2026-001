import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/order_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/ambient_food_backdrop.dart';
import 'auth_validators.dart';
import 'widgets/auth_3d_widgets.dart';
import 'widgets/password_strength_panel.dart';

enum AuthMode { signIn, signUp }

/// Unified, responsive Sign In / Sign Up screen with tactile 3D elements,
/// smooth segmented toggle, real-time on-blur/on-submit validation,
/// haptic shake submit guard, and interactive Sign Up password guide.
class AuthFlowScreen extends StatefulWidget {
  const AuthFlowScreen({
    super.key,
    this.initialMode = AuthMode.signIn,
  });

  final AuthMode initialMode;

  @override
  State<AuthFlowScreen> createState() => _AuthFlowScreenState();
}

class _AuthFlowScreenState extends State<AuthFlowScreen> {
  late AuthMode _mode;

  // Controllers
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  // Focus nodes for smooth field chaining & on-blur validation
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  // GlobalKeys to scroll focused/invalid fields cleanly above the keyboard
  final _nameKey = GlobalKey();
  final _emailKey = GlobalKey();
  final _phoneKey = GlobalKey();
  final _passwordKey = GlobalKey();
  final _confirmKey = GlobalKey();

  // Visibility state
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _passwordGuideVisible = false;

  // Touched flags (for on-blur + immediate revalidation once touched)
  bool _nameTouched = false;
  bool _emailTouched = false;
  bool _passwordTouched = false;
  bool _confirmTouched = false;

  // Current inline errors
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;

  // Shake counter incremented on invalid submit
  int _shakeCount = 0;

  bool get _isSignUp => _mode == AuthMode.signUp;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _attachFocusListeners();
  }

  void _attachFocusListeners() {
    _nameFocus.addListener(() {
      if (_nameFocus.hasFocus) {
        _ensureVisible(_nameKey);
      } else {
        setState(() {
          _nameTouched = true;
          _nameError = AuthValidators.validateFullName(_nameCtrl.text);
        });
      }
    });

    _emailFocus.addListener(() {
      if (_emailFocus.hasFocus) {
        _ensureVisible(_emailKey);
      } else {
        setState(() {
          _emailTouched = true;
          _emailError = AuthValidators.validateEmail(_emailCtrl.text);
        });
      }
    });

    _phoneFocus.addListener(() {
      if (_phoneFocus.hasFocus) {
        _ensureVisible(_phoneKey);
      }
    });

    _passwordFocus.addListener(() {
      if (_passwordFocus.hasFocus) {
        if (_isSignUp && !_passwordGuideVisible) {
          setState(() => _passwordGuideVisible = true);
        }
        _ensureVisible(_passwordKey);
      } else {
        setState(() {
          _passwordTouched = true;
          _passwordError = _isSignUp
              ? AuthValidators.validateSignUpPassword(_passwordCtrl.text)
              : AuthValidators.validateSignInPassword(_passwordCtrl.text);
        });
      }
    });

    _confirmFocus.addListener(() {
      if (_confirmFocus.hasFocus) {
        _ensureVisible(_confirmKey);
      } else {
        setState(() {
          _confirmTouched = true;
          _confirmError = AuthValidators.validateConfirmPassword(
            _confirmCtrl.text,
            _passwordCtrl.text,
          );
        });
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _phoneFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  void _ensureVisible(GlobalKey key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = key.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.25,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _switchMode(bool toSignUp) {
    final nextMode = toSignUp ? AuthMode.signUp : AuthMode.signIn;
    if (nextMode == _mode) return;
    FocusScope.of(context).unfocus();
    context.read<AuthProvider>().clearError();
    setState(() {
      _mode = nextMode;
      _nameTouched = false;
      _emailTouched = false;
      _passwordTouched = false;
      _confirmTouched = false;
      _nameError = null;
      _emailError = null;
      _passwordError = null;
      _confirmError = null;
      _passwordGuideVisible = toSignUp && _passwordCtrl.text.isNotEmpty;
    });
  }

  void _onNameChanged(String value) {
    if (_nameTouched) {
      setState(() => _nameError = AuthValidators.validateFullName(value));
    }
  }

  void _onEmailChanged(String value) {
    if (_emailTouched) {
      setState(() => _emailError = AuthValidators.validateEmail(value));
    }
  }

  void _onPasswordChanged(String value) {
    setState(() {
      if (_isSignUp) {
        _passwordGuideVisible = true;
        if (_passwordTouched) {
          _passwordError = AuthValidators.validateSignUpPassword(value);
        }
        // Immediately reflect mismatch if Confirm Password already has text or was touched
        if (_confirmTouched || _confirmCtrl.text.isNotEmpty) {
          _confirmError = AuthValidators.validateConfirmPassword(
            _confirmCtrl.text,
            value,
          );
        }
      } else if (_passwordTouched) {
        _passwordError = AuthValidators.validateSignInPassword(value);
      }
    });
  }

  void _onConfirmChanged(String value) {
    setState(() {
      _confirmTouched = true;
      _confirmError = AuthValidators.validateConfirmPassword(
        value,
        _passwordCtrl.text,
      );
    });
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    auth.clearError();

    final nameErr =
        _isSignUp ? AuthValidators.validateFullName(_nameCtrl.text) : null;
    final emailErr = AuthValidators.validateEmail(_emailCtrl.text);
    final passwordErr = _isSignUp
        ? AuthValidators.validateSignUpPassword(_passwordCtrl.text)
        : AuthValidators.validateSignInPassword(_passwordCtrl.text);
    final confirmErr = _isSignUp
        ? AuthValidators.validateConfirmPassword(
            _confirmCtrl.text,
            _passwordCtrl.text,
          )
        : null;

    setState(() {
      if (_isSignUp) {
        _nameTouched = true;
        _confirmTouched = true;
        _passwordGuideVisible = true;
      }
      _emailTouched = true;
      _passwordTouched = true;
      _nameError = nameErr;
      _emailError = emailErr;
      _passwordError = passwordErr;
      _confirmError = confirmErr;
    });

    // Submit guard: shake + haptic feedback + focus first invalid field
    if (nameErr != null ||
        emailErr != null ||
        passwordErr != null ||
        confirmErr != null) {
      HapticFeedback.heavyImpact();
      setState(() => _shakeCount++);

      if (nameErr != null) {
        _nameFocus.requestFocus();
        _ensureVisible(_nameKey);
      } else if (emailErr != null) {
        _emailFocus.requestFocus();
        _ensureVisible(_emailKey);
      } else if (passwordErr != null) {
        _passwordFocus.requestFocus();
        _ensureVisible(_passwordKey);
      } else if (confirmErr != null) {
        _confirmFocus.requestFocus();
        _ensureVisible(_confirmKey);
      }
      return;
    }

    FocusScope.of(context).unfocus();

    if (!_isSignUp) {
      final ok = await auth.signIn(_emailCtrl.text, _passwordCtrl.text);
      if (!mounted) return;
      if (ok) {
        final uid = auth.user?.id;
        await Future.wait([
          context.read<CartProvider>().loadCart(uid),
          context.read<OrderProvider>().loadOrders(uid),
          context.read<NotificationProvider>().loadNotifications(uid),
        ]);
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      } else {
        HapticFeedback.mediumImpact();
        setState(() => _shakeCount++);
      }
      return;
    }

    final res = await auth.register(
      fullName: _nameCtrl.text,
      email: _emailCtrl.text,
      password: _passwordCtrl.text,
      phoneNumber: _phoneCtrl.text,
    );
    if (!mounted) return;

    if (res.needsEmailVerification) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Verify your email'),
          content: const Text(
            'Your account has been created. Please check your email inbox to confirm your address, then sign in.',
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                if (mounted) _switchMode(false);
              },
              child: const Text('Go to Sign In'),
            ),
          ],
        ),
      );
      return;
    }

    if (res.user != null) {
      final uid = res.user!.id;
      await Future.wait([
        context.read<CartProvider>().loadCart(uid),
        context.read<OrderProvider>().loadOrders(uid),
        context.read<NotificationProvider>().loadNotifications(uid),
      ]);
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } else if (auth.error != null) {
      HapticFeedback.mediumImpact();
      setState(() => _shakeCount++);
    }
  }

  Future<void> _submitSocial(SocialAuthProvider provider) async {
    FocusScope.of(context).unfocus();
    final auth = context.read<AuthProvider>();
    final ok = await auth.signInWithSocial(provider);
    if (!mounted) return;

    if (ok) {
      final uid = auth.user?.id;
      await Future.wait([
        context.read<CartProvider>().loadCart(uid),
        context.read<OrderProvider>().loadOrders(uid),
        context.read<NotificationProvider>().loadNotifications(uid),
      ]);
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } else if (auth.error != null) {
      HapticFeedback.mediumImpact();
      setState(() => _shakeCount++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final p = AuthPalette.of(context);
    final eval = AuthValidators.evaluatePassword(_passwordCtrl.text);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: p.bgBottom,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.bgTop, p.bgBottom],
          ),
        ),
        child: AmbientFoodBackdrop(
          child: SafeArea(
            child: Column(
            children: [
              // Clean minimal top bar with 48x48 back button when pushed
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 0),
                child: Row(
                  children: [
                    if (Navigator.of(context).canPop())
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: Material(
                          color: p.cardSurface.withValues(alpha: 0.9),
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
                      )
                    else
                      const SizedBox(height: 48),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: p.cardSurface.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: p.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.shield_rounded,
                            size: 14,
                            color: p.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Secure Auth',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Scrollable form body kept clear of on-screen keyboard
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Floating 3D isometric glassmorphic header
                          Auth3DHeroHeader(
                            isSignUp: _isSignUp,
                            title: _isSignUp
                                ? 'Join the Marketplace'
                                : 'Welcome back',
                            subtitle: _isSignUp
                                ? 'Create your customer account to save your cart and track orders.'
                                : 'Sign in to manage your cart, track orders, and check out faster.',
                          ),
                          const SizedBox(height: 20),

                          // Smooth 3D segmented toggle
                          AuthSegmentedToggle(
                            isSignUp: _isSignUp,
                            onChanged: _switchMode,
                          ),
                          const SizedBox(height: 18),

                          // Main 3D elevated form surface card
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: p.cardSurface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: p.border),
                              boxShadow: [
                                BoxShadow(
                                  color: p.shadowColor,
                                  blurRadius: 28,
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
                                if (auth.error != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: p.errorBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: p.error.withValues(alpha: 0.4),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.error_outline_rounded,
                                          size: 18,
                                          color: p.error,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            auth.error!,
                                            style: TextStyle(
                                              color: p.error,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],

                                // Sign Up: Full Name
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: _isSignUp
                                      ? Padding(
                                          key: _nameKey,
                                          padding:
                                              const EdgeInsets.only(bottom: 14),
                                          child: AuthTextField(
                                            controller: _nameCtrl,
                                            focusNode: _nameFocus,
                                            label: 'Full Name',
                                            hint: 'e.g., Alex Mugisha',
                                            prefixIcon:
                                                Icons.person_outline_rounded,
                                            errorText: _nameError,
                                            textCapitalization:
                                                TextCapitalization.words,
                                            autofillHints: const [
                                              AutofillHints.name,
                                            ],
                                            textInputAction:
                                                TextInputAction.next,
                                            onChanged: _onNameChanged,
                                            onSubmitted: (_) =>
                                                _emailFocus.requestFocus(),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),

                                // Email Address (both modes)
                                Container(
                                  key: _emailKey,
                                  child: AuthTextField(
                                    controller: _emailCtrl,
                                    focusNode: _emailFocus,
                                    label: 'Email Address',
                                    hint: 'name@domain.com',
                                    prefixIcon: Icons.email_outlined,
                                    errorText: _emailError,
                                    keyboardType: TextInputType.emailAddress,
                                    autofillHints: const [AutofillHints.email],
                                    textInputAction: TextInputAction.next,
                                    onChanged: _onEmailChanged,
                                    onSubmitted: (_) => _isSignUp
                                        ? _phoneFocus.requestFocus()
                                        : _passwordFocus.requestFocus(),
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // Sign Up: Optional Phone Number
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: _isSignUp
                                      ? Padding(
                                          key: _phoneKey,
                                          padding:
                                              const EdgeInsets.only(bottom: 14),
                                          child: AuthTextField(
                                            controller: _phoneCtrl,
                                            focusNode: _phoneFocus,
                                            label: 'Phone Number (Optional)',
                                            hint: 'e.g., 078xxxxxxx',
                                            prefixIcon: Icons.phone_outlined,
                                            keyboardType: TextInputType.phone,
                                            autofillHints: const [
                                              AutofillHints.telephoneNumber,
                                            ],
                                            textInputAction:
                                                TextInputAction.next,
                                            onSubmitted: (_) =>
                                                _passwordFocus.requestFocus(),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),

                                // Password (both modes)
                                Container(
                                  key: _passwordKey,
                                  child: AuthTextField(
                                    controller: _passwordCtrl,
                                    focusNode: _passwordFocus,
                                    label: 'Password',
                                    hint: _isSignUp
                                        ? 'Create a strong password'
                                        : 'Enter your password',
                                    prefixIcon: Icons.lock_outline_rounded,
                                    errorText: _passwordError,
                                    obscureText: _obscurePassword,
                                    showPasswordToggle: true,
                                    onToggleObscure: () => setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    ),
                                    autofillHints: [
                                      _isSignUp
                                          ? AutofillHints.newPassword
                                          : AutofillHints.password,
                                    ],
                                    textInputAction: _isSignUp
                                        ? TextInputAction.next
                                        : TextInputAction.done,
                                    onChanged: _onPasswordChanged,
                                    onSubmitted: (_) => _isSignUp
                                        ? _confirmFocus.requestFocus()
                                        : _submit(),
                                  ),
                                ),

                                // Sign Up: Live Interactive Password Strength & Guidance Panel
                                if (_isSignUp)
                                  PasswordStrengthPanel(
                                    evaluation: eval,
                                    visible: _passwordGuideVisible,
                                  ),

                                // Sign Up: Confirm Password
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: _isSignUp
                                      ? Padding(
                                          key: _confirmKey,
                                          padding:
                                              const EdgeInsets.only(top: 14),
                                          child: AuthTextField(
                                            controller: _confirmCtrl,
                                            focusNode: _confirmFocus,
                                            label: 'Confirm Password',
                                            hint: 'Re-enter your password',
                                            prefixIcon:
                                                Icons.lock_reset_rounded,
                                            errorText: _confirmError,
                                            obscureText: _obscureConfirm,
                                            showPasswordToggle: true,
                                            onToggleObscure: () => setState(
                                              () => _obscureConfirm =
                                                  !_obscureConfirm,
                                            ),
                                            textInputAction:
                                                TextInputAction.done,
                                            onChanged: _onConfirmChanged,
                                            onSubmitted: (_) => _submit(),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),

                                const SizedBox(height: 22),

                                // Thumb-friendly 3D tactile CTA button with shake guard
                                ShakeWidget(
                                  shakeCount: _shakeCount,
                                  child: Tactile3DButton(
                                    label: _isSignUp
                                        ? 'Create Account'
                                        : 'Sign In',
                                    icon: _isSignUp
                                        ? Icons.person_add_alt_1_rounded
                                        : Icons.login_rounded,
                                    loading: auth.busy &&
                                        auth.activeSocialProvider == null,
                                    disabled: auth.busy &&
                                        auth.activeSocialProvider != null,
                                    onPressed: _submit,
                                  ),
                                ),

                                const SizedBox(height: 18),

                                // Google & Apple Sign-In options
                                SocialAuthSection(
                                  loadingGoogle: auth.activeSocialProvider ==
                                      SocialAuthProvider.google,
                                  loadingApple: auth.activeSocialProvider ==
                                      SocialAuthProvider.apple,
                                  disabled: auth.busy,
                                  onGooglePressed: () =>
                                      _submitSocial(SocialAuthProvider.google),
                                  onApplePressed: () =>
                                      _submitSocial(SocialAuthProvider.apple),
                                ),

                                const SizedBox(height: 14),

                                // Ergonomic footer toggle link (Wrap avoids narrow overflows)
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      _isSignUp
                                          ? 'Already have an account?'
                                          : 'New here?',
                                      style: TextStyle(
                                        color: p.muted,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(48, 48),
                                        foregroundColor: p.primary,
                                      ),
                                      onPressed: () => _switchMode(!_isSignUp),
                                      child: Text(
                                        _isSignUp
                                            ? 'Sign In'
                                            : 'Create an account',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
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
            ],
          ),
          ),
        ),
      ),
    );
  }
}

