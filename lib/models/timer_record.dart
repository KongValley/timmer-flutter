import 'package:flutter/foundation.dart';

enum TimerRecordStatus {
  completed,
  earlyCompleted;

  String get displayName {
    switch (this) {
      case TimerRecordStatus.completed:
        return '已完成';
      case TimerRecordStatus.earlyCompleted:
        return '提前结束';
    }
  }

  static TimerRecordStatus fromString(String? value) {
    return TimerRecordStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TimerRecordStatus.completed,
    );
  }
}

@immutable
class TimerRecord {
  const TimerRecord({
    required this.id,
    required this.title,
    required this.plannedDurationSeconds,
    required this.actualDurationSeconds,
    required this.startedAt,
    required this.endedAt,
    required this.status,
    this.note = '',
  });

  final String id;
  final String title;
  final int plannedDurationSeconds;
  final int actualDurationSeconds;
  final DateTime startedAt;
  final DateTime endedAt;
  final TimerRecordStatus status;
  final String note;

  TimerRecord copyWith({
    String? id,
    String? title,
    int? plannedDurationSeconds,
    int? actualDurationSeconds,
    DateTime? startedAt,
    DateTime? endedAt,
    TimerRecordStatus? status,
    String? note,
  }) {
    return TimerRecord(
      id: id ?? this.id,
      title: title ?? this.title,
      plannedDurationSeconds:
          plannedDurationSeconds ?? this.plannedDurationSeconds,
      actualDurationSeconds:
          actualDurationSeconds ?? this.actualDurationSeconds,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      status: status ?? this.status,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'plannedDurationSeconds': plannedDurationSeconds,
      'actualDurationSeconds': actualDurationSeconds,
      'startedAtEpochMs': startedAt.millisecondsSinceEpoch,
      'endedAtEpochMs': endedAt.millisecondsSinceEpoch,
      'status': status.name,
      'note': note,
    };
  }

  factory TimerRecord.fromJson(Map<String, dynamic> json) {
    return TimerRecord(
      id: json['id'] as String,
      title: json['title'] as String? ?? '倒计时',
      plannedDurationSeconds: (json['plannedDurationSeconds'] as num).toInt(),
      actualDurationSeconds: (json['actualDurationSeconds'] as num).toInt(),
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        (json['startedAtEpochMs'] as num).toInt(),
      ),
      endedAt: DateTime.fromMillisecondsSinceEpoch(
        (json['endedAtEpochMs'] as num).toInt(),
      ),
      status: TimerRecordStatus.fromString(json['status'] as String?),
      note: json['note'] as String? ?? '',
    );
  }
}
