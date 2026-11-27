import 'dart:async';

import 'package:flutter/material.dart';

import '../models/timer_preset.dart';
import '../models/timer_record.dart';
import '../models/timer_snapshot.dart';
import '../models/workout_stats.dart';
import '../services/timer_feedback_service.dart';
import '../services/timer_storage_service.dart';
import '../utils/duration_formatter.dart';

@immutable
class TimerStats {
  const TimerStats({
    required this.todayCount,
    required this.todaySeconds,
    required this.totalCount,
    required this.totalSeconds,
    required this.completedCount,
  });

  final int todayCount;
  final int todaySeconds;
  final int totalCount;
  final int totalSeconds;
  final int completedCount;

  int get completionRatePercent =>
      totalCount == 0 ? 0 : ((completedCount / totalCount) * 100).round();
}

class TimerController extends ChangeNotifier {
  TimerController({
    required this._storage,
    TimerFeedbackService? feedbackService,
    DateTime Function()? clock,
  }) : _feedback = feedbackService ?? PlatformTimerFeedbackService(),
       _now = clock ?? DateTime.now;

  static const int maxDurationSeconds = 23 * 3600 + 59 * 60 + 59;

  final TimerStorageService _storage;
  final TimerFeedbackService _feedback;
  final DateTime Function() _now;

  Timer? _ticker;
  int _idSequence = 0;
  bool _disposed = false;

  TimerRunState _state = TimerRunState.idle;
  String _title = 'HIIT 燃脂';
  String _note = '高强度冲刺与间歇恢复交替';
  int _plannedSeconds = 900;
  int _remainingMs = 900 * 1000;
  DateTime? _targetEnd;
  DateTime? _startedAt;
  String? _selectedPresetId = 'preset_hiit_15m';

  List<TimerRecord> _records = [];
  List<TimerPreset> _presets = TimerPreset.defaultPresets();
  bool _soundEnabled = true;
  ThemeMode _themeMode = ThemeMode.system;
  int _dailyGoalMinutes = 20;

  TimerRecord? _lastCompletedRecord;
  WorkoutReward? _lastReward;
  bool _hasUnacknowledgedCompletion = false;
  bool _isQuickRest = false;
  String? _restFinishedWorkoutTitle;
  ({
    String title,
    String note,
    int plannedSeconds,
    String? selectedPresetId,
  })? _preRestWorkout;

  int _dataRevision = 0;
  int _cachedSummaryRevision = -1;
  DateTime? _cachedSummaryDayKey;
  WorkoutSummary? _cachedWorkoutSummary;
  int _cachedStatsRevision = -1;
  DateTime? _cachedStatsDayKey;
  TimerStats? _cachedStats;

  TimerRunState get state => _state;
  String get title => _title;
  String get note => _note;
  int get plannedSeconds => _plannedSeconds;
  int get remainingMs => _remainingMs;
  DateTime? get targetEnd => _targetEnd;
  DateTime? get startedAt => _startedAt;
  String? get selectedPresetId => _selectedPresetId;

  List<TimerRecord> get records => List.unmodifiable(_records);
  List<TimerPreset> get presets => List.unmodifiable(_presets);
  bool get soundEnabled => _soundEnabled;
  ThemeMode get themeMode => _themeMode;
  int get dailyGoalMinutes => _dailyGoalMinutes;
  TimerRecord? get lastCompletedRecord => _lastCompletedRecord;
  WorkoutReward? get lastReward => _lastReward;
  bool get hasUnacknowledgedCompletion => _hasUnacknowledgedCompletion;
  bool get isQuickRest => _isQuickRest;
  String? get restFinishedWorkoutTitle => _restFinishedWorkoutTitle;

  bool get isIdle => _state == TimerRunState.idle;
  bool get isRunning => _state == TimerRunState.running;
  bool get isPaused => _state == TimerRunState.paused;
  bool get isCompleted => _state == TimerRunState.completed;

  int get displaySeconds {
    if (_remainingMs <= 0) return 0;
    return (_remainingMs / 1000).ceil().clamp(0, maxDurationSeconds);
  }

