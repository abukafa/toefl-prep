import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/toefl_models.dart';
import '../network/api_client.dart';
import '../storage/offline_cache_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main');
});

final offlineCacheServiceProvider = Provider<OfflineCacheService>((ref) {
  return OfflineCacheService(ref.watch(sharedPreferencesProvider));
});

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    cache: ref.watch(offlineCacheServiceProvider),
    onUnauthorized: () {
      ref.read(authControllerProvider.notifier).handleUnauthorized();
    },
  );
});

/// State autentikasi aplikasi berbasis JWT session.
class AuthState {
  const AuthState({
    required this.isAuthenticated,
    this.role = 'student',
    this.avatarUrl,
    this.isLoading = false,
    this.errorMessage,
  });

  final bool isAuthenticated;
  final String role;
  final String? avatarUrl;
  final bool isLoading;
  final String? errorMessage;

  bool get hasAccess => isAuthenticated;
  bool get isStaff => role == 'admin' || role == 'lecturer';

  AuthState copyWith({
    bool? isAuthenticated,
    String? role,
    String? avatarUrl,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      role: role ?? this.role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthController extends Notifier<AuthState> {
  static const String _googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue:
        '657327721751-9sc013skbeocpdlq8qvg5lnifnf0rer1.apps.googleusercontent.com',
  );
  static bool _googleInitialized = false;

  @override
  AuthState build() {
    final cache = ref.watch(offlineCacheServiceProvider);
    final token = cache.getAuthToken();
    final role = cache.getAuthRole() ?? 'student';
    final avatarUrl = cache.getAuthAvatarUrl();
    return AuthState(
      isAuthenticated: token != null && token.isNotEmpty,
      role: role,
      avatarUrl: avatarUrl,
    );
  }

  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize(
          clientId: kIsWeb ? _googleClientId : null,
          serverClientId: kIsWeb ? null : _googleClientId,
        );
        _googleInitialized = true;
      }

      String? idToken;
      String? accessToken;

      if (GoogleSignIn.instance.supportsAuthenticate()) {
        final account = await GoogleSignIn.instance.authenticate();
        idToken = account.authentication.idToken;
        try {
          final authz = await account.authorizationClient.authorizationForScopes(
            const ['email', 'profile'],
          );
          accessToken = authz?.accessToken;
        } catch (_) {}
      } else {
        // Web (google_sign_in_web): authenticate() is unsupported; use OAuth2 scope popup.
        final authz = await GoogleSignIn.instance.authorizationClient
            .authorizeScopes(const ['email', 'profile']);
        accessToken = authz.accessToken;
      }

      await ref.read(apiClientProvider).loginWithGoogle(
            idToken: idToken,
            accessToken: accessToken,
          );
      final cache = ref.read(offlineCacheServiceProvider);
      final role = cache.getAuthRole() ?? 'student';
      final avatarUrl = cache.getAuthAvatarUrl();
      state = AuthState(
        isAuthenticated: true,
        role: role,
        avatarUrl: avatarUrl,
        isLoading: false,
      );
      ref.invalidate(profileProvider);
      ref.invalidate(drillsProvider);
      ref.invalidate(cohortAnalyticsProvider);
      return true;
    } on GoogleSignInException catch (e) {
      final isCanceled = e.code == GoogleSignInExceptionCode.canceled;
      state = state.copyWith(
        isLoading: false,
        errorMessage: isCanceled
            ? 'Google sign-in was canceled.'
            : (e.description ?? 'Google sign-in failed.'),
      );
      return false;
    } on ApiException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to sign in with Google: $e',
      );
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await ref.read(apiClientProvider).logout();
    state = const AuthState(
      isAuthenticated: false,
      isLoading: false,
    );
    ref.invalidate(profileProvider);
  }

  void handleUnauthorized() {
    if (!state.isAuthenticated) return;
    state = const AuthState(
      isAuthenticated: false,
      isLoading: false,
      errorMessage: 'Session expired. Please sign in again.',
    );
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class ProfileNotifier extends AsyncNotifier<UserProfile> {
  @override
  Future<UserProfile> build() {
    return ref.watch(apiClientProvider).fetchProfile();
  }

  Future<void> recordStudyProgress({
    int addedMinutes = 0,
    double? updatedBand,
  }) async {
    final current = state.value;
    if (current == null) return;

    final cache = ref.read(offlineCacheServiceProvider);
    final nextMinutes = current.todayMinutes + addedMinutes;
    final nextBand = updatedBand ?? current.currentBand;

    await cache.setTodayMinutes(nextMinutes);
    await cache.setCurrentBand(nextBand);

    state = AsyncData(
      current.copyWith(todayMinutes: nextMinutes, currentBand: nextBand),
    );
  }

  void updateAiCreditsUsed(int used) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(aiCreditsUsed: used));
  }

  Future<void> setVoiceRetentionConsent(bool value) async {
    final current = state.value;
    if (current == null) return;
    await ref.read(offlineCacheServiceProvider).setVoiceRetentionConsent(value);
    state = AsyncData(current.copyWith(voiceRetentionConsent: value));
    try {
      await ref.read(apiClientProvider).updatePrivacyConsent(
            voiceRetention: value,
          );
    } catch (_) {
      // Keep local state if offline; backend sync will retry next change.
    }
  }

  Future<void> setCampusAnalyticsConsent(bool value) async {
    final current = state.value;
    if (current == null) return;
    await ref.read(offlineCacheServiceProvider).setCampusAnalyticsConsent(value);
    state = AsyncData(current.copyWith(campusAnalyticsConsent: value));
    try {
      await ref.read(apiClientProvider).updatePrivacyConsent(
            campusAnalytics: value,
          );
    } catch (_) {
      // Keep local state if offline.
    }
  }
}

final profileProvider = AsyncNotifierProvider<ProfileNotifier, UserProfile>(
  ProfileNotifier.new,
);

final drillsProvider = FutureProvider.family<List<DrillPack>, String>((
  ref,
  section,
) {
  return ref.watch(apiClientProvider).fetchDrills(section: section);
});

final drillDetailProvider = FutureProvider.family<DrillPack, String>((
  ref,
  drillId,
) {
  return ref.watch(apiClientProvider).fetchDrillDetail(drillId);
});

class CachedDrillIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    return ref.watch(offlineCacheServiceProvider).getCachedDrillIds();
  }

  Future<void> toggleOfflinePack(DrillPack pack) async {
    final cache = ref.read(offlineCacheServiceProvider);
    if (state.contains(pack.id)) {
      await cache.removeDrillPack(pack.id);
      state = {...state}..remove(pack.id);
    } else {
      final fullPack = await ref.read(apiClientProvider).fetchDrillDetail(pack.id);
      await cache.saveDrillPack(fullPack);
      state = {...state, pack.id};
    }
  }
}

final cachedDrillIdsProvider =
    NotifierProvider<CachedDrillIdsNotifier, Set<String>>(
      CachedDrillIdsNotifier.new,
    );

final cohortAnalyticsProvider = FutureProvider<CohortAnalytics>((ref) {
  return ref.watch(apiClientProvider).fetchCohortAnalytics();
});

final publicCohortsProvider = FutureProvider<List<PublicCohortOption>>((ref) {
  return ref.watch(apiClientProvider).fetchPublicCohorts();
});
