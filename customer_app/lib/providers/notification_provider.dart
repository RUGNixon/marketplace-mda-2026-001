import 'package:flutter/foundation.dart';

import '../core/utils/formatters.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  NotificationProvider({required this._notificationService});

  final NotificationService _notificationService;

  List<NotificationModel> _notifications = const [];
  bool _loading = false;
  String? _error;

  List<NotificationModel> get notifications => _notifications;
  bool get loading => _loading;
  String? get error => _error;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  Future<void> loadNotifications(String? userId) async {
    if (userId == null) {
      _notifications = const [];
      notifyListeners();
      return;
    }
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _notifications = await _notificationService.fetchNotifications(userId);
    } catch (e) {
      _error = Formatters.extractError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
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
    notifyListeners();
  }
}

