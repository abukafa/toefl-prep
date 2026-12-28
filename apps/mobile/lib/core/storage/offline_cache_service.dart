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
  static const String _keyAuthToken = 'toefl_auth_access_token';
  static const String _keyAuthEmail = 'toefl_auth_email';
  static const String _keyAuthRole = 'toefl_auth_role';
  static const String _keyAuthAvatarUrl = 'toefl_auth_avatar_url';

  String? getAuthToken() {
    final token = _prefs.getString(_keyAuthToken);
    if (token == null || token.isEmpty) return null;
    return token;
  }

  Future<void> setAuthToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _prefs.remove(_keyAuthToken);
    } else {
      await _prefs.setString(_keyAuthToken, token);
    }
  }

  String? getAuthEmail() => _prefs.getString(_keyAuthEmail);

  Future<void> setAuthEmail(String? email) async {
    if (email == null || email.isEmpty) {
      await _prefs.remove(_keyAuthEmail);
    } else {
      await _prefs.setString(_keyAuthEmail, email);
    }
  }

  String? getAuthRole() => _prefs.getString(_keyAuthRole);

  Future<void> setAuthRole(String? role) async {
    if (role == null || role.isEmpty) {
      await _prefs.remove(_keyAuthRole);
    } else {
      await _prefs.setString(_keyAuthRole, role);
    }
  }

  String? getAuthAvatarUrl() {
    final url = _prefs.getString(_keyAuthAvatarUrl);
    if (url == null || url.isEmpty) return null;
    return url;
  }

  Future<void> setAuthAvatarUrl(String? url) async {
    if (url == null || url.isEmpty) {
      await _prefs.remove(_keyAuthAvatarUrl);
    } else {
      await _prefs.setString(_keyAuthAvatarUrl, url);
    }
  }

  Future<void> clearAuth() => clearAuthSession();

  Future<void> clearAuthSession() async {
    await _prefs.remove(_keyAuthToken);
    await _prefs.remove(_keyAuthRole);
    await _prefs.remove(_keyAuthAvatarUrl);
  }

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
