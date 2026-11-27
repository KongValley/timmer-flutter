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
      TimerPreset(id: 'preset_1m', label: '快速提醒', durationSeconds: 60),
      TimerPreset(id: 'preset_5m', label: '短暂休息', durationSeconds: 300),
      TimerPreset(id: 'preset_15m', label: '小憩片刻', durationSeconds: 900),
      TimerPreset(id: 'preset_25m', label: '番茄专注', durationSeconds: 1500),
      TimerPreset(id: 'preset_45m', label: '深度工作', durationSeconds: 2700),
      TimerPreset(id: 'preset_60m', label: '一小时', durationSeconds: 3600),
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
