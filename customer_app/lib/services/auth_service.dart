import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import '../core/constants/app_config.dart';
import '../core/network/api_client.dart';
import '../models/customer_address_model.dart';
import '../models/user_model.dart';

enum SocialAuthProvider {
  google,
  apple;

  String get supabaseId => name;

  String get displayName => switch (this) {
        SocialAuthProvider.google => 'Google',
        SocialAuthProvider.apple => 'Apple',
      };
}

typedef OAuthLauncher = Future<String> Function({
  required String url,
  required String callbackUrlScheme,
});

class AuthResult {
  const AuthResult({
    this.user,
    this.needsEmailVerification = false,
    this.cancelled = false,
  });

  final UserModel? user;
  final bool needsEmailVerification;
  final bool cancelled;
}

class AuthService {
  AuthService({
    required ApiClient apiClient,
    OAuthLauncher? oauthLauncher,
  })  : _api = apiClient,
        _oauthLauncher = oauthLauncher ?? _defaultOAuthLauncher;

  final ApiClient _api;
  final OAuthLauncher _oauthLauncher;

  static Future<String> _defaultOAuthLauncher({
    required String url,
    required String callbackUrlScheme,
  }) {
    return FlutterWebAuth2.authenticate(
      url: url,
      callbackUrlScheme: callbackUrlScheme,
    );
  }

