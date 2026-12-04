import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DurationPickerResult {
  const DurationPickerResult({
    required this.duration,
    required this.label,
    required this.note,
  });

  final Duration duration;
  final String label;
  final String note;
}

class DurationPickerDialog extends StatefulWidget {
  const DurationPickerDialog({
    super.key,
    required this.initialDuration,
    this.initialLabel = '',
    this.initialNote = '',
    this.dialogTitle = '自定义倒计时',
    this.confirmText = '确定',
    this.showLabelField = false,
    this.showNoteField = false,
    this.labelRequired = false,
    this.labelFieldLabel = '预设名称',
    this.labelFieldHint = '例如：午休、煮咖啡、专项练习',
    this.noteFieldLabel = '默认备注（可选）',
    this.noteFieldHint = '应用此预设时自动带入备注',
  });

  final Duration initialDuration;
  final String initialLabel;
  final String initialNote;
  final String dialogTitle;
  final String confirmText;
  final bool showLabelField;
  final bool showNoteField;
  final bool labelRequired;
  final String labelFieldLabel;
  final String labelFieldHint;
  final String noteFieldLabel;
  final String noteFieldHint;

  static Future<DurationPickerResult?> show(
    BuildContext context, {
    required Duration initialDuration,
    String initialLabel = '',
    String initialNote = '',
    String dialogTitle = '自定义倒计时',
    String confirmText = '确定',
    bool showLabelField = false,
    bool showNoteField = false,
    bool labelRequired = false,
    String labelFieldLabel = '预设名称',
    String labelFieldHint = '例如：午休、煮咖啡、专项练习',
    String noteFieldLabel = '默认备注（可选）',
    String noteFieldHint = '应用此预设时自动带入备注',
  }) {
    return showDialog<DurationPickerResult>(
      context: context,
      builder: (context) => DurationPickerDialog(
        initialDuration: initialDuration,
        initialLabel: initialLabel,
        initialNote: initialNote,
        dialogTitle: dialogTitle,
        confirmText: confirmText,
        showLabelField: showLabelField,
        showNoteField: showNoteField,
        labelRequired: labelRequired,
        labelFieldLabel: labelFieldLabel,
        labelFieldHint: labelFieldHint,
        noteFieldLabel: noteFieldLabel,
        noteFieldHint: noteFieldHint,
      ),
    );
  }

  @override
  State<DurationPickerDialog> createState() => _DurationPickerDialogState();
}

class _DurationPickerDialogState extends State<DurationPickerDialog> {
  late int _hours;
  late int _minutes;
  late int _seconds;

  late final TextEditingController _hoursController;
  late final TextEditingController _minutesController;
  late final TextEditingController _secondsController;
  late final TextEditingController _labelController;
  late final TextEditingController _noteController;

  String? _errorText;

