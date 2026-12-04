import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controllers/timer_controller.dart';
import '../models/timer_preset.dart';
import '../utils/duration_formatter.dart';
import 'duration_picker_dialog.dart';
import 'shuttle_config_dialog.dart';

class PresetManagerDialog extends StatelessWidget {
  const PresetManagerDialog({
    super.key,
    required this.controller,
  });

  final TimerController controller;

  static Future<void> show(
    BuildContext context,
    TimerController controller,
  ) {
    return showDialog<void>(
      context: context,
      builder: (context) => PresetManagerDialog(controller: controller),
    );
  }

  Future<void> _addPreset(BuildContext context) async {
    final result = await DurationPickerDialog.show(
      context,
      initialDuration: const Duration(minutes: 10),
      dialogTitle: '新建快捷预设',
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
      );
    }
  }

  Future<void> _editPreset(BuildContext context, TimerPreset preset) async {
    if (preset.isShuttle) {
      final result = await ShuttleConfigDialog.show(
        context,
        initialSteps: preset.shuttleSteps,
        initialLoopCount: preset.shuttleLoopCount,
        initialTitle: preset.label,
        initialNote: preset.note,
        dialogTitle: '编辑往返预设',
        confirmText: '保存修改',
        showSaveAsPresetButton: false,
        showNoteField: true,
      );
      if (result != null) {
        await controller.updatePreset(
          preset.id,
          label: result.title,
          duration: result.cycleDuration,
          note: result.note,
          shuttleSteps: result.steps,
          shuttleLoopCount: result.loopCount,
        );
      }
      return;
    }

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

  Future<void> _confirmRestoreDefaults(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('恢复默认预设'),
        content: const Text('将重置为系统默认预设列表，已添加的自定义预设将被清除。确定继续吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认恢复'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.resetPresetsToDefault();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final presets = controller.presets;
        final canApply = controller.isIdle || controller.isCompleted;

        final dialogHeight = math.min(
          420.0,
          MediaQuery.sizeOf(context).height * 0.62,
        );

        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          title: const Text('管理快捷预设'),
          content: SizedBox(
            width: 460,
            height: dialogHeight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.tonalIcon(
                      key: const Key('btn_manager_add_preset'),
                      onPressed: () => _addPreset(context),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('新建预设'),
                    ),
                    TextButton.icon(
                      key: const Key('btn_manager_restore_defaults'),
                      onPressed: () => _confirmRestoreDefaults(context),
                      icon: const Icon(Icons.restore_rounded, size: 18),
                      label: const Text('恢复默认'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  canApply
                      ? '拖动左侧手柄可调整排序，点击条目可直接应用'
                      : '拖动左侧手柄可调整排序（计时中暂不可切换）',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: presets.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.bookmarks_outlined,
                                size: 42,
                                color: colorScheme.onSurfaceVariant.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text('暂无预设'),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: controller.resetPresetsToDefault,
                                icon: const Icon(Icons.restore_rounded),
                                label: const Text('恢复默认预设'),
                              ),
                            ],
                          ),
                        )
                      : ReorderableListView.builder(
                          buildDefaultDragHandles: false,
                          itemCount: presets.length,
                          onReorderItem: controller.reorderPresets,
                          itemBuilder: (context, index) {
                            final preset = presets[index];
                            final isSelected =
                                controller.selectedPresetId == preset.id;
                            final durationLabel =
                                DurationFormatter.formatHumanDuration(
                                  preset.durationSeconds,
                                );
                            final baseLabel = preset.isShuttle
                                ? '往返 · ${DurationFormatter.formatHumanDuration(preset.cycleDurationSeconds)}/轮 · ${preset.shuttleLoopCount == 0 ? '无限循环' : '共${preset.shuttleLoopCount}轮'}'
                                : durationLabel;

                            return Card(
                              key: ValueKey('preset_row_${preset.id}'),
                              margin: const EdgeInsets.only(bottom: 8),
                              color: isSelected
                                  ? colorScheme.primaryContainer.withValues(
                                      alpha: 0.35,
                                    )
                                  : null,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                onTap: canApply
                                    ? () async {
                                        await controller.selectPreset(preset);
                                        if (context.mounted) {
                                          Navigator.of(context).pop();
                                        }
                                      }
                                    : null,
                                leading: ReorderableDragStartListener(
                                  index: index,
                                  child: Icon(
                                    Icons.drag_handle_rounded,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                title: Text(
                                  preset.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  preset.note.isNotEmpty
                                      ? '$baseLabel · ${preset.note}'
                                      : baseLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      key: Key('btn_edit_preset_${preset.id}'),
                                      tooltip: '编辑预设',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          _editPreset(context, preset),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 19,
                                      ),
                                    ),
                                    IconButton(
                                      key: Key(
                                        'btn_delete_preset_${preset.id}',
                                      ),
                                      tooltip: '删除预设',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          controller.deletePreset(preset.id),
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                        color: colorScheme.error,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('完成'),
            ),
          ],
        );
      },
    );
  }
}
