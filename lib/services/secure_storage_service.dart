import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Safe wrapper around [FlutterSecureStorage] with an automatic in-memory
/// fallback so tests, emulators, or platforms without keychain access never crash.
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String keySeenOnboarding = 'luton_seen_onboarding';
  static const String keyAuthToken = 'luton_auth_token';
  static const String keyAuthUser = 'luton_auth_user';
  static const String keyPreferredBranch = 'luton_preferred_branch';
  static const String keyIncompleteOrders = 'luton_incomplete_orders';
  static const String keyCookiesConsent = 'luton_cookies_consent';
  static const String keySeenLocationPrompt = 'luton_seen_location_prompt';
  static const String keyDeliveryPreference = 'luton_delivery_preference';
  static const String keySavedAddresses = 'luton_saved_addresses_json';
  static const String keyReadNotificationIds = 'luton_read_notification_ids';

  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = <String, String>{};

  Future<String?> read(String key) async {
    try {
      final value = await _storage
          .read(key: key)
          .timeout(const Duration(milliseconds: 500));
      if (value != null) {
        _memoryFallback[key] = value;
        return value;
      }
      return _memoryFallback[key];
    } on MissingPluginException {
      return _memoryFallback[key];
    } on PlatformException {
      return _memoryFallback[key];
    } catch (_) {
      return _memoryFallback[key];
    }
  }

  Future<void> write(String key, String value) async {
    _memoryFallback[key] = value;
    try {
      await _storage
          .write(key: key, value: value)
          .timeout(const Duration(milliseconds: 500));
    } on MissingPluginException {
      // In-memory fallback already updated.
    } on PlatformException {
      // In-memory fallback already updated.
    } catch (_) {
      // In-memory fallback already updated.
    }
  }

  Future<void> delete(String key) async {
    _memoryFallback.remove(key);
    try {
      await _storage
          .delete(key: key)
          .timeout(const Duration(milliseconds: 500));
    } on MissingPluginException {
      // In-memory fallback already updated.
    } on PlatformException {
      // In-memory fallback already updated.
    } catch (_) {
      // In-memory fallback already updated.
    }
  }
}
