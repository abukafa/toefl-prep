import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    this.isLoading = false,
    this.errorMessage,
  });

  final bool isAuthenticated;
  final String role;
  final bool isLoading;
  final String? errorMessage;

  bool get hasAccess => isAuthenticated;
  bool get isStaff => role == 'admin' || role == 'lecturer';

  AuthState copyWith({
    bool? isAuthenticated,
    String? role,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      role: role ?? this.role,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final cache = ref.watch(offlineCacheServiceProvider);
    final token = cache.getAuthToken();
    final role = cache.getAuthRole() ?? 'student';
    return AuthState(
      isAuthenticated: token != null && token.isNotEmpty,
      role: role,
    );
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ref.read(apiClientProvider).login(
            email: email,
            password: password,
          );
      final role = ref.read(offlineCacheServiceProvider).getAuthRole() ?? 'student';
      state = AuthState(
        isAuthenticated: true,
        role: role,
        isLoading: false,
      );
      ref.invalidate(profileProvider);
      ref.invalidate(drillsProvider);
      ref.invalidate(cohortAnalyticsProvider);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to sign in. Please try again.',
      );
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String cohortId,
    required double targetBand,
    required bool voiceRetention,
    required bool campusAnalytics,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ref.read(apiClientProvider).register(
            name: name,
            email: email,
            password: password,
            cohortId: cohortId,
            targetBand: targetBand,
            voiceRetention: voiceRetention,
            campusAnalytics: campusAnalytics,
          );
      state = const AuthState(
        isAuthenticated: true,
        role: 'student',
        isLoading: false,
      );
      ref.invalidate(profileProvider);
      ref.invalidate(drillsProvider);
      ref.invalidate(cohortAnalyticsProvider);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to register. Please try again.',
      );
      return false;
    }
  }

  Future<void> logout() async {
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
