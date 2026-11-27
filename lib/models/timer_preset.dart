import 'package:flutter/foundation.dart';

@immutable
class TimerPreset {
  const TimerPreset({
    required this.id,
    required this.label,
    required this.durationSeconds,
    this.note = '',
    this.isCustom = false,
  });

  final String id;
  final String label;
  final int durationSeconds;
  final String note;
  final bool isCustom;

  Duration get duration => Duration(seconds: durationSeconds);

  TimerPreset copyWith({
    String? id,
    String? label,
    int? durationSeconds,
    String? note,
    bool? isCustom,
  }) {
    return TimerPreset(
      id: id ?? this.id,
      label: label ?? this.label,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      note: note ?? this.note,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'durationSeconds': durationSeconds,
      'note': note,
      'isCustom': isCustom,
    };
  }

  factory TimerPreset.fromJson(Map<String, dynamic> json) {
    return TimerPreset(
      id: json['id'] as String,
      label: json['label'] as String,
      durationSeconds: (json['durationSeconds'] as num).toInt(),
      note: json['note'] as String? ?? '',
      isCustom: json['isCustom'] as bool? ?? false,
    );
  }

  static List<TimerPreset> defaultPresets() {
    return const [
      TimerPreset(
        id: 'preset_plank_1m',
        label: '平板支撑',
        durationSeconds: 60,
        note: '核心收紧，保持均匀呼吸',
      ),
      TimerPreset(
        id: 'preset_stretch_5m',
        label: '热身拉伸',
        durationSeconds: 300,
        note: '充分活动肩颈与髋膝关节',
      ),
      TimerPreset(
        id: 'preset_rope_10m',
        label: '跳绳燃脂',
        durationSeconds: 600,
        note: '保持轻盈落地与稳定节奏',
      ),
      TimerPreset(
        id: 'preset_hiit_15m',
        label: 'HIIT 燃脂',
        durationSeconds: 900,
        note: '高强度冲刺与间歇恢复交替',
      ),
      TimerPreset(
        id: 'preset_run_30m',
        label: '有氧慢跑',
        durationSeconds: 1800,
        note: '保持舒适配速，享受多巴胺',
      ),
      TimerPreset(
        id: 'preset_strength_45m',
        label: '力量训练',
        durationSeconds: 2700,
        note: '注重动作质量，组间适度休息',
      ),
    ];
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TimerPreset &&
            other.id == id &&
            other.label == label &&
            other.durationSeconds == durationSeconds &&
            other.note == note &&
            other.isCustom == isCustom;
  }

  @override
  int get hashCode =>
      Object.hash(id, label, durationSeconds, note, isCustom);
}
