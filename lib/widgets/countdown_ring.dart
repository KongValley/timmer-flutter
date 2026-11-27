import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/timer_snapshot.dart';
import '../models/workout_stats.dart';
import '../utils/duration_formatter.dart';

class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.displaySeconds,
    required this.plannedSeconds,
    required this.progress,
    required this.state,
    required this.estimatedEndTime,
    this.onTapWhenIdle,
  });

  final int displaySeconds;
  final int plannedSeconds;
  final double progress;
  final TimerRunState state;
  final DateTime? estimatedEndTime;
  final VoidCallback? onTapWhenIdle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final Color ringColor;
    final String statusLabel;
    final Color statusColor;

    switch (state) {
      case TimerRunState.idle:
        ringColor = colorScheme.primary;
        statusLabel = '准备运动';
        statusColor = colorScheme.primary;
        break;
      case TimerRunState.running:
        ringColor = colorScheme.primary;
        statusLabel = '训练中';
        statusColor = colorScheme.primary;
        break;
      case TimerRunState.paused:
        ringColor = Colors.amber.shade700;
        statusLabel = '已暂停';
        statusColor = Colors.amber.shade700;
        break;
      case TimerRunState.completed:
        ringColor = colorScheme.secondary;
        statusLabel = '打卡完成';
        statusColor = colorScheme.secondary;
        break;
    }

    final formattedTime = DurationFormatter.formatCountdown(displaySeconds);
    final isHoursVisible = displaySeconds >= 3600;
    final timeFontSize = isHoursVisible ? 44.0 : 56.0;

    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 280.0;
          final size = math.min(maxWidth, 272.0).clamp(210.0, 272.0);

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: state == TimerRunState.idle || state == TimerRunState.completed
                  ? onTapWhenIdle
                  : null,
              borderRadius: BorderRadius.circular(size / 2),
              child: SizedBox(
                width: size,
                height: size,
                child: CustomPaint(
                  painter: _RingPainter(
                    progress: progress,
                    trackColor: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.75,
                    ),
                    progressColor: ringColor,
                    isCompleted: state == TimerRunState.completed,
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              statusLabel,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formattedTime,
                              key: const Key('countdown_display_text'),
                              style: theme.textTheme.displayLarge?.copyWith(
                                fontSize: timeFontSize,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (state == TimerRunState.running &&
                              estimatedEndTime != null) ...[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  size: 14,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${DurationFormatter.formatClockTime(estimatedEndTime!)} 结束',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              WorkoutCalculator.activePhaseTip(progress),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ]
                          else if (state == TimerRunState.idle)
                            Text(
                              '点击圆环自定义时长',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            )
                          else
                            Text(
                              '目标 ${DurationFormatter.formatHumanDuration(plannedSeconds)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.isCompleted,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;
  final bool isCompleted;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 12.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (isCompleted) {
      final completePaint = Paint()
        ..color = progressColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawCircle(center, radius, completePaint);
      return;
    }

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped <= 0) return;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    const startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * clamped;

    canvas.drawArc(rect, startAngle, sweepAngle, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.isCompleted != isCompleted;
  }
}
