import 'package:dio/dio.dart';

import '../core/api_config.dart';
import '../models/auth_user.dart';
import 'api_client.dart';

/// Contract for Luton Hospital Pharmacy authentication (OTP, Email, Google & /me).
abstract interface class AuthService {
  Future<String> sendOtp(String normalizedKenyaPhone);

  Future<AuthUser> verifyOtp({
    required String normalizedKenyaPhone,
    required String otpCode,
  });

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AuthUser> registerWithEmail({
    required String name,
    required String email,
    required String phone,
    required String password,
  });

  Future<AuthUser> signInWithGoogle({String? idToken});

  Future<AuthUser?> fetchMe();
}

/// Live Laravel API v1 auth service with seamless offline/mock fallback
/// whenever `https://pharmacy.lutonhospital.co.ke/api/v1` is unreachable.
class LutonApiAuthService implements AuthService {
  LutonApiAuthService({
    required ApiClient apiClient,
  }) : _api = apiClient;

  final ApiClient _api;
  static const String demoOtpCode = MockLutonAuthService.demoOtpCode;

  @override
  Future<String> sendOtp(String normalizedKenyaPhone) async {
    try {
      final response = await _api.post(
        ApiConfig.authOtpRequest,
        data: {'phone': normalizedKenyaPhone},
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final nested = ApiClient.unwrapData(data);
        final debugOtp = data['debug_otp'] ??
            data['otp'] ??
            (nested is Map<String, dynamic> ? nested['otp'] : null);
        if (debugOtp != null && debugOtp.toString().isNotEmpty) {
          return debugOtp.toString();
        }
      }
      return '';
    } on DioException catch (e) {
      if (ApiClient.allowOfflineFallbacks && ApiClient.isReachabilityError(e)) {
        return demoOtpCode;
      }
      throw FormatException(
        ApiClient.formatNetworkError(
          e,
          fallback: 'Unable to send OTP right now. Check your connection and retry.',
        ),
      );
    }
  }

