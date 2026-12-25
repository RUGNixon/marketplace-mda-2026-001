import 'package:dio/dio.dart';

import '../constants/app_config.dart';
import '../storage/token_storage.dart';

/// Unified HTTP client wrapping Supabase Auth/PostgREST/RPC and optional Express REST API.
class ApiClient {
  ApiClient({required this._tokenStorage}) {
    _supabaseDio = Dio(
      BaseOptions(
        baseUrl: AppConfig.supabaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        headers: {
          'apikey': AppConfig.supabasePublishableKey,
          'Content-Type': 'application/json',
        },
      ),
    );

    _expressDio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    _supabaseDio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.extra['skipAuth'] == true) {
            options.headers.remove('Authorization');
            handler.next(options);
            return;
          }
          final token = await _tokenStorage.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );

    _expressDio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.extra['skipAuth'] == true) {
            options.headers.remove('Authorization');
            handler.next(options);
            return;
          }
          final token = await _tokenStorage.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  final TokenStorage _tokenStorage;
  late final Dio _supabaseDio;
  late final Dio _expressDio;

  Dio get supabase => _supabaseDio;
  Dio get express => _expressDio;
  TokenStorage get tokenStorage => _tokenStorage;
}

