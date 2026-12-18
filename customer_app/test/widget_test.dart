import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:customer_app/core/constants/app_config.dart';
import 'package:customer_app/core/utils/formatters.dart';
import 'package:customer_app/models/product_model.dart';
import 'package:customer_app/widgets/product_card.dart';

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
}
