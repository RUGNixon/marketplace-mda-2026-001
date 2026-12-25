import 'package:customer_app/core/constants/app_config.dart';
import 'package:customer_app/core/network/api_client.dart';
import 'package:customer_app/core/storage/token_storage.dart';
import 'package:customer_app/providers/auth_provider.dart';
import 'package:customer_app/providers/cart_provider.dart';
import 'package:customer_app/providers/notification_provider.dart';
import 'package:customer_app/providers/order_provider.dart';
import 'package:customer_app/screens/auth/auth_flow_screen.dart';
import 'package:customer_app/screens/auth/auth_validators.dart';
import 'package:customer_app/screens/auth/widgets/auth_3d_widgets.dart';
import 'package:customer_app/services/auth_service.dart';
import 'package:customer_app/services/cart_service.dart';
import 'package:customer_app/services/notification_service.dart';
import 'package:customer_app/services/order_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Widget _wrapWithProviders({
  required Widget child,
  ThemeData? theme,
  OAuthLauncher? oauthLauncher,
}) {
  final apiClient = ApiClient(tokenStorage: TokenStorage());
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => AuthProvider(
          authService: AuthService(
            apiClient: apiClient,
            oauthLauncher: oauthLauncher,
          ),
        ),
      ),
      ChangeNotifierProvider(
        create: (_) => CartProvider(cartService: CartService(apiClient: apiClient)),
      ),
      ChangeNotifierProvider(
        create: (_) => OrderProvider(orderService: OrderService(apiClient: apiClient)),
      ),
      ChangeNotifierProvider(
        create: (_) => NotificationProvider(
          notificationService: NotificationService(apiClient: apiClient),
        ),
      ),
    ],
    child: MaterialApp(
      theme: theme ?? ThemeData.light(useMaterial3: true),
      home: child,
    ),
  );
}

