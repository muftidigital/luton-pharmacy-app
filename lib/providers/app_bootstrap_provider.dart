import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/notification_service.dart';
import '../services/secure_storage_service.dart';
import 'addresses_provider.dart';
import 'auth_provider.dart';
import 'notifications_provider.dart';
import 'orders_provider.dart';

@immutable
class AppBootstrapState {
  const AppBootstrapState({
    this.initialized = false,
    this.seenOnboarding = false,
    this.preferredBranch = 'China Centre, Ngong Road',
    this.cookiesConsent,
    this.seenLocationPrompt = false,
    this.deliveryPreference = '',
  });

  final bool initialized;
  final bool seenOnboarding;
  final String preferredBranch;

  /// `null` until user accepts (`'all'` or `'essential'`).
  final String? cookiesConsent;

  /// True once the one-time Home GPS location prompt has been answered or dismissed.
  final bool seenLocationPrompt;

  /// `'delivery'`, `'pickup'`, or `''` (not yet chosen).
  final String deliveryPreference;

  bool get hasAcceptedCookies =>
      cookiesConsent != null && cookiesConsent!.isNotEmpty;

  AppBootstrapState copyWith({
    bool? initialized,
    bool? seenOnboarding,
    String? preferredBranch,
    String? cookiesConsent,
    bool? seenLocationPrompt,
    String? deliveryPreference,
  }) {
    return AppBootstrapState(
      initialized: initialized ?? this.initialized,
      seenOnboarding: seenOnboarding ?? this.seenOnboarding,
      preferredBranch: preferredBranch ?? this.preferredBranch,
      cookiesConsent: cookiesConsent ?? this.cookiesConsent,
      seenLocationPrompt: seenLocationPrompt ?? this.seenLocationPrompt,
      deliveryPreference: deliveryPreference ?? this.deliveryPreference,
    );
  }
}

class AppBootstrapNotifier extends Notifier<AppBootstrapState> {
  @override
  AppBootstrapState build() => const AppBootstrapState();

  /// Runs parallel startup checks (session token, onboarding flag, branch,
  /// cookie consent, saved GPS addresses, unread notifications, incomplete orders).
  Future<AppBootstrapState> runStartupChecks() async {
    final storage = ref.read(secureStorageProvider);
    final authNotifier = ref.read(authProvider.notifier);

    var seenOnboarding = state.seenOnboarding;
    var branch = state.preferredBranch;
    var cookiesConsent = state.cookiesConsent;
    var seenLocationPrompt = state.seenLocationPrompt;
    var deliveryPreference = state.deliveryPreference;

    try {
      await Future.wait<void>([
        authNotifier.restoreSession(),
        ref.read(addressesProvider.notifier).restore(),
        ref.read(readNotificationsProvider.notifier).restore(),
        ref.read(incompleteOrdersProvider.notifier).restore(),
        LutonNotificationService.instance.ensureInitialized(),
        storage.read(SecureStorageService.keySeenOnboarding).then((val) {
          seenOnboarding = val == 'true';
        }),
        storage.read(SecureStorageService.keyCookiesConsent).then((val) {
          if (val != null && val.trim().isNotEmpty) {
            cookiesConsent = val.trim();
          }
        }),
        storage.read(SecureStorageService.keySeenLocationPrompt).then((val) {
          seenLocationPrompt = val == 'true';
        }),
        storage.read(SecureStorageService.keyDeliveryPreference).then((val) {
          if (val != null && val.trim().isNotEmpty) {
            deliveryPreference = val.trim();
          }
        }),
        storage.read(SecureStorageService.keyPreferredBranch).then((val) {
          // Single branch: always normalize to China Centre, Ngong Road.
          branch = 'China Centre, Ngong Road';
        }),
      ]).timeout(const Duration(milliseconds: 900));
    } catch (_) {
      // Fall back to safe defaults on timeout or storage errors.
    }

    state = AppBootstrapState(
      initialized: true,
      seenOnboarding: seenOnboarding,
      preferredBranch: branch,
      cookiesConsent: cookiesConsent,
      seenLocationPrompt: seenLocationPrompt,
      deliveryPreference: deliveryPreference,
    );
    return state;
  }

  Future<void> markOnboardingSeen() async {
    state = state.copyWith(seenOnboarding: true, initialized: true);
    await ref
        .read(secureStorageProvider)
        .write(SecureStorageService.keySeenOnboarding, 'true');
  }

  Future<void> setCookiesConsent(String mode) async {
    state = state.copyWith(cookiesConsent: mode);
    await ref
        .read(secureStorageProvider)
        .write(SecureStorageService.keyCookiesConsent, mode);
  }

  Future<void> markLocationPromptSeen() async {
    state = state.copyWith(seenLocationPrompt: true);
    await ref
        .read(secureStorageProvider)
        .write(SecureStorageService.keySeenLocationPrompt, 'true');
  }

  Future<void> setDeliveryPreference(String mode) async {
    state = state.copyWith(deliveryPreference: mode);
    await ref
        .read(secureStorageProvider)
        .write(SecureStorageService.keyDeliveryPreference, mode);
  }

  Future<void> setPreferredBranch(String branch) async {
    state = state.copyWith(preferredBranch: branch);
    await ref
        .read(secureStorageProvider)
        .write(SecureStorageService.keyPreferredBranch, branch);
  }
}

final appBootstrapProvider =
    NotifierProvider<AppBootstrapNotifier, AppBootstrapState>(
  AppBootstrapNotifier.new,
);
