import 'package:customer_app/core/network/api_client.dart';
import 'package:customer_app/core/storage/token_storage.dart';
import 'package:customer_app/models/customer_address_model.dart';
import 'package:customer_app/models/order_model.dart';
import 'package:customer_app/models/user_model.dart';
import 'package:customer_app/providers/auth_provider.dart';
import 'package:customer_app/providers/cart_provider.dart';
import 'package:customer_app/providers/notification_provider.dart';
import 'package:customer_app/providers/order_provider.dart';
import 'package:customer_app/screens/auth/profile_screen.dart';
import 'package:customer_app/screens/orders/order_detail_screen.dart';
import 'package:customer_app/services/auth_service.dart';
import 'package:customer_app/services/cart_service.dart';
import 'package:customer_app/services/notification_service.dart';
import 'package:customer_app/services/order_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _MemoryAddressAuthService extends AuthService {
  _MemoryAddressAuthService({
    required super.apiClient,
    required this.currentUser,
    List<CustomerAddressModel>? initialAddresses,
  }) : _addresses =
            List<CustomerAddressModel>.from(initialAddresses ?? const []);

  final UserModel currentUser;
  List<CustomerAddressModel> _addresses;
  int _seq = 100;

  @override
  Future<UserModel?> restoreSession() async => currentUser;

  @override
  Future<bool> hasValidAccessToken() async => true;

  @override
  Future<List<CustomerAddressModel>> fetchAddresses(String userId) async =>
      List<CustomerAddressModel>.from(_addresses);

  @override
  Future<CustomerAddressModel> saveAddress({
    required String userId,
    required String label,
    required String recipientName,
    required String phoneNumber,
    required String addressLine,
    String? city,
    String? district,
    String? deliveryNotes,
    bool isDefault = false,
  }) async {
    if (isDefault) {
      _addresses = _addresses
          .map(
            (a) => CustomerAddressModel(
              id: a.id,
              label: a.label,
              recipientName: a.recipientName,
              phoneNumber: a.phoneNumber,
              addressLine: a.addressLine,
              city: a.city,
              district: a.district,
              deliveryNotes: a.deliveryNotes,
              isDefault: false,
            ),
          )
          .toList();
    }
    final created = CustomerAddressModel(
      id: 'addr-${++_seq}',
      label: label,
      recipientName: recipientName,
      phoneNumber: phoneNumber,
      addressLine: addressLine,
      city: city,
      district: district,
      deliveryNotes: deliveryNotes,
      isDefault: isDefault,
    );
    _addresses.add(created);
    return created;
  }

  @override
  Future<CustomerAddressModel> updateAddress({
    required String userId,
    required String addressId,
    required String label,
    required String recipientName,
    required String phoneNumber,
    required String addressLine,
    String? city,
    String? district,
    String? deliveryNotes,
    bool isDefault = false,
  }) async {
    final updated = CustomerAddressModel(
      id: addressId,
      label: label,
      recipientName: recipientName,
      phoneNumber: phoneNumber,
      addressLine: addressLine,
      city: city,
      district: district,
      deliveryNotes: deliveryNotes,
      isDefault: isDefault,
    );
    _addresses = _addresses.map((a) {
      if (a.id == addressId) return updated;
      if (isDefault) {
        return CustomerAddressModel(
          id: a.id,
          label: a.label,
          recipientName: a.recipientName,
          phoneNumber: a.phoneNumber,
          addressLine: a.addressLine,
          city: a.city,
          district: a.district,
          deliveryNotes: a.deliveryNotes,
          isDefault: false,
        );
      }
      return a;
    }).toList();
    return updated;
  }

  @override
  Future<void> deleteAddress(String addressId) async {
    _addresses = _addresses.where((a) => a.id != addressId).toList();
  }

  String? lastChangedPassword;

  @override
  Future<void> changePassword({required String newPassword}) async {
    lastChangedPassword = newPassword;
  }

  @override
  Future<String> getPreferredPaymentProvider() async => 'mtn_momo';

  @override
  Future<void> setPreferredPaymentProvider(String provider) async {}
}

