import 'dart:async';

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
import 'services/local_notification_service.dart';
import 'services/notification_service.dart';
import 'services/order_service.dart';

class MarketplaceApp extends StatefulWidget {
  const MarketplaceApp({super.key});

  @override
  State<MarketplaceApp> createState() => _MarketplaceAppState();
}

class _MarketplaceAppState extends State<MarketplaceApp>
    with WidgetsBindingObserver {
  late final TokenStorage _tokenStorage;
  late final ApiClient _apiClient;
  late final LocalNotificationService _localNotifications;
  late final AuthProvider _authProvider;
  late final CatalogProvider _catalogProvider;
  late final CartProvider _cartProvider;
  late final OrderProvider _orderProvider;
  late final NotificationProvider _notificationProvider;
  Timer? _pendingPaymentPollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tokenStorage = TokenStorage();
    _apiClient = ApiClient(tokenStorage: _tokenStorage);
    _localNotifications = LocalNotificationService();
    _authProvider = AuthProvider(authService: AuthService(apiClient: _apiClient));
    _catalogProvider =
        CatalogProvider(catalogService: CatalogService(apiClient: _apiClient));
    _cartProvider = CartProvider(cartService: CartService(apiClient: _apiClient));
    _orderProvider = OrderProvider(orderService: OrderService(apiClient: _apiClient));
    _notificationProvider = NotificationProvider(
      notificationService: NotificationService(apiClient: _apiClient),
      localNotificationService: _localNotifications,
      tokenStorage: _tokenStorage,
    );

    _bootstrap();
    _pendingPaymentPollTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _pollPendingPaymentNotifications(),
    );
  }

  @override
  void dispose() {
    _pendingPaymentPollTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final uid = _authProvider.user?.id;
      if (uid != null) {
        _notificationProvider.loadNotifications(uid);
        _orderProvider.loadOrders(uid);
      }
    }
  }

  void _pollPendingPaymentNotifications() {
    final uid = _authProvider.user?.id;
    if (uid == null) return;
    final hasAwaitingPayment = _orderProvider.orders.any(
      (o) =>
          o.paymentStatus == 'waiting_for_approval' ||
          o.paymentStatus == 'pending',
    );
    if (hasAwaitingPayment) {
      _notificationProvider.loadNotifications(uid);
    }
  }

  Future<void> _bootstrap() async {
    await Future.wait([
      _localNotifications.initialize(),
      _notificationProvider.loadPreferences(),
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
