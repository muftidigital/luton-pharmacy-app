import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/api_config.dart';
import 'secure_storage_service.dart';

/// Shared HTTP client wrapping [Dio] with automatic Bearer token injection
/// via [SecureStorageService] and clean 401 session handling.
class ApiClient {
  ApiClient({
    required this.storage,
    Dio? dio,
    this.onUnauthorized,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: ApiConfig.baseUrl,
                connectTimeout: ApiConfig.connectTimeout,
                receiveTimeout: ApiConfig.receiveTimeout,
                sendTimeout: ApiConfig.sendTimeout,
                headers: const <String, dynamic>{
                  'Accept': 'application/json',
                },
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await storage.read(SecureStorageService.keyAuthToken);
          if (token != null && token.trim().isNotEmpty) {
            options.headers['Authorization'] = 'Bearer ${token.trim()}';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401) {
            await clearToken();
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  /// Strict production guard: offline mock fallbacks are ALWAYS disabled in
  /// Play Store / release builds and disabled by default in debug builds
  /// unless explicitly opted in via `--dart-define=LUTON_ALLOW_OFFLINE_MOCK=true`.
  static const bool allowOfflineFallbacks = !kReleaseMode &&
      bool.fromEnvironment('LUTON_ALLOW_OFFLINE_MOCK', defaultValue: false);

  final SecureStorageService storage;
  final Dio _dio;
  void Function()? onUnauthorized;

  Dio get dio => _dio;

  Future<String?> readToken() =>
      storage.read(SecureStorageService.keyAuthToken);

  Future<void> saveToken(String token) async {
    if (token.trim().isEmpty) return;
    await storage.write(SecureStorageService.keyAuthToken, token.trim());
  }

  Future<void> clearToken() async {
    await storage.delete(SecureStorageService.keyAuthToken);
    await storage.delete(SecureStorageService.keyAuthUser);
  }

  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) {
    return _dio.get<dynamic>(
      path,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response<dynamic>> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) {
    return _dio.post<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response<dynamic>> postMultipart(
    String path, {
    required FormData formData,
    Options? options,
  }) {
    return _dio.post<dynamic>(
      path,
      data: formData,
      options: (options ?? Options()).copyWith(
        contentType: 'multipart/form-data',
      ),
    );
  }

  /// Unwraps common Laravel API response envelopes (`{ "data": ... }`).
  static dynamic unwrapData(dynamic payload) {
    if (payload is Map<String, dynamic> && payload.containsKey('data')) {
      return payload['data'];
    }
    return payload;
  }

  /// Extracts a human-friendly Laravel validation or error message.
  static String? extractErrorMessage(DioException e) {
    final data = e.response?.data;
    if (data is Map<String, dynamic>) {
      final msg = data['message'];
      if (msg is String && msg.trim().isNotEmpty) return msg.trim();
      final errors = data['errors'];
      if (errors is Map<String, dynamic> && errors.isNotEmpty) {
        final firstVal = errors.values.first;
        if (firstVal is List && firstVal.isNotEmpty) {
          return firstVal.first.toString();
        }
      }
    }
    return null;
  }

  /// Returns an explicit, user-facing production error message for any [DioException].
  static String formatNetworkError(
    DioException e, {
    String fallback =
        'Unable to reach Luton Hospital Pharmacy servers. Check your connection and try again.',
  }) {
    final serverMessage = extractErrorMessage(e);
    if (serverMessage != null) return serverMessage;

    final status = e.response?.statusCode;
    if (status == 401) {
      return 'Please sign in to continue with your order.';
    }
    if (status == 403) {
      return 'You are not authorized to perform this action.';
    }
    if (status == 422) {
      return 'Please review your order details and try again.';
    }
    if (status == 503) {
      return 'This service is temporarily unavailable. Please try again shortly or call 0111 003 400.';
    }
    if (status != null && status >= 500) {
      return 'Luton Pharmacy server encountered an error (HTTP $status). Please try again shortly.';
    }

    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'Request timed out. Check your internet connection and try again.',
      DioExceptionType.connectionError =>
        'No internet connection. Please connect to the internet and try again.',
      _ => fallback,
    };
  }

  /// Offline fallback is disabled in production builds (`allowOfflineFallbacks == false`),
  /// ensuring API/network failures always surface explicitly instead of dummy data.
  static bool isReachabilityError(DioException e) {
    if (!allowOfflineFallbacks) {
      return false;
    }

    final status = e.response?.statusCode;
    final data = e.response?.data;
    final hasLaravelJsonError = data is Map<String, dynamic> &&
        (data.containsKey('message') || data.containsKey('errors'));

    if (status != null &&
        status >= 400 &&
        status < 500 &&
        status != 408 &&
        hasLaravelJsonError) {
      return false;
    }
    return true;
  }
}
