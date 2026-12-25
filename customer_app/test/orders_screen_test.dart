import 'package:customer_app/core/network/api_client.dart';
import 'package:customer_app/core/storage/token_storage.dart';
import 'package:customer_app/models/customer_address_model.dart';
import 'package:customer_app/models/order_model.dart';
import 'package:customer_app/models/user_model.dart';
import 'package:customer_app/providers/auth_provider.dart';
import 'package:customer_app/providers/notification_provider.dart';
import 'package:customer_app/providers/order_provider.dart';
import 'package:customer_app/screens/orders/orders_screen.dart';
import 'package:customer_app/services/auth_service.dart';
import 'package:customer_app/services/notification_service.dart';
import 'package:customer_app/services/order_service.dart';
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

class _FakeOrderService extends OrderService {
  _FakeOrderService({required super.apiClient, List<OrderModel>? seed})
      : _orders = List<OrderModel>.from(seed ?? const []);

  final List<OrderModel> _orders;

  @override
  Future<List<OrderModel>> fetchOrders(String userId) async =>
      List<OrderModel>.from(_orders);
}

void main() {
  testWidgets(
      'OrdersScreen empty state on 390x844 (Light Mode) renders 3D illustration and feature pills cleanly',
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

    final orderProvider = OrderProvider(
      orderService: _FakeOrderService(apiClient: apiClient),
    );
    await orderProvider.loadOrders('cust-1');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: orderProvider),
        ],
        child: MaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: const Scaffold(body: OrdersScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No orders yet'), findsOneWidget);
    expect(find.text('Live Timelines'), findsOneWidget);
    expect(find.text('Multi-Supplier'), findsOneWidget);
  });

  testWidgets(
      'OrdersScreen populated feed on 390x844 (Dark Mode) renders 3D dashboard, timeline, filters, and opens OrderDetailScreen',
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

    final sampleOrders = [
      OrderModel(
        id: 'ord-1',
        orderNumber: 'ORD-2026-0101',
        totalAmount: 38500,
        deliveryAddress: 'KG 11 Ave, Kigali',
        deliveryPhone: '0788123456',
        overallStatus: 'shipped',
        paymentStatus: 'waiting_for_approval',
        paymentProvider: 'mtn_momo',
        createdAt: DateTime.utc(2026, 12, 24, 9, 30),
        subOrders: const [
          SubOrderModel(
            id: 'sub-1',
            subOrderNumber: 'ORD-2026-0101-S1',
            supplierId: 'sup-1',
            supplierName: 'Kigali Roasters',
            subtotal: 24000,
            status: 'shipped',
            items: [
              OrderItemModel(
                id: 'oi-1',
                productNameSnapshot: 'Bourbon Coffee',
                unitPrice: 12000,
                quantity: 2,
                lineTotal: 24000,
              ),
              OrderItemModel(
                id: 'oi-2',
                productNameSnapshot: 'Espresso Grind',
                unitPrice: 6000,
                quantity: 1,
                lineTotal: 6000,
              ),
            ],
          ),
          SubOrderModel(
            id: 'sub-2',
            subOrderNumber: 'ORD-2026-0101-S2',
            supplierId: 'sup-2',
            supplierName: 'Nyungwe Apiaries',
            subtotal: 14500,
            status: 'confirmed',
            items: [
              OrderItemModel(
                id: 'oi-3',
                productNameSnapshot: 'Forest Honey',
                unitPrice: 8500,
                quantity: 1,
                lineTotal: 8500,
              ),
              OrderItemModel(
                id: 'oi-4',
                productNameSnapshot: 'Beeswax Candle',
                unitPrice: 6000,
                quantity: 1,
                lineTotal: 6000,
              ),
            ],
          ),
        ],
      ),
      OrderModel(
        id: 'ord-2',
        orderNumber: 'ORD-2026-0098',
        totalAmount: 15000,
        deliveryAddress: 'KN 5 Rd, Kigali',
        deliveryPhone: '0730000001',
        overallStatus: 'delivered',
        paymentStatus: 'successful',
        paymentProvider: 'airtel_money',
        createdAt: DateTime.utc(2026, 12, 20, 14, 15),
        subOrders: const [
          SubOrderModel(
            id: 'sub-3',
            subOrderNumber: 'ORD-2026-0098-S1',
            supplierId: 'sup-1',
            supplierName: 'Kigali Roasters',
            subtotal: 15000,
            status: 'delivered',
            items: [
              OrderItemModel(
                id: 'oi-5',
                productNameSnapshot: 'Green Tea Box',
                unitPrice: 7500,
                quantity: 2,
                lineTotal: 15000,
              ),
            ],
          ),
        ],
      ),
    ];

    final orderProvider = OrderProvider(
      orderService: _FakeOrderService(
        apiClient: apiClient,
        seed: sampleOrders,
      ),
    );
    await orderProvider.loadOrders('cust-1');

    final notificationProvider = NotificationProvider(
      notificationService: NotificationService(apiClient: apiClient),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: orderProvider),
          ChangeNotifierProvider.value(value: notificationProvider),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: const Scaffold(body: OrdersScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Overview dashboard + both orders + +1 thumbnail overflow counter + timeline labels
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('ORD-2026-0101'), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('MTN MoMo'), findsOneWidget);
    expect(find.text('RWF 38,500'), findsOneWidget);

    // Filter chips meet 48dp touch height
    final unpaidChip = find.byKey(const ValueKey<String>('order-filter-unpaid'));
    expect(tester.getSize(unpaidChip).height, greaterThanOrEqualTo(48));

    // Filter by Delivered -> hides ORD-2026-0101 and shows ORD-2026-0098
    final deliveredChip =
        find.byKey(const ValueKey<String>('order-filter-delivered'));
    await tester.ensureVisible(deliveredChip);
    await tester.pumpAndSettle();
    await tester.tap(deliveredChip);
    await tester.pumpAndSettle();
    expect(find.text('ORD-2026-0101'), findsNothing);
    expect(find.text('ORD-2026-0098'), findsOneWidget);
    expect(find.text('Airtel Money'), findsOneWidget);
    expect(find.text('RWF 15,000'), findsOneWidget);

    // Tapping View details navigates cleanly to the 3D OrderDetailScreen
    await tester.tap(find.text('View details'));
    await tester.pumpAndSettle();
    expect(find.text('Fulfillment Status'), findsOneWidget);
    expect(find.text('Supplier Shipments'), findsOneWidget);
  });
}

