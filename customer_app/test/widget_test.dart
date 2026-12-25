import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:customer_app/core/constants/app_config.dart';
import 'package:customer_app/core/network/api_client.dart';
import 'package:customer_app/core/storage/token_storage.dart';
import 'package:customer_app/core/utils/formatters.dart';
import 'package:customer_app/models/notification_model.dart';
import 'package:customer_app/models/product_model.dart';
import 'package:customer_app/models/supplier_model.dart';
import 'package:customer_app/providers/auth_provider.dart';
import 'package:customer_app/providers/cart_provider.dart';
import 'package:customer_app/providers/catalog_provider.dart';
import 'package:customer_app/providers/notification_provider.dart';
import 'package:customer_app/providers/order_provider.dart';
import 'package:customer_app/screens/main_shell.dart';
import 'package:customer_app/screens/suppliers/supplier_page.dart';
import 'package:customer_app/services/auth_service.dart';
import 'package:customer_app/services/cart_service.dart';
import 'package:customer_app/services/catalog_service.dart';
import 'package:customer_app/services/local_notification_service.dart';
import 'package:customer_app/services/notification_service.dart';
import 'package:customer_app/services/order_service.dart';
import 'package:customer_app/widgets/airtel_collection_widget.dart';
import 'package:customer_app/widgets/momo_collection_widget.dart';
import 'package:customer_app/widgets/product_card.dart';
import 'package:customer_app/widgets/star_rating_widgets.dart';

