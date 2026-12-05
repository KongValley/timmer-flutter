import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timmer_flutter/controllers/timer_controller.dart';
import 'package:timmer_flutter/main.dart';
import 'package:timmer_flutter/screens/about_screen.dart';
import 'package:timmer_flutter/services/display_refresh_service.dart';
import 'package:timmer_flutter/services/hyper_island_service.dart';
import 'package:timmer_flutter/services/timer_feedback_service.dart';
import 'package:timmer_flutter/services/timer_storage_service.dart';
import 'package:timmer_flutter/theme/app_theme.dart';
import 'package:timmer_flutter/utils/app_snack_bar.dart';
import 'package:timmer_flutter/widgets/countdown_ring.dart';
import 'package:timmer_flutter/widgets/timer_pane.dart';

class _SilentFeedbackService implements TimerFeedbackService {
  @override
  Future<void> playCompletionAlert() async {}

  @override
  Future<void> stopCompletionAlert() async {}

  @override
  Future<void> triggerTapFeedback() async {}
}

class _FakeWidgetLiveIslandService implements LiveIslandService {
  @override
  Stream<LiveIslandAction> get actions => const Stream.empty();

  @override
  Future<LiveIslandAction?> consumePendingAction() async => null;

  @override
  Future<void> cancel() async {}

  @override
  void dispose() {}

  @override
  Future<LiveIslandCapabilities> getCapabilities() async {
    return const LiveIslandCapabilities(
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
  }

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<void> syncState(LiveIslandState state) async {}
}

class _FakeWidgetDisplayRefreshService implements DisplayRefreshService {
  _FakeWidgetDisplayRefreshService({this.simulateSystemCap = false});

  final bool simulateSystemCap;
  DisplayRefreshMode _mode = DisplayRefreshMode.highest;

  @override
  Future<DisplayRefreshInfo> getDisplayInfo() async {
    final target = _mode == DisplayRefreshMode.standard ? 60.0 : 120.0;
    final actual = simulateSystemCap ? 60.0 : target;
    return DisplayRefreshInfo(
      mode: _mode,
      currentRefreshRate: actual,
      targetRefreshRate: target,
      maxSupportedRefreshRate: 120,
      activeModeId: actual >= 119 ? 2 : 1,
      preferredModeId: _mode == DisplayRefreshMode.standard ? 1 : 2,
      supportedRefreshRates: const [60, 90, 120],
    );
  }

  @override
  Future<void> openDisplaySettings() async {}

