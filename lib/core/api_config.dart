import 'media_url.dart';

/// Central API configuration for Luton Hospital Pharmacy backend (Laravel v1).
abstract final class ApiConfig {
  static const String hostOrigin = MediaUrlResolver.hostOrigin;
  static const String baseUrl = '$hostOrigin/api/v1';

  static const Duration connectTimeout = Duration(seconds: 12);
  static const Duration receiveTimeout = Duration(seconds: 18);
  static const Duration sendTimeout = Duration(seconds: 18);

  // Auth endpoints
  static const String authOtpRequest = '/auth/otp/request';
  static const String authOtpVerify = '/auth/otp/verify';
  static const String authLogin = '/auth/login';
  static const String authRegister = '/auth/register';
  static const String authGoogle = '/auth/google';
  static const String authMe = '/me';

  // Storefront & Pharmacy endpoints
  static const String categories = '/categories';
  static const String brands = '/brands';
  static const String products = '/products';
  static const String prescriptions = '/prescriptions';
  static const String deliveryQuote = '/delivery/quote';
  static const String orders = '/orders';

  static String resolveAssetUrl(String? raw) => MediaUrlResolver.resolve(raw);
}
