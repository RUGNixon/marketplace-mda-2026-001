import 'package:customer_app/core/network/api_client.dart';
import 'package:customer_app/core/storage/token_storage.dart';
import 'package:customer_app/providers/auth_provider.dart';
import 'package:customer_app/providers/cart_provider.dart';
import 'package:customer_app/providers/catalog_provider.dart';
import 'package:customer_app/providers/notification_provider.dart';
import 'package:customer_app/providers/order_provider.dart';
import 'package:customer_app/screens/main_shell.dart';
import 'package:customer_app/services/auth_service.dart';
import 'package:customer_app/services/cart_service.dart';
import 'package:customer_app/services/catalog_service.dart';
import 'package:customer_app/services/notification_service.dart';
import 'package:customer_app/services/order_service.dart';
import 'package:customer_app/widgets/ambient_food_backdrop.dart';
import 'package:customer_app/widgets/auth_gate_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
      'AmbientFoodBackdrop smoothly advances animation progress and respects OS Reduce Motion',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const Scaffold(
          body: AmbientFoodBackdrop(
            forceAnimateInTests: true,
            child: Center(child: Text('Foreground Card')),
          ),
        ),
      ),
    );

    final canvasFinder =
        find.byKey(const ValueKey<String>('ambient-food-canvas'));
    expect(canvasFinder, findsOneWidget);

    final p0 = (tester.widget<CustomPaint>(canvasFinder).painter!
            as AmbientFoodPainter)
        .progress;

    await tester.pump(const Duration(seconds: 4));
    final p1 = (tester.widget<CustomPaint>(canvasFinder).painter!
            as AmbientFoodPainter)
        .progress;
    expect(p1, isNot(equals(p0)));

    // Enable Reduce Motion -> animation stops advancing
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: const Scaffold(
            body: AmbientFoodBackdrop(
              forceAnimateInTests: true,
              child: Center(child: Text('Foreground Card')),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final paused0 = (tester.widget<CustomPaint>(canvasFinder).painter!
            as AmbientFoodPainter)
        .progress;
    await tester.pump(const Duration(seconds: 3));
    final paused1 = (tester.widget<CustomPaint>(canvasFinder).painter!
            as AmbientFoodPainter)
        .progress;
    expect(paused1, equals(paused0));
  });

  testWidgets(
      'AmbientFoodBackdrop renders on every guest sign-in prompt screen and on the Sign In / Sign Up screen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final apiClient = ApiClient(tokenStorage: TokenStorage());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) =>
                AuthProvider(authService: AuthService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider(
            create: (_) => CatalogProvider(
              catalogService: CatalogService(apiClient: apiClient),
            ),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                CartProvider(cartService: CartService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                OrderProvider(orderService: OrderService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider(
            create: (_) => NotificationProvider(
              notificationService: NotificationService(apiClient: apiClient),
            ),
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );

    // 1. Orders guest prompt screen renders AmbientFoodBackdrop
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to track orders'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('ambient-food-canvas')),
      findsOneWidget,
    );

    // 2. Account guest prompt screen renders AmbientFoodBackdrop
    await tester.tap(find.text('Account').last);
    await tester.pumpAndSettle();
    expect(find.text('Sign in to your account'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('ambient-food-canvas')),
      findsOneWidget,
    );

    // 3. Cart guest prompt screen renders AmbientFoodBackdrop
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to view your cart'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('ambient-food-canvas')),
      findsOneWidget,
    );

    // 4. Actual Sign In screen renders AmbientFoodBackdrop
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('ambient-food-canvas')),
      findsOneWidget,
    );
  });

  testWidgets('AuthGateView renders AmbientFoodBackdrop behind its 3D card',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AuthGateView(
            icon: Icons.lock_outline,
            title: 'Sign in to check out',
            subtitle: 'Please sign in first.',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign in to check out'), findsOneWidget);
    expect(find.byType(AmbientFoodBackdrop), findsOneWidget);
  });
}