  int get elapsedSeconds {
    final elapsedMs = (_plannedSeconds * 1000) - _remainingMs;
    if (elapsedMs <= 0) return 0;
    return (elapsedMs / 1000).floor().clamp(0, _plannedSeconds);
  }

  bool get canCompleteEarly =>
      (isRunning || isPaused) && !_isQuickRest && elapsedSeconds >= 1;

  double get progress {
    if (_plannedSeconds <= 0) return 0.0;
    if (isIdle) return 1.0;
    if (isCompleted) return 0.0;
    return (_remainingMs / (_plannedSeconds * 1000)).clamp(0.0, 1.0);
  }

  DateTime? get estimatedEndTime {
    if (isRunning) return _targetEnd;
    if (isPaused || isIdle) {
      return _now().add(Duration(milliseconds: _remainingMs));
    }
    return null;
  }

  Future<void> initialize() async {
    _records = _storage.loadRecords()
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    _presets = _storage.loadPresets();
    _soundEnabled = _storage.loadSoundEnabled();
    _themeMode = _storage.loadThemeMode();
    _dailyGoalMinutes = _storage.loadDailyGoalMinutes();
    _invalidateDerivedCaches();

    final snapshot = _storage.loadSnapshot();
    if (snapshot != null) {
      await _restoreSnapshot(snapshot);
    }
    _safeNotifyListeners();
  }

  Future<void> _restoreSnapshot(TimerSnapshot snapshot) async {
    _title = snapshot.title;
    _note = snapshot.note;
    _plannedSeconds = snapshot.plannedSeconds.clamp(1, maxDurationSeconds);
    _selectedPresetId = snapshot.selectedPresetId;
    _startedAt = snapshot.startedAtEpochMs != null
        ? DateTime.fromMillisecondsSinceEpoch(snapshot.startedAtEpochMs!)
        : null;

    switch (snapshot.state) {
      case TimerRunState.idle:
        _state = TimerRunState.idle;
        _remainingMs = _plannedSeconds * 1000;
        _targetEnd = null;
        break;
      case TimerRunState.paused:
        _state = TimerRunState.paused;
        _remainingMs = snapshot.remainingMs.clamp(0, _plannedSeconds * 1000);
        _targetEnd = null;
        break;
      case TimerRunState.completed:
        _state = TimerRunState.completed;
        _remainingMs = 0;
        _targetEnd = null;
        break;
      case TimerRunState.running:
        final endEpoch = snapshot.targetEndEpochMs;
        if (endEpoch == null) {
          _state = TimerRunState.idle;
          _remainingMs = _plannedSeconds * 1000;
          _targetEnd = null;
        } else {
          final target = DateTime.fromMillisecondsSinceEpoch(endEpoch);
          final diffMs = target.difference(_now()).inMilliseconds;
          if (diffMs <= 0) {
            await _completeTimer(completedAt: target, playAlert: false);
          } else {
            _state = TimerRunState.running;
            _targetEnd = target;
            _remainingMs = diffMs;
            _startTicker();
          }
        }
        break;
    }
  }

  void updateTitle(String newTitle) {
    final trimmed = newTitle.trim();
    _title = trimmed.isEmpty ? '倒计时' : trimmed;
    unawaited(_persistSnapshot());
    _safeNotifyListeners();
  }

  void updateNote(String newNote) {
    _note = newNote.trim();
    unawaited(_persistSnapshot());
    _safeNotifyListeners();
  }

  Future<void> selectPreset(TimerPreset preset) async {
    if (isRunning || isPaused) {
      return;
    }
    _selectedPresetId = preset.id;
    _title = preset.label;
    _note = preset.note;
    _plannedSeconds = preset.durationSeconds.clamp(1, maxDurationSeconds);
    _remainingMs = _plannedSeconds * 1000;
    _state = TimerRunState.idle;
    _targetEnd = null;
    _startedAt = null;
    _hasUnacknowledgedCompletion = false;
    _safeNotifyListeners();

    await _feedback.stopCompletionAlert();
    await _feedback.triggerTapFeedback();
    await _persistSnapshot();
  }

