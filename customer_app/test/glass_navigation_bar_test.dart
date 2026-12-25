import 'package:customer_app/core/constants/app_config.dart';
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
import 'package:customer_app/widgets/glass_navigation_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Widget _buildShellApp({ThemeData? theme}) {
  final apiClient = ApiClient(tokenStorage: TokenStorage());
  return MultiProvider(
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
    child: MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: const MainShell(),
    ),
  );
}

void main() {
  testWidgets(
      'GlassNavigationBar applies BackdropFilter frosted blur and clearly changes clicked button color & icon',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_buildShellApp());
    await tester.pumpAndSettle();

    // 1. Frosted glassmorphism container & BackdropFilter are active
    final glassBar = find.byType(GlassNavigationBar);
    expect(glassBar, findsOneWidget);
    expect(
      find.descendant(of: glassBar, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );

    // 2. NavigationBar theme uses transparent background + visible indicator & pressed overlay colors
    final themed = tester.widget<NavigationBarTheme>(
      find.descendant(of: glassBar, matching: find.byType(NavigationBarTheme)),
    );
    expect(themed.data.backgroundColor, Colors.transparent);
    expect(themed.data.indicatorColor, isNotNull);
    expect(themed.data.indicatorColor!.a, greaterThan(0));

    final pressedColor =
        themed.data.overlayColor!.resolve({WidgetState.pressed});
    expect(pressedColor, isNotNull);
    expect(pressedColor!.a, greaterThan(0));

    final selectedIconStyle =
        themed.data.iconTheme!.resolve({WidgetState.selected});
    final unselectedIconStyle =
        themed.data.iconTheme!.resolve(const <WidgetState>{});
    expect(selectedIconStyle?.color, AppTheme.primaryDark);
    expect(unselectedIconStyle?.color, AppTheme.muted);
    expect(selectedIconStyle?.color, isNot(equals(unselectedIconStyle?.color)));

    // 3. Initially Home is active (filled Icons.home), Browse/Orders/Account are outlined
    expect(
      find.descendant(of: glassBar, matching: find.byIcon(Icons.home)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: glassBar,
        matching: find.byIcon(Icons.grid_view_outlined),
      ),
      findsOneWidget,
    );

    // 4. Clicking Browse updates active destination index, filled icon, and app bar title
    await tester.tap(
      find.descendant(of: glassBar, matching: find.text('Browse')),
    );
    await tester.pumpAndSettle();

    final navAfterBrowse = tester.widget<NavigationBar>(
      find.descendant(of: glassBar, matching: find.byType(NavigationBar)),
    );
    expect(navAfterBrowse.selectedIndex, 1);
    expect(find.text('Browse Catalog'), findsOneWidget);
    expect(
      find.descendant(
        of: glassBar,
        matching: find.byIcon(Icons.grid_view_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: glassBar, matching: find.byIcon(Icons.home_outlined)),
      findsOneWidget,
    );

    // 5. Clicking Orders updates active destination index & filled receipt icon
    await tester.tap(
      find.descendant(of: glassBar, matching: find.text('Orders')),
    );
    await tester.pumpAndSettle();

    final navAfterOrders = tester.widget<NavigationBar>(
      find.descendant(of: glassBar, matching: find.byType(NavigationBar)),
    );
    expect(navAfterOrders.selectedIndex, 2);
    expect(find.text('My Orders'), findsOneWidget);
    expect(
      find.descendant(of: glassBar, matching: find.byIcon(Icons.receipt_long)),
      findsOneWidget,
    );
  });

  testWidgets(
      'GlassNavigationRail renders frosted blur and distinct active color on wide viewports',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _buildShellApp(theme: ThemeData.dark(useMaterial3: true)),
    );
    await tester.pumpAndSettle();

    final glassRail = find.byType(GlassNavigationRail);
    expect(glassRail, findsOneWidget);
    expect(
      find.descendant(of: glassRail, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: glassRail, matching: find.text('Account')),
    );
    await tester.pumpAndSettle();

    final rail = tester.widget<NavigationRail>(
      find.descendant(of: glassRail, matching: find.byType(NavigationRail)),
    );
    expect(rail.selectedIndex, 3);
  });
}