void main() {
  testWidgets(
      'OrderDetailScreen on 390x844 (Dark Mode) renders 3D hero, payment provider selector, shipments, and receipt summary',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final apiClient = ApiClient(tokenStorage: TokenStorage());
    final authProvider = AuthProvider(
      authService: _MemoryAddressAuthService(
        apiClient: apiClient,
        currentUser: const UserModel(
          id: 'cust-1',
          fullName: 'Alex Mugisha',
          email: 'alex@example.com',
          role: 'customer',
        ),
      ),
    );
    await authProvider.initialize();

    final order = OrderModel(
      id: 'ord-222',
      orderNumber: 'ORD-2026-0222',
      totalAmount: 32000,
      deliveryAddress: 'KG 9 Ave, Nyarutarama, Kigali',
      deliveryPhone: '0788123456',
      overallStatus: 'shipped',
      paymentStatus: 'pending',
      paymentProvider: 'mtn_momo',
      notes: 'Ring bell at main gate',
      createdAt: DateTime.utc(2026, 12, 24, 15, 0),
      payments: const [
        PaymentModel(
          id: 'pay-1',
          internalReference: 'MOMO-REF-900',
          provider: 'mtn_momo',
          amount: 32000,
          status: 'pending',
        ),
      ],
      subOrders: const [
        SubOrderModel(
          id: 'so-1',
          subOrderNumber: 'ORD-2026-0222-S1',
          supplierId: 'sup-1',
          supplierName: 'Kigali Roasters',
          subtotal: 24000,
          status: 'shipped',
          trackingNumber: 'TRK-8899',
          items: [
            OrderItemModel(
              id: 'item-1',
              productId: 'prod-1',
              productNameSnapshot: 'Bourbon Specialty Coffee',
              unitPrice: 12000,
              quantity: 2,
              lineTotal: 24000,
            ),
          ],
        ),
        SubOrderModel(
          id: 'so-2',
          subOrderNumber: 'ORD-2026-0222-S2',
          supplierId: 'sup-2',
          supplierName: 'Nyungwe Apiaries',
          subtotal: 8000,
          status: 'delivered',
          items: [
            OrderItemModel(
              id: 'item-2',
              productId: 'prod-2',
              productNameSnapshot: 'Organic Honey Jar',
              unitPrice: 8000,
              quantity: 1,
              lineTotal: 8000,
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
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
          theme: ThemeData.dark(useMaterial3: true),
          home: OrderDetailScreen(order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Hero + Timeline + Payment Vault
    expect(find.text('ORD-2026-0222'), findsOneWidget);
    expect(find.text('Fulfillment Status'), findsOneWidget);
    expect(find.text('Ref: MOMO-REF-900'), findsOneWidget);
    expect(find.text('Make Payment • MTN MoMo'), findsOneWidget);

    // Tapping 3D Airtel Money selector tile switches CTA label cleanly
    await tester.ensureVisible(find.text('Airtel Money'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Airtel Money'));
    await tester.pumpAndSettle();
    expect(find.text('Make Payment • Airtel Money'), findsOneWidget);

    // Scroll through Delivery Destination, Supplier Shipments, Tracking & Grand Total
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -680));
    await tester.pumpAndSettle();
    expect(find.text('Delivery Destination'), findsOneWidget);
    expect(find.text('Supplier Shipments'), findsOneWidget);
    expect(find.text('2 packages'), findsOneWidget);
    expect(find.text('Tracking: TRK-8899'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text('Grand Total'), findsOneWidget);
    expect(find.text('Rate'), findsOneWidget);
  });

  testWidgets(
      'ProfileScreen on 390x844 renders circular avatar + camera button, 3 stat tiles, Account Settings, Support & Legal, and Sign Out',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final apiClient = ApiClient(tokenStorage: TokenStorage());
    final authService = _MemoryAddressAuthService(
      apiClient: apiClient,
      currentUser: const UserModel(
        id: 'cust-1',
        fullName: 'Alex Mugisha',
        email: 'alex@example.com',
        phoneNumber: '0788000111',
        role: 'customer',
      ),
      initialAddresses: const [
        CustomerAddressModel(
          id: 'addr-1',
          label: 'Home',
          recipientName: 'Alex Mugisha',
          phoneNumber: '0788000111',
          addressLine: 'KG 11 Ave, House 4',
          district: 'Gasabo',
          city: 'Kigali',
          deliveryNotes: 'Near green gate',
          isDefault: true,
        ),
        CustomerAddressModel(
          id: 'addr-2',
          label: 'Work',
          recipientName: 'Alex Mugisha',
          phoneNumber: '0788000222',
          addressLine: 'KN 3 Rd, Downtown Tower',
          city: 'Kigali',
          isDefault: false,
        ),
      ],
    );

    final authProvider = AuthProvider(authService: authService);
    await authProvider.initialize();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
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
          theme: ThemeData.light(useMaterial3: true),
          home: const Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Hero card: circular avatar, camera upload button, name, email, Verified Customer, notifications bell
    expect(find.byType(ClipOval), findsOneWidget);
    expect(find.byIcon(Icons.camera_alt_rounded), findsOneWidget);
    expect(find.byTooltip('Change profile photo'), findsOneWidget);
    expect(find.byTooltip('Notifications'), findsOneWidget);
    expect(find.text('Alex Mugisha'), findsOneWidget);
    expect(find.text('Verified Customer'), findsOneWidget);

    // 2. Unchanged 3 stat widgets
    expect(find.text('Orders'), findsOneWidget);
    expect(find.text('In Cart'), findsOneWidget);
    expect(find.text('Addresses'), findsOneWidget);

    // 3. Account Settings section
    expect(find.text('Account Settings'), findsOneWidget);
    expect(find.text('Personal Information'), findsOneWidget);
    expect(find.text('Saved Addresses'), findsOneWidget);
    expect(find.text('Payment Methods'), findsOneWidget);

    // 4. Support & Legal + Sign Out
    await tester.ensureVisible(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(find.text('Support & Legal'), findsOneWidget);
    expect(find.text('Help & Support Center'), findsOneWidget);
    expect(find.text('Notification Settings'), findsOneWidget);
    expect(find.text('Privacy & Security'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);

    // 5. Toggle Phone Notifications in Notification Settings
    await tester.tap(find.text('Notification Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Phone Notifications'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Phone alerts disabled'), findsOneWidget);

    // 6. Change password in Privacy & Security
    await tester.tap(find.text('Privacy & Security'));
    await tester.pumpAndSettle();
    final passFields = find.descendant(
      of: find.byType(Form),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(passFields.at(0), 'FreshMeal9!');
    await tester.enterText(passFields.at(1), 'FreshMeal9!');
    await tester.ensureVisible(find.text('Update Password'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update Password'));
    await tester.pumpAndSettle();
    expect(authService.lastChangedPassword, 'FreshMeal9!');

    // 7. Saved Addresses screen -> Edit address & Delete address
    await tester.ensureVisible(find.text('Saved Addresses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved Addresses'));
    await tester.pumpAndSettle();

    expect(find.text('KG 11 Ave, House 4, Gasabo, Kigali'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit address').first);
    await tester.pumpAndSettle();
    final addrFields = find.descendant(
      of: find.byType(Form),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(addrFields.at(3), 'KG 15 Ave, Villa 9');
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('KG 15 Ave, Villa 9, Gasabo, Kigali'), findsOneWidget);

    final secondDelete = find.byTooltip('Delete address').last;
    await tester.ensureVisible(secondDelete);
    await tester.pumpAndSettle();
    await tester.tap(secondDelete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('KN 3 Rd, Downtown Tower, Kigali'), findsNothing);
  });
}