  Future<void> setCustomDuration(
    Duration duration, {
    String? customTitle,
    String? customNote,
  }) async {
    if (isRunning || isPaused) {
      return;
    }
    final seconds = duration.inSeconds.clamp(1, maxDurationSeconds);
    _selectedPresetId = null;
    if (customTitle != null && customTitle.trim().isNotEmpty) {
      _title = customTitle.trim();
    }
    if (customNote != null) {
      _note = customNote.trim();
    }
    _plannedSeconds = seconds;
    _remainingMs = seconds * 1000;
    _state = TimerRunState.idle;
    _targetEnd = null;
    _startedAt = null;
    _hasUnacknowledgedCompletion = false;
    _safeNotifyListeners();

    await _feedback.stopCompletionAlert();
    await _persistSnapshot();
  }

  Future<void> start() async {
    if (isRunning) return;

    final current = _now();
    if (isIdle || isCompleted || _remainingMs <= 0) {
      _remainingMs = _plannedSeconds * 1000;
      _startedAt = current;
    } else {
      _startedAt ??= current;
    }

    _state = TimerRunState.running;
    _targetEnd = current.add(Duration(milliseconds: _remainingMs));
    _hasUnacknowledgedCompletion = false;
    _startTicker();
    _safeNotifyListeners();

    await _feedback.stopCompletionAlert();
    await _feedback.triggerTapFeedback();
    await _persistSnapshot();
  }

  Future<void> pause() async {
    if (!isRunning) return;
    _syncRemainingFromClock();
    _stopTicker();
    if (_remainingMs <= 0) {
      await _completeTimer(completedAt: _targetEnd ?? _now(), playAlert: true);
      return;
    }
    _state = TimerRunState.paused;
    _targetEnd = null;
    _safeNotifyListeners();

    await _feedback.triggerTapFeedback();
    await _persistSnapshot();
  }

  Future<void> resume() async {
    if (!isPaused) return;
    _state = TimerRunState.running;
    _targetEnd = _now().add(Duration(milliseconds: _remainingMs));
    _startTicker();
    _safeNotifyListeners();

    await _feedback.triggerTapFeedback();
    await _persistSnapshot();
  }

  Future<void> toggleStartPause() async {
    if (isRunning) {
      await pause();
    } else if (isPaused) {
      await resume();
    } else {
      await start();
    }
  }

  Future<void> reset() async {
    _stopTicker();
    if (_isQuickRest && _preRestWorkout != null) {
      _restorePreRestWorkout();
    }
    _isQuickRest = false;
    _preRestWorkout = null;
    _state = TimerRunState.idle;
    _remainingMs = _plannedSeconds * 1000;
    _targetEnd = null;
    _startedAt = null;
    _hasUnacknowledgedCompletion = false;
    _safeNotifyListeners();

    await _feedback.stopCompletionAlert();
    await _feedback.triggerTapFeedback();
    await _persistSnapshot();
  }

  Future<void> addDuration(Duration extra) async {
    final extraSeconds = extra.inSeconds;
    if (extraSeconds <= 0) return;

    final newPlanned = (_plannedSeconds + extraSeconds).clamp(
      1,
      maxDurationSeconds,
    );
    final actualAddedSeconds = newPlanned - _plannedSeconds;
    if (actualAddedSeconds <= 0) return;

    _plannedSeconds = newPlanned;
    _remainingMs += actualAddedSeconds * 1000;
    if (isRunning && _targetEnd != null) {
      _targetEnd = _targetEnd!.add(Duration(seconds: actualAddedSeconds));
    }
    _safeNotifyListeners();

    await _feedback.triggerTapFeedback();
    await _persistSnapshot();
  }

  Future<TimerRecord?> completeEarly() async {
    if (!canCompleteEarly || _isQuickRest) return null;

    _syncRemainingFromClock();
    _stopTicker();
    final endedAt = _now();
    final actualSeconds = elapsedSeconds.clamp(1, _plannedSeconds);
    final startedAt =
        _startedAt ?? endedAt.subtract(Duration(seconds: actualSeconds));

    final record = TimerRecord(
      id: _generateId(),
      title: _title,
      plannedDurationSeconds: _plannedSeconds,
      actualDurationSeconds: actualSeconds,
      startedAt: startedAt,
      endedAt: endedAt,
      status: TimerRecordStatus.earlyCompleted,
      note: _note,
    );

    // Transition synchronously before async I/O so double-taps cannot log duplicates.
    final previousRecords = _records;
    _state = TimerRunState.idle;
    _remainingMs = _plannedSeconds * 1000;
    _targetEnd = null;
    _startedAt = null;
    _hasUnacknowledgedCompletion = false;
    _records = [record, ..._records]
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    _invalidateDerivedCaches();
    _lastReward = _buildReward(record, previousRecords: previousRecords);
    _safeNotifyListeners();

    await _storage.saveRecords(_records);
    await _persistSnapshot();
    await _feedback.triggerTapFeedback();
    return record;
  }