  @override
  Future<AuthUser> verifyOtp({
    required String normalizedKenyaPhone,
    required String otpCode,
  }) async {
    final trimmedOtp = otpCode.trim();
    if (trimmedOtp.length != 6 || !RegExp(r'^\d{6}$').hasMatch(trimmedOtp)) {
      throw const FormatException('Please enter a valid 6-digit OTP code.');
    }

    try {
      final response = await _api.post(
        ApiConfig.authOtpVerify,
        data: {
          'phone': normalizedKenyaPhone,
          'otp': trimmedOtp,
          'code': trimmedOtp,
        },
      );
      final user = _parseAuthResponse(
        response.data,
        fallbackPhone: normalizedKenyaPhone,
        provider: AuthProviderType.phone,
      );
      if (user.token != null && user.token!.isNotEmpty) {
        await _api.saveToken(user.token!);
      }
      return user;
    } on DioException catch (e) {
      if (ApiClient.allowOfflineFallbacks && ApiClient.isReachabilityError(e)) {
        return MockLutonAuthService().verifyOtp(
          normalizedKenyaPhone: normalizedKenyaPhone,
          otpCode: trimmedOtp,
        );
      }
      throw FormatException(
        ApiClient.formatNetworkError(
          e,
          fallback: 'Invalid or expired OTP code. Please try again.',
        ),
      );
    }
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    if (!trimmedEmail.contains('@')) {
      throw const FormatException('Enter a valid email address.');
    }
    if (password.length < 6) {
      throw const FormatException('Password must be at least 6 characters.');
    }
    try {
      final response = await _api.post(
        ApiConfig.authLogin,
        data: {'email': trimmedEmail, 'password': password},
      );
      final user = _parseAuthResponse(
        response.data,
        provider: AuthProviderType.phone,
      );
      if (user.token != null && user.token!.isNotEmpty) {
        await _api.saveToken(user.token!);
      }
      return user;
    } on DioException catch (e) {
      if (ApiClient.allowOfflineFallbacks && ApiClient.isReachabilityError(e)) {
        return MockLutonAuthService().signInWithEmail(
          email: trimmedEmail,
          password: password,
        );
      }
      if (e.response?.statusCode == 404) {
        throw const FormatException(
          'Email sign-in is being activated on the server. Please use Phone OTP for instant sign-in.',
        );
      }
      throw FormatException(
        ApiClient.formatNetworkError(
          e,
          fallback: 'Invalid email or password. Please retry.',
        ),
      );
    }
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final trimmedName = name.trim();
    final trimmedEmail = email.trim();
    if (trimmedName.isEmpty) {
      throw const FormatException('Please enter your full name.');
    }
    if (!trimmedEmail.contains('@')) {
      throw const FormatException('Enter a valid email address.');
    }
    if (password.length < 6) {
      throw const FormatException('Password must be at least 6 characters.');
    }
    try {
      final response = await _api.post(
        ApiConfig.authRegister,
        data: {
          'name': trimmedName,
          'email': trimmedEmail,
          'phone': phone.trim(),
          'password': password,
          'password_confirmation': password,
        },
      );
      final user = _parseAuthResponse(
        response.data,
        fallbackPhone: phone.trim().isEmpty ? null : phone.trim(),
        provider: AuthProviderType.phone,
      );
      if (user.token != null && user.token!.isNotEmpty) {
        await _api.saveToken(user.token!);
      }
      return user;
    } on DioException catch (e) {
      if (ApiClient.allowOfflineFallbacks && ApiClient.isReachabilityError(e)) {
        return MockLutonAuthService().registerWithEmail(
          name: trimmedName,
          email: trimmedEmail,
          phone: phone,
          password: password,
        );
      }
      if (e.response?.statusCode == 404) {
        throw const FormatException(
          'Email registration is being activated on the server. Please use Phone OTP to create your account instantly.',
        );
      }
      throw FormatException(
        ApiClient.formatNetworkError(
          e,
          fallback: 'Registration failed. Please check your details and retry.',
        ),
      );
    }
  }

  @override
  Future<AuthUser> signInWithGoogle({String? idToken}) async {
    try {
      final response = await _api.post(
        ApiConfig.authGoogle,
        data: {
          'id_token': idToken ?? 'google_oauth_client_token',
        },
      );
      final user = _parseAuthResponse(
        response.data,
        provider: AuthProviderType.google,
      );
      if (user.token != null && user.token!.isNotEmpty) {
        await _api.saveToken(user.token!);
      }
      return user;
    } on DioException catch (e) {
      if (ApiClient.allowOfflineFallbacks && ApiClient.isReachabilityError(e)) {
        return MockLutonAuthService().signInWithGoogle(idToken: idToken);
      }
      throw FormatException(
        ApiClient.formatNetworkError(
          e,
          fallback: 'Google sign-in could not be completed. Try Phone OTP instead.',
        ),
      );
    }
  }