void main() {
  test('AppConfig safely returns defaults when dotenv is not loaded', () {
    expect(AppConfig.supabaseUrl, startsWith('https://'));
    expect(AppConfig.supabasePublishableKey, isNotEmpty);
    expect(AppConfig.apiBaseUrl, isEmpty);
  });

  test('Formatters formats RWF currency cleanly', () {
    expect(Formatters.currency(25000), 'RWF 25,000');
    expect(Formatters.currency(0), 'RWF 0');
  });

  testWidgets(
      'ProductCard renders name, supplier, truncated description (#4D2F25), price (#E0591F), and add-to-cart button',
      (WidgetTester tester) async {
    const longDescription =
        'Freshly roasted single-origin highland Arabica beans with bright citrus aroma, smooth chocolate finish, and rich body ideal for daily brewing.';
    const product = ProductModel(
      id: 'p1',
      supplierId: 's1',
      name: 'Fresh Arabica Coffee Beans',
      description: longDescription,
      price: 12500,
      stockQuantity: 10,
      supplierName: 'Kigali Roasters',
    );

    var tapped = false;
    var added = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 172,
            height: 256,
            child: ProductCard(
              product: product,
              onTap: () => tapped = true,
              onAddToCart: () => added = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Fresh Arabica Coffee Beans'), findsOneWidget);
    expect(find.text('Kigali Roasters'), findsOneWidget);
    expect(find.text(longDescription), findsOneWidget);
    expect(find.text('RWF 12,500'), findsOneWidget);

    final descWidget = tester.widget<Text>(find.text(longDescription));
    expect(descWidget.style?.color, const Color(0xFF4D2F25));
    expect(descWidget.overflow, TextOverflow.ellipsis);
    expect(descWidget.maxLines, 2);

    final priceWidget = tester.widget<Text>(find.text('RWF 12,500'));
    expect(priceWidget.style?.color, const Color(0xFFE0591F));

    await tester.tap(find.byIcon(Icons.add_shopping_cart));
    await tester.pump();
    expect(added, isTrue);

    await tester.tap(find.text('Fresh Arabica Coffee Beans'));
    await tester.pump();
    expect(tapped, isTrue);
  });

  test('MomoPaymentResult parses waiting and successful states', () {
    final waiting = MomoPaymentResult.fromJson({
      'mode': 'sandbox_simulator',
      'status': 'waiting_for_approval',
      'order_number': 'ORD-2026-0010',
      'amount': 24000,
      'currency': 'RWF',
      'payer_phone': '250788123456',
      'internal_reference': 'ref-123',
      'message': 'Prompt sent',
    });

    expect(waiting.isSimulator, isTrue);
    expect(waiting.isWaiting, isTrue);
    expect(waiting.isSuccessful, isFalse);
    expect(waiting.amount, 24000);

    final paid = MomoPaymentResult.fromJson({
      'mode': 'mtn_sandbox',
      'status': 'successful',
      'order_number': 'ORD-2026-0010',
      'amount': 24000,
      'currency': 'RWF',
      'payer_phone': '46733123453',
      'internal_reference': 'ref-123',
      'external_reference': 'FIN-999',
      'message': 'Confirmed',
    });

    expect(paid.isSimulator, isFalse);
    expect(paid.isSuccessful, isTrue);
    expect(paid.externalReference, 'FIN-999');
  });

  testWidgets(
      'MomoCollectionSandboxSheet validates phone, initiates prompt, and simulates approval',
      (WidgetTester tester) async {
    String? initiatedPhone;
    String? simulatedOutcome;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MomoCollectionSandboxSheet(
              orderId: 'order-1',
              orderNumber: 'ORD-2026-0042',
              amount: 15000,
              currency: 'RWF',
              initialPhone: '0788000000',
              onInitiate: (orderId, phone) async {
                initiatedPhone = phone;
                return MomoPaymentResult(
                  mode: 'sandbox_simulator',
                  status: 'waiting_for_approval',
                  orderNumber: 'ORD-2026-0042',
                  amount: 15000,
                  currency: 'RWF',
                  payerPhone: phone,
                  internalReference: 'sbx-ref-1',
                  message: 'Sandbox prompt ready.',
                );
              },
              onSimulate: (orderId, outcome) async {
                simulatedOutcome = outcome;
                return const MomoPaymentResult(
                  mode: 'sandbox_simulator',
                  status: 'successful',
                  orderNumber: 'ORD-2026-0042',
                  amount: 15000,
                  currency: 'RWF',
                  payerPhone: '46733123453',
                  internalReference: 'sbx-ref-1',
                  externalReference: 'MOMO-SBX-777',
                  message: 'Sandbox MoMo payment approved.',
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('MTN MoMo Collection'), findsOneWidget);
    expect(find.text('SANDBOX'), findsOneWidget);
    expect(find.text('Order #ORD-2026-0042'), findsOneWidget);
    expect(find.text('RWF 15,000'), findsOneWidget);

    await tester.tap(find.text('Sandbox Pass (46733123453)'));
    await tester.pump();

    await tester.tap(find.text('Send MoMo Prompt'));
    await tester.pumpAndSettle();

    expect(initiatedPhone, '46733123453');
    expect(find.text('Awaiting MoMo Approval'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(simulatedOutcome, 'successful');
    expect(find.text('MoMo Payment Confirmed'), findsOneWidget);
    expect(find.text('Provider Txn ID: MOMO-SBX-777'), findsOneWidget);
  });

  testWidgets(
      'AirtelCollectionSandboxSheet validates phone, initiates prompt, and simulates approval',
      (WidgetTester tester) async {
    String? initiatedPhone;
    String? simulatedOutcome;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AirtelCollectionSandboxSheet(
              orderId: 'order-2',
              orderNumber: 'ORD-2026-0099',
              amount: 22000,
              currency: 'RWF',
              initialPhone: '0730000001',
              onInitiate: (orderId, phone) async {
                initiatedPhone = phone;
                return MomoPaymentResult(
                  provider: 'airtel_money',
                  mode: 'sandbox_simulator',
                  status: 'waiting_for_approval',
                  orderNumber: 'ORD-2026-0099',
                  amount: 22000,
                  currency: 'RWF',
                  payerPhone: phone,
                  internalReference: 'airtel-ref-1',
                  message: 'Airtel sandbox prompt ready.',
                );
              },
              onSimulate: (orderId, outcome) async {
                simulatedOutcome = outcome;
                return const MomoPaymentResult(
                  provider: 'airtel_money',
                  mode: 'sandbox_simulator',
                  status: 'successful',
                  orderNumber: 'ORD-2026-0099',
                  amount: 22000,
                  currency: 'RWF',
                  payerPhone: '0730000001',
                  internalReference: 'airtel-ref-1',
                  externalReference: 'AIRTEL-SBX-888',
                  message: 'Sandbox Airtel Money payment approved.',
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Airtel Money Collection'), findsOneWidget);
    expect(find.text('SANDBOX'), findsOneWidget);
    expect(find.text('Order #ORD-2026-0099'), findsOneWidget);
    expect(find.text('RWF 22,000'), findsOneWidget);

    await tester.tap(find.text('Airtel Pass (0730000001)'));
    await tester.pump();

    await tester.tap(find.text('Send Airtel Prompt'));
    await tester.pumpAndSettle();

    expect(initiatedPhone, '0730000001');
    expect(find.text('Awaiting Airtel PIN Approval'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(simulatedOutcome, 'successful');
    expect(find.text('Airtel Payment Confirmed'), findsOneWidget);
    expect(find.text('Provider Txn ID: AIRTEL-SBX-888'), findsOneWidget);
  });

  test('ProductModel computes Method A frequency average (43 / 10 = 4.3)', () {
    // 6x 5-star (30) + 3x 4-star (12) + 1x 1-star (1) = 43 / 10 = 4.3
    final avg = ProductModel.computeAverageFromCounts(
      n5: 6,
      n4: 3,
      n3: 0,
      n2: 0,
      n1: 1,
    );
    expect(avg, 4.3);
    expect(
      ProductModel.computeAverageFromCounts(
        n5: 0,
        n4: 0,
        n3: 0,
        n2: 0,
        n1: 0,
      ),
      0.0,
    );
  });

  testWidgets(
      'ProductRatingBreakdownCard and InteractiveStarRatingComposer render breakdown and submit rating',
      (WidgetTester tester) async {
    const ratedProduct = ProductModel(
      id: 'p-rated',
      supplierId: 's1',
      name: 'Rwandan Honey Jar',
      price: 8500,
      stockQuantity: 12,
      supplierName: 'Nyungwe Apiaries',
      ratingAvg: 4.3,
      ratingCount: 10,
      rating5Count: 6,
      rating4Count: 3,
      rating1Count: 1,
    );

    int? submittedStars;
    String? submittedComment;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(
                  width: 200,
                  height: 280,
                  child: ProductCard(
                    product: ratedProduct,
                    onTap: () {},
                    onAddToCart: () {},
                  ),
                ),
                const ProductRatingBreakdownCard(product: ratedProduct),
                InteractiveStarRatingComposer(
                  eligibility: const ProductRatingEligibility(
                    authenticated: true,
                    canRate: true,
                    hasVerifiedPurchase: true,
                  ),
                  onSubmit: (stars, reviewText) async {
                    submittedStars = stars;
                    submittedComment = reviewText;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('4.3 (10)'), findsOneWidget);
    expect(find.text('4.3'), findsOneWidget);
    expect(find.text('10 reviews'), findsOneWidget);
    expect(find.text('Verified Purchase'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Rate 5 stars'));
    await tester.tap(find.byTooltip('Rate 5 stars'));
    await tester.pump();
    expect(find.text('5 — Great'), findsOneWidget);

    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Pure natural honey!');
    await tester.ensureVisible(find.text('Submit Rating'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Rating'));
    await tester.pumpAndSettle();

    expect(submittedStars, 5);
    expect(submittedComment, 'Pure natural honey!');
  });

  testWidgets(
      'MainShell displays Cart as a FloatingActionButton and omits it from bottom navigation bar',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tokenStorage = TokenStorage();
    final apiClient = ApiClient(tokenStorage: tokenStorage);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => AuthProvider(authService: AuthService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                CatalogProvider(catalogService: CatalogService(apiClient: apiClient)),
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
        child: const MaterialApp(home: MainShell()),
      ),
    );

    final navBar = find.byType(NavigationBar);
    expect(navBar, findsOneWidget);
    expect(
      find.descendant(of: navBar, matching: find.byType(NavigationDestination)),
      findsNWidgets(4),
    );
    expect(find.descendant(of: navBar, matching: find.text('Cart')), findsNothing);

    final fab = find.byType(FloatingActionButton);
    expect(fab, findsOneWidget);
    expect(
      find.descendant(of: fab, matching: find.byIcon(Icons.shopping_cart_outlined)),
      findsOneWidget,
    );

    await tester.tap(fab);
    await tester.pumpAndSettle();

    expect(find.text('Shopping Cart'), findsOneWidget);
    expect(find.text('Sign in to view your cart'), findsOneWidget);
  });

  test(
      'LocalNotificationService formats payment status alerts and NotificationProvider deduplicates them',
      () async {
    final delivered = <PaymentNotificationPayload>[];
    final localNotifs = LocalNotificationService(
      presenter: (alert) async => delivered.add(alert),
    );
    final fakeService = _FakeNotificationService(
      apiClient: ApiClient(tokenStorage: TokenStorage()),
    );
    final provider = NotificationProvider(
      notificationService: fakeService,
      localNotificationService: localNotifs,
    );

    // 1. Initial load marks historical notifications seen without firing phone alerts
    fakeService.nextRows = const [
      NotificationModel(
        id: 'old-1',
        type: 'payment_successful',
        title: 'Payment Confirmed',
        message: 'Historical payment',
        referenceType: 'order',
        referenceId: 'ord-old',
        isRead: false,
      ),
    ];
    await provider.loadNotifications('user-1');
    expect(delivered, isEmpty);

    // 2. Immediate transaction completion alert fires once
    final shown = await provider.notifyTransactionStatus(
      orderId: 'ord-1',
      orderNumber: 'ORD-2026-0100',
      status: 'successful',
      amount: 15000,
      currency: 'RWF',
      provider: 'mtn_momo',
    );
    expect(shown, isTrue);
    expect(delivered.length, 1);
    expect(delivered.first.title, 'Payment Confirmed');
    expect(delivered.first.body, contains('MTN Mobile Money'));
    expect(delivered.first.body, contains('RWF 15,000'));
    expect(delivered.first.body, contains('ORD-2026-0100'));

    // 3. Subsequent DB refresh with same order payment notification does NOT duplicate alert
    //    AND a new failed payment on ord-2 DOES trigger an alert
    fakeService.nextRows = const [
      NotificationModel(
        id: 'new-1',
        type: 'payment_successful',
        title: 'Payment Confirmed',
        message: 'Your MTN Mobile Money payment of RWF 15,000 for order ORD-2026-0100 was successful.',
        referenceType: 'order',
        referenceId: 'ord-1',
        isRead: false,
      ),
      NotificationModel(
        id: 'new-2',
        type: 'payment_failed',
        title: 'Payment Failed',
        message: 'Your Airtel Money payment of RWF 8,000 for order ORD-2026-0101 failed. Please try again.',
        referenceType: 'order',
        referenceId: 'ord-2',
        isRead: false,
      ),
      NotificationModel(
        id: 'old-1',
        type: 'payment_successful',
        title: 'Payment Confirmed',
        message: 'Historical payment',
        referenceType: 'order',
        referenceId: 'ord-old',
        isRead: false,
      ),
    ];
    await provider.loadNotifications('user-1');
    expect(delivered.length, 2);
    expect(delivered.last.title, 'Payment Failed');
    expect(delivered.last.body, contains('ORD-2026-0101'));
  });

  test('SupplierRatingSummary computes exact aggregate average across all products', () {
    const products = [
      ProductModel(
        id: 'p1',
        supplierId: 'sup-1',
        name: 'Coffee Beans',
        price: 10000,
        stockQuantity: 10,
        ratingAvg: 5.0,
        ratingCount: 4,
        rating5Count: 4,
      ),
      ProductModel(
        id: 'p2',
        supplierId: 'sup-1',
        name: 'Black Tea',
        price: 6000,
        stockQuantity: 8,
        ratingAvg: 3.5,
        ratingCount: 4,
        rating4Count: 2,
        rating3Count: 2,
      ),
    ];

    // Total points = (4*5) + (2*4) + (2*3) = 20 + 8 + 6 = 34; 34 / 8 = 4.25
    final summary = SupplierRatingSummary.fromProducts(products);
    expect(summary.totalRatings, 8);
    expect(summary.average, 4.25);
    expect(summary.n5, 4);
    expect(summary.n4, 2);
    expect(summary.n3, 2);
  });

  testWidgets(
      'SupplierPage displays supplier info, aggregate rating, most rated carousel, and category filtering',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const supplier = SupplierModel(
      id: 'sup-1',
      businessName: 'Kigali Harvest',
      businessDescription: 'Fresh farm produce delivered daily.',
      businessAddress: 'KG 11 Ave, Kigali',
      businessPhone: '0788123456',
      businessEmail: 'sales@kigaliharvest.rw',
    );
    const products = [
      ProductModel(
        id: 'p1',
        supplierId: 'sup-1',
        categoryId: 'cat-coffee',
        categoryName: 'Coffee',
        name: 'Arabica Roast',
        price: 12000,
        stockQuantity: 10,
        supplierName: 'Kigali Harvest',
        ratingAvg: 5.0,
        ratingCount: 2,
        rating5Count: 2,
      ),
      ProductModel(
        id: 'p2',
        supplierId: 'sup-1',
        categoryId: 'cat-tea',
        categoryName: 'Tea',
        name: 'Green Tea Box',
        price: 7000,
        stockQuantity: 6,
        supplierName: 'Kigali Harvest',
        ratingAvg: 4.0,
        ratingCount: 2,
        rating4Count: 2,
      ),
    ];

    final storeData = SupplierStorefrontData(
      supplier: supplier,
      products: products,
      ratingSummary: SupplierRatingSummary.fromProducts(products),
    );

    final tokenStorage = TokenStorage();
    final apiClient = ApiClient(tokenStorage: tokenStorage);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => AuthProvider(authService: AuthService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                CatalogProvider(catalogService: CatalogService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider(
            create: (_) => CartProvider(cartService: CartService(apiClient: apiClient)),
          ),
        ],
        child: MaterialApp(
          home: SupplierPage(
            supplierId: 'sup-1',
            initialData: storeData,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Kigali Harvest'), findsWidgets);
    expect(find.text('Store Overview'), findsOneWidget);
    expect(find.text('Verified Supplier'), findsOneWidget);
    expect(find.text('Fresh farm produce delivered daily.'), findsOneWidget);
    expect(find.text('KG 11 Ave, Kigali'), findsOneWidget);
    expect(find.text('0788123456'), findsOneWidget);
    expect(find.text('sales@kigaliharvest.rw'), findsOneWidget);
    expect(find.text('4.5'), findsWidgets);
    expect(find.text('Most Rated Products'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);

    // Tapping the clean 3D logo pedestal opens the full-size logo preview dialog
    await tester.tap(find.byTooltip('Tap to inspect store logo'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close logo preview'), findsOneWidget);
    await tester.tap(find.byTooltip('Close logo preview'));
    await tester.pumpAndSettle();

    // Drag to bring the sticky filter header & category chips into view
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -640));
    await tester.pumpAndSettle();
    expect(find.text('All Products (2)'), findsOneWidget);

    await tester.tap(find.text('Coffee'));
    await tester.pumpAndSettle();

    expect(find.text('All Products (1)'), findsOneWidget);
  });

  test('AuthService.isUsableJwt rejects empty, malformed, and expired tokens', () {
    final now = DateTime.utc(2026, 12, 24, 12, 0);
    final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}')).replaceAll('=', '');
    String makeJwt(int expEpochSeconds) {
      final payload = base64Url
          .encode(utf8.encode('{"sub":"u1","exp":$expEpochSeconds}'))
          .replaceAll('=', '');
      return '$header.$payload.signature';
    }

    final validToken = makeJwt(now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000);
    final expiredToken = makeJwt(now.subtract(const Duration(minutes: 5)).millisecondsSinceEpoch ~/ 1000);

    expect(AuthService.isUsableJwt(null, now: now), isFalse);
    expect(AuthService.isUsableJwt('   ', now: now), isFalse);
    expect(AuthService.isUsableJwt('a.not-json.c', now: now), isFalse);
    expect(AuthService.isUsableJwt(expiredToken, now: now), isFalse);
    expect(AuthService.isUsableJwt(validToken, now: now), isTrue);
  });

  testWidgets(
      'Cart, Orders, and Account prompt guests to Sign In or Create Account when no JWT is present',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tokenStorage = TokenStorage();
    final apiClient = ApiClient(tokenStorage: tokenStorage);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => AuthProvider(authService: AuthService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                CatalogProvider(catalogService: CatalogService(apiClient: apiClient)),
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
        child: const MaterialApp(home: MainShell()),
      ),
    );

    // 1. Orders tab is gated with both Sign In and Create Account
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to track orders'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);

    // 2. Account tab is gated with both Sign In and Create Account
    await tester.tap(find.text('Account').last);
    await tester.pumpAndSettle();
    expect(find.text('Sign in to your account'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);

    // 3. Cart FAB opens CartScreen gated with Sign In and Create Account, and Create Account opens RegisterScreen
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to view your cart'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);

    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('Join the Marketplace'), findsOneWidget);
  });
}

class _FakeNotificationService extends NotificationService {
  _FakeNotificationService({required super.apiClient});

  List<NotificationModel> nextRows = const [];

  @override
  Future<List<NotificationModel>> fetchNotifications(String userId) async {
    return nextRows;
  }
}
