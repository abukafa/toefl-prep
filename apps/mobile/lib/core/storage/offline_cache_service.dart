import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/toefl_models.dart';

/// Layanan penyimpanan lokal menggunakan [SharedPreferences] untuk cache
/// paket drill semi-offline, privacy consent, dan progres lokal.
class OfflineCacheService {
  OfflineCacheService(this._prefs);

  final SharedPreferences _prefs;

  static const String _keyCachedDrillIds = 'toefl_cached_drill_ids';
  static const String _keyDrillPrefix = 'toefl_cached_drill_';
  static const String _keyVoiceConsent = 'toefl_consent_voice_retention';
  static const String _keyCampusConsent = 'toefl_consent_campus_analytics';
  static const String _keyTodayMinutes = 'toefl_local_today_minutes';
  static const String _keyCurrentBand = 'toefl_local_current_band';
  static const String _keyStreakDays = 'toefl_local_streak_days';
  static const String _keyAiCreditsUsed = 'toefl_local_ai_credits_used';

  Set<String> getCachedDrillIds() {
    final list = _prefs.getStringList(_keyCachedDrillIds) ?? const [];
    return list.toSet();
  }

  Future<void> saveDrillPack(DrillPack pack) async {
    final ids = getCachedDrillIds()..add(pack.id);
    await _prefs.setStringList(_keyCachedDrillIds, ids.toList());
    await _prefs.setString('$_keyDrillPrefix${pack.id}', jsonEncode(pack.toJson()));
  }

  Future<void> removeDrillPack(String drillId) async {
    final ids = getCachedDrillIds()..remove(drillId);
    await _prefs.setStringList(_keyCachedDrillIds, ids.toList());
    await _prefs.remove('$_keyDrillPrefix$drillId');
  }

  DrillPack? getCachedDrillPack(String drillId) {
    final raw = _prefs.getString('$_keyDrillPrefix$drillId');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return DrillPack.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  bool getVoiceRetentionConsent({bool fallback = true}) =>
      _prefs.getBool(_keyVoiceConsent) ?? fallback;

  Future<void> setVoiceRetentionConsent(bool value) =>
      _prefs.setBool(_keyVoiceConsent, value);

  bool getCampusAnalyticsConsent({bool fallback = true}) =>
      _prefs.getBool(_keyCampusConsent) ?? fallback;

  Future<void> setCampusAnalyticsConsent(bool value) =>
      _prefs.setBool(_keyCampusConsent, value);

  int getTodayMinutes({int fallback = 18}) =>
      _prefs.getInt(_keyTodayMinutes) ?? fallback;

  Future<void> setTodayMinutes(int minutes) =>
      _prefs.setInt(_keyTodayMinutes, minutes);

  double getCurrentBand({double fallback = 4.2}) =>
      _prefs.getDouble(_keyCurrentBand) ?? fallback;

  Future<void> setCurrentBand(double band) =>
      _prefs.setDouble(_keyCurrentBand, band);

  int getStreakDays({int fallback = 7}) =>
      _prefs.getInt(_keyStreakDays) ?? fallback;

  Future<void> setStreakDays(int days) =>
      _prefs.setInt(_keyStreakDays, days);

  int getAiCreditsUsed({int fallback = 7}) =>
      _prefs.getInt(_keyAiCreditsUsed) ?? fallback;

  Future<void> setAiCreditsUsed(int used) =>
      _prefs.setInt(_keyAiCreditsUsed, used);
}
