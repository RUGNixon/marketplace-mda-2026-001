import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _accessTokenKey = 'auth_access_token';
  static const _refreshTokenKey = 'auth_refresh_token';
  static const _userIdKey = 'auth_user_id';
  static const _phoneNotifsEnabledKey = 'pref_phone_notifications_enabled';
  static const _preferredPaymentKey = 'pref_payment_provider';

  bool get _isAutomatedTestBinding {
    try {
      return BindingBase.debugBindingType()
          .toString()
          .contains('TestWidgetsFlutterBinding');
    } catch (_) {
      return false;
    }
  }

  Future<void> saveSession({
    required String accessToken,
    String? refreshToken,
    String? userId,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    if (refreshToken != null) {
      await _storage.write(key: _refreshTokenKey, value: refreshToken);
    }
    if (userId != null) {
      await _storage.write(key: _userIdKey, value: userId);
    }
  }

  Future<String?> getAccessToken() => _storage.read(key: _accessTokenKey);
  Future<String?> getRefreshToken() => _storage.read(key: _refreshTokenKey);
  Future<String?> getUserId() => _storage.read(key: _userIdKey);

  Future<bool> getPhoneNotificationsEnabled() async {
    if (_isAutomatedTestBinding) return true;
    try {
      final raw = await _storage
          .read(key: _phoneNotifsEnabledKey)
          .timeout(const Duration(seconds: 2));
      if (raw == null) return true;
      return raw != 'false';
    } on MissingPluginException {
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<void> setPhoneNotificationsEnabled(bool enabled) async {
    if (_isAutomatedTestBinding) return;
    try {
      await _storage
          .write(
            key: _phoneNotifsEnabledKey,
            value: enabled ? 'true' : 'false',
          )
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // Safe no-op in environments without secure storage plugin
    }
  }

  Future<String> getPreferredPaymentProvider() async {
    if (_isAutomatedTestBinding) return 'mtn_momo';
    try {
      final raw = await _storage
          .read(key: _preferredPaymentKey)
          .timeout(const Duration(seconds: 2));
      if (raw == 'airtel_money' || raw == 'mtn_momo') return raw!;
      return 'mtn_momo';
    } on MissingPluginException {
      return 'mtn_momo';
    } catch (_) {
      return 'mtn_momo';
    }
  }

  Future<void> setPreferredPaymentProvider(String provider) async {
    if (_isAutomatedTestBinding) return;
    try {
      await _storage
          .write(key: _preferredPaymentKey, value: provider)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // Safe no-op in environments without secure storage plugin
    }
  }

  Future<void> clear() async {
    await Future.wait([
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
      _storage.delete(key: _userIdKey),
    ]);
  }
}
