import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/timer_preset.dart';
import '../models/timer_record.dart';
import '../models/timer_snapshot.dart';
import 'display_refresh_service.dart';

class TimerStorageService {
  TimerStorageService(this._prefs);

  static const _recordsKey = 'timmer_records_v1';
  static const _presetsKey = 'timmer_presets_v1';
  static const _snapshotKey = 'timmer_snapshot_v1';
  static const _soundEnabledKey = 'timmer_sound_enabled_v1';
  static const _themeModeKey = 'timmer_theme_mode_v1';
  static const _dailyGoalMinutesKey = 'timmer_daily_goal_minutes_v1';
  static const _hyperIslandEnabledKey = 'timmer_hyper_island_enabled_v1';
  static const _displayRefreshModeKey = 'timmer_display_refresh_mode_v1';

  final SharedPreferences _prefs;

  static Future<TimerStorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return TimerStorageService(prefs);
  }

  List<TimerRecord> loadRecords() {
    final raw = _prefs.getString(_recordsKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(TimerRecord.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveRecords(List<TimerRecord> records) async {
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await _prefs.setString(_recordsKey, encoded);
  }

  List<TimerPreset> loadPresets() {
    final raw = _prefs.getString(_presetsKey);
    if (raw == null || raw.isEmpty) {
      return TimerPreset.defaultPresets();
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(TimerPreset.fromJson)
          .toList();
    } catch (_) {
      return TimerPreset.defaultPresets();
    }
  }

  Future<void> savePresets(List<TimerPreset> presets) async {
    final encoded = jsonEncode(presets.map((p) => p.toJson()).toList());
    await _prefs.setString(_presetsKey, encoded);
  }

  TimerSnapshot? loadSnapshot() {
    final raw = _prefs.getString(_snapshotKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return TimerSnapshot.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSnapshot(TimerSnapshot snapshot) async {
    await _prefs.setString(_snapshotKey, jsonEncode(snapshot.toJson()));
  }

  bool loadSoundEnabled() {
    return _prefs.getBool(_soundEnabledKey) ?? true;
  }

  Future<void> saveSoundEnabled(bool enabled) async {
    await _prefs.setBool(_soundEnabledKey, enabled);
  }

  ThemeMode loadThemeMode() {
    final raw = _prefs.getString(_themeModeKey);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == raw,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    await _prefs.setString(_themeModeKey, mode.name);
  }

  int loadDailyGoalMinutes() {
    return (_prefs.getInt(_dailyGoalMinutesKey) ?? 20).clamp(5, 240);
  }

  Future<void> saveDailyGoalMinutes(int minutes) async {
    await _prefs.setInt(_dailyGoalMinutesKey, minutes.clamp(5, 240));
  }

  bool loadHyperIslandEnabled() {
    return _prefs.getBool(_hyperIslandEnabledKey) ?? true;
  }

  Future<void> saveHyperIslandEnabled(bool enabled) async {
    await _prefs.setBool(_hyperIslandEnabledKey, enabled);
  }

  DisplayRefreshMode loadDisplayRefreshMode() {
    return DisplayRefreshMode.fromWire(
      _prefs.getString(_displayRefreshModeKey),
    );
  }

  Future<void> saveDisplayRefreshMode(DisplayRefreshMode mode) async {
    await _prefs.setString(_displayRefreshModeKey, mode.name);
  }
}
