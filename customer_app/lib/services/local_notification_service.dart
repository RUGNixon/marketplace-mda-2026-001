import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/utils/formatters.dart';

class PaymentNotificationPayload {
  const PaymentNotificationPayload({
    required this.idKey,
    required this.title,
    required this.body,
    this.payload,
  });

  final String idKey;
  final String title;
  final String body;
  final String? payload;
}

typedef PaymentNotificationPresenter = Future<void> Function(
  PaymentNotificationPayload alert,
);

/// Displays native Android/iOS OS notifications (status bar, heads-up banner,
/// sound, vibration) when a customer's payment transaction completes or fails.
class LocalNotificationService {
  LocalNotificationService({this._presenter});

  final PaymentNotificationPresenter? _presenter;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Set<String> _shownKeys = <String>{};
  bool _initialized = false;

  static const String paymentChannelId = 'payment_transactions';
  static const String paymentChannelName = 'Payment & Transaction Alerts';
  static const String paymentChannelDescription =
      'Alerts when your mobile money or checkout payment is confirmed, failed, or refunded.';

  static String providerDisplayName(String? provider) {
    return switch (provider) {
      'mtn_momo' => 'MTN Mobile Money',
      'airtel_money' => 'Airtel Money',
      _ => 'Mobile Money',
    };
  }

  static ({String title, String body}) formatTransactionStatusAlert({
    required String orderNumber,
    required String status,
    required double amount,
    required String currency,
    String? provider,
  }) {
    final providerLabel = providerDisplayName(provider);
    final amountLabel = Formatters.currency(amount, currency);
    return switch (status) {
      'successful' => (
          title: 'Payment Confirmed',
          body:
              'Your $providerLabel payment of $amountLabel for order $orderNumber was successful.',
        ),
      'failed' => (
          title: 'Payment Failed',
          body:
              'Your $providerLabel payment of $amountLabel for order $orderNumber failed. Please try again.',
        ),
      'refunded' => (
          title: 'Payment Refunded',
          body:
              'Your $providerLabel payment of $amountLabel for order $orderNumber has been refunded.',
        ),
      _ => (
          title: 'Payment Update',
          body:
              'Your $providerLabel payment of $amountLabel for order $orderNumber is $status.',
        ),
    };
  }

  Future<void> initialize() async {
    if (_presenter != null || _initialized || kIsWeb) return;
    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _plugin.initialize(settings: initSettings);

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        const channel = AndroidNotificationChannel(
          paymentChannelId,
          paymentChannelName,
          description: paymentChannelDescription,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        );
        await androidPlugin.createNotificationChannel(channel);
        await androidPlugin.requestNotificationsPermission();
      }

      _initialized = true;
    } on MissingPluginException {
      // Safe no-op in widget tests or unsupported platforms.
    } catch (e) {
      debugPrint('LocalNotificationService.initialize skipped: $e');
    }
  }

  void markKeySeen(String idKey) {
    _shownKeys.add(idKey);
  }

  bool hasShownKey(String idKey) => _shownKeys.contains(idKey);

  Future<bool> showPaymentStatusNotification({
    required String idKey,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (_shownKeys.contains(idKey)) return false;
    _shownKeys.add(idKey);

    final alert = PaymentNotificationPayload(
      idKey: idKey,
      title: title,
      body: body,
      payload: payload,
    );

    if (_presenter != null) {
      await _presenter(alert);
      return true;
    }

    if (kIsWeb) return false;
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return false;

    try {
      final notificationId = idKey.hashCode & 0x7fffffff;
      const androidDetails = AndroidNotificationDetails(
        paymentChannelId,
        paymentChannelName,
        channelDescription: paymentChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        icon: '@mipmap/ic_launcher',
        styleInformation: BigTextStyleInformation(''),
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      await _plugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
      return true;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('LocalNotificationService.show skipped: $e');
      return false;
    }
  }

  void resetDedupCache() {
    _shownKeys.clear();
  }
}