  @override
  void initState() {
    super.initState();
    final total = widget.initialDuration.inSeconds.clamp(1, 23 * 3600 + 3599);
    _hours = total ~/ 3600;
    _minutes = (total % 3600) ~/ 60;
    _seconds = total % 60;

    _hoursController = TextEditingController(text: _twoDigits(_hours));
    _minutesController = TextEditingController(text: _twoDigits(_minutes));
    _secondsController = TextEditingController(text: _twoDigits(_seconds));
    _labelController = TextEditingController(text: widget.initialLabel);
    _noteController = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _hoursController.dispose();
    _minutesController.dispose();
    _secondsController.dispose();
    _labelController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _twoDigits(int value) => value.toString().padLeft(2, '0');

  void _syncControllers() {
    _hoursController.text = _twoDigits(_hours);
    _minutesController.text = _twoDigits(_minutes);
    _secondsController.text = _twoDigits(_seconds);
  }

  void _stepHours(int delta) {
    setState(() {
      _hours = (_hours + delta) % 24;
      if (_hours < 0) _hours += 24;
      _errorText = null;
      _syncControllers();
    });
  }

  void _stepMinutes(int delta) {
    setState(() {
      _minutes = (_minutes + delta) % 60;
      if (_minutes < 0) _minutes += 60;
      _errorText = null;
      _syncControllers();
    });
  }

  void _stepSeconds(int delta) {
    setState(() {
      _seconds = (_seconds + delta) % 60;
      if (_seconds < 0) _seconds += 60;
      _errorText = null;
      _syncControllers();
    });
  }

  void _applyQuickSeconds(int totalSeconds) {
    setState(() {
      final safe = totalSeconds.clamp(1, 23 * 3600 + 3599);
      _hours = safe ~/ 3600;
      _minutes = (safe % 3600) ~/ 60;
      _seconds = safe % 60;
      _errorText = null;
      _syncControllers();
    });
  }

  int _parseField(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return 0;
    return int.tryParse(text) ?? 0;
  }

  void _submit() {
    final parsedHours = _parseField(_hoursController);
    final parsedMinutes = _parseField(_minutesController);
    final parsedSeconds = _parseField(_secondsController);

    if (parsedHours > 23 || parsedMinutes > 59 || parsedSeconds > 59) {
      setState(() {
        _errorText = '小时需在 0~23 之间，分钟和秒需在 0~59 之间';
      });
      return;
    }

    final duration = Duration(
      hours: parsedHours,
      minutes: parsedMinutes,
      seconds: parsedSeconds,
    );

    if (duration.inSeconds <= 0) {
      setState(() {
        _errorText = '请设置至少 1 秒的倒计时时长';
      });
      return;
    }

    final label = _labelController.text.trim();
    if (widget.labelRequired && label.isEmpty) {
      setState(() {
        _errorText = '请输入预设名称';
      });
      return;
    }

    Navigator.of(context).pop(
      DurationPickerResult(
        duration: duration,
        label: label,
        note: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(widget.dialogTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showLabelField) ...[
                TextField(
                  controller: _labelController,
                  decoration: InputDecoration(
                    labelText: widget.labelFieldLabel,
                    hintText: widget.labelFieldHint,
                  ),
                  maxLength: 24,
                  textInputAction: widget.showNoteField
                      ? TextInputAction.next
                      : TextInputAction.done,
                  onChanged: (_) {
                    if (_errorText != null) {
                      setState(() => _errorText = null);
                    }
                  },
                ),
                const SizedBox(height: 8),
              ],
              if (widget.showNoteField) ...[
                TextField(
                  controller: _noteController,
                  decoration: InputDecoration(
                    labelText: widget.noteFieldLabel,
                    hintText: widget.noteFieldHint,
                  ),
                  maxLength: 80,
                ),
                const SizedBox(height: 12),
              ],
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _TimeUnitColumn(
                      label: '时',
                      controller: _hoursController,
                      maxValue: 23,
                      onIncrement: () => _stepHours(1),
                      onDecrement: () => _stepHours(-1),
                      onChanged: (v) {
                        _hours = v.clamp(0, 23);
                        if (_errorText != null) {
                          setState(() => _errorText = null);
                        }
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        ':',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    _TimeUnitColumn(
                      label: '分',
                      controller: _minutesController,
                      maxValue: 59,
                      onIncrement: () => _stepMinutes(1),
                      onDecrement: () => _stepMinutes(-1),
                      onChanged: (v) {
                        _minutes = v.clamp(0, 59);
                        if (_errorText != null) {
                          setState(() => _errorText = null);
                        }
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        ':',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    _TimeUnitColumn(
                      label: '秒',
                      controller: _secondsController,
                      maxValue: 59,
                      onIncrement: () => _stepSeconds(1),
                      onDecrement: () => _stepSeconds(-1),
                      onChanged: (v) {
                        _seconds = v.clamp(0, 59);
                        if (_errorText != null) {
                          setState(() => _errorText = null);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ActionChip(
                    label: const Text('30秒'),
                    onPressed: () => _applyQuickSeconds(30),
                  ),
                  ActionChip(
                    label: const Text('3分钟'),
                    onPressed: () => _applyQuickSeconds(180),
                  ),
                  ActionChip(
                    label: const Text('10分钟'),
                    onPressed: () => _applyQuickSeconds(600),
                  ),
                  ActionChip(
                    label: const Text('30分钟'),
                    onPressed: () => _applyQuickSeconds(1800),
                  ),
                ],
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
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
          onPressed: _submit,
          child: Text(widget.confirmText),
        ),
      ],
    );
  }
}

class _TimeUnitColumn extends StatelessWidget {
  const _TimeUnitColumn({
    required this.label,
    required this.controller,
    required this.maxValue,
    required this.onIncrement,
    required this.onDecrement,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final int maxValue;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: onIncrement,
          tooltip: '增加$label',
          icon: const Icon(Icons.keyboard_arrow_up_rounded),
        ),
        SizedBox(
          width: 72,
          child: TextField(
            controller: controller,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              helperText: label,
              helperStyle: theme.textTheme.labelSmall,
            ),
            onChanged: (value) {
              if (value.trim().isEmpty) {
                onChanged(0);
                return;
              }
              final parsed = int.tryParse(value);
              if (parsed != null) {
                onChanged(parsed.clamp(0, maxValue));
              }
            },
          ),
        ),
        IconButton(
          onPressed: onDecrement,
          tooltip: '减少$label',
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
        ),
      ],
    );
  }
}
