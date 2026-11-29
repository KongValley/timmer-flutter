import 'package:flutter/material.dart';

import '../controllers/timer_controller.dart';
import '../models/timer_preset.dart';
import '../models/timer_snapshot.dart';
import '../models/workout_stats.dart';
import '../utils/app_snack_bar.dart';
import '../utils/duration_formatter.dart';
import 'countdown_ring.dart';
import 'duration_picker_dialog.dart';
import 'preset_manager_dialog.dart';

class TimerPane extends StatelessWidget {
  const TimerPane({
    super.key,
    required this.controller,
    this.onOpenMotivation,
  });

  final TimerController controller;
  final VoidCallback? onOpenMotivation;

  Future<void> _editSessionInfo(BuildContext context) async {
    final result = await showDialog<({String title, String note})>(
      context: context,
      builder: (context) => _SessionInfoDialog(
        initialTitle: controller.title,
        initialNote: controller.note,
      ),
    );

    if (result != null) {
      controller.updateTitle(result.title);
      controller.updateNote(result.note);
    }
  }

  Future<void> _pickCustomDuration(BuildContext context) async {
    if (controller.isRunning || controller.isPaused) return;
    final result = await DurationPickerDialog.show(
      context,
      initialDuration: Duration(seconds: controller.plannedSeconds),
      dialogTitle: '设置倒计时时长',
      confirmText: '应用',
    );
    if (result != null) {
      await controller.setCustomDuration(result.duration);
    }
  }

  Future<void> _createPreset(BuildContext context) async {
    final result = await DurationPickerDialog.show(
      context,
      initialDuration: const Duration(minutes: 10),
      dialogTitle: '新建快捷预设',
      confirmText: '添加预设',
      showLabelField: true,
      showNoteField: true,
      labelRequired: true,
    );
    if (result != null) {
      await controller.addPreset(
        label: result.label,
        duration: result.duration,
        note: result.note,
      );
    }
  }

