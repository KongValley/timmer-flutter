import 'package:flutter/material.dart';

import '../models/shuttle_step.dart';
import '../utils/duration_formatter.dart';
import 'duration_picker_dialog.dart';

/// 配置往返循环计时的返回结果。
class ShuttleConfigResult {
  const ShuttleConfigResult({
    required this.steps,
    required this.loopCount,
    required this.title,
    this.note = '',
    this.saveAsPreset = false,
  });

  final List<ShuttleStep> steps;
  final int loopCount;
  final String title;
  final String note;
  final bool saveAsPreset;

  Duration get cycleDuration => Duration(
    seconds: steps.fold<int>(0, (sum, step) => sum + step.durationSeconds),
  );
}

class _ShuttleTemplate {
  const _ShuttleTemplate({
    required this.label,
    required this.loopCount,
    required this.steps,
  });

  final String label;
  final int loopCount;
  final List<ShuttleStep> steps;
}

/// 往返循环阶段与轮次配置弹窗。
class ShuttleConfigDialog extends StatefulWidget {
  const ShuttleConfigDialog({
    super.key,
    required this.initialSteps,
    this.initialLoopCount = 0,
    this.initialTitle = '',
    this.initialNote = '',
    this.dialogTitle = '配置往返计时',
    this.confirmText = '应用往返',
    this.showSaveAsPresetButton = true,
    this.showNoteField = false,
  });

  final List<ShuttleStep> initialSteps;
  final int initialLoopCount;
  final String initialTitle;
  final String initialNote;
  final String dialogTitle;
  final String confirmText;
  final bool showSaveAsPresetButton;
  final bool showNoteField;

  static Future<ShuttleConfigResult?> show(
    BuildContext context, {
    required List<ShuttleStep> initialSteps,
    int initialLoopCount = 0,
    String initialTitle = '',
    String initialNote = '',
    String dialogTitle = '配置往返计时',
    String confirmText = '应用往返',
    bool showSaveAsPresetButton = true,
    bool showNoteField = false,
  }) {
    return showDialog<ShuttleConfigResult>(
      context: context,
      builder: (context) => ShuttleConfigDialog(
        initialSteps: initialSteps,
        initialLoopCount: initialLoopCount,
        initialTitle: initialTitle,
        initialNote: initialNote,
        dialogTitle: dialogTitle,
        confirmText: confirmText,
        showSaveAsPresetButton: showSaveAsPresetButton,
        showNoteField: showNoteField,
      ),
    );
  }

  @override
  State<ShuttleConfigDialog> createState() => _ShuttleConfigDialogState();
}

class _ShuttleConfigDialogState extends State<ShuttleConfigDialog> {
  static const List<_ShuttleTemplate> _templates = [
    _ShuttleTemplate(
      label: '高抬腿 30秒 ⇄ 深蹲 30秒',
      loopCount: 0,
      steps: [
        ShuttleStep(title: '高抬腿', durationSeconds: 30),
        ShuttleStep(title: '深蹲', durationSeconds: 30),
      ],
    ),
    _ShuttleTemplate(
      label: '运动 40秒 ⇄ 休息 20秒',
      loopCount: 0,
      steps: [
        ShuttleStep(title: '高强度运动', durationSeconds: 40),
        ShuttleStep(title: '间歇休息', durationSeconds: 20),
      ],
    ),
    _ShuttleTemplate(
      label: 'Tabata 20秒 ⇄ 10秒 · 8轮',
      loopCount: 8,
      steps: [
        ShuttleStep(title: '全力冲刺', durationSeconds: 20),
        ShuttleStep(title: '短暂恢复', durationSeconds: 10),
      ],
    ),
  ];

