import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timmer_flutter/controllers/timer_controller.dart';
import 'package:timmer_flutter/main.dart';
import 'package:timmer_flutter/services/timer_feedback_service.dart';
import 'package:timmer_flutter/services/timer_storage_service.dart';

class _SilentFeedbackService implements TimerFeedbackService {
  @override
  Future<void> playCompletionAlert() async {}

  @override
  Future<void> stopCompletionAlert() async {}

  @override
  Future<void> triggerTapFeedback() async {}
}

void main() {
  Future<TimerController> buildController({DateTime Function()? clock}) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await TimerStorageService.create();
    final controller = TimerController(
      storage: storage,
      feedbackService: _SilentFeedbackService(),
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

    expect(find.text('运动打卡计时'), findsOneWidget);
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
}