  /// Generates a cryptographically random PKCE code verifier (RFC 7636).
  static String generatePkceVerifier() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  /// Computes the S256 PKCE code challenge for [verifier].
  static String generatePkceChallenge(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  /// Builds the Supabase Auth OAuth authorize URI with PKCE parameters.
  static Uri buildOAuthAuthorizeUri({
    required SocialAuthProvider provider,
    required String codeChallenge,
    String? redirectTo,
  }) {
    final base = Uri.parse(AppConfig.supabaseUrl);
    final query = <String, String>{
      'provider': provider.supabaseId,
      'redirect_to': redirectTo ?? AppConfig.oauthRedirectUrl,
      'code_challenge': codeChallenge,
      'code_challenge_method': 's256',
      if (provider == SocialAuthProvider.google) 'prompt': 'select_account',
    };
    return base.replace(
      path: '/auth/v1/authorize',
      queryParameters: query,
    );
  }

  /// Extracts `sub` (user ID) from a JWT payload when available.
  static String? extractJwtSubject(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (decoded is Map<String, dynamic>) {
        final sub = decoded['sub']?.toString();
        if (sub != null && sub.isNotEmpty) return sub;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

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

  /// Signs in (or creates a customer account) via Google or Apple using
  /// Supabase Auth OAuth with PKCE and an in-app browser session.
  Future<AuthResult> signInWithOAuth(SocialAuthProvider provider) async {
    final codeVerifier = generatePkceVerifier();
    final codeChallenge = generatePkceChallenge(codeVerifier);
    final authorizeUri = buildOAuthAuthorizeUri(
      provider: provider,
      codeChallenge: codeChallenge,
    );

    final String callbackUrl;
    try {
      callbackUrl = await _oauthLauncher(
        url: authorizeUri.toString(),
        callbackUrlScheme: AppConfig.oauthCallbackScheme,
      );
    } on PlatformException catch (e) {
      final code = e.code.toUpperCase();
      final msg = (e.message ?? '').toLowerCase();
      if (code == 'CANCELED' ||
          code == 'CANCELLED' ||
          msg.contains('cancel') ||
          msg.contains('user canceled')) {
        return const AuthResult(cancelled: true);
      }
      throw Exception(
        'Could not open ${provider.displayName} sign-in: ${e.message ?? e.code}',
      );
    }

    final uri = Uri.parse(callbackUrl);
    final params = <String, String>{
      ...uri.queryParameters,
      if (uri.fragment.isNotEmpty) ...Uri.splitQueryString(uri.fragment),
    };

    final oauthError = params['error_description'] ?? params['error'];
    if (oauthError != null && oauthError.trim().isNotEmpty) {
      final lower = oauthError.toLowerCase();
      if (lower.contains('unsupported provider') ||
          lower.contains('provider is not enabled')) {
        throw Exception(
          '${provider.displayName} sign-in is not yet enabled on the server. '
          'Enable ${provider.displayName} in Supabase Authentication → Providers.',
        );
      }
      if (lower.contains('access_denied') || lower.contains('cancel')) {
        return const AuthResult(cancelled: true);
      }
      throw Exception(oauthError.replaceAll('+', ' '));
    }

    String? accessToken = params['access_token'];
    String? refreshToken = params['refresh_token'];
    String? authUid;

    final authCode = params['code'];
    if (authCode != null && authCode.isNotEmpty) {
      final res = await _api.supabase.post<Map<String, dynamic>>(
        '/auth/v1/token?grant_type=pkce',
        data: {
          'auth_code': authCode,
          'code_verifier': codeVerifier,
        },
        options: Options(extra: const {'skipAuth': true}),
      );
      final data = res.data ?? const <String, dynamic>{};
      accessToken = data['access_token']?.toString();
      refreshToken = data['refresh_token']?.toString();
      final authUser = data['user'] as Map<String, dynamic>?;
      authUid = authUser?['id']?.toString();
    }

    if (accessToken == null || !isUsableJwt(accessToken)) {
      throw Exception(
        '${provider.displayName} sign-in did not return a valid session.',
      );
    }

    authUid ??= extractJwtSubject(accessToken);
    if (authUid == null || authUid.isEmpty) {
      throw Exception('Could not determine user identity from ${provider.displayName}.');
    }

    await _api.tokenStorage.saveSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: authUid,
    );

    // First-time OAuth users are provisioned by the DB trigger on auth.users;
    // retry once briefly if the row is still committing.
    UserModel? user = await fetchProfile(authUid);
    if (user == null) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      user = await fetchProfile(authUid);
    }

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

  static const _userSelectFields =
      'id,full_name,email,phone_number,avatar_url,role,is_active';

  Future<UserModel?> fetchProfile(String uid) async {
    final res = await _api.supabase.get<List<dynamic>>(
      '/rest/v1/users',
      queryParameters: {
        'select': _userSelectFields,
        'or': '(auth_user_id.eq.$uid,id.eq.$uid)',
        'limit': '1',
      },
    );
    final list = res.data ?? const [];
    if (list.isEmpty) return null;
    return UserModel.fromJson(list.first as Map<String, dynamic>);
  }

  Future<UserModel> uploadAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final lower = fileName.toLowerCase();
    final (ext, contentType) = lower.endsWith('.png')
        ? ('png', 'image/png')
        : lower.endsWith('.webp')
            ? ('webp', 'image/webp')
            : ('jpg', 'image/jpeg');

    final authUid = (await _api.tokenStorage.getUserId()) ?? userId;
    final objectPath =
        '$authUid/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _api.supabase.post<dynamic>(
      '/storage/v1/object/user-avatars/$objectPath',
      data: bytes,
      options: Options(
        headers: {
          'Content-Type': contentType,
          'x-upsert': 'true',
        },
      ),
    );

    final publicUrl =
        '${AppConfig.supabaseUrl}/storage/v1/object/public/user-avatars/$objectPath';

    if (AppConfig.useExpressBackend) {
      final res = await _api.express.patch<Map<String, dynamic>>(
        '/auth/me',
        data: {'avatar_url': publicUrl},
      );
      return UserModel.fromJson(res.data!['user'] as Map<String, dynamic>);
    }

    final res = await _api.supabase.patch<List<dynamic>>(
      '/rest/v1/users',
      queryParameters: {
        'id': 'eq.$userId',
        'select': _userSelectFields,
      },
      options: Options(headers: {'Prefer': 'return=representation'}),
      data: {'avatar_url': publicUrl},
    );
    return UserModel.fromJson(res.data!.first as Map<String, dynamic>);
  }

  Future<void> changePassword({required String newPassword}) async {
    if (AppConfig.useExpressBackend) {
      await _api.express.post<Map<String, dynamic>>(
        '/auth/change-password',
        data: {'new_password': newPassword},
      );
      return;
    }

    await _api.supabase.put<Map<String, dynamic>>(
      '/auth/v1/user',
      data: {'password': newPassword},
    );
  }

  Future<String> getPreferredPaymentProvider() =>
      _api.tokenStorage.getPreferredPaymentProvider();

  Future<void> setPreferredPaymentProvider(String provider) =>
      _api.tokenStorage.setPreferredPaymentProvider(provider);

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
      queryParameters: {
        'id': 'eq.$userId',
        'select': _userSelectFields,
      },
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

