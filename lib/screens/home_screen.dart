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
  final GlobalKey _navPillAnchorKey = GlobalKey();
  int _mobileTabIndex = 0;
  int _desktopRightTabIndex = 0;
  late final PageController _mobilePageController;
  bool? _lastIsWide;
  int _mobileAnimationToken = 0;
  bool _isAnimatingMobileTab = false;
  bool _completionDialogOpen = false;
  String? _lastShownRecordId;
  bool _avatarPrecached = false;

  @override
  void initState() {
    super.initState();
    _mobilePageController = PageController(initialPage: _mobileTabIndex);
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
    _mobilePageController.dispose();
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _syncMobilePagerOnLayoutTransition(bool isWide) {
    final wasWide = _lastIsWide;
    _lastIsWide = isWide;
    if (wasWide == true && !isWide && _mobileTabIndex != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_mobilePageController.hasClients) return;
        final currentPage = _mobilePageController.page?.round();
        if (currentPage != _mobileTabIndex) {
          _mobilePageController.jumpToPage(_mobileTabIndex);
        }
      });
    }
  }

  Future<void> _selectMobileTab(int index) async {
    final targetIndex = index.clamp(0, 2);
    if (_mobileTabIndex != targetIndex) {
      HapticFeedback.selectionClick();
      setState(() => _mobileTabIndex = targetIndex);
    }
    if (!_mobilePageController.hasClients) return;

    final currentPage = _mobilePageController.page?.round();
    if (currentPage == targetIndex && !_isAnimatingMobileTab) {
      return;
    }

    final token = ++_mobileAnimationToken;
    _isAnimatingMobileTab = true;
    try {
      await _mobilePageController.animateToPage(
        targetIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } finally {
      if (mounted && token == _mobileAnimationToken) {
        _isAnimatingMobileTab = false;
      }
    }
  }

  void _onMobilePageChanged(int index) {
    if (_isAnimatingMobileTab || _mobileTabIndex == index) return;
    setState(() => _mobileTabIndex = index);
  }

  bool _handleMobileScrollEnd(ScrollEndNotification notification) {
    if (notification.depth != 0 || !_mobilePageController.hasClients) {
      return false;
    }
    if (!_isAnimatingMobileTab) {
      final settledPage = _mobilePageController.page?.round();
      if (settledPage != null && settledPage != _mobileTabIndex) {
        setState(() => _mobileTabIndex = settledPage);
      }
    }
    return false;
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

    final controller = widget.controller;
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
            _syncMobilePagerOnLayoutTransition(isWide);
            final navBarHeight =
                Theme.of(context).navigationBarTheme.height ?? 80.0;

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
                    SelectedListenableBuilder<
                      ({bool visible, int displaySeconds, bool isPaused})
                    >(
                      listenable: controller,
                      selector: () => (
                        visible:
                            !isWide &&
                            _mobileTabIndex != 0 &&
                            (controller.isRunning || controller.isPaused),
                        displaySeconds: controller.displaySeconds,
                        isPaused: controller.isPaused,
                      ),
                      builder: (context, pill, _) {
                        return AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: pill.visible
                              ? Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: _MiniRunningPill(
                                    displaySeconds: pill.displaySeconds,
                                    isPaused: pill.isPaused,
                                    onTap: () => _selectMobileTab(0),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        );
                      },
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
                                    child: SelectedListenableBuilder<int>(
                                      listenable: controller,
                                      selector: () => controller.structureVersion,
                                      builder: (context, _, _) {
                                        final summary =
                                            controller.computeWorkoutSummary();
                                        return SegmentedButton<int>(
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
                                        );
                                      },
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
                      : NotificationListener<ScrollEndNotification>(
                          onNotification: _handleMobileScrollEnd,
                          child: Builder(
                            builder: (context) {
                              final pages = <Widget>[
                                TimerPane(
                                  controller: controller,
                                  onOpenMotivation: () => _selectMobileTab(1),
                                ),
                                MotivationPane(controller: controller),
                                RecordsPane(
                                  controller: controller,
                                  onRecordApplied: () => _selectMobileTab(0),
                                ),
                              ];
                              return PageView(
                                key: const ValueKey('mobile_tab_page_view'),
                                controller: _mobilePageController,
                                onPageChanged: _onMobilePageChanged,
                                children: [
                                  for (var i = 0; i < pages.length; i++)
                                    KeepAlivePage(
                                      child: ParallaxScalePage(
                                        pageController: _mobilePageController,
                                        index: i,
                                        fallbackIndex: _mobileTabIndex,
                                        child: pages[i],
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                ),
                bottomNavigationBar: isWide
                    ? null
                    : SelectedListenableBuilder<int>(
                        listenable: controller,
                        selector: () => controller.structureVersion,
                        builder: (context, _, _) {
                          final summary = controller.computeWorkoutSummary();
                          final navSpecs = [
                            (
                              label: '运动',
                              icon: Icons.fitness_center_outlined,
                              selectedIcon: Icons.fitness_center_rounded,
                              showBadge: false,
                              badgeLabel: null as String?,
                              anchorKey: _navPillAnchorKey,
                            ),
                            (
                              label: '打卡',
                              icon: Icons.local_fire_department_outlined,
                              selectedIcon: Icons.local_fire_department_rounded,
                              showBadge: summary.currentStreak > 0,
                              badgeLabel: '${summary.currentStreak}天',
                              anchorKey: null as GlobalKey?,
                            ),
                            (
                              label: '记录',
                              icon: Icons.history_outlined,
                              selectedIcon: Icons.history_rounded,
                              showBadge: controller.records.isNotEmpty,
                              badgeLabel: '${controller.records.length}',
                              anchorKey: null as GlobalKey?,
                            ),
                          ];
                          return SlidingNavPillBar(
                            pageController: _mobilePageController,
                            selectedIndex: _mobileTabIndex,
                            destinationCount: navSpecs.length,
                            pillAnchorKey: _navPillAnchorKey,
                            height: navBarHeight,
                            child: NavigationBar(
                              height: navBarHeight,
                              backgroundColor: Colors.transparent,
                              surfaceTintColor: Colors.transparent,
                              elevation: 0,
                              indicatorColor: Colors.transparent,
                              maintainBottomViewPadding: false,
                              animationDuration: const Duration(
                                milliseconds: 300,
                              ),
                              selectedIndex: _mobileTabIndex,
                              onDestinationSelected: _selectMobileTab,
                              destinations: [
                                for (var i = 0; i < navSpecs.length; i++)
                                  NavigationDestination(
                                    icon: AnimatedNavBarIcon(
                                      key: navSpecs[i].anchorKey,
                                      selected: _mobileTabIndex == i,
                                      icon: navSpecs[i].icon,
                                      selectedIcon: navSpecs[i].selectedIcon,
                                      showBadge: navSpecs[i].showBadge,
                                      badgeLabel: navSpecs[i].badgeLabel,
                                    ),
                                    label: navSpecs[i].label,
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              );
            },
          ),
        ),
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
      key: const Key('btn_mini_running_pill'),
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