  Future<void> acknowledgeCompletion() async {
    _hasUnacknowledgedCompletion = false;
    _safeNotifyListeners();
    await _feedback.stopCompletionAlert();
  }

  void clearRestFinishedNotice() {
    if (_restFinishedWorkoutTitle == null) return;
    _restFinishedWorkoutTitle = null;
    _safeNotifyListeners();
  }

  Future<void> restartFromCompletion() async {
    _stopTicker();
    final current = _now();
    _isQuickRest = false;
    _preRestWorkout = null;
    _hasUnacknowledgedCompletion = false;
    _remainingMs = _plannedSeconds * 1000;
    _startedAt = current;
    _state = TimerRunState.running;
    _targetEnd = current.add(Duration(milliseconds: _remainingMs));
    _startTicker();
    _safeNotifyListeners();

    await _feedback.stopCompletionAlert();
    await _feedback.triggerTapFeedback();
    await _persistSnapshot();
  }

  Future<void> startQuickRest({
    Duration duration = const Duration(minutes: 1),
  }) async {
    _stopTicker();
    final current = _now();
    final seconds = duration.inSeconds.clamp(1, maxDurationSeconds);
    if (!_isQuickRest) {
      _preRestWorkout = (
        title: _title,
        note: _note,
        plannedSeconds: _plannedSeconds,
        selectedPresetId: _selectedPresetId,
      );
    }
    _isQuickRest = true;
    _restFinishedWorkoutTitle = null;
    _hasUnacknowledgedCompletion = false;
    _selectedPresetId = null;
    _title = '组间休息';
    _note = '调整呼吸，准备下一组';
    _plannedSeconds = seconds;
    _remainingMs = seconds * 1000;
    _startedAt = current;
    _state = TimerRunState.running;
    _targetEnd = current.add(Duration(milliseconds: _remainingMs));
    _startTicker();
    _safeNotifyListeners();

    await _feedback.stopCompletionAlert();
    await _feedback.triggerTapFeedback();
    await _persistSnapshot();
  }

  void _restorePreRestWorkout() {
    final prev = _preRestWorkout;
    if (prev == null) return;
    _title = prev.title;
    _note = prev.note;
    _plannedSeconds = prev.plannedSeconds;
    _selectedPresetId = prev.selectedPresetId;
  }

  /// Advances or syncs the timer state using the injected clock.
  /// Exposed cleanly for deterministic tests as well as periodic ticks.
  Future<void> tick() async {
    if (!isRunning || _targetEnd == null) return;
    _syncRemainingFromClock();
    if (_remainingMs <= 0) {
      await _completeTimer(completedAt: _targetEnd!, playAlert: true);
    } else {
      _safeNotifyListeners();
    }
  }

  void _syncRemainingFromClock() {
    if (_targetEnd == null) return;
    final diff = _targetEnd!.difference(_now()).inMilliseconds;
    _remainingMs = diff < 0 ? 0 : diff;
  }

