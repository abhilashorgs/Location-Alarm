import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/location_alarm.dart';
import '../models/saved_place.dart';

/// Local JSON persistence backed by [SharedPreferences] across Android, iOS,
/// and Web.
class StorageService {
  static const _alarmsKey = 'location_alarm.alarms.v1';
  static const _placesKey = 'location_alarm.places.v1';
  static const _historyKey = 'location_alarm.history.v1';
  static const _settingsKey = 'location_alarm.settings.v1';

  Future<List<LocationAlarm>> loadAlarms() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_alarmsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(LocationAlarm.fromJson)
        .toList();
  }

  Future<void> saveAlarms(List<LocationAlarm> alarms) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _alarmsKey,
      jsonEncode(alarms.map((a) => a.toJson()).toList()),
    );
  }

  Future<List<SavedPlace>> loadPlaces() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_placesKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(SavedPlace.fromJson)
        .toList();
  }

  Future<void> savePlaces(List<SavedPlace> places) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _placesKey,
      jsonEncode(places.map((p) => p.toJson()).toList()),
    );
  }

  Future<List<AlarmTriggerEvent>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(AlarmTriggerEvent.fromJson)
        .toList();
  }

  Future<void> saveHistory(List<AlarmTriggerEvent> history) async {
    final prefs = await SharedPreferences.getInstance();
    // Cap history at 50 most recent events to keep storage lightweight.
    final trimmed = history.take(50).toList();
    await prefs.setString(
      _historyKey,
      jsonEncode(trimmed.map((e) => e.toJson()).toList()),
    );
  }

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return const AppSettings();
    return AppSettings.fromJson(decoded);
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }
}
