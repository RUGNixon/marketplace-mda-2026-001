import 'package:dio/dio.dart';

class Formatters {
  static String currency(num? amount, [String currency = 'RWF']) {
    final value = (amount ?? 0).round();
    final str = value.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final reverseIndex = str.length - i;
      buffer.write(str[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write(',');
      }
    }
    return '$currency ${buffer.toString()}';
  }

  static String dateTime(DateTime? dt) {
    if (dt == null) return '—';
    final local = dt.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = months[local.month - 1];
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '${local.day} $m ${local.year}, $h:$min';
  }

  static String extractError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final msg = data['error_description'] ??
            data['msg'] ??
            data['message'] ??
            data['error'];
        if (msg != null && msg.toString().isNotEmpty) {
          return msg.toString();
        }
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Connection timed out. Please check your internet and try again.';
      }
      if (error.type == DioExceptionType.connectionError) {
        return 'Unable to reach the marketplace server. Check your internet connection.';
      }
      return error.message ?? 'Network request failed.';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }
}

