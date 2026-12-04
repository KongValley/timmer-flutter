import 'package:flutter/foundation.dart';

import 'shuttle_step.dart';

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
    this.shuttleSteps = const [],
    this.shuttleLoopCount = 0,
    this.currentStepIndex = 0,
    this.currentRound = 1,
    this.completedStepsCount = 0,
    this.accumulatedElapsedMs = 0,
  });

  final TimerRunState state;
  final String title;
  final String note;
  final int plannedSeconds;
  final int remainingMs;
  final int? targetEndEpochMs;
  final int? startedAtEpochMs;
  final String? selectedPresetId;
  final List<ShuttleStep> shuttleSteps;
  final int shuttleLoopCount;
  final int currentStepIndex;
  final int currentRound;
  final int completedStepsCount;
  final int accumulatedElapsedMs;

  bool get isShuttle => shuttleSteps.length >= 2;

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
      if (isShuttle) ...{
        'shuttleSteps': shuttleSteps.map((s) => s.toJson()).toList(),
        'shuttleLoopCount': shuttleLoopCount,
        'currentStepIndex': currentStepIndex,
        'currentRound': currentRound,
        'completedStepsCount': completedStepsCount,
        'accumulatedElapsedMs': accumulatedElapsedMs,
      },
    };
  }

  factory TimerSnapshot.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['shuttleSteps'] as List<dynamic>?;
    final steps = rawSteps == null
        ? const <ShuttleStep>[]
        : rawSteps
              .whereType<Map<String, dynamic>>()
              .map(ShuttleStep.fromJson)
              .toList();

    return TimerSnapshot(
      state: TimerRunState.fromString(json['state'] as String?),
      title: json['title'] as String? ?? 'HIIT 燃脂',
      note: json['note'] as String? ?? '',
      plannedSeconds: (json['plannedSeconds'] as num?)?.toInt() ?? 900,
      remainingMs: (json['remainingMs'] as num?)?.toInt() ?? 900000,
      targetEndEpochMs: (json['targetEndEpochMs'] as num?)?.toInt(),
      startedAtEpochMs: (json['startedAtEpochMs'] as num?)?.toInt(),
      selectedPresetId: json['selectedPresetId'] as String?,
      shuttleSteps: steps.length >= 2 ? List.unmodifiable(steps) : const [],
      shuttleLoopCount: ((json['shuttleLoopCount'] as num?)?.toInt() ?? 0).clamp(
        0,
        999,
      ),
      currentStepIndex: ((json['currentStepIndex'] as num?)?.toInt() ?? 0)
          .clamp(0, steps.isEmpty ? 0 : steps.length - 1),
      currentRound: ((json['currentRound'] as num?)?.toInt() ?? 1).clamp(
        1,
        1000000,
      ),
      completedStepsCount:
          ((json['completedStepsCount'] as num?)?.toInt() ?? 0).clamp(
            0,
            10000000,
          ),
      accumulatedElapsedMs:
          ((json['accumulatedElapsedMs'] as num?)?.toInt() ?? 0).clamp(
            0,
            1000000000,
          ),
    );
  }
}
