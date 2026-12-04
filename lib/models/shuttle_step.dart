import 'package:flutter/foundation.dart';

/// Represents a single exercise/rest stage inside a shuttle (alternating loop) timer.
@immutable
class ShuttleStep {
  const ShuttleStep({
    required this.title,
    required this.durationSeconds,
  });

  final String title;
  final int durationSeconds;

  Duration get duration => Duration(seconds: durationSeconds);

  ShuttleStep copyWith({
    String? title,
    int? durationSeconds,
  }) {
    return ShuttleStep(
      title: title ?? this.title,
      durationSeconds: durationSeconds ?? this.durationSeconds,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'durationSeconds': durationSeconds,
    };
  }

  factory ShuttleStep.fromJson(Map<String, dynamic> json) {
    return ShuttleStep(
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? (json['title'] as String).trim()
          : '阶段',
      durationSeconds: ((json['durationSeconds'] as num?)?.toInt() ?? 30)
          .clamp(1, 23 * 3600 + 59 * 60 + 59),
    );
  }

  static List<ShuttleStep> defaultSteps() {
    return const [
      ShuttleStep(title: '高抬腿', durationSeconds: 30),
      ShuttleStep(title: '深蹲', durationSeconds: 30),
    ];
  }

  static String buildTitle(List<ShuttleStep> steps) {
    if (steps.isEmpty) return '往返循环';
    if (steps.length == 2) {
      return '${steps[0].title} ⇄ ${steps[1].title}';
    }
    return steps.map((s) => s.title).join(' · ');
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ShuttleStep &&
            other.title == title &&
            other.durationSeconds == durationSeconds;
  }

  @override
  int get hashCode => Object.hash(title, durationSeconds);
}
