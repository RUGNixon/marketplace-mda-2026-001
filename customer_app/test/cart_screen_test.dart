import 'package:customer_app/core/network/api_client.dart';
import 'package:customer_app/core/storage/token_storage.dart';
import 'package:customer_app/models/cart_item_model.dart';
import 'package:customer_app/models/customer_address_model.dart';
import 'package:customer_app/models/user_model.dart';
import 'package:customer_app/providers/auth_provider.dart';
import 'package:customer_app/providers/cart_provider.dart';
import 'package:customer_app/screens/cart/cart_screen.dart';
import 'package:customer_app/screens/cart/widgets/cart_3d_widgets.dart';
import 'package:customer_app/services/auth_service.dart';
import 'package:customer_app/services/cart_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({
    required super.apiClient,
    this.restoredUser,
    this.hasToken = false,
  });

  final UserModel? restoredUser;
  final bool hasToken;

  @override
  Future<UserModel?> restoreSession() async => restoredUser;

  @override
  Future<bool> hasValidAccessToken() async => hasToken;

  @override
  Future<List<CustomerAddressModel>> fetchAddresses(String userId) async =>
      const [];
}

class _FakeCartService extends CartService {
  _FakeCartService({required super.apiClient, List<CartItemModel>? seed})
      : _items = List<CartItemModel>.from(seed ?? const []);

  List<CartItemModel> _items;

  @override
  Future<List<CartItemModel>> fetchCartItems(String userId) async =>
      List<CartItemModel>.from(_items);

  @override
  Future<List<CartItemModel>> updateQuantity({
    required String userId,
    required String itemId,
    required int quantity,
  }) async {
    _items = _items
        .map(
          (i) => i.id == itemId
              ? CartItemModel(
                  id: i.id,
                  productId: i.productId,
                  productName: i.productName,
                  price: i.price,
                  currency: i.currency,
                  quantity: quantity,
                  stockQuantity: i.stockQuantity,
                  unit: i.unit,
                  supplierId: i.supplierId,
                  supplierName: i.supplierName,
                  imageUrl: i.imageUrl,
                )
              : i,
        )
        .toList();
    return List<CartItemModel>.from(_items);
  }

  @override
  Future<List<CartItemModel>> removeItem({
    required String userId,
    required String itemId,
  }) async {
    _items = _items.where((i) => i.id != itemId).toList();
    return List<CartItemModel>.from(_items);
  }
}

void main() {
  testWidgets(
      'CartScreen empty state on 390x844 (Light Mode) renders 3D illustration, trust pills, and triggers Browse Products',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final apiClient = ApiClient(tokenStorage: TokenStorage());
    final authProvider = AuthProvider(
      authService: _FakeAuthService(
        apiClient: apiClient,
        restoredUser: const UserModel(
          id: 'cust-1',
          fullName: 'Alex Mugisha',
          email: 'alex@example.com',
          role: 'customer',
        ),
        hasToken: true,
      ),
    );
    await authProvider.initialize();

    final cartProvider = CartProvider(
      cartService: _FakeCartService(apiClient: apiClient),
    );
    await cartProvider.loadCart('cust-1');

    var browsed = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: cartProvider),
        ],
        child: MaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: CartScreen(
            showAppBar: true,
            onBrowseCatalog: () => browsed = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Shopping Cart'), findsOneWidget);
    expect(find.text('Empty'), findsOneWidget);
    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(find.text('Verified Stores'), findsOneWidget);
    expect(find.text('Mobile Money'), findsOneWidget);

    final cta = find.byType(CartTactileButton);
    expect(tester.getSize(cta).height, greaterThanOrEqualTo(48));
    await tester.tap(cta);
    await tester.pumpAndSettle();
    expect(browsed, isTrue);
  });

  testWidgets(
      'CartScreen populated multi-vendor layout on 390x844 (Dark Mode) groups suppliers, updates quantities, and removes items cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final apiClient = ApiClient(tokenStorage: TokenStorage());
    final authProvider = AuthProvider(
      authService: _FakeAuthService(
        apiClient: apiClient,
        restoredUser: const UserModel(
          id: 'cust-1',
          fullName: 'Alex Mugisha',
          email: 'alex@example.com',
          role: 'customer',
        ),
        hasToken: true,
      ),
    );
    await authProvider.initialize();

    final cartProvider = CartProvider(
      cartService: _FakeCartService(
        apiClient: apiClient,
        seed: const [
          CartItemModel(
            id: 'ci-1',
            productId: 'p-1',
            productName: 'Bourbon Specialty Coffee',
            price: 12000,
            quantity: 2,
            stockQuantity: 10,
            unit: 'bag',
            supplierId: 'sup-1',
            supplierName: 'Kigali Roasters',
          ),
          CartItemModel(
            id: 'ci-2',
            productId: 'p-2',
            productName: 'Wild Forest Honey',
            price: 8500,
            quantity: 1,
            stockQuantity: 3, // triggers low-stock warning badge
            unit: 'jar',
            supplierId: 'sup-2',
            supplierName: 'Nyungwe Apiaries',
          ),
        ],
      ),
    );
    await cartProvider.loadCart('cust-1');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: cartProvider),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: CartScreen(
            showAppBar: true,
            onBrowseCatalog: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Top bar + Multi-vendor overview + Supplier groupings + Low stock pill
    expect(find.text('3 items'), findsOneWidget);
    expect(find.text('2 Verified Suppliers • 3 Units'), findsOneWidget);
    expect(find.text('Kigali Roasters'), findsOneWidget);
    expect(find.text('Nyungwe Apiaries'), findsOneWidget);
    expect(find.text('Only 3 left'), findsOneWidget);

    // Dock shows 2 shipments, Mobile Money badges, and RWF 32,500 subtotal (2*12000 + 8500)
    expect(find.text('MTN MoMo'), findsOneWidget);
    expect(find.text('Airtel Money'), findsOneWidget);
    expect(find.text('2 shipments'), findsOneWidget);
    expect(find.text('Subtotal (3 items)'), findsOneWidget);
    expect(find.text('RWF 32,500'), findsOneWidget);

    // Interactive touch targets meet 48dp minimum
    expect(
      tester.getSize(find.byTooltip('Increase quantity').first).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byTooltip('Remove item').first).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(CartTactileButton)).height,
      greaterThanOrEqualTo(48),
    );

    // Increase quantity of first item (2 -> 3 => +12,000 => RWF 44,500)
    await tester.tap(find.byTooltip('Increase quantity').first);
    await tester.pumpAndSettle();
    expect(find.text('Subtotal (4 items)'), findsOneWidget);
    expect(find.text('RWF 44,500'), findsOneWidget);

    // Remove second supplier's item -> drops to 1 shipment and RWF 36,000
    final secondRemove = find.byTooltip('Remove item').last;
    await tester.ensureVisible(secondRemove);
    await tester.pumpAndSettle();
    await tester.tap(secondRemove);
    await tester.pumpAndSettle();

    expect(find.text('1 shipment'), findsOneWidget);
    expect(find.text('Subtotal (3 items)'), findsOneWidget);
    expect(find.text('RWF 36,000'), findsWidgets);
  });
}

