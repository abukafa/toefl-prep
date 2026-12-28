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
  return ApiClient(cache: ref.watch(offlineCacheServiceProvider));
});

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
  }

  Future<void> setCampusAnalyticsConsent(bool value) async {
    final current = state.value;
    if (current == null) return;
    await ref.read(offlineCacheServiceProvider).setCampusAnalyticsConsent(value);
    state = AsyncData(current.copyWith(campusAnalyticsConsent: value));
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
