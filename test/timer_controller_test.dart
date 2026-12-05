import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timmer_flutter/controllers/timer_controller.dart';
import 'package:timmer_flutter/models/shuttle_step.dart';
import 'package:timmer_flutter/models/timer_record.dart';
import 'package:timmer_flutter/models/timer_snapshot.dart';
import 'package:timmer_flutter/models/workout_stats.dart';
import 'package:timmer_flutter/services/display_refresh_service.dart';
import 'package:timmer_flutter/services/hyper_island_service.dart';
import 'package:timmer_flutter/services/timer_feedback_service.dart';
import 'package:timmer_flutter/services/timer_storage_service.dart';
import 'package:timmer_flutter/utils/duration_formatter.dart';

class FakeFeedbackService implements TimerFeedbackService {
  int playAlertCount = 0;
  int stopAlertCount = 0;
  int tapCount = 0;

  @override
  Future<void> playCompletionAlert() async {
    playAlertCount++;
  }

  @override
  Future<void> stopCompletionAlert() async {
    stopAlertCount++;
  }

  @override
  Future<void> triggerTapFeedback() async {
    tapCount++;
  }
}

class FakeLiveIslandService implements LiveIslandService {
  final StreamController<LiveIslandAction> _actions =
      StreamController<LiveIslandAction>.broadcast();
  final List<LiveIslandState> syncedStates = [];
  LiveIslandAction? pendingActionOnBoot;
  int cancelCount = 0;
  int requestPermissionCount = 0;
  int openSettingsCount = 0;
  bool permissionGranted = true;
  LiveIslandCapabilities capabilities = const LiveIslandCapabilities(
    isXiaomi: true,
    isSupported: true,
    androidSdk: 36,
    hyperOsVersion: 'OS3.0',
    focusProtocolVersion: 3,
    isIslandFeatureEnabled: true,
    canShowFocus: false,
    canPostPromoted: true,
    hasPostNotificationsPermission: true,
  );

  @override
  Stream<LiveIslandAction> get actions => _actions.stream;

  @override
  Future<void> cancel() async {
    cancelCount++;
  }

  @override
  Future<LiveIslandCapabilities> getCapabilities() async => capabilities;

  @override
  Future<void> openNotificationSettings() async {
    openSettingsCount++;
  }

  @override
  Future<bool> requestNotificationPermission() async {
    requestPermissionCount++;
    capabilities = LiveIslandCapabilities(
      isXiaomi: capabilities.isXiaomi,
      isSupported: capabilities.isSupported,
      androidSdk: capabilities.androidSdk,
      hyperOsVersion: capabilities.hyperOsVersion,
      focusProtocolVersion: capabilities.focusProtocolVersion,
      isIslandFeatureEnabled: capabilities.isIslandFeatureEnabled,
      canShowFocus: capabilities.canShowFocus,
      canPostPromoted: capabilities.canPostPromoted,
      hasPostNotificationsPermission: permissionGranted,
    );
    return permissionGranted;
  }

  @override
  Future<LiveIslandAction?> consumePendingAction() async {
    final next = pendingActionOnBoot;
    pendingActionOnBoot = null;
    return next;
  }

  @override
  Future<void> syncState(LiveIslandState state) async {
    syncedStates.add(state);
  }

  void emitAction(LiveIslandAction action) {
    _actions.add(action);
  }

  @override
  void dispose() {
    _actions.close();
  }
}

