import 'package:flutter/foundation.dart';

import 'shuttle_step.dart';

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
    this.shuttleSteps = const [],
    this.shuttleLoopCount = 0,
  });

  final String id;
  final String title;
  final int plannedDurationSeconds;
  final int actualDurationSeconds;
  final DateTime startedAt;
  final DateTime endedAt;
  final TimerRecordStatus status;
  final String note;
  final List<ShuttleStep> shuttleSteps;
  final int shuttleLoopCount;

  bool get isShuttle => shuttleSteps.length >= 2;

  TimerRecord copyWith({
    String? id,
    String? title,
    int? plannedDurationSeconds,
    int? actualDurationSeconds,
    DateTime? startedAt,
    DateTime? endedAt,
    TimerRecordStatus? status,
    String? note,
    List<ShuttleStep>? shuttleSteps,
    int? shuttleLoopCount,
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
      shuttleSteps: shuttleSteps ?? this.shuttleSteps,
      shuttleLoopCount: shuttleLoopCount ?? this.shuttleLoopCount,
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
      if (isShuttle) ...{
        'shuttleSteps': shuttleSteps.map((s) => s.toJson()).toList(),
        'shuttleLoopCount': shuttleLoopCount,
      },
    };
  }

  factory TimerRecord.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['shuttleSteps'] as List<dynamic>?;
    final steps = rawSteps == null
        ? const <ShuttleStep>[]
        : rawSteps
              .whereType<Map<String, dynamic>>()
              .map(ShuttleStep.fromJson)
              .toList();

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
      shuttleSteps: steps.length >= 2 ? List.unmodifiable(steps) : const [],
      shuttleLoopCount: (json['shuttleLoopCount'] as num?)?.toInt() ?? 0,
    );
  }
}
