import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:customer_app/core/constants/app_config.dart';
import 'package:customer_app/core/utils/formatters.dart';
import 'package:customer_app/models/product_model.dart';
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

  testWidgets('ProductCard renders name, supplier, price, and add-to-cart button',
      (WidgetTester tester) async {
    const product = ProductModel(
      id: 'p1',
      supplierId: 's1',
      name: 'Fresh Arabica Coffee Beans',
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
            width: 200,
            height: 280,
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
    expect(find.text('RWF 12,500'), findsOneWidget);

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
}
