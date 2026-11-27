import 'package:flutter/foundation.dart';

enum TimerRunState {
  idle,
  running,
  paused,
  completed;

  static TimerRunState fromString(String? value) {
    return TimerRunState.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TimerRunState.idle,
    );
  }
}

@immutable
class TimerSnapshot {
  const TimerSnapshot({
    required this.state,
    required this.title,
    required this.note,
    required this.plannedSeconds,
    required this.remainingMs,
    this.targetEndEpochMs,
    this.startedAtEpochMs,
    this.selectedPresetId,
  });

  final TimerRunState state;
  final String title;
  final String note;
  final int plannedSeconds;
  final int remainingMs;
  final int? targetEndEpochMs;
  final int? startedAtEpochMs;
  final String? selectedPresetId;

  Map<String, dynamic> toJson() {
    return {
      'state': state.name,
      'title': title,
      'note': note,
      'plannedSeconds': plannedSeconds,
      'remainingMs': remainingMs,
      'targetEndEpochMs': targetEndEpochMs,
      'startedAtEpochMs': startedAtEpochMs,
      'selectedPresetId': selectedPresetId,
    };
  }

  factory TimerSnapshot.fromJson(Map<String, dynamic> json) {
    return TimerSnapshot(
      state: TimerRunState.fromString(json['state'] as String?),
      title: json['title'] as String? ?? 'HIIT 燃脂',
      note: json['note'] as String? ?? '',
      plannedSeconds: (json['plannedSeconds'] as num?)?.toInt() ?? 900,
      remainingMs: (json['remainingMs'] as num?)?.toInt() ?? 900000,
      targetEndEpochMs: (json['targetEndEpochMs'] as num?)?.toInt(),
      startedAtEpochMs: (json['startedAtEpochMs'] as num?)?.toInt(),
      selectedPresetId: json['selectedPresetId'] as String?,
    );
  }
}