  @override
  Future<AuthUser?> fetchMe() async {
    final token = await _api.readToken();
    if (token == null || token.isEmpty) return null;

    try {
      final response = await _api.get(ApiConfig.authMe);
      final unwrapped = ApiClient.unwrapData(response.data);
      if (unwrapped is Map<String, dynamic>) {
        final userMap = unwrapped['user'] is Map<String, dynamic>
            ? unwrapped['user'] as Map<String, dynamic>
            : unwrapped;
        return _mapLaravelUser(
          userMap,
          token: token,
          defaultProvider: AuthProviderType.phone,
        );
      }
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        return null;
      }
      rethrow;
    }
  }

  AuthUser _parseAuthResponse(
    dynamic raw, {
    String? fallbackPhone,
    required AuthProviderType provider,
  }) {
    final map = raw is Map<String, dynamic> ? raw : <String, dynamic>{};
    final unwrapped = ApiClient.unwrapData(map);
    final payload = unwrapped is Map<String, dynamic> ? unwrapped : map;

    final token = (payload['token'] ??
            payload['access_token'] ??
            map['token'] ??
            map['access_token'])
        ?.toString();

    final userJson = payload['user'] is Map<String, dynamic>
        ? payload['user'] as Map<String, dynamic>
        : payload;

    return _mapLaravelUser(
      userJson,
      token: token,
      fallbackPhone: fallbackPhone,
      defaultProvider: provider,
    );
  }

  AuthUser _mapLaravelUser(
    Map<String, dynamic> json, {
    String? token,
    String? fallbackPhone,
    required AuthProviderType defaultProvider,
  }) {
    final email = json['email']?.toString();
    final phone = json['phone']?.toString() ??
        json['phone_number']?.toString() ??
        fallbackPhone;
    final name = json['name']?.toString() ??
        json['full_name']?.toString() ??
        (phone != null ? 'Luton Patient' : 'Luton Member');

    final providerStr = json['provider']?.toString();
    final provider = providerStr == 'google'
        ? AuthProviderType.google
        : (providerStr == 'phone' ? AuthProviderType.phone : defaultProvider);

    return AuthUser(
      id: (json['id'] ?? 'user').toString(),
      name: name,
      phone: phone,
      email: email,
      provider: provider,
      token: token,
    );
  }
}

/// Offline/demo implementation retained for fallback and unit tests.
class MockLutonAuthService implements AuthService {
  static const String demoOtpCode = '123456';

  /// Validates and normalizes Kenyan mobile numbers to `+254XXXXXXXXX`.
  static String? normalizeKenyaPhone(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\s\-()]'), '');
    if (cleaned.isEmpty) return null;

    String digits;
    if (cleaned.startsWith('+254')) {
      digits = cleaned.substring(4);
    } else if (cleaned.startsWith('254')) {
      digits = cleaned.substring(3);
    } else if (cleaned.startsWith('0')) {
      digits = cleaned.substring(1);
    } else {
      digits = cleaned;
    }

    if (!RegExp(r'^[17]\d{8}$').hasMatch(digits)) {
      return null;
    }
    return '+254$digits';
  }

  @override
  Future<String> sendOtp(String normalizedKenyaPhone) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return demoOtpCode;
  }

  @override
  Future<AuthUser> verifyOtp({
    required String normalizedKenyaPhone,
    required String otpCode,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (otpCode.trim().length != 6 ||
        !RegExp(r'^\d{6}$').hasMatch(otpCode.trim())) {
      throw const FormatException('Please enter a valid 6-digit OTP code.');
    }
    if (otpCode.trim() != demoOtpCode) {
      throw const FormatException(
        'Invalid OTP code. Use demo code 123456 when offline.',
      );
    }

    final suffix =
        normalizedKenyaPhone.substring(normalizedKenyaPhone.length - 4);
    return AuthUser(
      id: 'phone-$suffix',
      name: 'Luton Patient ($suffix)',
      phone: normalizedKenyaPhone,
      provider: AuthProviderType.phone,
      token: 'luton_otp_${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final namePart = email.split('@').first;
    final displayName = namePart.isEmpty
        ? 'Luton Patient'
        : '${namePart[0].toUpperCase()}${namePart.substring(1)}';
    return AuthUser(
      id: 'email-${DateTime.now().millisecondsSinceEpoch}',
      name: displayName,
      email: email.trim(),
      phone: '+254712345678',
      provider: AuthProviderType.phone,
      token: 'luton_email_${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return AuthUser(
      id: 'reg-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      email: email.trim(),
      phone: phone.trim().isEmpty ? '+254712345678' : phone.trim(),
      provider: AuthProviderType.phone,
      token: 'luton_reg_${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  @override
  Future<AuthUser> signInWithGoogle({String? idToken}) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return AuthUser(
      id: 'google-grace-001',
      name: 'Grace Wanjiku',
      email: 'grace.wanjiku@gmail.com',
      phone: '+254712345678',
      provider: AuthProviderType.google,
      token: 'luton_google_${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  @override
  Future<AuthUser?> fetchMe() async => null;
}