  Future<void> _completeTimer({
    required DateTime completedAt,
    required bool playAlert,
  }) async {
    _stopTicker();
    _targetEnd = null;

    if (_isQuickRest) {
      _isQuickRest = false;
      _restorePreRestWorkout();
      _preRestWorkout = null;
      _state = TimerRunState.idle;
      _remainingMs = _plannedSeconds * 1000;
      _startedAt = null;
      _hasUnacknowledgedCompletion = false;
      _restFinishedWorkoutTitle = _title;
      _safeNotifyListeners();

      await _persistSnapshot();
      if (playAlert && _soundEnabled) {
        await _feedback.playCompletionAlert();
      }
      return;
    }

    _remainingMs = 0;
    _state = TimerRunState.completed;

    final started =
        _startedAt ?? completedAt.subtract(Duration(seconds: _plannedSeconds));

    final record = TimerRecord(
      id: _generateId(),
      title: _title,
      plannedDurationSeconds: _plannedSeconds,
      actualDurationSeconds: _plannedSeconds,
      startedAt: started,
      endedAt: completedAt,
      status: TimerRecordStatus.completed,
      note: _note,
    );

    final previousRecords = _records;
    _records = [record, ..._records]
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    _invalidateDerivedCaches();
    _lastCompletedRecord = record;
    _lastReward = _buildReward(record, previousRecords: previousRecords);
    _hasUnacknowledgedCompletion = true;
    _safeNotifyListeners();

    await _storage.saveRecords(_records);
    await _persistSnapshot();

    if (playAlert && _soundEnabled) {
      await _feedback.playCompletionAlert();
    }
  }

  WorkoutReward _buildReward(
    TimerRecord record, {
    required List<TimerRecord> previousRecords,
  }) {
    final before = WorkoutCalculator.computeSummary(
      records: previousRecords,
      dailyGoalMinutes: _dailyGoalMinutes,
      now: _now(),
    );
    final after = WorkoutCalculator.computeSummary(
      records: _records,
      dailyGoalMinutes: _dailyGoalMinutes,
      now: _now(),
    );
    final beforeUnlocked = before.badges
        .where((b) => b.unlocked)
        .map((b) => b.id)
        .toSet();
    final newlyUnlocked = after.badges
        .where((b) => b.unlocked && !beforeUnlocked.contains(b.id))
        .toList();
    final goalJustReached = !before.todayGoalMet && after.todayGoalMet;

    return WorkoutReward(
      record: record,
      earnedXp: WorkoutCalculator.xpForRecord(record),
      newlyUnlockedBadges: newlyUnlocked,
      goalJustReached: goalJustReached,
      currentStreak: after.currentStreak,
      encouragement: WorkoutCalculator.buildEncouragement(
        record: record,
        summary: after,
        goalJustReached: goalJustReached,
        newlyUnlockedBadges: newlyUnlocked,
      ),
    );
  }

  Future<void> setDailyGoalMinutes(int minutes) async {
    _dailyGoalMinutes = minutes.clamp(5, 240);
    _invalidateDerivedCaches();
    _safeNotifyListeners();
    await _storage.saveDailyGoalMinutes(_dailyGoalMinutes);
  }

  WorkoutSummary computeWorkoutSummary() {
    final now = _now();
    final dayKey = DateTime.utc(now.year, now.month, now.day);
    if (_cachedWorkoutSummary != null &&
        _cachedSummaryRevision == _dataRevision &&
        _cachedSummaryDayKey == dayKey) {
      return _cachedWorkoutSummary!;
    }
    final summary = WorkoutCalculator.computeSummary(
      records: _records,
      dailyGoalMinutes: _dailyGoalMinutes,
      now: now,
    );
    _cachedWorkoutSummary = summary;
    _cachedSummaryRevision = _dataRevision;
    _cachedSummaryDayKey = dayKey;
    return summary;
  }

  Future<TimerPreset> addPreset({
    required String label,
    required Duration duration,
    String note = '',
    bool selectAfterAdd = false,
  }) async {
    final seconds = duration.inSeconds.clamp(1, maxDurationSeconds);
    final trimmed = label.trim().isEmpty
        ? DurationFormatter.formatHumanDuration(seconds)
        : label.trim();
    final trimmedNote = note.trim();

    final preset = TimerPreset(
      id: _generateId(),
      label: trimmed,
      durationSeconds: seconds,
      note: trimmedNote,
      isCustom: true,
    );

    _presets = [..._presets, preset];
    if (selectAfterAdd && (isIdle || isCompleted)) {
      _selectedPresetId = preset.id;
      _title = preset.label;
      _note = preset.note;
      _plannedSeconds = preset.durationSeconds;
      _remainingMs = _plannedSeconds * 1000;
      _state = TimerRunState.idle;
      _targetEnd = null;
      _startedAt = null;
      _hasUnacknowledgedCompletion = false;
    }
    _safeNotifyListeners();
    await _storage.savePresets(_presets);
    if (selectAfterAdd) {
      await _persistSnapshot();
    }
    return preset;
  }