  Future<void> _saveCurrentAsPreset(BuildContext context) async {
    final result = await DurationPickerDialog.show(
      context,
      initialDuration: Duration(seconds: controller.plannedSeconds),
      initialLabel: controller.title,
      initialNote: controller.note,
      dialogTitle: '存为快捷预设',
      confirmText: '保存预设',
      showLabelField: true,
      showNoteField: true,
      labelRequired: true,
    );
    if (result != null) {
      await controller.addPreset(
        label: result.label,
        duration: result.duration,
        note: result.note,
        selectAfterAdd: true,
      );
      if (!context.mounted) return;
      AppSnackBar.show(
        context,
        SnackBar(
          content: Text('已保存预设“${result.label}”'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _editPreset(BuildContext context, TimerPreset preset) async {
    final result = await DurationPickerDialog.show(
      context,
      initialDuration: preset.duration,
      initialLabel: preset.label,
      initialNote: preset.note,
      dialogTitle: '编辑预设',
      confirmText: '保存修改',
      showLabelField: true,
      showNoteField: true,
      labelRequired: true,
    );
    if (result != null) {
      await controller.updatePreset(
        preset.id,
        label: result.label,
        duration: result.duration,
        note: result.note,
      );
    }
  }

  Future<void> _completeEarlyWithFeedback(BuildContext context) async {
    final record = await controller.completeEarly();
    if (record == null || !context.mounted) return;

    final reward = controller.lastReward;
    final xpText = reward != null ? ' · +${reward.earnedXp} XP' : '';
    final badgeText =
        reward != null && reward.newlyUnlockedBadges.isNotEmpty
            ? ' · 解锁成就「${reward.newlyUnlockedBadges.first.title}」'
            : '';

    AppSnackBar.show(
      context,
      SnackBar(
        content: Text(
          '完成打卡“${record.title}” (${DurationFormatter.formatHumanDuration(record.actualDurationSeconds)})$xpText$badgeText',
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canEditDuration = controller.isIdle || controller.isCompleted;
    final summary = controller.computeWorkoutSummary();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Compact daily check-in & streak banner
              _DailyCheckinBanner(
                summary: summary,
                onTap: onOpenMotivation,
              ),
              const SizedBox(height: 12),

              // Task title & note card
              Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _editSessionInfo(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.timer_outlined,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                controller.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                controller.note.isNotEmpty
                                    ? controller.note
                                    : '点击设置计时名称或备注',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          key: const Key('btn_save_as_preset'),
                          tooltip: '存为快捷预设',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _saveCurrentAsPreset(context),
                          icon: Icon(
                            Icons.bookmark_add_outlined,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                        ),
                        Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Countdown ring card
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 24,
                  ),
                  child: Column(
                    children: [
                      CountdownRing(
                        displaySeconds: controller.displaySeconds,
                        plannedSeconds: controller.plannedSeconds,
                        progress: controller.progress,
                        state: controller.state,
                        estimatedEndTime: controller.estimatedEndTime,
                        onTapWhenIdle: canEditDuration
                            ? () => _pickCustomDuration(context)
                            : null,
                      ),
                      const SizedBox(height: 20),

                      // Quick time extension while active
                      if (controller.isRunning || controller.isPaused) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.add, size: 16),
                              label: const Text('1 分钟'),
                              onPressed: () => controller.addDuration(
                                const Duration(minutes: 1),
                              ),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.add, size: 16),
                              label: const Text('5 分钟'),
                              onPressed: () => controller.addDuration(
                                const Duration(minutes: 5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Primary action controls
                      _buildActionRow(context),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Presets section
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '快捷预设',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('btn_manage_presets'),
                    onPressed: () =>
                        PresetManagerDialog.show(context, controller),
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: const Text('管理'),
                  ),
                  TextButton.icon(
                    key: const Key('btn_add_preset'),
                    onPressed: () => _createPreset(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('新建预设'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (controller.presets.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.bookmarks_outlined,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(child: Text('暂无快捷预设')),
                        TextButton(
                          onPressed: controller.resetPresetsToDefault,
                          child: const Text('恢复默认'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: controller.presets.map((preset) {
                    return _PresetChip(
                      preset: preset,
                      isSelected: controller.selectedPresetId == preset.id,
                      enabled: canEditDuration,
                      onTap: () => controller.selectPreset(preset),
                      onLongPress: () => _editPreset(context, preset),
                      onDelete: preset.isCustom
                          ? () => controller.deletePreset(preset.id)
                          : null,
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionRow(BuildContext context) {
    switch (controller.state) {
      case TimerRunState.idle:
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              key: const Key('btn_start_timer'),
              onPressed: controller.start,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('开始运动'),
            ),
            OutlinedButton.icon(
              key: const Key('btn_custom_duration'),
              onPressed: () => _pickCustomDuration(context),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.tune_rounded),
              label: const Text('自定义'),
            ),
          ],
        );

      case TimerRunState.running:
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              key: const Key('btn_pause_timer'),
              onPressed: controller.pause,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.pause_rounded),
              label: const Text('暂停'),
            ),
            FilledButton.tonalIcon(
              key: const Key('btn_finish_early'),
              onPressed: controller.canCompleteEarly
                  ? () => _completeEarlyWithFeedback(context)
                  : null,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.check_rounded),
              label: const Text('完成打卡'),
            ),
            OutlinedButton.icon(
              key: const Key('btn_reset_timer'),
              onPressed: controller.reset,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('重置'),
            ),
          ],
        );

      case TimerRunState.paused:
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              key: const Key('btn_resume_timer'),
              onPressed: controller.resume,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('继续'),
            ),
            FilledButton.tonalIcon(
              key: const Key('btn_finish_early'),
              onPressed: controller.canCompleteEarly
                  ? () => _completeEarlyWithFeedback(context)
                  : null,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.check_rounded),
              label: const Text('完成打卡'),
            ),
            OutlinedButton.icon(
              key: const Key('btn_reset_timer'),
              onPressed: controller.reset,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('重置'),
            ),
          ],
        );

      case TimerRunState.completed:
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              key: const Key('btn_restart_timer'),
              onPressed: controller.restartFromCompletion,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('再来一组'),
            ),
            OutlinedButton.icon(
              key: const Key('btn_reset_timer'),
              onPressed: controller.reset,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('重置'),
            ),
          ],
        );
    }
  }
}

class _DailyCheckinBanner extends StatelessWidget {
  const _DailyCheckinBanner({
    required this.summary,
    this.onTap,
  });

  final WorkoutSummary summary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final todayMinutes = summary.todaySeconds ~/ 60;

    return Card(
      key: const Key('daily_checkin_banner'),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.local_fire_department_rounded,
                                size: 15,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                summary.currentStreak > 0
                                    ? '连胜 ${summary.currentStreak} 天'
                                    : '今日待打卡',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer.withValues(
                              alpha: 0.7,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Lv.${summary.levelInfo.level} ${summary.levelInfo.title}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '成就 ${summary.unlockedBadgeCount}/${summary.badges.length}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: summary.todayGoalProgress,
                        minHeight: 7,
                        color: summary.todayGoalMet
                            ? colorScheme.secondary
                            : colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    summary.todayGoalMet
                        ? '今日已达标 ✓'
                        : summary.todaySeconds > 0 && todayMinutes == 0
                        ? '${summary.todaySeconds}秒/${summary.dailyGoalMinutes}分钟'
                        : '$todayMinutes/${summary.dailyGoalMinutes}分钟',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: summary.todayGoalMet
                          ? colorScheme.secondary
                          : colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.preset,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
    required this.onLongPress,
    this.onDelete,
  });

  final TimerPreset preset;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final durationLabel = DurationFormatter.formatHumanDuration(
      preset.durationSeconds,
    );
    final tooltipText = preset.note.isNotEmpty
        ? '${preset.note}\n长按编辑预设'
        : '长按编辑预设';

    return Tooltip(
      message: tooltipText,
      child: GestureDetector(
        onLongPress: enabled ? onLongPress : null,
        child: InputChip(
          selected: isSelected,
          isEnabled: enabled,
          onPressed: enabled ? onTap : null,
          onDeleted: enabled ? onDelete : null,
          deleteIcon: onDelete != null
              ? const Icon(Icons.close_rounded, size: 16)
              : null,
          deleteButtonTooltipMessage: '删除预设',
          label: Text('${preset.label} · $durationLabel'),
          selectedColor: colorScheme.primaryContainer,
          labelStyle: theme.textTheme.labelLarge?.copyWith(
            color: isSelected
                ? colorScheme.onPrimaryContainer
                : colorScheme.onSurface,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _SessionInfoDialog extends StatefulWidget {
  const _SessionInfoDialog({
    required this.initialTitle,
    required this.initialNote,
  });

  final String initialTitle;
  final String initialNote;

  @override
  State<_SessionInfoDialog> createState() => _SessionInfoDialogState();
}

class _SessionInfoDialogState extends State<_SessionInfoDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _noteController = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('编辑计时信息'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: '计时名称',
                  hintText: '例如：专注阅读、午休、会议',
                ),
                maxLength: 28,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: '备注（可选）',
                  hintText: '记录此次倒计时的具体内容',
                ),
                maxLength: 80,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            title: _titleController.text,
            note: _noteController.text,
          )),
          child: const Text('保存'),
        ),
      ],
    );
  }
}