  late List<ShuttleStep> _steps;
  late bool _isInfiniteLoop;
  late int _fixedLoopCount;
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _steps = widget.initialSteps.length >= 2
        ? [...widget.initialSteps]
        : [...ShuttleStep.defaultSteps()];
    _isInfiniteLoop = widget.initialLoopCount <= 0;
    _fixedLoopCount = widget.initialLoopCount > 0
        ? widget.initialLoopCount.clamp(1, 99)
        : 4;
    final defaultTitle = ShuttleStep.buildTitle(_steps);
    final trimmedTitle = widget.initialTitle.trim();
    _titleController = TextEditingController(
      text: trimmedTitle.isEmpty || trimmedTitle == defaultTitle
          ? ''
          : trimmedTitle,
    );
    _noteController = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int get _cycleSeconds =>
      _steps.fold<int>(0, (sum, step) => sum + step.durationSeconds);

  Future<void> _editStep(int index) async {
    final step = _steps[index];
    final result = await DurationPickerDialog.show(
      context,
      initialDuration: step.duration,
      initialLabel: step.title,
      dialogTitle: '编辑阶段 ${index + 1}',
      confirmText: '保存阶段',
      showLabelField: true,
      labelRequired: true,
      labelFieldLabel: '阶段名称',
      labelFieldHint: '例如：高抬腿、深蹲、平板支撑',
    );
    if (result == null || !mounted) return;
    setState(() {
      _steps[index] = ShuttleStep(
        title: result.label,
        durationSeconds: result.duration.inSeconds,
      );
    });
  }

  Future<void> _addStep() async {
    final result = await DurationPickerDialog.show(
      context,
      initialDuration: const Duration(seconds: 30),
      initialLabel: '阶段 ${_steps.length + 1}',
      dialogTitle: '添加往返阶段',
      confirmText: '添加',
      showLabelField: true,
      labelRequired: true,
      labelFieldLabel: '阶段名称',
      labelFieldHint: '例如：开合跳、波比跳、站立休息',
    );
    if (result == null || !mounted) return;
    setState(() {
      _steps.add(
        ShuttleStep(
          title: result.label,
          durationSeconds: result.duration.inSeconds,
        ),
      );
    });
  }