  Future<void> updatePreset(
    String id, {
    required String label,
    required Duration duration,
    String note = '',
  }) async {
    final seconds = duration.inSeconds.clamp(1, maxDurationSeconds);
    final trimmed = label.trim().isEmpty
        ? DurationFormatter.formatHumanDuration(seconds)
        : label.trim();
    final trimmedNote = note.trim();

    TimerPreset? updatedPreset;
    _presets = _presets.map((p) {
      if (p.id != id) return p;
      updatedPreset = p.copyWith(
        label: trimmed,
        durationSeconds: seconds,
        note: trimmedNote,
      );
      return updatedPreset!;
    }).toList();

    final shouldSyncTimer =
        updatedPreset != null &&
        _selectedPresetId == id &&
        (isIdle || isCompleted);
    if (shouldSyncTimer) {
      _title = updatedPreset!.label;
      _note = updatedPreset!.note;
      _plannedSeconds = updatedPreset!.durationSeconds;
      _remainingMs = _plannedSeconds * 1000;
      _state = TimerRunState.idle;
      _targetEnd = null;
      _startedAt = null;
      _hasUnacknowledgedCompletion = false;
    }

    _safeNotifyListeners();
    await _storage.savePresets(_presets);
    if (shouldSyncTimer) {
      await _persistSnapshot();
    }
  }

  Future<void> reorderPresets(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _presets.length) return;
    final targetIndex = newIndex.clamp(0, _presets.length - 1);
    if (oldIndex == targetIndex) return;

