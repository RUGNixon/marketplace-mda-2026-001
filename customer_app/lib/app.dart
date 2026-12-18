import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_config.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_storage.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/order_provider.dart';
import 'screens/main_shell.dart';
import 'services/auth_service.dart';
import 'services/cart_service.dart';
import 'services/catalog_service.dart';
import 'services/notification_service.dart';
import 'services/order_service.dart';

class MarketplaceApp extends StatefulWidget {
  const MarketplaceApp({super.key});

  @override
  State<MarketplaceApp> createState() => _MarketplaceAppState();
}

class _MarketplaceAppState extends State<MarketplaceApp> {
  late final TokenStorage _tokenStorage;
  late final ApiClient _apiClient;
  late final AuthProvider _authProvider;
  late final CatalogProvider _catalogProvider;
  late final CartProvider _cartProvider;
  late final OrderProvider _orderProvider;
  late final NotificationProvider _notificationProvider;

  @override
  void initState() {
    super.initState();
    _tokenStorage = TokenStorage();
    _apiClient = ApiClient(tokenStorage: _tokenStorage);
    _authProvider = AuthProvider(authService: AuthService(apiClient: _apiClient));
    _catalogProvider =
        CatalogProvider(catalogService: CatalogService(apiClient: _apiClient));
    _cartProvider = CartProvider(cartService: CartService(apiClient: _apiClient));
    _orderProvider = OrderProvider(orderService: OrderService(apiClient: _apiClient));
    _notificationProvider = NotificationProvider(
        notificationService: NotificationService(apiClient: _apiClient));

    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await Future.wait([
      _catalogProvider.loadHome(),
      _authProvider.initialize(),
    ]);
    final uid = _authProvider.user?.id;
    if (uid != null) {
      await Future.wait([
        _cartProvider.loadCart(uid),
        _orderProvider.loadOrders(uid),
        _notificationProvider.loadNotifications(uid),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _authProvider),
        ChangeNotifierProvider.value(value: _catalogProvider),
        ChangeNotifierProvider.value(value: _cartProvider),
        ChangeNotifierProvider.value(value: _orderProvider),
        ChangeNotifierProvider.value(value: _notificationProvider),
      ],
      child: MaterialApp(
        title: 'Marketplace',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const MainShell(),
      ),
    );
  }
}