  void _moveStep(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _steps.length) return;
    setState(() {
      final step = _steps.removeAt(index);
      _steps.insert(target, step);
    });
  }

  void _removeStep(int index) {
    if (_steps.length <= 2) return;
    setState(() {
      _steps.removeAt(index);
    });
  }

  void _applyTemplate(_ShuttleTemplate template) {
    setState(() {
      _steps = [...template.steps];
      _isInfiniteLoop = template.loopCount <= 0;
      if (template.loopCount > 0) {
        _fixedLoopCount = template.loopCount;
      }
      _titleController.clear();
    });
  }

  void _submit({bool saveAsPreset = false}) {
    final customTitle = _titleController.text.trim();
    final resolvedTitle = customTitle.isEmpty
        ? ShuttleStep.buildTitle(_steps)
        : customTitle;
    Navigator.of(context).pop(
      ShuttleConfigResult(
        steps: List.unmodifiable(_steps),
        loopCount: _isInfiniteLoop ? 0 : _fixedLoopCount,
        title: resolvedTitle,
        note: _noteController.text.trim(),
        saveAsPreset: saveAsPreset,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final autoTitleHint = ShuttleStep.buildTitle(_steps);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.repeat_rounded, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.dialogTitle)),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('field_shuttle_title'),
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: '训练名称（留空则自动生成）',
                  hintText: autoTitleHint,
                ),
                maxLength: 32,
              ),
              if (widget.showNoteField) ...[
                const SizedBox(height: 4),
                TextField(
                  key: const Key('field_shuttle_note'),
                  controller: _noteController,
                  decoration: const InputDecoration(
                    labelText: '默认备注（可选）',
                    hintText: '应用此往返预设时自动带入备注',
                  ),
                  maxLength: 80,
                ),
              ],
              const SizedBox(height: 6),
              Text(
                '快速模板',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < _templates.length; i++)
                    ActionChip(
                      key: Key('chip_shuttle_template_$i'),
                      avatar: Icon(
                        Icons.flash_on_rounded,
                        size: 16,
                        color: colors.primary,
                      ),
                      label: Text(_templates[i].label),
                      onPressed: () => _applyTemplate(_templates[i]),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    '循环方式',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  ChoiceChip(
                    key: const Key('btn_shuttle_loop_infinite'),
                    label: const Text('无限循环'),
                    selected: _isInfiniteLoop,
                    onSelected: (_) => setState(() => _isInfiniteLoop = true),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    key: const Key('btn_shuttle_loop_fixed'),
                    label: const Text('指定轮数'),
                    selected: !_isInfiniteLoop,
                    onSelected: (_) => setState(() => _isInfiniteLoop = false),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: _isInfiniteLoop
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest.withValues(
                              alpha: 0.45,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: colors.outlineVariant.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(
                                '循环总轮数',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                key: const Key('btn_shuttle_loop_minus'),
                                tooltip: '减少轮数',
                                onPressed: _fixedLoopCount > 1
                                    ? () => setState(() => _fixedLoopCount--)
                                    : null,
                                icon: const Icon(
                                  Icons.remove_circle_outline_rounded,
                                ),
                              ),
                              Text(
                                '$_fixedLoopCount 轮',
                                key: const Key('text_shuttle_loop_count'),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              IconButton(
                                key: const Key('btn_shuttle_loop_plus'),
                                tooltip: '增加轮数',
                                onPressed: _fixedLoopCount < 99
                                    ? () => setState(() => _fixedLoopCount++)
                                    : null,
                                icon: const Icon(
                                  Icons.add_circle_outline_rounded,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    '阶段顺序（至少 2 个阶段）',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    key: const Key('btn_shuttle_add_step'),
                    onPressed: _addStep,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('添加阶段'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < _steps.length; i++) ...[
                _ShuttleStepTile(
                  key: Key('shuttle_step_tile_$i'),
                  index: i,
                  totalCount: _steps.length,
                  step: _steps[i],
                  onEdit: () => _editStep(i),
                  onMoveUp: i > 0 ? () => _moveStep(i, -1) : null,
                  onMoveDown: i < _steps.length - 1
                      ? () => _moveStep(i, 1)
                      : null,
                  onDelete: _steps.length > 2 ? () => _removeStep(i) : null,
                ),
                const SizedBox(height: 8),
              ],
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 17,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isInfiniteLoop
                            ? '单轮 ${DurationFormatter.formatHumanDuration(_cycleSeconds)} · 自动往返无限循环'
                            : '单轮 ${DurationFormatter.formatHumanDuration(_cycleSeconds)} · 共 $_fixedLoopCount 轮（约 ${DurationFormatter.formatHumanDuration(_cycleSeconds * _fixedLoopCount)}）',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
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
        if (widget.showSaveAsPresetButton)
          OutlinedButton.icon(
            key: const Key('btn_shuttle_save_preset'),
            onPressed: () => _submit(saveAsPreset: true),
            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
            label: const Text('存为预设'),
          ),
        FilledButton.icon(
          key: const Key('btn_shuttle_confirm'),
          onPressed: () => _submit(),
          icon: const Icon(Icons.check_rounded, size: 18),
          label: Text(widget.confirmText),
        ),
      ],
    );
  }
}

class _ShuttleStepTile extends StatelessWidget {
  const _ShuttleStepTile({
    super.key,
    required this.index,
    required this.totalCount,
    required this.step,
    required this.onEdit,
    this.onMoveUp,
    this.onMoveDown,
    this.onDelete,
  });

  final int index;
  final int totalCount;
  final ShuttleStep step;
  final VoidCallback onEdit;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('btn_shuttle_step_edit_$index'),
        borderRadius: BorderRadius.circular(14),
        onTap: onEdit,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${index + 1}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${DurationFormatter.formatHumanDuration(step.durationSeconds)} · 点击编辑',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('btn_shuttle_step_up_$index'),
                visualDensity: VisualDensity.compact,
                tooltip: '上移阶段',
                onPressed: onMoveUp,
                icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
              ),
              IconButton(
                key: Key('btn_shuttle_step_down_$index'),
                visualDensity: VisualDensity.compact,
                tooltip: '下移阶段',
                onPressed: onMoveDown,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              ),
              IconButton(
                key: Key('btn_shuttle_step_delete_$index'),
                visualDensity: VisualDensity.compact,
                tooltip: '删除阶段',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: onDelete == null ? colors.outline : colors.error,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