    final updated = [..._presets];
    final item = updated.removeAt(oldIndex);
    updated.insert(targetIndex, item);
    _presets = updated;
    _safeNotifyListeners();
    await _storage.savePresets(_presets);
  }

  Future<void> movePreset(String id, int delta) async {
    final index = _presets.indexWhere((p) => p.id == id);
    if (index == -1) return;
    final target = (index + delta).clamp(0, _presets.length - 1);
    if (index == target) return;

    final updated = [..._presets];
    final item = updated.removeAt(index);
    updated.insert(target, item);
    _presets = updated;
    _safeNotifyListeners();
    await _storage.savePresets(_presets);
  }

  Future<void> deletePreset(String id) async {
    _presets = _presets.where((p) => p.id != id).toList();
    if (_selectedPresetId == id) {
      _selectedPresetId = null;
    }
    _safeNotifyListeners();
    await _storage.savePresets(_presets);
  }

  Future<void> resetPresetsToDefault() async {
    _presets = TimerPreset.defaultPresets();
    if (_selectedPresetId != null &&
        !_presets.any((p) => p.id == _selectedPresetId)) {
      _selectedPresetId = null;
    }
    _safeNotifyListeners();
    await _storage.savePresets(_presets);
  }

  Future<void> updateRecordNote(String id, String note) async {
    final trimmed = note.trim();
    _records = _records
        .map((r) => r.id == id ? r.copyWith(note: trimmed) : r)
        .toList();
    _invalidateDerivedCaches();
    _safeNotifyListeners();
    await _storage.saveRecords(_records);
  }

  Future<void> deleteRecord(String id) async {
    _records = _records.where((r) => r.id != id).toList();
    _invalidateDerivedCaches();
    _safeNotifyListeners();
    await _storage.saveRecords(_records);
  }

  Future<void> restoreRecord(TimerRecord record) async {
    if (_records.any((r) => r.id == record.id)) return;
    _records = [record, ..._records]
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    _invalidateDerivedCaches();
    _safeNotifyListeners();
    await _storage.saveRecords(_records);
  }

  Future<void> clearRecords() async {
    _records = [];
    _invalidateDerivedCaches();
    _safeNotifyListeners();
    await _storage.saveRecords(_records);
  }

  Future<void> applyRecordToTimer(TimerRecord record) async {
    _stopTicker();
    _selectedPresetId = null;
    _title = record.title;
    _note = record.note;
    _plannedSeconds = record.plannedDurationSeconds.clamp(
      1,
      maxDurationSeconds,
    );
    _remainingMs = _plannedSeconds * 1000;
    _state = TimerRunState.idle;
    _targetEnd = null;
    _startedAt = null;
    _hasUnacknowledgedCompletion = false;
    _safeNotifyListeners();

    await _feedback.stopCompletionAlert();
    await _persistSnapshot();
  }

  Future<void> setSoundEnabled(bool enabled) async {
    _soundEnabled = enabled;
    _safeNotifyListeners();
    if (!enabled) {
      await _feedback.stopCompletionAlert();
    }
    await _storage.saveSoundEnabled(enabled);
  }

  Future<void> cycleThemeMode() async {
    final next = switch (_themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    _themeMode = next;
    _safeNotifyListeners();
    await _storage.saveThemeMode(next);
  }

  TimerStats computeStats() {
    final now = _now();
    final dayKey = DateTime.utc(now.year, now.month, now.day);
    if (_cachedStats != null &&
        _cachedStatsRevision == _dataRevision &&
        _cachedStatsDayKey == dayKey) {
      return _cachedStats!;
    }
    final todayStart = DateTime(now.year, now.month, now.day);

    var todayCount = 0;
    var todaySeconds = 0;
    var totalSeconds = 0;
    var completedCount = 0;

    for (final record in _records) {
      totalSeconds += record.actualDurationSeconds;
      if (record.status == TimerRecordStatus.completed) {
        completedCount++;
      }
      if (!record.endedAt.isBefore(todayStart)) {
        todayCount++;
        todaySeconds += record.actualDurationSeconds;
      }
    }

    final stats = TimerStats(
      todayCount: todayCount,
      todaySeconds: todaySeconds,
      totalCount: _records.length,
      totalSeconds: totalSeconds,
      completedCount: completedCount,
    );
    _cachedStats = stats;
    _cachedStatsRevision = _dataRevision;
    _cachedStatsDayKey = dayKey;
    return stats;
  }

  void _invalidateDerivedCaches() {
    _dataRevision++;
    _cachedWorkoutSummary = null;
    _cachedStats = null;
  }

  List<TimerRecord> filteredRecords({
    RecordDateFilter dateFilter = RecordDateFilter.all,
    RecordStatusFilter statusFilter = RecordStatusFilter.all,
    String query = '',
  }) {
    final now = _now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final sevenDaysAgo = DateTime(now.year, now.month, now.day - 6);
    final normalizedQuery = query.trim().toLowerCase();

    return _records.where((record) {
      switch (dateFilter) {
        case RecordDateFilter.all:
          break;
        case RecordDateFilter.today:
          if (record.endedAt.isBefore(todayStart)) return false;
          break;
        case RecordDateFilter.last7Days:
          if (record.endedAt.isBefore(sevenDaysAgo)) return false;
          break;
      }

      switch (statusFilter) {
        case RecordStatusFilter.all:
          break;
        case RecordStatusFilter.completed:
          if (record.status != TimerRecordStatus.completed) return false;
          break;
        case RecordStatusFilter.earlyCompleted:
          if (record.status != TimerRecordStatus.earlyCompleted) return false;
          break;
      }

      if (normalizedQuery.isNotEmpty) {
        final matchTitle = record.title.toLowerCase().contains(normalizedQuery);
        final matchNote = record.note.toLowerCase().contains(normalizedQuery);
        if (!matchTitle && !matchNote) return false;
      }

      return true;
    }).toList();
  }

  void _startTicker() {
    _stopTicker();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      unawaited(tick());
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  Future<void> _persistSnapshot() async {
    await _storage.saveSnapshot(
      TimerSnapshot(
        state: _state,
        title: _title,
        note: _note,
        plannedSeconds: _plannedSeconds,
        remainingMs: _remainingMs,
        targetEndEpochMs: _targetEnd?.millisecondsSinceEpoch,
        startedAtEpochMs: _startedAt?.millisecondsSinceEpoch,
        selectedPresetId: _selectedPresetId,
      ),
    );
  }

  String _generateId() {
    _idSequence++;
    return '${_now().microsecondsSinceEpoch}_$_idSequence';
  }

  void _safeNotifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicker();
    super.dispose();
  }
}
