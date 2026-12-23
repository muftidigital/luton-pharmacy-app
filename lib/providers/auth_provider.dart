import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/auth_user.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/secure_storage_service.dart';

final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  final client = ApiClient(storage: storage);
  client.onUnauthorized = () {
    ref.read(authProvider.notifier).handleUnauthorized();
  };
  return client;
});

final authServiceProvider = Provider<AuthService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return LutonApiAuthService(apiClient: apiClient);
});

@immutable
class AuthState {
  const AuthState({
    required this.user,
    this.isLoading = false,
    this.errorMessage,
  });

  final AuthUser user;
  final bool isLoading;
  final String? errorMessage;

  bool get isSignedIn => user.isSignedIn;
  bool get isGuest => user.isGuest;

  AuthState copyWith({
    AuthUser? user,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState(user: AuthUser.guest);

  SecureStorageService get _storage => ref.read(secureStorageProvider);
  AuthService get _authService => ref.read(authServiceProvider);

  /// Restores saved session from secure storage, then refreshes from `/me`
  /// when online while falling back cleanly to the cached profile if offline.
  Future<void> restoreSession() async {
    try {
      final token = await _storage.read(SecureStorageService.keyAuthToken);
      final rawUser = await _storage.read(SecureStorageService.keyAuthUser);
      if (token != null && token.isNotEmpty) {
        if (rawUser != null) {
          state = AuthState(user: AuthUser.fromJsonString(rawUser));
        }
        await refreshProfile(silent: true);
      }
    } catch (_) {
      // Keep cached or guest state safely.
    }
  }

  /// Calls `GET /me` to synchronize the signed-in user profile.
  Future<void> refreshProfile({bool silent = false}) async {
    final token = await _storage.read(SecureStorageService.keyAuthToken);
    if (token == null || token.isEmpty) return;

    if (!silent) {
      state = state.copyWith(isLoading: true, clearError: true);
    }

    try {
      final freshUser = await _authService.fetchMe();
      if (freshUser != null) {
        await _persistUser(freshUser);
        state = AuthState(user: freshUser);
      } else {
        state = const AuthState(user: AuthUser.guest);
      }
    } catch (_) {
      // Preserve existing cached session when API is unreachable.
      if (!silent) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  void handleUnauthorized() {
    if (state.isSignedIn) {
      state = const AuthState(user: AuthUser.guest);
    }
  }

  Future<String?> sendOtp(String normalizedPhone) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final demoOrDebugCode = await _authService.sendOtp(normalizedPhone);
      state = state.copyWith(isLoading: false, clearError: true);
      return demoOrDebugCode;
    } on FormatException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return null;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to send OTP. Please try again.',
      );
      return null;
    }
  }

  Future<bool> verifyOtp({
    required String normalizedPhone,
    required String otpCode,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _authService.verifyOtp(
        normalizedKenyaPhone: normalizedPhone,
        otpCode: otpCode,
      );
      await _persistUser(user);
      state = AuthState(user: user);
      return true;
    } on FormatException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'OTP verification failed. Please retry.',
      );
      return false;
    }
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _authService.signInWithEmail(
        email: email,
        password: password,
      );
      await _persistUser(user);
      state = AuthState(user: user);
      return true;
    } on FormatException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Sign in failed. Please check your credentials.',
      );
      return false;
    }
  }

  Future<bool> registerWithEmail({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _authService.registerWithEmail(
        name: name,
        email: email,
        phone: phone,
        password: password,
      );
      await _persistUser(user);
      state = AuthState(user: user);
      return true;
    } on FormatException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Registration failed. Please try again.',
      );
      return false;
    }
  }

  Future<bool> signInWithGoogle({String? idToken}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _authService.signInWithGoogle(idToken: idToken);
      await _persistUser(user);
      state = AuthState(user: user);
      return true;
    } on FormatException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Google sign-in could not be completed.',
      );
      return false;
    }
  }

  Future<void> continueAsGuest() async {
    state = const AuthState(user: AuthUser.guest);
  }

  Future<void> signOut() async {
    await ref.read(apiClientProvider).clearToken();
    state = const AuthState(user: AuthUser.guest);
  }

  /// Required by Apple App Store Guideline 5.1.1(v) & Google Play Data Safety:
  /// requests account deletion on the server (if signed in) and wipes all local
  /// credentials and cached user data from the device.
  Future<void> deleteAccount() async {
    final api = ref.read(apiClientProvider);
    try {
      await api.post('/auth/logout');
    } catch (_) {
      // Proceed with local data erasure even if token already expired.
    }
    try {
      await api.dio.delete<dynamic>('/account');
    } catch (_) {
      // Backend endpoint may not be provisioned yet; local erasure still runs.
    }
    await api.clearToken();
    await _storage.delete(SecureStorageService.keyIncompleteOrders);
    state = const AuthState(user: AuthUser.guest);
  }

  Future<void> _persistUser(AuthUser user) async {
    if (user.token != null && user.token!.isNotEmpty) {
      await _storage.write(SecureStorageService.keyAuthToken, user.token!);
    }
    await _storage.write(
      SecureStorageService.keyAuthUser,
      user.toJsonString(),
    );
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
