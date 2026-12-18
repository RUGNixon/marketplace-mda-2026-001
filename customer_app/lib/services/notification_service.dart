import '../core/constants/app_config.dart';
import '../core/network/api_client.dart';
import '../models/notification_model.dart';

class NotificationService {
  NotificationService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<List<NotificationModel>> fetchNotifications(String userId) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>('/notifications');
      final list = res.data?['notifications'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(NotificationModel.fromJson)
          .toList();
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/notifications',
      queryParameters: {
        'user_id': 'eq.$userId',
        'select': '*',
        'order': 'created_at.desc',
        'limit': '50',
      },
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(NotificationModel.fromJson)
        .toList();
  }

  Future<void> markAsRead(String notificationId) async {
    if (AppConfig.useExpressBackend) {
      await _api.express.patch<void>('/notifications/$notificationId/read');
      return;
    }

    await _api.supabase.patch<void>(
      '/rest/v1/notifications',
      queryParameters: {'id': 'eq.$notificationId'},
      data: {
        'is_read': true,
        'read_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }
}