  @override
  Future<DisplayRefreshInfo> setRefreshMode(DisplayRefreshMode mode) async {
    _mode = mode;
    return getDisplayInfo();
  }
}

void main() {
  Future<TimerController> buildController({
    DateTime Function()? clock,
    LiveIslandService? liveIslandService,
    DisplayRefreshService? displayRefreshService,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TimerStorageService.create();
    final controller = TimerController(
      storage: storage,
      feedbackService: _SilentFeedbackService(),
      liveIslandService: liveIslandService ?? _FakeWidgetLiveIslandService(),
      displayRefreshService:
          displayRefreshService ?? _FakeWidgetDisplayRefreshService(),
      clock: clock,
    );
    await controller.initialize();
    return controller;
  }

  testWidgets('desktop wide layout renders countdown and records side by side', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var fakeNow = DateTime(2026, 11, 27, 18, 0, 0);
    final controller = await buildController(clock: () => fakeNow);
    addTearDown(controller.dispose);

    await tester.pumpWidget(TimmerApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('运动打卡'), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);
    expect(find.text('计时记录'), findsOneWidget);
    expect(find.text('今日待打卡'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    // Switch preset to 1 minute Plank.
    await tester.tap(find.text('平板支撑 · 1分钟'));
    await tester.pumpAndSettle();
    expect(find.text('01:00'), findsOneWidget);

    // Start countdown.
    await tester.tap(find.byKey(const Key('btn_start_timer')));
    await tester.pump();
    expect(find.text('训练中'), findsOneWidget);
    expect(find.byKey(const Key('btn_pause_timer')), findsOneWidget);

    // Typing 'r' into search field must NOT trigger reset shortcut.
    final searchField = find.widgetWithText(TextField, '搜索计时名称或备注...');
    await tester.tap(searchField);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump();
    expect(controller.isRunning, isTrue);

    // Pause and reset cleanly so no background ticker remains open.
    await tester.tap(find.byKey(const Key('btn_reset_timer')));
    await tester.pumpAndSettle();
    expect(controller.isIdle, isTrue);

    // Switch desktop right pane to 打卡成就 and adjust daily goal.
    await tester.tap(find.byKey(const Key('daily_checkin_banner')));
    await tester.pumpAndSettle();
    expect(find.text('每日打卡目标'), findsOneWidget);
    expect(find.text('近 28 天打卡日历'), findsOneWidget);
    expect(find.text('运动成就徽章'), findsOneWidget);

    await tester.tap(find.byKey(const Key('chip_goal_30')));
    await tester.pumpAndSettle();
    expect(controller.dailyGoalMinutes, 30);
  });

  testWidgets('mobile narrow layout uses bottom navigation bar and switches tabs', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var fakeNow = DateTime(2026, 11, 27, 18, 0, 0);
    final controller = await buildController(clock: () => fakeNow);
    addTearDown(controller.dispose);

    await tester.pumpWidget(TimmerApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);

    // Switch to check-in motivation tab, then records tab.
    await tester.tap(find.text('打卡'));
    await tester.pumpAndSettle();
    expect(find.text('每日打卡目标'), findsOneWidget);

    await tester.tap(find.text('记录'));
    await tester.pumpAndSettle();
    expect(find.text('暂无计时记录'), findsOneWidget);

    // Switch back to workout tab and verify custom duration dialog works.
    await tester.tap(find.text('运动'));
    await tester.pumpAndSettle();

    // Verify 360px narrow AppBar with running pill on non-timer tab does not overflow.
    tester.view.physicalSize = const Size(360, 760);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_start_timer')));
    await tester.pump();
    await tester.tap(find.text('打卡'));
    await tester.pumpAndSettle();
    expect(find.text('15:00'), findsWidgets);
    await tester.tap(find.text('运动'));
    await tester.pumpAndSettle();
    final resetBtn = find.byKey(const Key('btn_reset_timer'));
    await tester.ensureVisible(resetBtn);
    await tester.pumpAndSettle();
    await tester.tap(resetBtn);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(400, 820);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_custom_duration')));
    await tester.pumpAndSettle();
    expect(find.text('设置倒计时时长'), findsOneWidget);

    await tester.tap(find.text('30秒'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();

    expect(find.text('00:30'), findsOneWidget);

    // Complete a 2-second workout and verify celebration dialog & unlocked badge.
    await controller.setCustomDuration(
      const Duration(seconds: 2),
      customTitle: '快速测试',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_start_timer')));
    await tester.pump();
    fakeNow = fakeNow.add(const Duration(seconds: 2, milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    expect(find.text('运动打卡成功！'), findsOneWidget);
    expect(find.text('+30 XP'), findsOneWidget);
    expect(find.text('新解锁成就 · 初次流汗'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('记录'));
    await tester.pumpAndSettle();
    expect(find.text('快速测试'), findsOneWidget);
    expect(find.text('已完成'), findsWidgets);

    // Edit session note dialog opens and disposes cleanly without controller errors.
    await tester.tap(find.byTooltip('编辑备注'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '复核备注');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('复核备注'), findsOneWidget);

    // Simulate soft-keyboard / compact landscape height on Records tab without overflow.
    tester.view.physicalSize = const Size(400, 300);
    await tester.pumpAndSettle();
    expect(find.text('计时记录'), findsOneWidget);
  });

  testWidgets('duration picker validates cleared and out-of-range fields', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = await buildController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(TimmerApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_custom_duration')));
    await tester.pumpAndSettle();

    // Clear minutes (the middle TextField) while hours=00, seconds=00.
    final fields = find.descendant(
      of: find.byType(AlertDialog).last,
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(1), '');
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();
    expect(find.text('请设置至少 1 秒的倒计时时长'), findsOneWidget);

    // Enter out-of-range minutes (99).
    await tester.enterText(fields.at(1), '99');
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();
    expect(find.text('小时需在 0~23 之间，分钟和秒需在 0~59 之间'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
  });

  testWidgets('save current as preset and manage presets dialog work cleanly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = await buildController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(TimmerApp(controller: controller));
    await tester.pumpAndSettle();

    // Save current timer config as a preset via top card action.
    await tester.tap(find.byKey(const Key('btn_save_as_preset')));
    await tester.pumpAndSettle();
    expect(find.text('存为快捷预设'), findsOneWidget);

    final fields = find.descendant(
      of: find.byType(AlertDialog).last,
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), '早会同步');
    await tester.enterText(fields.at(1), '站会汇报');
    await tester.tap(find.text('保存预设'));
    await tester.pumpAndSettle();

    expect(find.text('早会同步 · 15分钟'), findsOneWidget);
    expect(controller.note, '站会汇报');

    // Open Preset Manager dialog, edit and delete a preset, then restore defaults.
    await tester.tap(find.byKey(const Key('btn_manage_presets')));
    await tester.pumpAndSettle();
    expect(find.text('管理快捷预设'), findsOneWidget);

    final created = controller.presets.last;
    final editBtnFinder = find.byKey(Key('btn_edit_preset_${created.id}'));
    final dialogScrollable = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      editBtnFinder,
      100,
      scrollable: dialogScrollable.last,
    );
    await tester.ensureVisible(editBtnFinder);
    await tester.pumpAndSettle();
    await tester.tap(editBtnFinder);
    await tester.pumpAndSettle();
    expect(find.text('编辑预设'), findsOneWidget);

    final editFields = find.descendant(
      of: find.byType(AlertDialog).last,
      matching: find.byType(TextField),
    );
    await tester.enterText(editFields.first, '每日站会');
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();
    expect(find.text('每日站会'), findsWidgets);

    await tester.tap(find.byKey(Key('btn_delete_preset_${created.id}')));
    await tester.pumpAndSettle();
    expect(controller.presets.any((p) => p.id == created.id), isFalse);

    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
  });

  testWidgets('applies blue-and-white palette in light theme and cycles theme mode', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = await buildController();
    addTearDown(controller.dispose);
    await controller.cycleThemeMode();
    expect(controller.themeMode, ThemeMode.light);

    await tester.pumpWidget(TimmerApp(controller: controller));
    await tester.pumpAndSettle();

    final scaffoldContext = tester.element(find.byType(Scaffold));
    final theme = Theme.of(scaffoldContext);
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, AppTheme.light().colorScheme.primary);
    expect(theme.colorScheme.primary, const Color(0xFF1D63EB));
    expect(theme.cardTheme.color, Colors.white);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF4F8FF));

    // Toggle theme mode from light -> dark and verify dark blue palette renders cleanly.
    await tester.tap(find.byKey(const Key('btn_toggle_theme')));
    await tester.pumpAndSettle();
    expect(controller.themeMode, ThemeMode.dark);

    final darkTheme = Theme.of(tester.element(find.byType(Scaffold)));
    expect(darkTheme.brightness, Brightness.dark);
    expect(darkTheme.colorScheme.primary, AppTheme.dark().colorScheme.primary);
  });

  testWidgets(
    'all modal dialogs dismiss on desktop Escape and Android back without side effects',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var fakeNow = DateTime(2026, 11, 29, 15, 0, 0);
      final controller = await buildController(clock: () => fakeNow);
      addTearDown(controller.dispose);

      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      Future<void> expectDismissesViaEscAndBack(
        Future<void> Function() openDialog,
        String dialogTitle,
      ) async {
        await openDialog();
        expect(find.text(dialogTitle), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text(dialogTitle), findsNothing);

        await openDialog();
        expect(find.text(dialogTitle), findsOneWidget);
        expect(await tester.binding.handlePopRoute(), isTrue);
        await tester.pumpAndSettle();
        expect(find.text(dialogTitle), findsNothing);
      }

      // 1. Session info dialog (with focused TextField inside)
      await expectDismissesViaEscAndBack(() async {
        await tester.tap(find.text('HIIT 燃脂'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog).last,
            matching: find.byType(TextField),
          ).first,
        );
        await tester.pump();
      }, '编辑计时信息');

      // 2. Duration picker dialog
      await expectDismissesViaEscAndBack(() async {
        await tester.tap(find.byKey(const Key('btn_custom_duration')));
        await tester.pumpAndSettle();
      }, '设置倒计时时长');

      // 3. Nested PresetManagerDialog + restore-defaults confirm dialog
      await tester.tap(find.byKey(const Key('btn_manage_presets')));
      await tester.pumpAndSettle();
      expect(find.text('管理快捷预设'), findsOneWidget);

      await tester.tap(find.byKey(const Key('btn_manager_restore_defaults')));
      await tester.pumpAndSettle();
      expect(find.text('恢复默认预设'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('恢复默认预设'), findsNothing);
      expect(find.text('管理快捷预设'), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('管理快捷预设'), findsNothing);

      // 4. Celebration dialog (closes via Esc and Back and clears completion state)
      await controller.setCustomDuration(
        const Duration(seconds: 2),
        customTitle: 'Esc测试训练',
      );
      await tester.pumpAndSettle();

      Future<void> completeShortWorkout() async {
        await tester.tap(find.byKey(const Key('btn_start_timer')));
        await tester.pump();
        fakeNow = fakeNow.add(const Duration(seconds: 2, milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
      }

      await completeShortWorkout();
      expect(find.text('运动打卡成功！'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('运动打卡成功！'), findsNothing);
      expect(controller.hasUnacknowledgedCompletion, isFalse);

      await tester.tap(find.byKey(const Key('btn_reset_timer')));
      await tester.pumpAndSettle();

      await completeShortWorkout();
      expect(find.text('运动打卡成功！'), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('运动打卡成功！'), findsNothing);
      expect(controller.hasUnacknowledgedCompletion, isFalse);

      // 5. Records dialogs: Edit note, Clear all confirm, and Reset running confirm
      await expectDismissesViaEscAndBack(() async {
        await tester.tap(find.byTooltip('编辑备注').first);
        await tester.pumpAndSettle();
      }, '备注 · Esc测试训练');

      await expectDismissesViaEscAndBack(() async {
        await tester.tap(find.text('清空'));
        await tester.pumpAndSettle();
      }, '清空全部记录');
      expect(controller.records, hasLength(2));

      await tester.tap(find.byKey(const Key('btn_restart_timer')));
      await tester.pump();
      await expectDismissesViaEscAndBack(() async {
        await tester.tap(find.byTooltip('再计一次').first);
        await tester.pumpAndSettle();
      }, '重置当前计时？');
      expect(controller.isRunning, isTrue);

      await tester.tap(find.byKey(const Key('btn_reset_timer')));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'active SnackBar dismisses on desktop Escape and Android back without popping app',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var fakeNow = DateTime(2026, 11, 29, 15, 30, 0);
      final controller = await buildController(clock: () => fakeNow);
      addTearDown(controller.dispose);

      await controller.setCustomDuration(
        const Duration(seconds: 2),
        customTitle: '提示条测试',
      );
      await controller.start();
      fakeNow = fakeNow.add(const Duration(seconds: 2, milliseconds: 100));
      await controller.tick();
      await controller.acknowledgeCompletion();

      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      // Trigger delete-record SnackBar and dismiss with Escape.
      await tester.tap(find.byTooltip('删除记录'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('已删除记录“提示条测试”'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      // Undo deletion via controller or trigger preset-saved SnackBar and dismiss with Android back.
      await tester.tap(find.byKey(const Key('btn_save_as_preset')));
      await tester.pumpAndSettle();
      final presetFields = find.descendant(
        of: find.byType(AlertDialog).last,
        matching: find.byType(TextField),
      );
      await tester.enterText(presetFields.first, '快捷测试');
      await tester.tap(find.text('保存预设'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);

      // Android Back intercepts and dismisses SnackBar instead of exiting app.
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('运动打卡'), findsOneWidget);

      // Once SnackBar is gone, Back passes through cleanly as normal app exit.
      expect(await tester.binding.handlePopRoute(), isFalse);

      // Even when a TextField holds focus, Escape dismisses an active SnackBar.
      await tester.tap(find.byKey(const Key('btn_start_timer')));
      await tester.pump();
      fakeNow = fakeNow.add(const Duration(seconds: 2, milliseconds: 100));
      await controller.tick();
      await tester.pumpAndSettle();
      await tester.tap(find.text('知道了'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_reset_timer')));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('再计一次').first);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);

      await tester.tap(find.widgetWithText(TextField, '搜索计时名称或备注...'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets(
    'about page showcases personal GitHub, copies links, handles fallback, and closes on Esc/back',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copiedText = args['text'] as String?;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final controller = await buildController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      // Open About page from Home AppBar.
      await tester.tap(find.byKey(const Key('btn_open_about')));
      await tester.pumpAndSettle();

      expect(find.text('关于'), findsOneWidget);
      expect(find.byKey(const Key('img_github_avatar')), findsOneWidget);
      expect(find.byKey(const Key('img_app_poster_logo')), findsOneWidget);
      expect(find.text('大鹏'), findsOneWidget);
      expect(find.text('@KongValley'), findsOneWidget);
      expect(find.text("console.log('Hello World!');"), findsOneWidget);
      expect(find.text('https://github.com/KongValley'), findsWidgets);
      expect(
        find.text('https://github.com/KongValley/timmer-flutter'),
        findsOneWidget,
      );
      expect(find.text('https://conboo.cn/'), findsNothing);

      // Copy GitHub URL -> shows SnackBar; first Esc dismisses SnackBar, second Esc pops AboutScreen.
      await tester.tap(find.byKey(const Key('btn_copy_github_profile')));
      await tester.pumpAndSettle();
      expect(copiedText, 'https://github.com/KongValley');
      expect(find.byType(SnackBar), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('@KongValley'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('@KongValley'), findsNothing);
      expect(find.text('运动打卡'), findsOneWidget);

      // Verify Android back closes active SnackBar first and then pops AboutScreen.
      await tester.tap(find.byKey(const Key('btn_open_about')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_copy_github_profile')));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('@KongValley'), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('@KongValley'), findsNothing);
      expect(find.text('运动打卡'), findsOneWidget);

      // Verify external URL launcher & fallback copy behavior directly.
      Uri? launchedUri;
      var shouldSucceed = true;
      final snackController = AppSnackBarController();
      addTearDown(snackController.dispose);

      await tester.pumpWidget(
        AppSnackBarScope(
          controller: snackController,
          child: MaterialApp(
            scaffoldMessengerKey: snackController.messengerKey,
            home: AboutScreen(
              onOpenUrl: (uri) async {
                launchedUri = uri;
                return shouldSucceed;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('btn_open_github_profile')));
      await tester.pumpAndSettle();
      expect(launchedUri.toString(), 'https://github.com/KongValley');
      expect(find.byType(SnackBar), findsNothing);

      shouldSucceed = false;
      copiedText = null;
      await tester.tap(find.byKey(const Key('btn_open_github_profile')));
      await tester.pumpAndSettle();
      expect(copiedText, 'https://github.com/KongValley');
      expect(find.byType(SnackBar), findsOneWidget);
    },
  );

  testWidgets(
    'shuttle loop timer alternates high-knees and squats, configures steps, and checks in',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var fakeNow = DateTime(2026, 11, 27, 18, 0, 0);
      final controller = await buildController(clock: () => fakeNow);
      addTearDown(controller.dispose);

      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      // Switch to shuttle loop mode -> shows 高抬腿 30秒 ⇄ 深蹲 30秒.
      await tester.tap(find.byKey(const Key('btn_mode_shuttle')));
      await tester.pumpAndSettle();

      expect(find.text('高抬腿'), findsOneWidget);
      expect(find.text('00:30'), findsOneWidget);
      expect(find.text('1. 高抬腿 30秒'), findsOneWidget);
      expect(find.text('2. 深蹲 30秒'), findsOneWidget);

      // Start shuttle timer and advance 30 seconds -> transitions to 深蹲 30s.
      await tester.tap(find.byKey(const Key('btn_start_timer')));
      await tester.pumpAndSettle();

      fakeNow = fakeNow.add(const Duration(seconds: 30));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.text('深蹲'), findsOneWidget);
      expect(find.text('00:30'), findsOneWidget);
      expect(find.text('第 1 轮 · 无限循环'), findsOneWidget);

      // Advance another 30 seconds -> loops back to 高抬腿 Round 2.
      fakeNow = fakeNow.add(const Duration(seconds: 30));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.text('高抬腿'), findsOneWidget);
      expect(find.text('第 2 轮 · 无限循环'), findsOneWidget);

      // Skip directly to next step, advance 10s, then complete check-in.
      await tester.tap(find.byKey(const Key('btn_next_shuttle_step')));
      await tester.pumpAndSettle();
      expect(find.text('深蹲'), findsOneWidget);

      fakeNow = fakeNow.add(const Duration(seconds: 10));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const Key('btn_finish_early')));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(controller.records, hasLength(1));
      expect(controller.records.first.isShuttle, isTrue);

      // Dismiss SnackBar and open ShuttleConfigDialog to save a shuttle preset.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('btn_custom_duration')));
      await tester.pumpAndSettle();

      expect(find.text('配置往返计时'), findsOneWidget);
      await tester.tap(find.byKey(const Key('btn_shuttle_loop_fixed')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('text_shuttle_loop_count')), findsOneWidget);

      await tester.tap(find.byKey(const Key('btn_shuttle_save_preset')));
      await tester.pumpAndSettle();

      expect(controller.presets.last.isShuttle, isTrue);
      expect(controller.presets.last.shuttleLoopCount, 4);

      // Verify Esc closes ShuttleConfigDialog cleanly when reopened.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_custom_duration')));
      await tester.pumpAndSettle();
      expect(find.text('配置往返计时'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('配置往返计时'), findsNothing);
    },
  );

  testWidgets(
    'android shows Xiaomi Super Island dialog with capability diagnostics and toggle',
    variant: TargetPlatformVariant.only(TargetPlatform.android),
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await TimerStorageService.create();
      final controller = TimerController(
        storage: storage,
        feedbackService: _SilentFeedbackService(),
        liveIslandService: _FakeWidgetLiveIslandService(),
        displayRefreshService: _FakeWidgetDisplayRefreshService(),
      );
      await controller.initialize();
      addTearDown(controller.dispose);

      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('btn_hyper_island')), findsOneWidget);
      await tester.tap(find.byKey(const Key('btn_hyper_island')));
      await tester.pumpAndSettle();

      expect(find.text('小米超级岛 / 实况通知'), findsOneWidget);
      expect(find.text('HyperOS OS3.0 · SDK 36'), findsOneWidget);
      expect(find.text('协议 v3 · 已启用特性'), findsOneWidget);
      expect(find.textContaining('最高 120Hz'), findsOneWidget);

      await tester.tap(find.byKey(const Key('switch_hyper_island_enabled')));
      await tester.pumpAndSettle();
      expect(controller.hyperIslandEnabled, isFalse);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('小米超级岛 / 实况通知'), findsNothing);

      // Open About screen on Android and verify in-app 120Hz+ refresh controls.
      await tester.tap(find.byKey(const Key('btn_open_about')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('card_display_refresh_settings')),
        findsOneWidget,
      );
      expect(find.text('面板最高 120Hz'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('btn_refresh_adaptive')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_refresh_adaptive')));
      await tester.pumpAndSettle();
      expect(controller.displayRefreshMode, DisplayRefreshMode.adaptive);
      await tester.ensureVisible(find.byKey(const Key('btn_refresh_highest')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_refresh_highest')));
      await tester.pumpAndSettle();
      expect(controller.displayRefreshMode, DisplayRefreshMode.highest);
    },
  );

  testWidgets(
    'countdown ticks update ring and finish button cleanly and about screen reports system Hz cap',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var fakeNow = DateTime(2026, 12, 5, 14, 0, 0);
      final controller = await buildController(
        clock: () => fakeNow,
        displayRefreshService: _FakeWidgetDisplayRefreshService(
          simulateSystemCap: true,
        ),
      );
      addTearDown(controller.dispose);

      await controller.setCustomDuration(const Duration(seconds: 10));
      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('btn_start_timer')));
      await tester.pump();
      expect(find.text('00:10'), findsOneWidget);

      // Sub-second tick advances progress without breaking layout or finish state.
      fakeNow = fakeNow.add(const Duration(milliseconds: 250));
      await controller.tick();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('00:10'), findsOneWidget);

      // Crossing 1s updates digits cleanly and enables finish-early button.
      fakeNow = fakeNow.add(const Duration(milliseconds: 850));
      await controller.tick();
      await tester.pumpAndSettle();
      expect(find.text('00:09'), findsOneWidget);
      final finishButton = tester.widget<ButtonStyleButton>(
        find.byKey(const Key('btn_finish_early')),
      );
      expect(finishButton.onPressed, isNotNull);

      await tester.ensureVisible(find.byKey(const Key('btn_reset_timer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_reset_timer')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('btn_open_about')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('当前申请：120Hz · 屏幕实际：60Hz'),
        findsOneWidget,
      );
      expect(find.textContaining('游戏加速/云控锁帧'), findsOneWidget);
    },
  );

  testWidgets(
    'mobile pages switch smoothly via left/right swipe, keep state, and jump cleanly from NavigationBar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await buildController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      final pagerFinder = find.byKey(const ValueKey('mobile_tab_page_view'));
      expect(pagerFinder, findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(
        find.byKey(const Key('btn_start_timer')).hitTestable(),
        findsOneWidget,
      );

      // Swipe left: 运动 (0) -> 打卡 (1).
      await tester.fling(pagerFinder, const Offset(-260, 0), 1000);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(find.text('近 28 天打卡日历').hitTestable(), findsOneWidget);

      // Swipe left: 打卡 (1) -> 记录 (2).
      await tester.fling(pagerFinder, const Offset(-260, 0), 1000);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
      final searchFieldFinder = find.widgetWithText(
        TextField,
        '搜索计时名称或备注...',
      );
      expect(searchFieldFinder.hitTestable(), findsOneWidget);

      // Mutate state in RecordsPane so KeepAlivePage preservation is verified.
      await tester.enterText(searchFieldFinder, '深蹲');
      await tester.pumpAndSettle();

      // Swipe right: 记录 (2) -> 打卡 (1) -> 运动 (0).
      await tester.fling(pagerFinder, const Offset(260, 0), 1000);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );

      await tester.fling(pagerFinder, const Offset(260, 0), 1000);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(
        find.byKey(const Key('btn_start_timer')).hitTestable(),
        findsOneWidget,
      );
      expect(searchFieldFinder.hitTestable(), findsNothing);

      // Tap NavigationBar 记录 (2) from 运动 (0): should not flash index 1 mid-flight.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('记录'),
        ),
      );
      final observedIndices = <int>{};
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        observedIndices.add(
          tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        );
      }
      await tester.pumpAndSettle();

      expect(observedIndices, equals({2}));
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '深蹲',
      );
    },
  );

  testWidgets(
    'bottom navigation bar animates sliding pill, velocity stretch, icon bounce, and tracks page drags',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = await buildController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      final pillFinder = find.byKey(const Key('sliding_nav_pill'));
      final accentFinder = find.byKey(const Key('sliding_nav_bar_accent'));
      expect(pillFinder, findsOneWidget);
      expect(accentFinder, findsOneWidget);

      final initialPill = tester.getRect(pillFinder);
      final initialAccent = tester.getRect(accentFinder);
      expect(initialPill.center.dx, closeTo(65.0, 2.0));
      expect(initialPill.width, closeTo(64.0, 0.5));
      expect(initialAccent.center.dx, closeTo(65.0, 2.0));

      // Tap tab 2 (记录) from tab 0 (运动) and sample mid-flight transition.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('记录'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));

      final midPill = tester.getRect(pillFinder);
      final midAccent = tester.getRect(accentFinder);
      expect(midPill.center.dx, greaterThan(initialPill.center.dx + 30.0));
      expect(midPill.center.dx, lessThan(325.0 - 20.0));
      expect(midPill.width, greaterThan(64.5));
      expect(midAccent.center.dx, greaterThan(initialAccent.center.dx + 30.0));

      await tester.pumpAndSettle();
      final endPill = tester.getRect(pillFinder);
      final endAccent = tester.getRect(accentFinder);
      expect(endPill.center.dx, closeTo(325.0, 2.0));
      expect(endPill.width, closeTo(64.0, 0.5));
      expect(endAccent.center.dx, closeTo(325.0, 2.0));

      // Drag page right partially from 记录 (2) toward 打卡 (1) and confirm pill follows finger.
      final gesture = await tester.startGesture(const Offset(80, 620));
      await gesture.moveBy(const Offset(24, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(160, 0));
      await tester.pump();
      final draggedPill = tester.getRect(pillFinder);
      expect(draggedPill.center.dx, lessThan(endPill.center.dx - 20.0));
      expect(draggedPill.center.dx, greaterThan(130.0));

      // Release drag so it finishes settling cleanly.
      await gesture.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'short duration CountdownRing sweeps monotonically and updates on pause extension',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var fakeNow = DateTime(2026, 12, 5, 15, 0, 0);
      final controller = await buildController(clock: () => fakeNow);
      addTearDown(controller.dispose);

      await controller.setCustomDuration(const Duration(seconds: 3));
      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('btn_start_timer')));
      await tester.pump();

      final paintFinder = find
          .descendant(
            of: find.byType(CountdownRing),
            matching: find.byType(CustomPaint),
          )
          .first;
      final renderedListenable =
          (tester.widget<CustomPaint>(paintFinder).painter as dynamic)
              .progressListenable;

      var previous = renderedListenable.value as double;
      expect(previous, closeTo(1.0, 1e-6));

      for (var i = 0; i < 15; i++) {
        fakeNow = fakeNow.add(const Duration(milliseconds: 100));
        await controller.tick();
        await tester.pump(const Duration(milliseconds: 100));
        final current = renderedListenable.value as double;
        expect(current, lessThanOrEqualTo(previous + 1e-6));
        expect(current, greaterThanOrEqualTo(0.0));
        previous = current;
      }

      // Pause and add 1 minute: paused progress should visibly update on the ring.
      await tester.tap(find.byKey(const Key('btn_pause_timer')));
      await tester.pumpAndSettle();
      final pausedProgress = renderedListenable.value as double;

      await tester.ensureVisible(find.text('1 分钟'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 分钟'));
      await tester.pumpAndSettle();
      expect((renderedListenable.value as double), greaterThan(pausedProgress + 0.3));

      await tester.ensureVisible(find.byKey(const Key('btn_reset_timer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_reset_timer')));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'programmatic tab jumps, KeepAlivePage scroll preservation, and interrupted nav animation stay in sync',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var fakeNow = DateTime(2026, 12, 5, 15, 30, 0);
      final controller = await buildController(clock: () => fakeNow);
      addTearDown(controller.dispose);

      // Seed one completed record cleanly before pumping UI.
      await controller.setCustomDuration(
        const Duration(seconds: 10),
        customTitle: '热身冲刺',
      );
      await controller.start();
      fakeNow = fakeNow.add(const Duration(seconds: 10));
      await controller.tick();
      controller.acknowledgeCompletion();

      await tester.pumpWidget(TimmerApp(controller: controller));
      await tester.pumpAndSettle();

      // Scroll TimerPane down vertically and confirm offset is preserved across swipes.
      final timerScrollFinder = find.descendant(
        of: find.byType(TimerPane),
        matching: find.byWidgetPredicate(
          (w) => w is SingleChildScrollView && w.scrollDirection == Axis.vertical,
        ),
      );
      await tester.drag(timerScrollFinder, const Offset(0, -140));
      await tester.pumpAndSettle();
      final initialScrollOffset =
          tester.state<ScrollableState>(find.descendant(
            of: timerScrollFinder,
            matching: find.byType(Scrollable),
          )).position.pixels;
      expect(initialScrollOffset, greaterThan(40.0));

      // Scroll back up so daily_checkin_banner is visible, verify KeepAlive across swipes.
      await tester.drag(timerScrollFinder, const Offset(0, -40));
      await tester.pumpAndSettle();
      final savedScrollOffset =
          tester.state<ScrollableState>(find.descendant(
            of: timerScrollFinder,
            matching: find.byType(Scrollable),
          )).position.pixels;
      final pagerFinder = find.byKey(const ValueKey('mobile_tab_page_view'));
      await tester.fling(pagerFinder, const Offset(-260, 0), 1000);
      await tester.pumpAndSettle();
      await tester.fling(pagerFinder, const Offset(260, 0), 1000);
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(find.descendant(
          of: timerScrollFinder,
          matching: find.byType(Scrollable),
        )).position.pixels,
        closeTo(savedScrollOffset, 1.0),
      );

      // Jump back to top, then test daily_checkin_banner -> 打卡 (1).
      await tester.ensureVisible(find.byKey(const Key('daily_checkin_banner')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('daily_checkin_banner')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );

      // Start timer cleanly via AppBar mini running pill after jumping via Records replay.
      await tester.fling(pagerFinder, const Offset(-260, 0), 1000);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
      await tester.tap(find.byTooltip('再计一次').first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );

      // Start timer, swipe to tab 1, then tap AppBar mini running pill -> returns to tab 0.
      await tester.ensureVisible(find.byKey(const Key('btn_start_timer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_start_timer')));
      await tester.pump();
      await tester.fling(pagerFinder, const Offset(-260, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('btn_mini_running_pill')), findsOneWidget);
      await tester.tap(find.byKey(const Key('btn_mini_running_pill')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      await tester.ensureVisible(find.byKey(const Key('btn_reset_timer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('btn_reset_timer')));
      await tester.pumpAndSettle();

      // Interrupt programmatic 0 -> 2 jump mid-flight (~page 1.1) and settle onto tab 1.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('记录'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      final dragBack = await tester.startGesture(const Offset(80, 620));
      await dragBack.moveBy(const Offset(24, 0));
      await tester.pump();
      await dragBack.moveBy(const Offset(60, 0));
      await tester.pump();
      await dragBack.up();
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
    },
  );
}
