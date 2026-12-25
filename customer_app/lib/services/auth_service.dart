import 'dart:convert';

import 'package:dio/dio.dart';

import '../core/constants/app_config.dart';
import '../core/network/api_client.dart';
import '../models/customer_address_model.dart';
import '../models/user_model.dart';

class AuthResult {
  const AuthResult({
    this.user,
    this.needsEmailVerification = false,
  });

  final UserModel? user;
  final bool needsEmailVerification;
}

class AuthService {
  AuthService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  /// Returns true when [token] is non-empty and, if formatted as a 3-part JWT,
  /// its `exp` claim (when present) has not elapsed yet.
  static bool isUsableJwt(String? token, {DateTime? now}) {
    final trimmed = token?.trim() ?? '';
    if (trimmed.isEmpty) return false;
    final parts = trimmed.split('.');
    if (parts.length != 3) return true;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (decoded is Map<String, dynamic>) {
        final exp = decoded['exp'];
        if (exp is num) {
          final currentEpochSeconds =
              (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
          if (currentEpochSeconds >= exp.toInt()) {
            return false;
          }
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasValidAccessToken() async {
    final token = await _api.tokenStorage.getAccessToken();
    return isUsableJwt(token);
  }

  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      final data = res.data!;
      final token = data['token']?.toString() ?? '';
      if (!isUsableJwt(token)) {
        throw Exception('Invalid authentication response.');
      }
      final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
      if (user.role != 'customer') {
        throw Exception('Please use a customer account to sign in here.');
      }
      await _api.tokenStorage.saveSession(
        accessToken: token,
        userId: user.id,
      );
      return AuthResult(user: user);
    }

    final res = await _api.supabase.post<Map<String, dynamic>>(
      '/auth/v1/token?grant_type=password',
      data: {'email': email.trim(), 'password': password},
    );
    final data = res.data!;
    final accessToken = data['access_token']?.toString();
    final refreshToken = data['refresh_token']?.toString();
    final authUser = data['user'] as Map<String, dynamic>?;
    final authUid = authUser?['id']?.toString();

    if (accessToken == null || authUid == null) {
      throw Exception('Invalid authentication response.');
    }

    await _api.tokenStorage.saveSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: authUid,
    );

    final user = await fetchProfile(authUid);
    if (user == null || !user.isActive) {
      await signOut();
      throw Exception('This customer account is inactive or unavailable.');
    }
    return AuthResult(user: user);
  }

  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String password,
    String? phoneNumber,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'full_name': fullName.trim(),
          'email': email.trim(),
          'password': password,
          if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
            'phone_number': phoneNumber.trim(),
          'role': 'customer',
        },
      );
      final data = res.data!;
      final token = data['token']?.toString() ?? '';
      if (!isUsableJwt(token)) {
        throw Exception('Invalid authentication response.');
      }
      final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
      await _api.tokenStorage.saveSession(
        accessToken: token,
        userId: user.id,
      );
      return AuthResult(user: user);
    }

    final res = await _api.supabase.post<Map<String, dynamic>>(
      '/auth/v1/signup',
      data: {
        'email': email.trim(),
        'password': password,
        'data': {'full_name': fullName.trim()},
      },
    );
    final data = res.data!;
    final session = data['session'] as Map<String, dynamic>?;
    final accessToken =
        (data['access_token'] ?? session?['access_token'])?.toString();
    final refreshToken =
        (data['refresh_token'] ?? session?['refresh_token'])?.toString();
    final authUid =
        (data['user']?['id'] ?? session?['user']?['id'])?.toString();

    if (accessToken == null || accessToken.isEmpty || authUid == null) {
      return const AuthResult(needsEmailVerification: true);
    }

    await _api.tokenStorage.saveSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: authUid,
    );

    if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
      try {
        await updateProfile(
          userId: authUid,
          fullName: fullName.trim(),
          phoneNumber: phoneNumber.trim(),
        );
      } catch (_) {
        // Non-blocking if phone number conflicts or is optional
      }
    }

    final user = await fetchProfile(authUid);
    return AuthResult(user: user);
  }

  Future<UserModel?> restoreSession() async {
    final token = await _api.tokenStorage.getAccessToken();
    final userId = await _api.tokenStorage.getUserId();
    if (token == null || token.trim().isEmpty) return null;

    if (AppConfig.useExpressBackend) {
      if (!isUsableJwt(token)) {
        await signOut();
        return null;
      }
      try {
        final res = await _api.express.get<Map<String, dynamic>>('/auth/me');
        return UserModel.fromJson(res.data!['user'] as Map<String, dynamic>);
      } catch (_) {
        await signOut();
        return null;
      }
    }

    if (userId == null) {
      await signOut();
      return null;
    }

    if (!isUsableJwt(token)) {
      final refreshed = await _tryRefreshSupabaseToken();
      if (!refreshed) {
        await signOut();
        return null;
      }
    }

    try {
      return await fetchProfile(userId);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        final refreshed = await _tryRefreshSupabaseToken();
        if (refreshed) {
          final uid = await _api.tokenStorage.getUserId();
          if (uid != null) return fetchProfile(uid);
        }
        await signOut();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _tryRefreshSupabaseToken() async {
    final refreshToken = await _api.tokenStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return false;
    try {
      final res = await _api.supabase.post<Map<String, dynamic>>(
        '/auth/v1/token?grant_type=refresh_token',
        data: {'refresh_token': refreshToken},
      );
      final data = res.data!;
      final accessToken = data['access_token']?.toString();
      final nextRefresh = data['refresh_token']?.toString();
      final uid = data['user']?['id']?.toString();
      if (accessToken == null) return false;
      await _api.tokenStorage.saveSession(
        accessToken: accessToken,
        refreshToken: nextRefresh ?? refreshToken,
        userId: uid,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<UserModel?> fetchProfile(String uid) async {
    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/users',
      queryParameters: {
        'select': 'id,full_name,email,phone_number,role,is_active',
        'or': '(auth_user_id.eq.$uid,id.eq.$uid)',
        'limit': '1',
      },
    );
    final list = res.data ?? const [];
    if (list.isEmpty) return null;
    return UserModel.fromJson(list.first as Map<String, dynamic>);
  }

  Future<UserModel> updateProfile({
    required String userId,
    required String fullName,
    String? phoneNumber,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.patch<Map<String, dynamic>>(
        '/auth/me',
        data: {
          'full_name': fullName.trim(),
          'phone_number': phoneNumber?.trim().isEmpty ?? true
              ? null
              : phoneNumber!.trim(),
        },
      );
      return UserModel.fromJson(res.data!['user'] as Map<String, dynamic>);
    }

    final res = await _api.supabase.patch<List<dynamic>>(
      '/rest/v1/users',
      queryParameters: {'id': 'eq.$userId'},
      options: Options(headers: {'Prefer': 'return=representation'}),
      data: {
        'full_name': fullName.trim(),
        'phone_number': phoneNumber?.trim().isEmpty ?? true
            ? null
            : phoneNumber!.trim(),
      },
    );
    return UserModel.fromJson(res.data!.first as Map<String, dynamic>);
  }

  Future<List<CustomerAddressModel>> fetchAddresses(String userId) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.get<Map<String, dynamic>>('/auth/addresses');
      final list = res.data?['addresses'] as List? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(CustomerAddressModel.fromJson)
          .toList();
    }

    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/customer_addresses',
      queryParameters: {
        'customer_id': 'eq.$userId',
        'select': '*',
        'order': 'is_default.desc,created_at.desc',
      },
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(CustomerAddressModel.fromJson)
        .toList();
  }

  Future<CustomerAddressModel> saveAddress({
    required String userId,
    required String label,
    required String recipientName,
    required String phoneNumber,
    required String addressLine,
    String? city,
    String? district,
    String? deliveryNotes,
    bool isDefault = false,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.post<Map<String, dynamic>>(
        '/auth/addresses',
        data: {
          'label': label.trim(),
          'recipient_name': recipientName.trim(),
          'phone_number': phoneNumber.trim(),
          'address_line': addressLine.trim(),
          'city': city?.trim(),
          'district': district?.trim(),
          'delivery_notes': deliveryNotes?.trim(),
          'is_default': isDefault,
        },
      );
      return CustomerAddressModel.fromJson(
          res.data!['address'] as Map<String, dynamic>);
    }

    if (isDefault) {
      await _api.supabase.patch<void>(
        '/rest/v1/customer_addresses',
        queryParameters: {'customer_id': 'eq.$userId', 'is_default': 'eq.true'},
        data: {'is_default': false},
      );
    }

    final res = await _api.supabase.post<List<dynamic>>(
      '/rest/v1/customer_addresses',
      options: Options(headers: {'Prefer': 'return=representation'}),
      data: {
        'customer_id': userId,
        'label': label.trim(),
        'recipient_name': recipientName.trim(),
        'phone_number': phoneNumber.trim(),
        'address_line': addressLine.trim(),
        'city': city?.trim().isEmpty ?? true ? null : city!.trim(),
        'district': district?.trim().isEmpty ?? true ? null : district!.trim(),
        'delivery_notes': deliveryNotes?.trim().isEmpty ?? true
            ? null
            : deliveryNotes!.trim(),
        'is_default': isDefault,
      },
    );
    return CustomerAddressModel.fromJson(
        res.data!.first as Map<String, dynamic>);
  }

  Future<CustomerAddressModel> updateAddress({
    required String userId,
    required String addressId,
    required String label,
    required String recipientName,
    required String phoneNumber,
    required String addressLine,
    String? city,
    String? district,
    String? deliveryNotes,
    bool isDefault = false,
  }) async {
    if (AppConfig.useExpressBackend) {
      final res = await _api.express.patch<Map<String, dynamic>>(
        '/auth/addresses/$addressId',
        data: {
          'label': label.trim(),
          'recipient_name': recipientName.trim(),
          'phone_number': phoneNumber.trim(),
          'address_line': addressLine.trim(),
          'city': city?.trim() ?? '',
          'district': district?.trim() ?? '',
          'delivery_notes': deliveryNotes?.trim() ?? '',
          'is_default': isDefault,
        },
      );
      return CustomerAddressModel.fromJson(
          res.data!['address'] as Map<String, dynamic>);
    }

    if (isDefault) {
      await _api.supabase.patch<void>(
        '/rest/v1/customer_addresses',
        queryParameters: {
          'customer_id': 'eq.$userId',
          'is_default': 'eq.true',
          'id': 'neq.$addressId',
        },
        data: {'is_default': false},
      );
    }

    final res = await _api.supabase.patch<List<dynamic>>(
      '/rest/v1/customer_addresses',
      queryParameters: {
        'id': 'eq.$addressId',
        'customer_id': 'eq.$userId',
      },
      options: Options(headers: {'Prefer': 'return=representation'}),
      data: {
        'label': label.trim(),
        'recipient_name': recipientName.trim(),
        'phone_number': phoneNumber.trim(),
        'address_line': addressLine.trim(),
        'city': city?.trim().isEmpty ?? true ? null : city!.trim(),
        'district': district?.trim().isEmpty ?? true ? null : district!.trim(),
        'delivery_notes': deliveryNotes?.trim().isEmpty ?? true
            ? null
            : deliveryNotes!.trim(),
        'is_default': isDefault,
      },
    );
    return CustomerAddressModel.fromJson(
        res.data!.first as Map<String, dynamic>);
  }

  Future<void> deleteAddress(String addressId) async {
    if (AppConfig.useExpressBackend) {
      await _api.express.delete<void>('/auth/addresses/$addressId');
      return;
    }
    await _api.supabase.delete<void>(
      '/rest/v1/customer_addresses',
      queryParameters: {'id': 'eq.$addressId'},
    );
  }

  Future<void> signOut() async {
    try {
      if (!AppConfig.useExpressBackend) {
        final token = await _api.tokenStorage.getAccessToken();
        if (token != null && token.isNotEmpty) {
          await _api.supabase.post<void>('/auth/v1/logout');
        }
      }
    } catch (_) {
      // Ignore logout network failures and clear local session
    } finally {
      await _api.tokenStorage.clear();
    }
  }
}

