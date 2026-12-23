import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/notification_service.dart';
import '../services/secure_storage_service.dart';
import 'auth_provider.dart';
import 'orders_provider.dart';

@immutable
class AppBootstrapState {
  const AppBootstrapState({
    this.initialized = false,
    this.seenOnboarding = false,
    this.preferredBranch = 'China Centre, Ngong Road',
  });

  final bool initialized;
  final bool seenOnboarding;
  final String preferredBranch;

  AppBootstrapState copyWith({
    bool? initialized,
    bool? seenOnboarding,
    String? preferredBranch,
  }) {
    return AppBootstrapState(
      initialized: initialized ?? this.initialized,
      seenOnboarding: seenOnboarding ?? this.seenOnboarding,
      preferredBranch: preferredBranch ?? this.preferredBranch,
    );
  }
}

class AppBootstrapNotifier extends Notifier<AppBootstrapState> {
  @override
  AppBootstrapState build() => const AppBootstrapState();

  /// Runs parallel startup checks (session token, onboarding flag, branch,
  /// incomplete orders & local notification setup) with a hard timeout.
  Future<AppBootstrapState> runStartupChecks() async {
    final storage = ref.read(secureStorageProvider);
    final authNotifier = ref.read(authProvider.notifier);

    var seenOnboarding = state.seenOnboarding;
    var branch = state.preferredBranch;

    try {
      await Future.wait<void>([
        authNotifier.restoreSession(),
        ref.read(incompleteOrdersProvider.notifier).restore(),
        LutonNotificationService.instance.ensureInitialized(),
        storage.read(SecureStorageService.keySeenOnboarding).then((val) {
          seenOnboarding = val == 'true';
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
    );
    return state;
  }

  Future<void> markOnboardingSeen() async {
    state = state.copyWith(seenOnboarding: true, initialized: true);
    await ref
        .read(secureStorageProvider)
        .write(SecureStorageService.keySeenOnboarding, 'true');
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