void main() {
  test('AuthValidators enforces all Sign In and Sign Up rules and exact messages', () {
    // Full name
    expect(
      AuthValidators.validateFullName(''),
      'Please enter your full name (at least 2 characters)',
    );
    expect(
      AuthValidators.validateFullName('A'),
      'Please enter your full name (at least 2 characters)',
    );
    expect(
      AuthValidators.validateFullName('Alex 123'),
      'Please enter your full name (at least 2 characters)',
    );
    expect(AuthValidators.validateFullName('Alex Mugisha'), isNull);

    // Email
    expect(
      AuthValidators.validateEmail(''),
      'Enter a valid email address (e.g., alex@example.com)',
    );
    expect(
      AuthValidators.validateEmail('alex@invalid'),
      'Enter a valid email address (e.g., alex@example.com)',
    );
    expect(AuthValidators.validateEmail('alex@example.com'), isNull);

    // Sign In password
    expect(
      AuthValidators.validateSignInPassword(''),
      'Password is required to sign in',
    );
    expect(AuthValidators.validateSignInPassword('any'), isNull);

    // Confirm password
    expect(
      AuthValidators.validateConfirmPassword('Secret1!', 'Secret2!'),
      'Passwords do not match',
    );
    expect(
      AuthValidators.validateConfirmPassword('Secret1!', 'Secret1!'),
      isNull,
    );

    // Password strength transitions: Weak -> Fair -> Good -> Strong
    expect(AuthValidators.evaluatePassword('').level, PasswordStrengthLevel.none);
    expect(AuthValidators.evaluatePassword('abc').level, PasswordStrengthLevel.weak);
    expect(AuthValidators.evaluatePassword('Abc123').level, PasswordStrengthLevel.fair);
    expect(AuthValidators.evaluatePassword('Abcdefg1').level, PasswordStrengthLevel.good);
    final strong = AuthValidators.evaluatePassword('Abcdefg1!');
    expect(strong.level, PasswordStrengthLevel.strong);
    expect(strong.activeSegments, 4);
    expect(strong.showTip, isFalse);
    expect(strong.checklist.isAllSatisfied, isTrue);
  });

  testWidgets(
      'Sign In flow on 390x844 validates empty & malformed inputs, toggles password, and switches to Sign Up',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrapWithProviders(
        child: const AuthFlowScreen(initialMode: AuthMode.signIn),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);

    // Primary CTA meets 48dp+ touch target
    final ctaSize = tester.getSize(find.byType(Tactile3DButton));
    expect(ctaSize.height, greaterThanOrEqualTo(48));

    // Empty submit shows inline errors & focuses first invalid field
    await tester.tap(find.byType(Tactile3DButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid email address (e.g., alex@example.com)'),
      findsOneWidget,
    );
    expect(find.text('Password is required to sign in'), findsOneWidget);

    // Malformed email keeps error visible
    await tester.enterText(find.byType(TextField).first, 'bad-email');
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid email address (e.g., alex@example.com)'),
      findsOneWidget,
    );

    // Valid email clears error live
    await tester.enterText(find.byType(TextField).first, 'alex@example.com');
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid email address (e.g., alex@example.com)'),
      findsNothing,
    );

    // Password eye toggle switches obscureText
    final passwordFieldBefore =
        tester.widget<TextField>(find.byType(TextField).last);
    expect(passwordFieldBefore.obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    final passwordFieldAfter =
        tester.widget<TextField>(find.byType(TextField).last);
    expect(passwordFieldAfter.obscureText, isFalse);

    // Smooth segmented toggle switches to Sign Up
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Join the Marketplace'), findsOneWidget);
  });

  testWidgets(
      'Sign Up flow on 390x844 (Dark Mode) shows live password guide Weak->Fair->Good->Strong and checks mismatched passwords',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrapWithProviders(
        theme: ThemeData.dark(useMaterial3: true),
        child: const AuthFlowScreen(initialMode: AuthMode.signUp),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Join the Marketplace'), findsOneWidget);

    // Submit empty form shows all required inline errors cleanly
    await tester.ensureVisible(find.byType(Tactile3DButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Tactile3DButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Please enter your full name (at least 2 characters)'),
      findsOneWidget,
    );
    expect(
      find.text('Enter a valid email address (e.g., alex@example.com)'),
      findsOneWidget,
    );
    expect(find.text('Passwords do not match'), findsOneWidget);

    // Fill valid name and email
    await tester.enterText(find.byType(TextField).at(0), 'Alex Mugisha');
    await tester.enterText(find.byType(TextField).at(1), 'alex@example.com');
    await tester.pumpAndSettle();

    // Focus password field (index 3: Name, Email, Phone, Password, Confirm)
    final passwordField = find.byType(TextField).at(3);
    await tester.ensureVisible(passwordField);
    await tester.tap(passwordField);
    await tester.pumpAndSettle();

    // Password guidance panel & smart tip appear
    expect(find.text('Password strength'), findsOneWidget);
    expect(find.text('At least 8 characters long'), findsOneWidget);
    expect(find.text(PasswordEvaluation.smartTip), findsOneWidget);

    // Weak
    await tester.enterText(passwordField, 'abc');
    await tester.pumpAndSettle();
    expect(find.text('Weak'), findsOneWidget);

    // Fair
    await tester.enterText(passwordField, 'Abc123');
    await tester.pumpAndSettle();
    expect(find.text('Fair'), findsOneWidget);

    // Good
    await tester.enterText(passwordField, 'Abcdefg1');
    await tester.pumpAndSettle();
    expect(find.text('Good'), findsOneWidget);

    // Strong -> Smart Tip disappears
    await tester.enterText(passwordField, 'Abcdefg1!');
    await tester.pumpAndSettle();
    expect(find.text('Strong'), findsOneWidget);
    expect(find.text(PasswordEvaluation.smartTip), findsNothing);

    // Mismatched confirm password immediately shows error
    final confirmField = find.byType(TextField).at(4);
    await tester.ensureVisible(confirmField);
    await tester.enterText(confirmField, 'Abcdefg1?');
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsOneWidget);

    // Matching confirm password immediately clears error
    await tester.enterText(confirmField, 'Abcdefg1!');
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsNothing);
  });

  test('AuthService builds valid PKCE authorize URIs for Google and Apple', () {
    final verifier = AuthService.generatePkceVerifier();
    final challenge = AuthService.generatePkceChallenge(verifier);
    expect(verifier.length, greaterThanOrEqualTo(43));
    expect(challenge.length, greaterThanOrEqualTo(43));
    expect(verifier.contains('='), isFalse);
    expect(challenge.contains('='), isFalse);

    final googleUri = AuthService.buildOAuthAuthorizeUri(
      provider: SocialAuthProvider.google,
      codeChallenge: challenge,
    );
    expect(googleUri.path, '/auth/v1/authorize');
    expect(googleUri.queryParameters['provider'], 'google');
    expect(googleUri.queryParameters['redirect_to'], AppConfig.oauthRedirectUrl);
    expect(googleUri.queryParameters['code_challenge'], challenge);
    expect(googleUri.queryParameters['code_challenge_method'], 's256');
    expect(googleUri.queryParameters['prompt'], 'select_account');

    final appleUri = AuthService.buildOAuthAuthorizeUri(
      provider: SocialAuthProvider.apple,
      codeChallenge: challenge,
    );
    expect(appleUri.queryParameters['provider'], 'apple');
    expect(appleUri.queryParameters['code_challenge_method'], 's256');
    expect(appleUri.queryParameters.containsKey('prompt'), isFalse);
  });

  testWidgets(
      'Google and Apple sign-in options render cleanly, meet 48dp target, and handle cancel & provider errors',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final launchedUrls = <String>[];
    var nextAction = 'cancel';

    await tester.pumpWidget(
      _wrapWithProviders(
        oauthLauncher: ({required url, required callbackUrlScheme}) async {
          launchedUrls.add(url);
          expect(callbackUrlScheme, AppConfig.oauthCallbackScheme);
          if (nextAction == 'cancel') {
            throw PlatformException(code: 'CANCELED', message: 'User canceled');
          }
          return '${AppConfig.oauthRedirectUrl}?error=validation_failed&error_description=Unsupported+provider:+provider+is+not+enabled';
        },
        child: const AuthFlowScreen(initialMode: AuthMode.signIn),
      ),
    );
    await tester.pumpAndSettle();

    final googleBtn = find.byKey(const Key('social_google_button'));
    final appleBtn = find.byKey(const Key('social_apple_button'));
    expect(googleBtn, findsOneWidget);
    expect(appleBtn, findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with Apple'), findsOneWidget);

    expect(tester.getSize(googleBtn).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(appleBtn).height, greaterThanOrEqualTo(48));

    // Tapping Google and canceling does not show an error banner
    await tester.ensureVisible(googleBtn);
    await tester.tap(googleBtn);
    await tester.pumpAndSettle();
    expect(launchedUrls.last, contains('provider=google'));
    expect(find.byIcon(Icons.error_outline_rounded), findsNothing);

    // Tapping Apple when provider isn't enabled shows clear guidance
    nextAction = 'provider_disabled';
    await tester.ensureVisible(appleBtn);
    await tester.tap(appleBtn);
    await tester.pumpAndSettle();
    expect(launchedUrls.last, contains('provider=apple'));
    expect(
      find.textContaining('Apple sign-in is not yet enabled on the server'),
      findsOneWidget,
    );
  });
}