void main() {
  late DateTime currentTime;
  late FakeFeedbackService feedback;
  late TimerStorageService storage;
  late TimerController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    currentTime = DateTime(2026, 11, 27, 18, 0, 0);
    feedback = FakeFeedbackService();
    storage = await TimerStorageService.create();
    controller = TimerController(
      storage: storage,
      feedbackService: feedback,
      clock: () => currentTime,
    );
    await controller.initialize();
  });

  tearDown(() {
    controller.dispose();
  });

  test('initializes with default 15-minute sport preset and idle state', () {
    expect(controller.state, TimerRunState.idle);
    expect(controller.plannedSeconds, 900);
    expect(controller.displaySeconds, 900);
    expect(controller.title, 'HIIT 燃脂');
    expect(controller.dailyGoalMinutes, 20);
    expect(controller.presets.length, 6);
    expect(controller.records, isEmpty);
  });

  test('countdown ticks accurately and logs completed record', () async {
    await controller.setCustomDuration(
      const Duration(seconds: 10),
      customTitle: '泡茶',
    );
    expect(controller.displaySeconds, 10);

    await controller.start();
    expect(controller.isRunning, isTrue);

    // After 400ms, remaining is 9600ms -> ceiling keeps display at 10s.
    currentTime = currentTime.add(const Duration(milliseconds: 400));
    await controller.tick();
    expect(controller.displaySeconds, 10);

    // After 1000ms total, remaining is 9000ms -> display becomes 9s.
    currentTime = currentTime.add(const Duration(milliseconds: 600));
    await controller.tick();
    expect(controller.displaySeconds, 9);

    // Advance past target end.
    currentTime = currentTime.add(const Duration(seconds: 9));
    await controller.tick();

    expect(controller.state, TimerRunState.completed);
    expect(controller.displaySeconds, 0);
    expect(controller.hasUnacknowledgedCompletion, isTrue);
    expect(feedback.playAlertCount, 1);

    expect(controller.records, hasLength(1));
    final record = controller.records.first;
    expect(record.title, '泡茶');
    expect(record.plannedDurationSeconds, 10);
    expect(record.actualDurationSeconds, 10);
    expect(record.status, TimerRecordStatus.completed);
  });

  test('pause and resume keep remaining duration unaffected by pause gap', () async {
    await controller.setCustomDuration(const Duration(seconds: 30));
    await controller.start();

    currentTime = currentTime.add(const Duration(seconds: 10));
    await controller.pause();
    expect(controller.isPaused, isTrue);
    expect(controller.displaySeconds, 20);

    // Simulate 5 minutes passing while paused.
    currentTime = currentTime.add(const Duration(minutes: 5));
    await controller.resume();
    expect(controller.isRunning, isTrue);
    expect(controller.displaySeconds, 20);

    currentTime = currentTime.add(const Duration(seconds: 20));
    await controller.tick();
    expect(controller.isCompleted, isTrue);
    expect(controller.records.single.actualDurationSeconds, 30);
  });

  test('addDuration extends running timer and completeEarly records elapsed time', () async {
    await controller.setCustomDuration(
      const Duration(seconds: 60),
      customTitle: '演讲彩排',
      customNote: '第一轮',
    );
    await controller.start();

    currentTime = currentTime.add(const Duration(seconds: 25));
    await controller.tick();
    expect(controller.displaySeconds, 35);

    await controller.addDuration(const Duration(minutes: 1));
    expect(controller.plannedSeconds, 120);
    expect(controller.displaySeconds, 95);

    final record = await controller.completeEarly();
    expect(record, isNotNull);
    expect(record!.status, TimerRecordStatus.earlyCompleted);
    expect(record.plannedDurationSeconds, 120);
    expect(record.actualDurationSeconds, 25);
    expect(record.note, '第一轮');
    expect(controller.isIdle, isTrue);
    expect(controller.displaySeconds, 120);
  });

  test('restores running timer across app restart and detects offline completion', () async {
    await controller.setCustomDuration(
      const Duration(seconds: 60),
      customTitle: '离线任务',
    );
    await controller.start();

    // Case 1: Reopen 20 seconds later -> still 40 seconds remaining.
    currentTime = currentTime.add(const Duration(seconds: 20));
    final storage1 = await TimerStorageService.create();
    final restored1 = TimerController(
      storage: storage1,
      feedbackService: feedback,
      clock: () => currentTime,
    );
    await restored1.initialize();

    expect(restored1.isRunning, isTrue);
    expect(restored1.displaySeconds, 40);
    restored1.dispose();

    // Case 2: Reopen 50 seconds after that -> expired while closed.
    currentTime = currentTime.add(const Duration(seconds: 50));
    final storage2 = await TimerStorageService.create();
    final restored2 = TimerController(
      storage: storage2,
      feedbackService: feedback,
      clock: () => currentTime,
    );
    await restored2.initialize();

    expect(restored2.isCompleted, isTrue);
    expect(restored2.records, hasLength(1));
    expect(restored2.records.first.title, '离线任务');
    expect(restored2.records.first.status, TimerRecordStatus.completed);
    restored2.dispose();
  });

  test('sound setting disables completion alert', () async {
    await controller.setSoundEnabled(false);
    await controller.setCustomDuration(const Duration(seconds: 5));
    await controller.start();

    currentTime = currentTime.add(const Duration(seconds: 5));
    await controller.tick();

    expect(controller.isCompleted, isTrue);
    expect(feedback.playAlertCount, 0);
  });

  test('filters, stats, note updates, deletion, and presets persist properly', () async {
    // Seed a completed record today and an early record 10 days ago.
    final recent = TimerRecord(
      id: 'rec_1',
      title: '英语听力',
      plannedDurationSeconds: 1200,
      actualDurationSeconds: 1200,
      startedAt: DateTime(2026, 11, 27, 9, 0),
      endedAt: DateTime(2026, 11, 27, 9, 20),
      status: TimerRecordStatus.completed,
      note: '精听训练',
    );
    final old = TimerRecord(
      id: 'rec_2',
      title: '代码复盘',
      plannedDurationSeconds: 1800,
      actualDurationSeconds: 900,
      startedAt: DateTime(2026, 11, 10, 14, 0),
      endedAt: DateTime(2026, 11, 10, 14, 15),
      status: TimerRecordStatus.earlyCompleted,
    );
    await controller.restoreRecord(old);
    await controller.restoreRecord(recent);

    final stats = controller.computeStats();
    expect(stats.todayCount, 1);
    expect(stats.todaySeconds, 1200);
    expect(stats.totalCount, 2);
    expect(stats.totalSeconds, 2100);
    expect(stats.completedCount, 1);
    expect(stats.completionRatePercent, 50);

    expect(
      controller.filteredRecords(dateFilter: RecordDateFilter.today),
      hasLength(1),
    );
    expect(
      controller.filteredRecords(
        statusFilter: RecordStatusFilter.earlyCompleted,
      ),
      hasLength(1),
    );
    expect(controller.filteredRecords(query: '精听'), hasLength(1));

    await controller.updateRecordNote('rec_2', '重构模块');
    expect(
      controller.records.firstWhere((r) => r.id == 'rec_2').note,
      '重构模块',
    );

    await controller.addPreset(
      label: '冥想',
      duration: const Duration(minutes: 12),
    );
    expect(controller.presets.any((p) => p.label == '冥想'), isTrue);

    final customPreset = controller.presets.firstWhere((p) => p.label == '冥想');
    await controller.deletePreset(customPreset.id);
    expect(controller.presets.any((p) => p.label == '冥想'), isFalse);

    await controller.applyRecordToTimer(recent);
    expect(controller.title, '英语听力');
    expect(controller.plannedSeconds, 1200);

    await controller.deleteRecord('rec_1');
    expect(controller.records, hasLength(1));
    await controller.clearRecords();
    expect(controller.records, isEmpty);
  });

  test('concurrent completeEarly and duplicate restoreRecord do not duplicate entries', () async {
    await controller.setCustomDuration(const Duration(seconds: 60));
    await controller.start();
    currentTime = currentTime.add(const Duration(seconds: 10));
    await controller.tick();

    final results = await Future.wait([
      controller.completeEarly(),
      controller.completeEarly(),
    ]);

    expect(results.whereType<TimerRecord>(), hasLength(1));
    expect(controller.records, hasLength(1));

    final rec = controller.records.single;
    await controller.restoreRecord(rec);
    expect(controller.records, hasLength(1));
  });

  test('DurationFormatter handles calendar days cleanly across boundaries', () {
    final text = DurationFormatter.formatDateTimeRange(
      DateTime(2026, 3, 8, 10, 0),
      DateTime(2026, 3, 8, 10, 25),
      now: DateTime(2026, 3, 9, 9, 0),
    );
    expect(text, '昨天 10:00 - 10:25');
  });

  test('presets support editing, notes, reordering, deleting all, and restoring defaults', () async {
    final created = await controller.addPreset(
      label: '英语晨读',
      duration: const Duration(minutes: 20),
      note: '背诵课文',
      selectAfterAdd: true,
    );
    expect(controller.selectedPresetId, created.id);
    expect(controller.title, '英语晨读');
    expect(controller.note, '背诵课文');
    expect(controller.plannedSeconds, 1200);

    // Edit the selected preset while idle -> syncs timer metadata & duration.
    await controller.updatePreset(
      created.id,
      label: '英语精读',
      duration: const Duration(minutes: 30),
      note: '长难句分析',
    );
    expect(controller.title, '英语精读');
    expect(controller.note, '长难句分析');
    expect(controller.plannedSeconds, 1800);

    // Reorder last preset to top and then forward to index 2.
    final lastIndex = controller.presets.length - 1;
    await controller.reorderPresets(lastIndex, 0);
    expect(controller.presets.first.id, created.id);
    await controller.reorderPresets(0, 2);
    expect(controller.presets[2].id, created.id);
    await controller.reorderPresets(2, 0);
    expect(controller.presets.first.id, created.id);

    final storage2 = await TimerStorageService.create();
    final reloaded = TimerController(
      storage: storage2,
      feedbackService: feedback,
      clock: () => currentTime,
    );
    await reloaded.initialize();
    expect(reloaded.presets.first.label, '英语精读');
    expect(reloaded.presets.first.note, '长难句分析');

    // Deleting all presets keeps empty list across reload instead of silently resurrecting defaults.
    for (final preset in [...reloaded.presets]) {
      await reloaded.deletePreset(preset.id);
    }
    expect(reloaded.presets, isEmpty);

    final reloadedEmpty = TimerController(
      storage: await TimerStorageService.create(),
      feedbackService: feedback,
      clock: () => currentTime,
    );
    await reloadedEmpty.initialize();
    expect(reloadedEmpty.presets, isEmpty);

    await reloadedEmpty.resetPresetsToDefault();
    expect(reloadedEmpty.presets, hasLength(6));

    reloaded.dispose();
    reloadedEmpty.dispose();
  });

  test('computes workout streaks, XP levels, daily goal, badges, and celebration rewards', () async {
    // Seed workouts on 2026-11-25 and 2026-11-26 (before today 2026-11-27 18:00).
    await controller.restoreRecord(
      TimerRecord(
        id: 'day1',
        title: '晨跑',
        plannedDurationSeconds: 1800,
        actualDurationSeconds: 1800,
        startedAt: DateTime(2026, 11, 25, 7, 0),
        endedAt: DateTime(2026, 11, 25, 7, 30),
        status: TimerRecordStatus.completed,
      ),
    );
    await controller.restoreRecord(
      TimerRecord(
        id: 'day2',
        title: '跳绳',
        plannedDurationSeconds: 600,
        actualDurationSeconds: 600,
        startedAt: DateTime(2026, 11, 26, 19, 0),
        endedAt: DateTime(2026, 11, 26, 19, 10),
        status: TimerRecordStatus.completed,
      ),
    );

    // Before today's workout, streak from yesterday is still 2 days.
    var summary = controller.computeWorkoutSummary();
    expect(summary.currentStreak, 2);
    expect(summary.longestStreak, 2);
    expect(summary.todayGoalMet, isFalse);
    expect(
      summary.badges.firstWhere((b) => b.id == WorkoutBadgeId.earlyBird).unlocked,
      isTrue,
    );
    expect(
      summary.badges.firstWhere((b) => b.id == WorkoutBadgeId.endurance30m).unlocked,
      isTrue,
    );
    expect(
      summary.badges.firstWhere((b) => b.id == WorkoutBadgeId.streak3).unlocked,
      isFalse,
    );

    // Lower daily goal to 10 minutes and persist.
    await controller.setDailyGoalMinutes(10);
    expect(controller.dailyGoalMinutes, 10);

    // Complete a 10-minute workout today -> extends streak to 3, reaches today's goal, unlocks streak3 & total60m? (40+10=50m -> streak3 unlocked!).
    await controller.setCustomDuration(
      const Duration(minutes: 10),
      customTitle: '核心燃脂',
    );
    await controller.start();
    currentTime = currentTime.add(const Duration(minutes: 10));
    await controller.tick();

    final reward = controller.lastReward;
    expect(reward, isNotNull);
    expect(reward!.earnedXp, 120); // 10 min * 10 + 20 completion bonus
    expect(reward.goalJustReached, isTrue);
    expect(reward.currentStreak, 3);
    expect(
      reward.newlyUnlockedBadges.any((b) => b.id == WorkoutBadgeId.streak3),
      isTrue,
    );

    summary = controller.computeWorkoutSummary();
    expect(summary.todayGoalMet, isTrue);
    expect(summary.recent28Days, hasLength(28));
    expect(summary.recent28Days.last.goalMet, isTrue);
    expect(summary.levelInfo.totalXp, 320 + 120 + 120); // day1(320)+day2(120)+day3(120) = 560 XP -> Lv.3
    expect(summary.levelInfo.level, 3);

    // Quick rest starts 1-minute rest timer, then restores previous workout without polluting records or XP.
    final recordCountBeforeRest = controller.records.length;
    await controller.startQuickRest();
    expect(controller.isRunning, isTrue);
    expect(controller.isQuickRest, isTrue);
    expect(controller.title, '组间休息');
    expect(controller.plannedSeconds, 60);
    expect(controller.canCompleteEarly, isFalse);

    currentTime = currentTime.add(const Duration(seconds: 60));
    await controller.tick();
    expect(controller.isIdle, isTrue);
    expect(controller.isQuickRest, isFalse);
    expect(controller.title, '核心燃脂');
    expect(controller.plannedSeconds, 600);
    expect(controller.records, hasLength(recordCountBeforeRest));
    expect(controller.restFinishedWorkoutTitle, '核心燃脂');
  });

  test(
    'shuttle loop alternates steps indefinitely, supports finite completion, offline O(1) recovery, and preset replay',
    () async {
      // 1. Default shuttle switch sets 高抬腿 30s ⇄ 深蹲 30s (infinite loop).
      await controller.switchToShuttleMode();
      expect(controller.isShuttleMode, isTrue);
      expect(controller.shuttleLoopCount, 0);
      expect(controller.currentShuttleStep?.title, '高抬腿');
      expect(controller.nextShuttleStep?.title, '深蹲');
      expect(controller.plannedSeconds, 30);
      expect(controller.currentRound, 1);

      await controller.start();

      // Advance 30s -> transitions automatically to 深蹲 (Round 1) with alert chime.
      currentTime = currentTime.add(const Duration(seconds: 30));
      await controller.tick();
      expect(controller.isRunning, isTrue);
      expect(controller.currentStepIndex, 1);
      expect(controller.currentRound, 1);
      expect(controller.currentShuttleStep?.title, '深蹲');
      expect(controller.displaySeconds, 30);
      expect(feedback.playAlertCount, 1);

      // Advance 30s -> loops automatically back to 高抬腿 (Round 2).
      currentTime = currentTime.add(const Duration(seconds: 30));
      await controller.tick();
      expect(controller.currentStepIndex, 0);
      expect(controller.currentRound, 2);
      expect(controller.currentShuttleStep?.title, '高抬腿');
      expect(controller.totalShuttleElapsedSeconds, 60);
      expect(feedback.playAlertCount, 2);

      // Skip directly to 深蹲, advance 12s, and complete early -> logs consolidated shuttle record.
      await controller.skipToNextShuttleStep();
      expect(controller.currentStepIndex, 1);
      currentTime = currentTime.add(const Duration(seconds: 12));
      await controller.tick();

      final earlyRecord = await controller.completeEarly();
      expect(earlyRecord, isNotNull);
      expect(earlyRecord!.isShuttle, isTrue);
      expect(earlyRecord.shuttleSteps, hasLength(2));
      expect(earlyRecord.actualDurationSeconds, 72);
      expect(controller.isIdle, isTrue);
      expect(controller.currentStepIndex, 0);
      expect(controller.currentRound, 1);

      // 2. Finite shuttle loop auto-completes at end of last round and grants reward.
      await controller.setShuttleConfig(
        steps: const [
          ShuttleStep(title: '冲刺', durationSeconds: 20),
          ShuttleStep(title: '慢走', durationSeconds: 10),
        ],
        loopCount: 2,
      );
      expect(controller.shuttleCycleSeconds, 30);
      await controller.start();

      // Simulate app restart 45s later -> O(1) recovery puts us 15s into Round 2 step 0 (5s remaining).
      currentTime = currentTime.add(const Duration(seconds: 45));
      final storage1 = await TimerStorageService.create();
      final restored = TimerController(
        storage: storage1,
        feedbackService: feedback,
        clock: () => currentTime,
      );
      await restored.initialize();
      expect(restored.isRunning, isTrue);
      expect(restored.isShuttleMode, isTrue);
      expect(restored.currentRound, 2);
      expect(restored.currentStepIndex, 0);
      expect(restored.displaySeconds, 5);

      // Advance remaining 15s (5s step0 + 10s step1) -> completes finite workout!
      currentTime = currentTime.add(const Duration(seconds: 15));
      await restored.tick();
      expect(restored.isCompleted, isTrue);
      expect(restored.records.first.status, TimerRecordStatus.completed);
      expect(restored.records.first.isShuttle, isTrue);
      expect(restored.records.first.actualDurationSeconds, 60);
      expect(restored.lastReward, isNotNull);
      restored.dispose();

      // 3. Save, update, persist, and select a shuttle preset.
      final savedPreset = await controller.addPreset(
        label: '高抬腿深蹲组',
        duration: const Duration(seconds: 60),
        shuttleSteps: ShuttleStep.defaultSteps(),
        shuttleLoopCount: 3,
      );
      await controller.updatePreset(
        savedPreset.id,
        label: '高抬腿深蹲进阶',
        duration: const Duration(seconds: 70),
        shuttleSteps: const [
          ShuttleStep(title: '高抬腿', durationSeconds: 40),
          ShuttleStep(title: '深蹲', durationSeconds: 30),
        ],
        shuttleLoopCount: 5,
      );
      final updated = controller.presets.firstWhere(
        (p) => p.id == savedPreset.id,
      );
      expect(updated.isShuttle, isTrue);
      expect(updated.cycleDurationSeconds, 70);
      expect(updated.shuttleLoopCount, 5);

      await controller.reset();
      await controller.selectPreset(updated);
      expect(controller.isShuttleMode, isTrue);
      expect(controller.plannedSeconds, 40);
      expect(controller.shuttleLoopCount, 5);

      // 4. Switching back to single mode restores single timer state without losing shuttle presets.
      await controller.switchToSingleMode();
      expect(controller.isShuttleMode, isFalse);
      expect(controller.presets.any((p) => p.id == savedPreset.id), isTrue);
    },
  );

  test(
    'syncs active shuttle and single sessions to HyperIsland and responds to island actions',
    () async {
      final fakeIsland = FakeLiveIslandService();
      final islandController = TimerController(
        storage: storage,
        feedbackService: feedback,
        liveIslandService: fakeIsland,
        clock: () => currentTime,
      );
      await islandController.initialize();
      addTearDown(() {
        islandController.dispose();
        fakeIsland.dispose();
      });

      expect(islandController.islandCapabilities.focusProtocolVersion, 3);
      expect(islandController.islandCapabilities.isXiaomi, isTrue);

      await islandController.switchToShuttleMode();
      await islandController.start();

      expect(fakeIsland.syncedStates, isNotEmpty);
      expect(fakeIsland.syncedStates.last.state, TimerRunState.running);
      expect(fakeIsland.syncedStates.last.isShuttle, isTrue);
      expect(fakeIsland.syncedStates.last.activePhaseTitle, '高抬腿');
      expect(fakeIsland.syncedStates.last.nextPhaseTitle, '深蹲');
      expect(fakeIsland.syncedStates.last.stepDurationsSeconds, [30, 30]);

      // Simulate tapping Pause from Xiaomi Super Island / Live Update notification.
      fakeIsland.emitAction(LiveIslandAction.pause);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(islandController.isPaused, isTrue);
      expect(fakeIsland.syncedStates.last.state, TimerRunState.paused);

      // Simulate tapping Resume from notification.
      fakeIsland.emitAction(LiveIslandAction.resume);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(islandController.isRunning, isTrue);

      // Simulate tapping Next Stage in shuttle mode -> switches directly to 深蹲.
      fakeIsland.emitAction(LiveIslandAction.nextStep);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(islandController.currentShuttleStep?.title, '深蹲');
      expect(fakeIsland.syncedStates.last.activePhaseTitle, '深蹲');
      expect(fakeIsland.syncedStates.last.nextPhaseTitle, '高抬腿');

      // Disabling HyperIsland cancels active island notification immediately.
      await islandController.setHyperIslandEnabled(false);
      expect(islandController.hyperIslandEnabled, isFalse);
      expect(fakeIsland.cancelCount, 1);

      await islandController.setHyperIslandEnabled(true);
      expect(fakeIsland.syncedStates.last.enabled, isTrue);
      expect(fakeIsland.syncedStates.last.activePhaseTitle, '深蹲');

      // Advancing 10s then tapping Finish Early logs record & cancels live notification.
      currentTime = currentTime.add(const Duration(seconds: 10));
      await islandController.tick();
      fakeIsland.emitAction(LiveIslandAction.finishEarly);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(islandController.isIdle, isTrue);
      expect(islandController.records, hasLength(1));
      expect(fakeIsland.cancelCount, 2);
    },
  );

  test(
    'configures and persists in-app 120Hz+ display refresh rate mode',
    () async {
      final fakeDisplay = _FakeDisplayRefreshService();
      final refreshController = TimerController(
        storage: storage,
        feedbackService: feedback,
        displayRefreshService: fakeDisplay,
      );
      await refreshController.initialize();
      addTearDown(refreshController.dispose);

      expect(refreshController.displayRefreshMode, DisplayRefreshMode.highest);
      expect(fakeDisplay.appliedModes, [DisplayRefreshMode.highest]);
      expect(refreshController.displayRefreshInfo.supportsHighRefresh, isTrue);
      expect(
        refreshController.displayRefreshInfo.maxSupportedRefreshRate,
        120,
      );

      await refreshController.setDisplayRefreshMode(DisplayRefreshMode.adaptive);
      expect(
        refreshController.displayRefreshMode,
        DisplayRefreshMode.adaptive,
      );
      expect(fakeDisplay.appliedModes.last, DisplayRefreshMode.adaptive);
      expect(
        storage.loadDisplayRefreshMode(),
        DisplayRefreshMode.adaptive,
      );

      await refreshController.setDisplayRefreshMode(DisplayRefreshMode.standard);
      expect(
        refreshController.displayRefreshInfo.targetRefreshRate,
        60,
      );
      await refreshController.openDisplaySettings();
      expect(fakeDisplay.openSettingsCount, 1);
    },
  );

  test(
    'steady ticks update progressListenable without bumping structureVersion',
    () async {
      await controller.setCustomDuration(const Duration(seconds: 10));
      final baseVersion = controller.structureVersion;

      await controller.start();
      await Future<void>.delayed(Duration.zero);
      expect(controller.structureVersion, greaterThan(baseVersion));
      expect(controller.progressListenable.value, 1.0);

      final runningVersion = controller.structureVersion;
      currentTime = currentTime.add(const Duration(milliseconds: 200));
      await controller.tick();
      expect(controller.structureVersion, runningVersion);
      expect(controller.progressListenable.value, closeTo(0.98, 1e-6));

      currentTime = currentTime.add(const Duration(seconds: 1));
      await controller.tick();
      expect(controller.structureVersion, runningVersion);
      expect(controller.displaySeconds, 9);
      expect(controller.progressListenable.value, closeTo(0.88, 1e-6));

      // State transition (pause / completion) must increment structureVersion.
      await controller.pause();
      expect(controller.structureVersion, greaterThan(runningVersion));
    },
  );

  test(
    'consumes buffered pending HyperIsland action after snapshot restore',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await TimerStorageService.create();
      var currentTime = DateTime(2026, 12, 5, 15, 0, 0);

      final firstIsland = FakeLiveIslandService();
      final firstController = TimerController(
        storage: storage,
        feedbackService: FakeFeedbackService(),
        liveIslandService: firstIsland,
        displayRefreshService: _FakeDisplayRefreshService(),
        clock: () => currentTime,
      );
      await firstController.initialize();
      await firstController.start();
      firstController.dispose();

      // Simulate notification action arriving while Activity was recreated.
      final bootIsland = FakeLiveIslandService()
        ..pendingActionOnBoot = LiveIslandAction.pause;
      final restoredController = TimerController(
        storage: storage,
        feedbackService: FakeFeedbackService(),
        liveIslandService: bootIsland,
        displayRefreshService: _FakeDisplayRefreshService(),
        clock: () => currentTime.add(const Duration(seconds: 5)),
      );
      addTearDown(restoredController.dispose);

      await restoredController.initialize();
      await Future<void>.delayed(Duration.zero);

      expect(restoredController.isPaused, isTrue);
      expect(bootIsland.pendingActionOnBoot, isNull);
    },
  );
}

class _FakeDisplayRefreshService implements DisplayRefreshService {
  final List<DisplayRefreshMode> appliedModes = [];
  int openSettingsCount = 0;
  DisplayRefreshMode _mode = DisplayRefreshMode.highest;

  @override
  Future<DisplayRefreshInfo> getDisplayInfo() async {
    return DisplayRefreshInfo(
      mode: _mode,
      currentRefreshRate: _mode == DisplayRefreshMode.standard ? 60 : 120,
      targetRefreshRate: _mode == DisplayRefreshMode.standard ? 60 : 120,
      maxSupportedRefreshRate: 120,
      activeModeId: _mode == DisplayRefreshMode.standard ? 1 : 2,
      preferredModeId: _mode == DisplayRefreshMode.standard ? 1 : 2,
      supportedRefreshRates: const [60, 90, 120],
    );
  }

  @override
  Future<void> openDisplaySettings() async {
    openSettingsCount++;
  }

  @override
  Future<DisplayRefreshInfo> setRefreshMode(DisplayRefreshMode mode) async {
    _mode = mode;
    appliedModes.add(mode);
    return getDisplayInfo();
  }
}
