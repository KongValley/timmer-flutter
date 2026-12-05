import 'package:flutter/material.dart';

import '../controllers/timer_controller.dart';
import '../models/workout_stats.dart';
import '../utils/duration_formatter.dart';
import 'motion_widgets.dart';

class MotivationPane extends StatefulWidget {
  const MotivationPane({
    super.key,
    required this.controller,
  });

  final TimerController controller;

  @override
  State<MotivationPane> createState() => _MotivationPaneState();
}

class _MotivationPaneState extends State<MotivationPane> {
  int _quoteOffset = 0;

  static const List<int> _goalOptions = [10, 15, 20, 30, 45, 60];

  @override
  Widget build(BuildContext context) {
    return SelectedListenableBuilder<int>(
      listenable: widget.controller,
      selector: () => widget.controller.structureVersion,
      builder: (context, _, _) => _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final summary = widget.controller.computeWorkoutSummary();
    final level = summary.levelInfo;

    final heatmapRestBg = isDark
        ? const Color(0xFF1D293D)
        : const Color(0xFFEEF2F8);
    final heatmapRestText = colorScheme.onSurfaceVariant;
    final heatmapActiveBg = isDark
        ? const Color(0xFF1D4ED8)
        : const Color(0xFF93C5FD);
    final heatmapActiveText = isDark
        ? const Color(0xFFE0ECFF)
        : const Color(0xFF0E347E);
    final heatmapGoalBg = isDark
        ? colorScheme.secondary
        : colorScheme.primary;
    final heatmapGoalText = isDark
        ? colorScheme.onSecondary
        : colorScheme.onPrimary;

    final quotes = WorkoutCalculator.dailyQuotes;
    final quoteIndex =
        (DateTime.now().day + _quoteOffset) % quotes.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Level & Motivational Quote Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              colorScheme.primary,
                              colorScheme.secondary,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Lv.${level.level} · ${level.title}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${level.totalXp} XP',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AnimatedProgressBar(
                    value: level.progress,
                    minHeight: 8,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    level.nextLevelMinXp != null
                        ? '距离下一段位还差 ${level.xpToNextLevel} XP'
                        : '已达最高段位，继续保持传奇节奏！',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Divider(height: 22),
                  Row(
                    children: [
                      Icon(
                        Icons.format_quote_rounded,
                        size: 20,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, anim) {
                            return FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.14),
                                  end: Offset.zero,
                                ).animate(anim),
                                child: child,
                              ),
                            );
                          },
                          child: Align(
                            key: ValueKey(quoteIndex),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              quotes[quoteIndex],
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '换一句鼓励语',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setState(() => _quoteOffset++);
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Streak & Daily Goal Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '每日打卡目标',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: summary.todayGoalMet
                              ? colorScheme.secondary.withValues(alpha: 0.15)
                              : colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          summary.todayGoalMet ? '今日已达标 ✓' : '进行中',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: summary.todayGoalMet
                                ? colorScheme.secondary
                                : colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '今日已练 ${DurationFormatter.formatHumanDuration(summary.todaySeconds)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '目标 ${summary.dailyGoalMinutes} 分钟',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AnimatedProgressBar(
                    value: summary.todayGoalProgress,
                    minHeight: 10,
                    color: summary.todayGoalMet
                        ? colorScheme.secondary
                        : colorScheme.primary,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _StreakStatItem(
                          icon: Icons.local_fire_department_rounded,
                          color: colorScheme.primary,
                          value: '${summary.currentStreak} 天',
                          label: '当前连胜',
                        ),
                      ),
                      Expanded(
                        child: _StreakStatItem(
                          icon: Icons.workspace_premium_rounded,
                          color: colorScheme.secondary,
                          value: '${summary.longestStreak} 天',
                          label: '历史最长',
                        ),
                      ),
                      Expanded(
                        child: _StreakStatItem(
                          icon: Icons.calendar_month_rounded,
                          color: isDark
                              ? const Color(0xFF7DD3FC)
                              : const Color(0xFF0EA5E9),
                          value: '${summary.totalCheckedDays} 天',
                          label: '累计打卡',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '调整每日目标（今日已完成 ${DurationFormatter.formatHumanDuration(summary.todaySeconds)}）',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _goalOptions.map((minutes) {
                      return ChoiceChip(
                        key: Key('chip_goal_$minutes'),
                        label: Text('$minutes分钟'),
                        selected: summary.dailyGoalMinutes == minutes,
                        onSelected: (_) =>
                            widget.controller.setDailyGoalMinutes(minutes),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 28-day Heatmap
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '近 28 天打卡日历',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _HeatmapLegendDot(
                            color: heatmapRestBg,
                            label: '休息',
                          ),
                          _HeatmapLegendDot(
                            color: heatmapActiveBg,
                            label: '已练',
                          ),
                          _HeatmapLegendDot(
                            color: heatmapGoalBg,
                            label: '达标',
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  RepaintBoundary(
                    child: _HeatmapCalendarGrid(
                      days: summary.recent28Days,
                      theme: theme,
                      colorScheme: colorScheme,
                      isDark: isDark,
                      heatmapRestBg: heatmapRestBg,
                      heatmapRestText: heatmapRestText,
                      heatmapActiveBg: heatmapActiveBg,
                      heatmapActiveText: heatmapActiveText,
                      heatmapGoalBg: heatmapGoalBg,
                      heatmapGoalText: heatmapGoalText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Badges Wall
          Row(
            children: [
              Text(
                '运动成就徽章',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${summary.unlockedBadgeCount}/${summary.badges.length}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 500 ? 2 : 1;
              final spacing = 10.0;
              final itemWidth = columns == 1
                  ? constraints.maxWidth
                  : (constraints.maxWidth - spacing) / 2;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: summary.badges.map((badge) {
                  return SizedBox(
                    width: itemWidth,
                    child: _BadgeCard(badge: badge),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HeatmapCalendarGrid extends StatelessWidget {
  const _HeatmapCalendarGrid({
    required this.days,
    required this.theme,
    required this.colorScheme,
    required this.isDark,
    required this.heatmapRestBg,
    required this.heatmapRestText,
    required this.heatmapActiveBg,
    required this.heatmapActiveText,
    required this.heatmapGoalBg,
    required this.heatmapGoalText,
  });

  final List<DailyCheckinDay> days;
  final ThemeData theme;
  final ColorScheme colorScheme;
  final bool isDark;
  final Color heatmapRestBg;
  final Color heatmapRestText;
  final Color heatmapActiveBg;
  final Color heatmapActiveText;
  final Color heatmapGoalBg;
  final Color heatmapGoalText;

  @override
  Widget build(BuildContext context) {
    const columns = 7;
    final rowCount = (days.length / columns).ceil();

    return Column(
      children: List<Widget>.generate(rowCount, (row) {
        return Padding(
          padding: EdgeInsets.only(bottom: row < rowCount - 1 ? 6 : 0),
          child: Row(
            children: List<Widget>.generate(columns, (col) {
              final index = row * columns + col;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: col < columns - 1 ? 6 : 0),
                  child: index < days.length
                      ? _buildTile(index)
                      : const SizedBox.shrink(),
                ),
              );
            }),
          ),
        );
      }),
    );
  }

  Widget _buildTile(int index) {
    final day = days[index];
    final isToday = index == days.length - 1;
    final Color tileColor;
    final Color textColor;

    if (day.goalMet) {
      tileColor = heatmapGoalBg;
      textColor = heatmapGoalText;
    } else if (day.hasWorkout) {
      tileColor = heatmapActiveBg;
      textColor = heatmapActiveText;
    } else {
      tileColor = heatmapRestBg;
      textColor = heatmapRestText;
    }

    final tip = day.hasWorkout
        ? '${day.date.month}月${day.date.day}日 · ${DurationFormatter.formatHumanDuration(day.totalSeconds)}（${day.sessionCount} 次）'
        : '${day.date.month}月${day.date.day}日 · 暂无打卡';

    final todayBorderColor = day.goalMet
        ? (isDark
              ? colorScheme.onSecondary.withValues(alpha: 0.5)
              : colorScheme.primaryContainer)
        : colorScheme.primary.withValues(alpha: 0.75);
    final effectiveTextColor = isToday && !day.hasWorkout
        ? colorScheme.primary
        : textColor;

    return Tooltip(
      message: tip,
      child: AspectRatio(
        aspectRatio: 1.25,
        child: Container(
          decoration: BoxDecoration(
            color: tileColor,
            borderRadius: BorderRadius.circular(8),
            border: isToday
                ? Border.all(
                    color: todayBorderColor,
                    width: 1.5,
                  )
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                '${day.date.day}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: effectiveTextColor,
                  fontWeight: isToday || day.hasWorkout
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
              if (isToday)
                Positioned(
                  bottom: 3,
                  child: Container(
                    width: 10,
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: day.goalMet
                          ? heatmapGoalText.withValues(alpha: 0.85)
                          : colorScheme.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StreakStatItem extends StatelessWidget {
  const _StreakStatItem({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _HeatmapLegendDot extends StatelessWidget {
  const _HeatmapLegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.badge});

  final WorkoutBadge badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final unlocked = badge.unlocked;
    final badgeColor = badge.adaptiveColor(theme.brightness);

    return Card(
      color: unlocked
          ? badgeColor.withValues(alpha: 0.08)
          : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: unlocked
                    ? badgeColor.withValues(alpha: 0.16)
                    : colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                badge.icon,
                color: unlocked ? badgeColor : colorScheme.onSurfaceVariant,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          badge.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: unlocked
                              ? badgeColor.withValues(alpha: 0.15)
                              : colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          unlocked
                              ? '已解锁'
                              : '${badge.currentProgress}/${badge.targetProgress}${badge.unitLabel}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: unlocked
                                ? badgeColor
                                : colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    badge.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (!unlocked) ...[
                    const SizedBox(height: 6),
                    AnimatedProgressBar(
                      value: badge.progressRatio,
                      minHeight: 5,
                      color: badgeColor,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
