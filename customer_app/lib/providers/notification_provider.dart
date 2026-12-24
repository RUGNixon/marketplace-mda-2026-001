import 'package:flutter/foundation.dart';

import '../core/utils/formatters.dart';
import '../models/notification_model.dart';
import '../services/local_notification_service.dart';
import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  NotificationProvider({
    required this._notificationService,
    LocalNotificationService? localNotificationService,
  }) : _localNotifications = localNotificationService;

  final NotificationService _notificationService;
  final LocalNotificationService? _localNotifications;

  List<NotificationModel> _notifications = const [];
  bool _loading = false;
  String? _error;

  String? _activeUserId;
  bool _hasLoadedOnce = false;
  final Set<String> _seenNotificationIds = <String>{};

  static const Set<String> _paymentNotificationTypes = {
    'payment_successful',
    'payment_failed',
    'payment_refunded',
  };

  List<NotificationModel> get notifications => _notifications;
  bool get loading => _loading;
  String? get error => _error;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  static String _paymentDedupKey(String orderId, String type) =>
      'payment:$orderId:$type';

  Future<void> loadNotifications(String? userId) async {
    if (userId == null) {
      clearLocal();
      return;
    }

    if (_activeUserId != userId) {
      _activeUserId = userId;
      _hasLoadedOnce = false;
      _seenNotificationIds.clear();
      _localNotifications?.resetDedupCache();
    }

    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final fetched = await _notificationService.fetchNotifications(userId);
      final isInitialLoad = !_hasLoadedOnce;
      _notifications = fetched;
      _hasLoadedOnce = true;

      for (final n in fetched) {
        final alreadySeen = _seenNotificationIds.contains(n.id);
        _seenNotificationIds.add(n.id);

        if (isInitialLoad) {
          if (n.referenceType == 'order' &&
              n.referenceId != null &&
              _paymentNotificationTypes.contains(n.type)) {
            _localNotifications?.markKeySeen(
              _paymentDedupKey(n.referenceId!, n.type),
            );
          }
          continue;
        }

        if (!alreadySeen &&
            !n.isRead &&
            _paymentNotificationTypes.contains(n.type)) {
          final idKey = (n.referenceType == 'order' && n.referenceId != null)
              ? _paymentDedupKey(n.referenceId!, n.type)
              : 'notif:${n.id}';
          await _localNotifications?.showPaymentStatusNotification(
            idKey: idKey,
            title: n.title,
            body: n.message,
            payload: n.referenceId,
          );
        }
      }
    } catch (e) {
      _error = Formatters.extractError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Immediately alerts the customer on their phone when a payment finishes
  /// processing (successful, failed, or refunded). Shares a dedup key with
  /// backend `public.notifications` rows so the user is never buzzed twice.
  Future<bool> notifyTransactionStatus({
    required String orderId,
    required String orderNumber,
    required String status,
    required double amount,
    required String currency,
    String? provider,
  }) async {
    if (status != 'successful' && status != 'failed' && status != 'refunded') {
      return false;
    }

    final service = _localNotifications;
    if (service == null) return false;

    final alert = LocalNotificationService.formatTransactionStatusAlert(
      orderNumber: orderNumber,
      status: status,
      amount: amount,
      currency: currency,
      provider: provider,
    );

    return service.showPaymentStatusNotification(
      idKey: _paymentDedupKey(orderId, 'payment_$status'),
      title: alert.title,
      body: alert.body,
      payload: orderId,
    );
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      await _notificationService.markAsRead(notificationId);
      _notifications = _notifications
          .map(
            (n) => n.id == notificationId
                ? NotificationModel(
                    id: n.id,
                    type: n.type,
                    title: n.title,
                    message: n.message,
                    referenceType: n.referenceType,
                    referenceId: n.referenceId,
                    isRead: true,
                    createdAt: n.createdAt,
                  )
                : n,
          )
          .toList();
      notifyListeners();
    } catch (e) {
      _error = Formatters.extractError(e);
      notifyListeners();
    }
  }

  void clearLocal() {
    _notifications = const [];
    _error = null;
    _activeUserId = null;
    _hasLoadedOnce = false;
    _seenNotificationIds.clear();
    _localNotifications?.resetDedupCache();
    notifyListeners();
  }
}
