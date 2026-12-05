import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/timer_controller.dart';
import '../models/workout_stats.dart';
import '../utils/app_snack_bar.dart';
import '../utils/duration_formatter.dart';
import '../widgets/hyper_island_dialog.dart';
import '../widgets/motion_widgets.dart';
import '../widgets/motivation_pane.dart';
import '../widgets/records_pane.dart';
import '../widgets/timer_pane.dart';
import '../widgets/workout_celebration_dialog.dart';
import 'about_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
  });

  final TimerController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _mobileTabIndex = 0;
  int _desktopRightTabIndex = 0;
  bool _completionDialogOpen = false;
  String? _lastShownRecordId;
  bool _avatarPrecached = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkCompletionDialog();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_avatarPrecached) {
      _avatarPrecached = true;
      precacheImage(const AssetImage(AboutScreen.githubAvatarAsset), context);
    }
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    _checkCompletionDialog();
    _checkRestFinishedNotice();
  }

  void _checkRestFinishedNotice() {
    final restTitle = widget.controller.restFinishedWorkoutTitle;
    if (restTitle == null) return;
    widget.controller.clearRestFinishedNotice();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppSnackBar.show(
        context,
        SnackBar(
          content: Text('组间休息结束，已恢复“$restTitle”，随时开始下一组！'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: '开始下一组',
            onPressed: widget.controller.start,
          ),
        ),
      );
    });
  }

  void _checkCompletionDialog() {
    final controller = widget.controller;
    final record = controller.lastCompletedRecord;
    if (!controller.hasUnacknowledgedCompletion ||
        record == null ||
        _completionDialogOpen ||
        _lastShownRecordId == record.id) {
      return;
    }

    _lastShownRecordId = record.id;
    _completionDialogOpen = true;

    final reward =
        controller.lastReward ??
        WorkoutReward(
          record: record,
          earnedXp: WorkoutCalculator.xpForRecord(record),
          newlyUnlockedBadges: const [],
          goalJustReached: false,
          currentStreak: controller.computeWorkoutSummary().currentStreak,
          encouragement: '漂亮完成“${record.title}”！继续保持热爱与坚持。',
        );

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => WorkoutCelebrationDialog(
        reward: reward,
        onAcknowledge: () {
          Navigator.of(dialogContext).pop();
          controller.acknowledgeCompletion();
        },
        onRestart: () {
          Navigator.of(dialogContext).pop();
          controller.restartFromCompletion();
        },
        onQuickRest: () {
          Navigator.of(dialogContext).pop();
          controller.startQuickRest();
          if (mounted) {
            setState(() => _mobileTabIndex = 0);
          }
        },
      ),
    ).whenComplete(() {
      _completionDialogOpen = false;
      if (mounted && widget.controller.hasUnacknowledgedCompletion) {
        widget.controller.acknowledgeCompletion();
      }
    });
  }

  bool _isTypingInTextField() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    return focusContext.widget is EditableText ||
        focusContext.findAncestorStateOfType<EditableTextState>() != null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_isTypingInTextField()) return KeyEventResult.ignored;
    if (ModalRoute.of(context)?.isCurrent != true) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      final snackBarController = AppSnackBarScope.read(context);
      if (snackBarController?.hasActive ?? false) {
        Tooltip.dismissAllToolTips();
        snackBarController!.dismissCurrent();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.space) {
      widget.controller.toggleStartPause();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyR) {
      widget.controller.reset();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  IconData _themeIcon(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => Icons.brightness_auto_rounded,
      ThemeMode.light => Icons.light_mode_rounded,
      ThemeMode.dark => Icons.dark_mode_rounded,
    };
  }

  String _themeTooltip(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => '主题：跟随系统（点击切换）',
      ThemeMode.light => '主题：浅色模式（点击切换）',
      ThemeMode.dark => '主题：深色模式（点击切换）',
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDesktopPlatform =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux);

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final summary = controller.computeWorkoutSummary();
        final snackBarController = AppSnackBarScope.maybeOf(context);
        final hasActiveSnackBar = snackBarController?.hasActive ?? false;

        return PopScope(
          canPop: !hasActiveSnackBar,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              snackBarController?.dismissCurrent();
            }
          },
          child: FocusScope(
            autofocus: true,
            onKeyEvent: _handleKeyEvent,
            child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;

              return Scaffold(
                appBar: AppBar(
                  title: Row(
                    children: [
                      Icon(
                        Icons.directions_run_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Text(
                          '运动打卡',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: (!isWide &&
                                _mobileTabIndex != 0 &&
                                (controller.isRunning || controller.isPaused))
                            ? Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: _MiniRunningPill(
                                  displaySeconds: controller.displaySeconds,
                                  isPaused: controller.isPaused,
                                  onTap: () =>
                                      setState(() => _mobileTabIndex = 0),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  actions: [
                    if (isDesktopPlatform)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Tooltip(
                          message: '快捷键：空格 开始/暂停 · R 重置',
                          child: Icon(Icons.keyboard_alt_outlined, size: 20),
                        ),
                      ),
                    if (!kIsWeb &&
                        defaultTargetPlatform == TargetPlatform.android)
                      IconButton(
                        key: const Key('btn_hyper_island'),
                        visualDensity: VisualDensity.compact,
                        tooltip: controller.hyperIslandEnabled
                            ? '小米超级岛 / 实况通知：已开启'
                            : '小米超级岛 / 实况通知：已关闭',
                        onPressed: () =>
                            HyperIslandStatusDialog.show(context, controller),
                        icon: Icon(
                          controller.hyperIslandEnabled
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_paused_outlined,
                          color: controller.hyperIslandEnabled
                              ? Theme.of(context).colorScheme.primary
                              : null,
                        ),
                      ),
                    IconButton(
                      key: const Key('btn_toggle_sound'),
                      visualDensity: VisualDensity.compact,
                      tooltip: controller.soundEnabled ? '提示音：开启' : '提示音：静音',
                      onPressed: () =>
                          controller.setSoundEnabled(!controller.soundEnabled),
                      icon: Icon(
                        controller.soundEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                      ),
                    ),
                    IconButton(
                      key: const Key('btn_toggle_theme'),
                      visualDensity: VisualDensity.compact,
                      tooltip: _themeTooltip(controller.themeMode),
                      onPressed: controller.cycleThemeMode,
                      icon: Icon(_themeIcon(controller.themeMode)),
                    ),
                    IconButton(
                      key: const Key('btn_open_about'),
                      visualDensity: VisualDensity.compact,
                      tooltip: '关于',
                      onPressed: () {
                        AppSnackBar.dismissCurrent(context);
                        Navigator.of(context).push(
                          buildSmoothPageRoute<void>(
                            builder: (_) => AboutScreen(
                              controller: widget.controller,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.info_outline_rounded),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
                body: Actions(
                  actions: <Type, Action<Intent>>{
                    DismissIntent: _DismissSnackBarAction(snackBarController),
                  },
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 5,
                              child: TimerPane(
                                controller: controller,
                                onOpenMotivation: () =>
                                    setState(() => _desktopRightTabIndex = 1),
                              ),
                            ),
                            VerticalDivider(
                              width: 1,
                              thickness: 1,
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant.withValues(alpha: 0.4),
                            ),
                            Expanded(
                              flex: 6,
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      12,
                                      20,
                                      4,
                                    ),
                                    child: SegmentedButton<int>(
                                      selected: {_desktopRightTabIndex},
                                      onSelectionChanged: (values) {
                                        setState(
                                          () => _desktopRightTabIndex =
                                              values.first,
                                        );
                                      },
                                      segments: [
                                        ButtonSegment<int>(
                                          value: 0,
                                          icon: const Icon(
                                            Icons.history_rounded,
                                          ),
                                          label: Text(
                                            '运动记录 (${controller.records.length})',
                                          ),
                                        ),
                                        ButtonSegment<int>(
                                          value: 1,
                                          icon: const Icon(
                                            Icons.local_fire_department_rounded,
                                          ),
                                          label: Text(
                                            '打卡成就 (${summary.unlockedBadgeCount}/${summary.badges.length})',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: AnimatedIndexedStack(
                                      index: _desktopRightTabIndex,
                                      children: [
                                        RecordsPane(controller: controller),
                                        MotivationPane(controller: controller),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : AnimatedIndexedStack(
                          index: _mobileTabIndex,
                          children: [
                            TimerPane(
                              controller: controller,
                              onOpenMotivation: () =>
                                  setState(() => _mobileTabIndex = 1),
                            ),
                            MotivationPane(controller: controller),
                            RecordsPane(
                              controller: controller,
                              onRecordApplied: () =>
                                  setState(() => _mobileTabIndex = 0),
                            ),
                          ],
                        ),
                ),
                bottomNavigationBar: isWide
                    ? null
                    : NavigationBar(
                        selectedIndex: _mobileTabIndex,
                        onDestinationSelected: (index) =>
                            setState(() => _mobileTabIndex = index),
                        destinations: [
                          const NavigationDestination(
                            icon: Icon(Icons.fitness_center_outlined),
                            selectedIcon: Icon(Icons.fitness_center_rounded),
                            label: '运动',
                          ),
                          NavigationDestination(
                            icon: Badge(
                              isLabelVisible: summary.currentStreak > 0,
                              label: Text('${summary.currentStreak}天'),
                              child: const Icon(
                                Icons.local_fire_department_outlined,
                              ),
                            ),
                            selectedIcon: Badge(
                              isLabelVisible: summary.currentStreak > 0,
                              label: Text('${summary.currentStreak}天'),
                              child: const Icon(
                                Icons.local_fire_department_rounded,
                              ),
                            ),
                            label: '打卡',
                          ),
                          NavigationDestination(
                            icon: Badge(
                              isLabelVisible: controller.records.isNotEmpty,
                              label: Text('${controller.records.length}'),
                              child: const Icon(Icons.history_outlined),
                            ),
                            selectedIcon: Badge(
                              isLabelVisible: controller.records.isNotEmpty,
                              label: Text('${controller.records.length}'),
                              child: const Icon(Icons.history_rounded),
                            ),
                            label: '记录',
                          ),
                        ],
                      ),
              );
            },
          ),
        ),
      );
      },
    );
  }
}

class _DismissSnackBarAction extends DismissAction {
  _DismissSnackBarAction(this.snackBarController);

  final AppSnackBarController? snackBarController;

  @override
  bool isEnabled(DismissIntent intent) {
    return snackBarController?.hasActive ?? false;
  }

  @override
  Object? invoke(DismissIntent intent) {
    Tooltip.dismissAllToolTips();
    snackBarController?.dismissCurrent();
    return null;
  }
}

class _MiniRunningPill extends StatelessWidget {
  const _MiniRunningPill({
    required this.displaySeconds,
    required this.isPaused,
    required this.onTap,
  });

  final int displaySeconds;
  final bool isPaused;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isPaused ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 14,
              color: colorScheme.onPrimaryContainer,
            ),
            const SizedBox(width: 4),
            Text(
              DurationFormatter.formatCountdown(displaySeconds),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: colorScheme.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
