import 'package:customer_app/core/constants/app_config.dart';
import 'package:customer_app/core/network/api_client.dart';
import 'package:customer_app/core/storage/token_storage.dart';
import 'package:customer_app/models/category_model.dart';
import 'package:customer_app/models/product_model.dart';
import 'package:customer_app/models/supplier_model.dart';
import 'package:customer_app/providers/auth_provider.dart';
import 'package:customer_app/providers/cart_provider.dart';
import 'package:customer_app/providers/catalog_provider.dart';
import 'package:customer_app/screens/home/home_screen.dart';
import 'package:customer_app/screens/home/widgets/home_promo_carousel.dart';
import 'package:customer_app/services/auth_service.dart';
import 'package:customer_app/services/cart_service.dart';
import 'package:customer_app/services/catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeHomeCatalogService extends CatalogService {
  _FakeHomeCatalogService({required super.apiClient});

  @override
  Future<List<CategoryModel>> fetchCategories() async => const [
        CategoryModel(id: 'c1', name: 'Burgers', slug: 'burgers'),
      ];

  @override
  Future<List<ProductModel>> fetchProducts({
    String? categoryId,
    String? searchQuery,
    String sort = 'newest',
  }) async =>
      const [
        ProductModel(
          id: 'p1',
          supplierId: 'sup-1',
          name: 'Smoky Double Burger',
          description: 'Char-grilled beef with melted cheddar.',
          price: 9500,
          stockQuantity: 10,
          supplierName: 'Kigali Grill House',
          ratingAvg: 4.8,
          ratingCount: 12,
        ),
        ProductModel(
          id: 'p2',
          supplierId: 'sup-2',
          name: 'Classic Croissant',
          description: 'Flaky butter pastry baked fresh.',
          price: 3500,
          stockQuantity: 20,
          supplierName: 'Nyamirambo Bakehouse',
          ratingAvg: 3.5,
          ratingCount: 4,
        ),
      ];

  @override
  Future<List<({String productId, int totalOrdered})>> fetchPopularProductIds({
    int limit = 10,
  }) async =>
      const [
        (productId: 'p2', totalOrdered: 18),
        (productId: 'p1', totalOrdered: 9),
      ];

  @override
  Future<List<SupplierModel>> fetchSuppliers() async => const [
        SupplierModel(
          id: 'sup-1',
          businessName: 'Kigali Grill House',
          businessDescription: 'Flame-grilled burgers and fresh local sides.',
          businessAddress: 'KG 11 Ave, Kigali',
        ),
        SupplierModel(
          id: 'sup-2',
          businessName: 'Nyamirambo Bakehouse',
          businessDescription: 'Artisan pastries, breads, and brewed coffee.',
          businessAddress: 'KN 2 Rd, Kigali',
        ),
      ];
}

void main() {
  testWidgets(
      'HomePromoCarousel renders 3 sliding food ads with zero discount copy and triggers CTA cleanly on 390x844',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var explored = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HomePromoCarousel(
              onExploreTap: () => explored = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Slide 1
    expect(find.text('Crave-Worthy Meals, Delivered Fast'), findsOneWidget);
    expect(find.text('Order Now'), findsOneWidget);

    // Swipe to Slide 2
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Build Your Feast in One Cart'), findsOneWidget);
    expect(find.text('Explore Menus'), findsOneWidget);

    // Swipe to Slide 3
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Hot, Fresh & Ready When You Are'), findsOneWidget);
    expect(find.text('Browse Catalog'), findsOneWidget);

    // Tapping CTA invokes onExploreTap
    await tester.tap(find.text('Browse Catalog'));
    await tester.pumpAndSettle();
    expect(explored, isTrue);
  });

  testWidgets(
      'HomeScreen displays Kitchens You\'ll Love section below Featured Products with supplier cards',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final apiClient = ApiClient(tokenStorage: TokenStorage());
    final catalogProvider = CatalogProvider(
      catalogService: _FakeHomeCatalogService(apiClient: apiClient),
    );
    await catalogProvider.loadHome();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) =>
                AuthProvider(authService: AuthService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                CartProvider(cartService: CartService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider.value(value: catalogProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: HomeScreen(
              onBrowseCategory: (_) {},
              onOpenBrowseAll: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Most Rated strictly keeps 4.0..5.0 rated products (p1=4.8 kept, p2=3.5 excluded)
    expect(catalogProvider.mostRated.map((p) => p.id).toList(), ['p1']);
    // Popular Products keeps most-ordered descending order (p2=18, p1=9)
    expect(
      catalogProvider.popularProducts.map((p) => p.id).toList(),
      ['p2', 'p1'],
    );

    // Scroll to verify Most Rated & Popular Products below New Arrivals
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -520));
    await tester.pumpAndSettle();
    expect(find.text('Most Rated'), findsOneWidget);
    expect(find.text('4.0 – 5.0 ★'), findsOneWidget);
    expect(find.text('Popular Products'), findsOneWidget);
    expect(find.text('Most ordered'), findsOneWidget);

    // Scroll further past Featured Products to Kitchens You'll Love
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -820));
    await tester.pumpAndSettle();

    expect(find.text("Kitchens You'll Love"), findsOneWidget);
    expect(find.text('Kigali Grill House'), findsWidgets);
    expect(find.text('Nyamirambo Bakehouse'), findsWidgets);
    expect(find.text('Visit'), findsNWidgets(2));
  });
}
