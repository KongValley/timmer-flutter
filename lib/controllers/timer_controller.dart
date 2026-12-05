import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';

import '../models/shuttle_step.dart';
import '../models/timer_preset.dart';
import '../models/timer_record.dart';
import '../models/timer_snapshot.dart';
import '../models/workout_stats.dart';
import '../services/display_refresh_service.dart';
import '../services/hyper_island_service.dart';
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
  final ValueNotifier<double> _progressNotifier = ValueNotifier<double>(0.0);
  int _structureVersion = 0;
  bool _isTickOnly = false;

  /// Emits smooth progress (`0.0..1.0`) updates without forcing non-ring widgets
  /// to rebuild on every sub-second tick.
  ValueListenable<double> get progressListenable => _progressNotifier;

  /// Increments whenever structural state (mode, presets, records, status,
  /// title/note, settings, or phase) changes, staying unchanged on steady ticks.
  int get structureVersion => _structureVersion;
  TimerController({
    required this._storage,
    TimerFeedbackService? feedbackService,
    LiveIslandService? liveIslandService,
    DisplayRefreshService? displayRefreshService,
    DateTime Function()? clock,
  }) : _feedback = feedbackService ?? PlatformTimerFeedbackService(),
       _liveIsland = liveIslandService ?? MethodChannelLiveIslandService(),
       _ownsLiveIsland = liveIslandService == null,
       _displayRefresh =
           displayRefreshService ?? MethodChannelDisplayRefreshService(),
       _now = clock ?? DateTime.now;

  static const int maxDurationSeconds = 23 * 3600 + 59 * 60 + 59;

  final TimerStorageService _storage;
  final TimerFeedbackService _feedback;
  final LiveIslandService _liveIsland;
  final bool _ownsLiveIsland;
  final DisplayRefreshService _displayRefresh;
  final DateTime Function() _now;

  Timer? _ticker;
  int _idSequence = 0;
  bool _disposed = false;
  StreamSubscription<LiveIslandAction>? _islandActionSub;
  bool _hasPostedLiveIsland = false;
  bool _requestedNotificationPermission = false;
  int _lastIslandProgressBucket = -1;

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
  bool _hyperIslandEnabled = true;
  LiveIslandCapabilities _islandCapabilities = const LiveIslandCapabilities();
  DisplayRefreshMode _displayRefreshMode = DisplayRefreshMode.highest;
  DisplayRefreshInfo _displayRefreshInfo = const DisplayRefreshInfo();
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
    List<ShuttleStep> shuttleSteps,
    int shuttleLoopCount,
  })? _preRestWorkout;

  List<ShuttleStep> _shuttleSteps = const [];
  int _shuttleLoopCount = 0;
  int _currentStepIndex = 0;
  int _currentRound = 1;
  int _completedStepsCount = 0;
  int _accumulatedElapsedMs = 0;

  List<ShuttleStep> _lastShuttleSteps = ShuttleStep.defaultSteps();
  int _lastShuttleLoopCount = 0;
  String? _lastSinglePresetId = 'preset_hiit_15m';
  String _lastSingleTitle = 'HIIT 燃脂';
  String _lastSingleNote = '高强度冲刺与间歇恢复交替';
  int _lastSingleSeconds = 900;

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
  bool get hyperIslandEnabled => _hyperIslandEnabled;
  LiveIslandCapabilities get islandCapabilities => _islandCapabilities;
  DisplayRefreshMode get displayRefreshMode => _displayRefreshMode;
  DisplayRefreshInfo get displayRefreshInfo => _displayRefreshInfo;
  ThemeMode get themeMode => _themeMode;
  int get dailyGoalMinutes => _dailyGoalMinutes;
  TimerRecord? get lastCompletedRecord => _lastCompletedRecord;
  WorkoutReward? get lastReward => _lastReward;
  bool get hasUnacknowledgedCompletion => _hasUnacknowledgedCompletion;
  bool get isQuickRest => _isQuickRest;
  String? get restFinishedWorkoutTitle => _restFinishedWorkoutTitle;

  bool get isShuttleMode => _shuttleSteps.length >= 2;
  List<ShuttleStep> get shuttleSteps => List.unmodifiable(_shuttleSteps);
  int get shuttleLoopCount => _shuttleLoopCount;
  int get currentStepIndex => _currentStepIndex;
  int get currentRound => _currentRound;
  int get completedStepsCount => _completedStepsCount;
  int get shuttleCycleSeconds => _shuttleSteps.fold<int>(
    0,
    (sum, step) => sum + step.durationSeconds,
  );
  ShuttleStep? get currentShuttleStep => isShuttleMode
      ? _shuttleSteps[_currentStepIndex.clamp(0, _shuttleSteps.length - 1)]
      : null;
  ShuttleStep? get nextShuttleStep {
    if (!isShuttleMode) return null;
    if (_shuttleLoopCount > 0 &&
        _currentRound >= _shuttleLoopCount &&
        _currentStepIndex >= _shuttleSteps.length - 1) {
      return null;
    }
    return _shuttleSteps[(_currentStepIndex + 1) % _shuttleSteps.length];
  }

  String get activeDisplayTitle {
    if (isShuttleMode && (isRunning || isPaused)) {
      return currentShuttleStep?.title ?? _title;
    }
    return _title;
  }

  int get totalShuttleElapsedSeconds {
    if (!isShuttleMode) return elapsedSeconds;
    final currentStepElapsedMs = (_plannedSeconds * 1000) - _remainingMs;
    final safeCurrentMs = currentStepElapsedMs < 0
        ? 0
        : currentStepElapsedMs.clamp(0, _plannedSeconds * 1000);
    return ((_accumulatedElapsedMs + safeCurrentMs) / 1000).floor();
  }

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
      (isRunning || isPaused) &&
      !_isQuickRest &&
      (isShuttleMode ? totalShuttleElapsedSeconds >= 1 : elapsedSeconds >= 1);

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
    _hyperIslandEnabled = _storage.loadHyperIslandEnabled();
    _displayRefreshMode = _storage.loadDisplayRefreshMode();
    _themeMode = _storage.loadThemeMode();
    _dailyGoalMinutes = _storage.loadDailyGoalMinutes();
    _invalidateDerivedCaches();

    _islandCapabilities = await _liveIsland.getCapabilities();
    _displayRefreshInfo = await _displayRefresh.setRefreshMode(
      _displayRefreshMode,
    );
    await _islandActionSub?.cancel();
    _islandActionSub = _liveIsland.actions.listen(_handleIslandAction);

    final snapshot = _storage.loadSnapshot();
    if (snapshot != null) {
      await _restoreSnapshot(snapshot);
    }
    _safeNotifyListeners();
    if (isRunning || isPaused) {
      await _syncLiveIsland();
    }
    final pendingAction = await _liveIsland.consumePendingAction();
    if (!_disposed && pendingAction != null) {
      _handleIslandAction(pendingAction);
    }
  }

  Future<void> _restoreSnapshot(TimerSnapshot snapshot) async {
    _title = snapshot.title;
    _note = snapshot.note;
    _shuttleSteps = snapshot.isShuttle
        ? List.unmodifiable(snapshot.shuttleSteps)
        : const [];
    _shuttleLoopCount = snapshot.isShuttle ? snapshot.shuttleLoopCount : 0;
    _currentStepIndex = snapshot.isShuttle
        ? snapshot.currentStepIndex.clamp(0, _shuttleSteps.length - 1)
        : 0;
    _currentRound = snapshot.isShuttle ? snapshot.currentRound : 1;
    _completedStepsCount = snapshot.isShuttle
        ? snapshot.completedStepsCount
        : 0;
    _accumulatedElapsedMs = snapshot.isShuttle
        ? snapshot.accumulatedElapsedMs
        : 0;

    if (isShuttleMode) {
      _lastShuttleSteps = _shuttleSteps;
      _lastShuttleLoopCount = _shuttleLoopCount;
    } else {
      _lastSinglePresetId = snapshot.selectedPresetId;
      _lastSingleTitle = snapshot.title;
      _lastSingleNote = snapshot.note;
      _lastSingleSeconds = snapshot.plannedSeconds.clamp(1, maxDurationSeconds);
    }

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
            if (isShuttleMode) {
              await _advanceShuttleOrComplete(
                stepEndedAt: target,
                playAlert: false,
              );
            } else {
              await _completeTimer(completedAt: target, playAlert: false);
            }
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
    if (preset.isShuttle) {
      _shuttleSteps = List.unmodifiable(preset.shuttleSteps);
      _shuttleLoopCount = preset.shuttleLoopCount.clamp(0, 999);
      _currentStepIndex = 0;
      _currentRound = 1;
      _completedStepsCount = 0;
      _accumulatedElapsedMs = 0;
      _lastShuttleSteps = _shuttleSteps;
      _lastShuttleLoopCount = _shuttleLoopCount;
      _plannedSeconds = _shuttleSteps.first.durationSeconds.clamp(
        1,
        maxDurationSeconds,
      );
    } else {
      _shuttleSteps = const [];
      _shuttleLoopCount = 0;
      _currentStepIndex = 0;
      _currentRound = 1;
      _completedStepsCount = 0;
      _accumulatedElapsedMs = 0;
      _plannedSeconds = preset.durationSeconds.clamp(1, maxDurationSeconds);
      _lastSinglePresetId = preset.id;
      _lastSingleTitle = preset.label;
      _lastSingleNote = preset.note;
      _lastSingleSeconds = _plannedSeconds;
    }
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
    _shuttleSteps = const [];
    _shuttleLoopCount = 0;
    _currentStepIndex = 0;
    _currentRound = 1;
    _completedStepsCount = 0;
    _accumulatedElapsedMs = 0;
    _selectedPresetId = null;
    if (customTitle != null && customTitle.trim().isNotEmpty) {
      _title = customTitle.trim();
    }
    if (customNote != null) {
      _note = customNote.trim();
    }
    _plannedSeconds = seconds;
    _lastSinglePresetId = null;
    _lastSingleTitle = _title;
    _lastSingleNote = _note;
    _lastSingleSeconds = _plannedSeconds;
    _remainingMs = seconds * 1000;
    _state = TimerRunState.idle;
    _targetEnd = null;
    _startedAt = null;
    _hasUnacknowledgedCompletion = false;
    _safeNotifyListeners();

    await _feedback.stopCompletionAlert();
    await _persistSnapshot();
  }

  /// Configures the timer into alternating shuttle loop mode with [steps].
  Future<void> setShuttleConfig({
    required List<ShuttleStep> steps,
    int loopCount = 0,
    String? customTitle,
    String? customNote,
  }) async {
    if (isRunning || isPaused || steps.length < 2) {
      return;
    }
    if (!isShuttleMode) {
      _rememberSingleState();
    }
    final sanitized = _sanitizeShuttleSteps(steps);

    _shuttleSteps = List.unmodifiable(sanitized);
    _shuttleLoopCount = loopCount.clamp(0, 999);
    _resetShuttleProgress();
    _lastShuttleSteps = _shuttleSteps;
    _lastShuttleLoopCount = _shuttleLoopCount;

    _selectedPresetId = null;
    _title = (customTitle != null && customTitle.trim().isNotEmpty)
        ? customTitle.trim()
        : ShuttleStep.buildTitle(_shuttleSteps);
    _note = customNote != null
        ? customNote.trim()
        : (_shuttleLoopCount == 0
              ? '往返无限循环'
              : '往返循环 $_shuttleLoopCount 轮');
    _plannedSeconds = _shuttleSteps.first.durationSeconds;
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

  /// Switches from single countdown into shuttle loop mode using last or default steps.
  Future<void> switchToShuttleMode() async {
    if (isRunning || isPaused || isShuttleMode) return;
    _rememberSingleState();
    final steps = _lastShuttleSteps.length >= 2
        ? _lastShuttleSteps
        : ShuttleStep.defaultSteps();
    await setShuttleConfig(
      steps: steps,
      loopCount: _lastShuttleLoopCount,
    );
  }

  /// Switches back from shuttle loop mode to single countdown mode.
  Future<void> switchToSingleMode() async {
    if (isRunning || isPaused || !isShuttleMode) return;
    _lastShuttleSteps = _shuttleSteps;
    _lastShuttleLoopCount = _shuttleLoopCount;

    _shuttleSteps = const [];
    _shuttleLoopCount = 0;
    _currentStepIndex = 0;
    _currentRound = 1;
    _completedStepsCount = 0;
    _accumulatedElapsedMs = 0;

    _selectedPresetId = _lastSinglePresetId;
    _title = _lastSingleTitle;
    _note = _lastSingleNote;
    _plannedSeconds = _lastSingleSeconds.clamp(1, maxDurationSeconds);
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

  void _rememberSingleState() {
    _lastSinglePresetId = _selectedPresetId;
    _lastSingleTitle = _title;
    _lastSingleNote = _note;
    _lastSingleSeconds = _plannedSeconds;
  }

  /// Advances immediately to the next shuttle phase while accumulating elapsed time.
  Future<void> skipToNextShuttleStep() async {
    if (!isShuttleMode || (!isRunning && !isPaused)) return;
    _syncRemainingFromClock();
    final stepElapsedMs = ((_plannedSeconds * 1000) - _remainingMs).clamp(
      0,
      _plannedSeconds * 1000,
    );
    _accumulatedElapsedMs += stepElapsedMs;
    _completedStepsCount++;

    final isFinalFiniteStep =
        _shuttleLoopCount > 0 &&
        _currentRound >= _shuttleLoopCount &&
        _currentStepIndex >= _shuttleSteps.length - 1;
    if (isFinalFiniteStep) {
      await _completeTimer(completedAt: _now(), playAlert: true);
      return;
    }

    _currentStepIndex = (_currentStepIndex + 1) % _shuttleSteps.length;
    if (_currentStepIndex == 0) {
      _currentRound++;
    }
    _plannedSeconds = _shuttleSteps[_currentStepIndex].durationSeconds;
    _remainingMs = _plannedSeconds * 1000;
    if (isRunning) {
      _targetEnd = _now().add(Duration(milliseconds: _remainingMs));
    }
    _safeNotifyListeners();

    await _feedback.triggerTapFeedback();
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
    unawaited(_ensureNotificationPermissionAndSync());
  }

  Future<void> pause() async {
    if (!isRunning) return;
    _syncRemainingFromClock();
    _stopTicker();
    if (_remainingMs <= 0) {
      if (isShuttleMode) {
        await _advanceShuttleOrComplete(
          stepEndedAt: _targetEnd ?? _now(),
          playAlert: true,
        );
        if (isRunning) {
          _syncRemainingFromClock();
          _stopTicker();
          _state = TimerRunState.paused;
          _targetEnd = null;
          _safeNotifyListeners();
          await _feedback.triggerTapFeedback();
          await _persistSnapshot();
        }
      } else {
        await _completeTimer(completedAt: _targetEnd ?? _now(), playAlert: true);
      }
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
    _resetShuttleProgress();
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

  void _resetShuttleProgress() {
    _currentStepIndex = 0;
    _currentRound = 1;
    _completedStepsCount = 0;
    _accumulatedElapsedMs = 0;
    if (isShuttleMode) {
      _plannedSeconds = _shuttleSteps.first.durationSeconds;
    }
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
    final int actualSeconds;
    final int plannedSecondsForRecord;
    final TimerRecordStatus status;
    final String recordNote;

    if (isShuttleMode) {
      actualSeconds = totalShuttleElapsedSeconds.clamp(1, maxDurationSeconds);
      final cycleSec = shuttleCycleSeconds.clamp(1, maxDurationSeconds);
      plannedSecondsForRecord = _shuttleLoopCount > 0
          ? (cycleSec * _shuttleLoopCount).clamp(1, maxDurationSeconds)
          : (actualSeconds > cycleSec ? actualSeconds : cycleSec);
      status = _shuttleLoopCount == 0 &&
              _completedStepsCount >= _shuttleSteps.length
          ? TimerRecordStatus.completed
          : TimerRecordStatus.earlyCompleted;
      final summaryText = _buildShuttleRecordNote();
      recordNote = _note.isEmpty ? summaryText : '$_note · $summaryText';
    } else {
      actualSeconds = elapsedSeconds.clamp(1, _plannedSeconds);
      plannedSecondsForRecord = _plannedSeconds;
      status = TimerRecordStatus.earlyCompleted;
      recordNote = _note;
    }

    final startedAt =
        _startedAt ?? endedAt.subtract(Duration(seconds: actualSeconds));

    final record = TimerRecord(
      id: _generateId(),
      title: _title,
      plannedDurationSeconds: plannedSecondsForRecord,
      actualDurationSeconds: actualSeconds,
      startedAt: startedAt,
      endedAt: endedAt,
      status: status,
      note: recordNote,
      shuttleSteps: isShuttleMode ? _shuttleSteps : const [],
      shuttleLoopCount: isShuttleMode ? _shuttleLoopCount : 0,
    );

    // Transition synchronously before async I/O so double-taps cannot log duplicates.
    final previousRecords = _records;
    _resetShuttleProgress();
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

  String _buildShuttleRecordNote() {
    final fullRounds = _completedStepsCount ~/ _shuttleSteps.length;
    return '往返 $fullRounds 轮 · 完成 $_completedStepsCount 个阶段';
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
    _resetShuttleProgress();
    _remainingMs = _plannedSeconds * 1000;
    _startedAt = current;
    _state = TimerRunState.running;
    _targetEnd = current.add(Duration(milliseconds: _remainingMs));
    _startTicker();
    _safeNotifyListeners();

    await _feedback.stopCompletionAlert();
    await _feedback.triggerTapFeedback();
    await _persistSnapshot();
    unawaited(_ensureNotificationPermissionAndSync());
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
        shuttleSteps: _shuttleSteps,
        shuttleLoopCount: _shuttleLoopCount,
      );
    }
    _isQuickRest = true;
    _shuttleSteps = const [];
    _shuttleLoopCount = 0;
    _currentStepIndex = 0;
    _currentRound = 1;
    _completedStepsCount = 0;
    _accumulatedElapsedMs = 0;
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
    unawaited(_ensureNotificationPermissionAndSync());
  }

  void _restorePreRestWorkout() {
    final prev = _preRestWorkout;
    if (prev == null) return;
    _title = prev.title;
    _note = prev.note;
    _shuttleSteps = prev.shuttleSteps;
    _shuttleLoopCount = prev.shuttleLoopCount;
    _currentStepIndex = 0;
    _currentRound = 1;
    _completedStepsCount = 0;
    _accumulatedElapsedMs = 0;
    _plannedSeconds = isShuttleMode
        ? _shuttleSteps.first.durationSeconds
        : prev.plannedSeconds;
    _selectedPresetId = prev.selectedPresetId;
  }

  /// Advances or syncs the timer state using the injected clock.
  /// Exposed cleanly for deterministic tests as well as periodic ticks.
  Future<void> tick() async {
    if (!isRunning || _targetEnd == null) return;
    _syncRemainingFromClock();
    if (_remainingMs <= 0) {
      if (isShuttleMode) {
        await _advanceShuttleOrComplete(
          stepEndedAt: _targetEnd!,
          playAlert: true,
        );
      } else {
        await _completeTimer(completedAt: _targetEnd!, playAlert: true);
      }
    } else {
      _safeNotifyTickOnly();
      final bucket = (progress * 20).floor();
      if (bucket != _lastIslandProgressBucket) {
        await _syncLiveIsland();
      }
    }
  }

  Future<void> _advanceShuttleOrComplete({
    required DateTime stepEndedAt,
    required bool playAlert,
  }) async {
    _accumulatedElapsedMs += _plannedSeconds * 1000;
    _completedStepsCount++;

    final isFinalFiniteStep =
        _shuttleLoopCount > 0 &&
        _currentRound >= _shuttleLoopCount &&
        _currentStepIndex >= _shuttleSteps.length - 1;
    if (isFinalFiniteStep) {
      await _completeTimer(completedAt: stepEndedAt, playAlert: playAlert);
      return;
    }

    var nextIndex = (_currentStepIndex + 1) % _shuttleSteps.length;
    var nextRound = nextIndex == 0 ? _currentRound + 1 : _currentRound;
    var overshootMs = _now().difference(stepEndedAt).inMilliseconds;
    if (overshootMs < 0) overshootMs = 0;

    var cursorEnd = stepEndedAt;
    final cycleMs = shuttleCycleSeconds * 1000;

    // Fast-forward full cycles in O(1) across long offline / background gaps.
    if (cycleMs > 0 && overshootMs >= cycleMs) {
      final fullCyclesInOvershoot = overshootMs ~/ cycleMs;
      final cyclesToSkip = _shuttleLoopCount > 0
          ? fullCyclesInOvershoot.clamp(
              0,
              (_shuttleLoopCount - nextRound).clamp(0, fullCyclesInOvershoot),
            )
          : fullCyclesInOvershoot;
      if (cyclesToSkip > 0) {
        _accumulatedElapsedMs += cyclesToSkip * cycleMs;
        _completedStepsCount += cyclesToSkip * _shuttleSteps.length;
        nextRound += cyclesToSkip;
        overshootMs -= cyclesToSkip * cycleMs;
        cursorEnd = cursorEnd.add(Duration(milliseconds: cyclesToSkip * cycleMs));
      }
    }

    // Advance remaining partial steps (bounded by _shuttleSteps.length).
    for (var i = 0; i < _shuttleSteps.length; i++) {
      final stepDurationMs = _shuttleSteps[nextIndex].durationSeconds * 1000;
      if (overshootMs < stepDurationMs) {
        break;
      }
      _accumulatedElapsedMs += stepDurationMs;
      _completedStepsCount++;
      overshootMs -= stepDurationMs;
      cursorEnd = cursorEnd.add(Duration(milliseconds: stepDurationMs));

      final finishedFinite =
          _shuttleLoopCount > 0 &&
          nextRound >= _shuttleLoopCount &&
          nextIndex >= _shuttleSteps.length - 1;
      if (finishedFinite) {
        await _completeTimer(completedAt: cursorEnd, playAlert: playAlert);
        return;
      }

      nextIndex = (nextIndex + 1) % _shuttleSteps.length;
      if (nextIndex == 0) {
        nextRound++;
      }
    }

    _currentStepIndex = nextIndex;
    _currentRound = nextRound;
    _plannedSeconds = _shuttleSteps[_currentStepIndex].durationSeconds;
    _remainingMs = (_plannedSeconds * 1000) - overshootMs;
    if (_remainingMs <= 0) {
      _remainingMs = 1;
    }
    _state = TimerRunState.running;
    _targetEnd = _now().add(Duration(milliseconds: _remainingMs));
    _startTicker();
    _safeNotifyListeners();

    await _persistSnapshot();
    if (playAlert && _soundEnabled) {
      await _feedback.playCompletionAlert();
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

    final int totalActualSeconds;
    final int plannedForRecord;
    final String recordNote;

    if (isShuttleMode) {
      totalActualSeconds =
          (_accumulatedElapsedMs / 1000).round().clamp(1, maxDurationSeconds);
      plannedForRecord = _shuttleLoopCount > 0
          ? (shuttleCycleSeconds * _shuttleLoopCount).clamp(
              1,
              maxDurationSeconds,
            )
          : totalActualSeconds;
      final summaryText = _buildShuttleRecordNote();
      recordNote = _note.isEmpty ? summaryText : '$_note · $summaryText';
    } else {
      totalActualSeconds = _plannedSeconds;
      plannedForRecord = _plannedSeconds;
      recordNote = _note;
    }

    final started =
        _startedAt ?? completedAt.subtract(Duration(seconds: totalActualSeconds));

    final record = TimerRecord(
      id: _generateId(),
      title: _title,
      plannedDurationSeconds: plannedForRecord,
      actualDurationSeconds: totalActualSeconds,
      startedAt: started,
      endedAt: completedAt,
      status: TimerRecordStatus.completed,
      note: recordNote,
      shuttleSteps: isShuttleMode ? _shuttleSteps : const [],
      shuttleLoopCount: isShuttleMode ? _shuttleLoopCount : 0,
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

  List<ShuttleStep> _sanitizeShuttleSteps(List<ShuttleStep> steps) {
    return steps
        .map(
          (step) => ShuttleStep(
            title: step.title.trim().isEmpty ? '阶段' : step.title.trim(),
            durationSeconds: step.durationSeconds.clamp(1, maxDurationSeconds),
          ),
        )
        .toList(growable: false);
  }

  void _applyPresetState(TimerPreset preset) {
    _selectedPresetId = preset.id;
    _title = preset.label;
    _note = preset.note;
    if (preset.isShuttle) {
      _shuttleSteps = preset.shuttleSteps;
      _shuttleLoopCount = preset.shuttleLoopCount;
      _lastShuttleSteps = _shuttleSteps;
      _lastShuttleLoopCount = _shuttleLoopCount;
    } else {
      _shuttleSteps = const [];
      _shuttleLoopCount = 0;
    }
    _resetShuttleProgress();
    if (!preset.isShuttle) {
      _plannedSeconds = preset.durationSeconds;
    }
    _remainingMs = _plannedSeconds * 1000;
    _state = TimerRunState.idle;
    _targetEnd = null;
    _startedAt = null;
    _hasUnacknowledgedCompletion = false;
  }

  Future<TimerPreset> addPreset({
    required String label,
    required Duration duration,
    String note = '',
    bool selectAfterAdd = false,
    List<ShuttleStep> shuttleSteps = const [],
    int shuttleLoopCount = 0,
  }) async {
    final isShuttlePreset = shuttleSteps.length >= 2;
    final sanitizedSteps = isShuttlePreset
        ? _sanitizeShuttleSteps(shuttleSteps)
        : const <ShuttleStep>[];
    final seconds = isShuttlePreset
        ? sanitizedSteps
              .fold<int>(0, (sum, s) => sum + s.durationSeconds)
              .clamp(1, maxDurationSeconds)
        : duration.inSeconds.clamp(1, maxDurationSeconds);
    final trimmed = label.trim().isEmpty
        ? (isShuttlePreset
              ? ShuttleStep.buildTitle(sanitizedSteps)
              : DurationFormatter.formatHumanDuration(seconds))
        : label.trim();
    final trimmedNote = note.trim();

    final preset = TimerPreset(
      id: _generateId(),
      label: trimmed,
      durationSeconds: seconds,
      note: trimmedNote,
      isCustom: true,
      shuttleSteps: isShuttlePreset ? List.unmodifiable(sanitizedSteps) : const [],
      shuttleLoopCount: isShuttlePreset ? shuttleLoopCount.clamp(0, 999) : 0,
    );

    _presets = [..._presets, preset];
    if (selectAfterAdd && (isIdle || isCompleted)) {
      _applyPresetState(preset);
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
    List<ShuttleStep>? shuttleSteps,
    int? shuttleLoopCount,
  }) async {
    final trimmedNote = note.trim();

    TimerPreset? updatedPreset;
    _presets = _presets.map((p) {
      if (p.id != id) return p;

      final List<ShuttleStep> nextSteps;
      final int nextLoopCount;
      if (shuttleSteps != null) {
        nextSteps = shuttleSteps.length >= 2
            ? List.unmodifiable(_sanitizeShuttleSteps(shuttleSteps))
            : const [];
        nextLoopCount = nextSteps.isNotEmpty
            ? (shuttleLoopCount ?? p.shuttleLoopCount).clamp(0, 999)
            : 0;
      } else {
        nextSteps = p.shuttleSteps;
        nextLoopCount = shuttleLoopCount != null && nextSteps.isNotEmpty
            ? shuttleLoopCount.clamp(0, 999)
            : p.shuttleLoopCount;
      }

      final isShuttlePreset = nextSteps.length >= 2;
      final seconds = isShuttlePreset
          ? nextSteps
                .fold<int>(0, (sum, s) => sum + s.durationSeconds)
                .clamp(1, maxDurationSeconds)
          : duration.inSeconds.clamp(1, maxDurationSeconds);
      final trimmedLabel = label.trim().isEmpty
          ? (isShuttlePreset
                ? ShuttleStep.buildTitle(nextSteps)
                : DurationFormatter.formatHumanDuration(seconds))
          : label.trim();

      updatedPreset = p.copyWith(
        label: trimmedLabel,
        durationSeconds: seconds,
        note: trimmedNote,
        shuttleSteps: nextSteps,
        shuttleLoopCount: nextLoopCount,
      );
      return updatedPreset!;
    }).toList();

    final shouldSyncTimer =
        updatedPreset != null &&
        _selectedPresetId == id &&
        (isIdle || isCompleted);
    if (shouldSyncTimer) {
      _applyPresetState(updatedPreset!);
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
    if (record.isShuttle) {
      _shuttleSteps = List.unmodifiable(record.shuttleSteps);
      _shuttleLoopCount = record.shuttleLoopCount.clamp(0, 999);
      _currentStepIndex = 0;
      _currentRound = 1;
      _completedStepsCount = 0;
      _accumulatedElapsedMs = 0;
      _lastShuttleSteps = _shuttleSteps;
      _lastShuttleLoopCount = _shuttleLoopCount;
      _plannedSeconds = _shuttleSteps.first.durationSeconds.clamp(
        1,
        maxDurationSeconds,
      );
    } else {
      _shuttleSteps = const [];
      _shuttleLoopCount = 0;
      _currentStepIndex = 0;
      _currentRound = 1;
      _completedStepsCount = 0;
      _accumulatedElapsedMs = 0;
      _plannedSeconds = record.plannedDurationSeconds.clamp(
        1,
        maxDurationSeconds,
      );
    }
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

  Future<void> setHyperIslandEnabled(bool enabled) async {
    _hyperIslandEnabled = enabled;
    _safeNotifyListeners();
    await _storage.saveHyperIslandEnabled(enabled);
    if (enabled && !_islandCapabilities.hasPostNotificationsPermission) {
      await requestLiveIslandPermission();
    }
    await _syncLiveIsland();
  }

  Future<bool> requestLiveIslandPermission() async {
    _requestedNotificationPermission = true;
    final granted = await _liveIsland.requestNotificationPermission();
    _islandCapabilities = await _liveIsland.getCapabilities();
    _safeNotifyListeners();
    if (granted && (isRunning || isPaused)) {
      await _syncLiveIsland();
    }
    return granted;
  }

  Future<LiveIslandCapabilities> refreshLiveIslandCapabilities() async {
    _islandCapabilities = await _liveIsland.getCapabilities();
    _safeNotifyListeners();
    return _islandCapabilities;
  }

  Future<void> openLiveIslandSettings() async {
    await _liveIsland.openNotificationSettings();
  }

  Future<void> setDisplayRefreshMode(DisplayRefreshMode mode) async {
    _displayRefreshMode = mode;
    _safeNotifyListeners();
    await _storage.saveDisplayRefreshMode(mode);
    _displayRefreshInfo = await _displayRefresh.setRefreshMode(mode);
    _safeNotifyListeners();
  }

  Future<DisplayRefreshInfo> refreshDisplayInfo() async {
    _displayRefreshInfo = await _displayRefresh.getDisplayInfo();
    _safeNotifyListeners();
    return _displayRefreshInfo;
  }

  Future<void> openDisplaySettings() async {
    await _displayRefresh.openDisplaySettings();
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
        shuttleSteps: _shuttleSteps,
        shuttleLoopCount: _shuttleLoopCount,
        currentStepIndex: _currentStepIndex,
        currentRound: _currentRound,
        completedStepsCount: _completedStepsCount,
        accumulatedElapsedMs: _accumulatedElapsedMs,
      ),
    );
    await _syncLiveIsland();
  }

  Future<void> _ensureNotificationPermissionAndSync() async {
    if (_disposed || !_hyperIslandEnabled) return;
    if (_requestedNotificationPermission ||
        _islandCapabilities.hasPostNotificationsPermission) {
      return;
    }
    _requestedNotificationPermission = true;
    final granted = await _liveIsland.requestNotificationPermission();
    if (_disposed) return;
    _islandCapabilities = await _liveIsland.getCapabilities();
    _safeNotifyListeners();
    if (granted && (isRunning || isPaused)) {
      await _syncLiveIsland();
    }
  }

  Future<void> _syncLiveIsland() async {
    if (_disposed) return;
    _lastIslandProgressBucket = (progress * 20).floor();
    if (!_hyperIslandEnabled || isIdle) {
      if (_hasPostedLiveIsland) {
        _hasPostedLiveIsland = false;
        await _liveIsland.cancel();
      }
      return;
    }

    final targetEpoch = isRunning && _remainingMs > 0
        ? DateTime.now().millisecondsSinceEpoch + _remainingMs
        : 0;
    final nextStep = nextShuttleStep;
    _hasPostedLiveIsland = !isCompleted;
    await _liveIsland.syncState(
      LiveIslandState(
        enabled: _hyperIslandEnabled,
        state: _state,
        title: _title,
        note: _note,
        isShuttle: isShuttleMode,
        isQuickRest: _isQuickRest,
        canCompleteEarly: canCompleteEarly,
        activePhaseTitle: currentShuttleStep?.title ?? '',
        nextPhaseTitle: nextStep?.title ?? '',
        nextPhaseDurationSeconds: nextStep?.durationSeconds ?? 0,
        currentRound: _currentRound,
        shuttleLoopCount: _shuttleLoopCount,
        currentStepIndex: _currentStepIndex,
        stepCount: _shuttleSteps.length,
        stepDurationsSeconds: isShuttleMode
            ? _shuttleSteps.map((s) => s.durationSeconds).toList(growable: false)
            : const [],
        plannedSeconds: _plannedSeconds,
        remainingMs: _remainingMs,
        targetEndEpochMs: targetEpoch,
        totalElapsedSeconds: totalShuttleElapsedSeconds,
        progress: progress,
      ),
    );
    if (!_disposed && _islandCapabilities.isSupported) {
      _islandCapabilities = await _liveIsland.getCapabilities();
      _safeNotifyListeners();
    }
  }

  void _handleIslandAction(LiveIslandAction action) {
    if (_disposed) return;
    switch (action) {
      case LiveIslandAction.pause:
        unawaited(pause());
        break;
      case LiveIslandAction.resume:
        unawaited(resume());
        break;
      case LiveIslandAction.nextStep:
        unawaited(skipToNextShuttleStep());
        break;
      case LiveIslandAction.finishEarly:
        unawaited(completeEarly());
        break;
    }
  }

  String _generateId() {
    _idSequence++;
    return '${_now().microsecondsSinceEpoch}_$_idSequence';
  }

  @override
  void notifyListeners() {
    _progressNotifier.value = progress;
    if (!_isTickOnly) {
      _structureVersion++;
    }
    super.notifyListeners();
  }

  void _safeNotifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _safeNotifyTickOnly() {
    if (_disposed) return;
    _isTickOnly = true;
    try {
      notifyListeners();
    } finally {
      _isTickOnly = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicker();
    unawaited(_islandActionSub?.cancel());
    if (_ownsLiveIsland) {
      _liveIsland.dispose();
    }
    _progressNotifier.dispose();
    super.dispose();
  }
}
