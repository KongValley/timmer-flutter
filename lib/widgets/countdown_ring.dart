import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/timer_snapshot.dart';
import '../models/workout_stats.dart';
import '../utils/duration_formatter.dart';
import 'motion_widgets.dart';

class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.displaySeconds,
    required this.plannedSeconds,
    required this.progress,
    this.progressListenable,
    required this.state,
    required this.estimatedEndTime,
    this.onTapWhenIdle,
    this.isShuttleMode = false,
    this.activePhaseTitle,
    this.nextPhaseSummary,
    this.roundLabel,
    this.totalElapsedSeconds = 0,
  });

  final int displaySeconds;
  final int plannedSeconds;
  final double progress;
  final ValueListenable<double>? progressListenable;
  final TimerRunState state;
  final DateTime? estimatedEndTime;
  final VoidCallback? onTapWhenIdle;
  final bool isShuttleMode;
  final String? activePhaseTitle;
  final String? nextPhaseSummary;
  final String? roundLabel;
  final int totalElapsedSeconds;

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
        statusLabel = isShuttleMode ? (roundLabel ?? '往返就绪') : '准备运动';
        statusColor = colorScheme.primary;
        break;
      case TimerRunState.running:
        ringColor = colorScheme.primary;
        statusLabel = isShuttleMode ? (roundLabel ?? '往返训练中') : '训练中';
        statusColor = colorScheme.primary;
        break;
      case TimerRunState.paused:
        ringColor = colorScheme.tertiary;
        statusLabel = isShuttleMode ? '往返已暂停' : '已暂停';
        statusColor = colorScheme.tertiary;
        break;
      case TimerRunState.completed:
        ringColor = colorScheme.secondary;
        statusLabel = isShuttleMode ? '往返完成' : '打卡完成';
        statusColor = colorScheme.secondary;
        break;
    }

    final formattedTime = DurationFormatter.formatCountdown(displaySeconds);
    final isHoursVisible = displaySeconds >= 3600;
    final hasShuttlePhaseTitle =
        isShuttleMode &&
        activePhaseTitle != null &&
        activePhaseTitle!.isNotEmpty;
    final timeFontSize = hasShuttlePhaseTitle
        ? (isHoursVisible ? 38.0 : 44.0)
        : (isHoursVisible ? 42.0 : 52.0);
    final canTapRing =
        (state == TimerRunState.idle || state == TimerRunState.completed) &&
        onTapWhenIdle != null;

    final Widget subInfo;
    if (isShuttleMode) {
      subInfo = _buildShuttleSubInfo(theme, colorScheme);
    } else if (state == TimerRunState.running && estimatedEndTime != null) {
      subInfo = Column(
        key: const ValueKey('running_subinfo'),
        mainAxisSize: MainAxisSize.min,
        children: [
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
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            child: Text(
              WorkoutCalculator.activePhaseTip(progress),
              key: ValueKey(WorkoutCalculator.activePhaseTip(progress)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    } else if (state == TimerRunState.idle) {
      subInfo = Text(
        '点击圆环自定义时长',
        key: const ValueKey('idle_subinfo'),
        style: theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      );
    } else {
      subInfo = Text(
        '目标 ${DurationFormatter.formatHumanDuration(plannedSeconds)}',
        key: ValueKey('goal_$plannedSeconds'),
        style: theme.textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      );
    }

    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 280.0;
          final size = math.min(maxWidth, 232.0).clamp(192.0, 232.0);

          return BouncyPress(
            enabled: canTapRing,
            pressedScale: 0.97,
            child: AnimatedScale(
              scale: state == TimerRunState.completed ? 1.03 : 1.0,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: canTapRing ? onTapWhenIdle : null,
                  borderRadius: BorderRadius.circular(size / 2),
                  child: SizedBox(
                    width: size,
                    height: size,
                    child: _SmoothRingTransition(
                      progress: progress,
                      progressListenable: progressListenable,
                      plannedSeconds: plannedSeconds,
                      isRunning: state == TimerRunState.running,
                      isPaused: state == TimerRunState.paused,
                      trackColor: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.75,
                      ),
                      ringColor: ringColor,
                      isCompleted: state == TimerRunState.completed,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                transitionBuilder: (child, anim) {
                                  return FadeTransition(
                                    opacity: anim,
                                    child: ScaleTransition(
                                      scale: Tween<double>(
                                        begin: 0.92,
                                        end: 1.0,
                                      ).animate(anim),
                                      child: child,
                                    ),
                                  );
                                },
                                child: AnimatedContainer(
                                  key: ValueKey(statusLabel),
                                  duration: const Duration(milliseconds: 220),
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
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: statusColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ),
                              SizedBox(height: hasShuttlePhaseTitle ? 6 : 10),
                              if (hasShuttlePhaseTitle) ...[
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  child: Text(
                                    activePhaseTitle!,
                                    key: ValueKey(
                                      'shuttle_phase_$activePhaseTitle',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                              ],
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
                              SizedBox(height: hasShuttlePhaseTitle ? 4 : 8),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: subInfo,
                              ),
                            ],
                          ),
                        ),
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

  Widget _buildShuttleSubInfo(ThemeData theme, ColorScheme colorScheme) {
    final nextText = nextPhaseSummary?.trim() ?? '';
    final elapsedText = totalElapsedSeconds > 0
        ? '累计 ${DurationFormatter.formatHumanDuration(totalElapsedSeconds)}'
        : '';

    return Column(
      key: ValueKey('shuttle_subinfo_${state.name}_$nextText'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (nextText.isNotEmpty && state != TimerRunState.completed)
          Text(
            nextText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        if (state == TimerRunState.idle)
          Text(
            '点击圆环配置阶段',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          )
        else if (elapsedText.isNotEmpty)
          Text(
            elapsedText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

class _SmoothRingTransition extends StatefulWidget {
  const _SmoothRingTransition({
    required this.progress,
    required this.progressListenable,
    required this.plannedSeconds,
    required this.isRunning,
    required this.isPaused,
    required this.trackColor,
    required this.ringColor,
    required this.isCompleted,
    required this.child,
  });

  final double progress;
  final ValueListenable<double>? progressListenable;
  final int plannedSeconds;
  final bool isRunning;
  final bool isPaused;
  final Color trackColor;
  final Color ringColor;
  final bool isCompleted;
  final Widget child;

  @override
  State<_SmoothRingTransition> createState() => _SmoothRingTransitionState();
}

class _SmoothRingTransitionState extends State<_SmoothRingTransition>
    with TickerProviderStateMixin {
  late final AnimationController _progressController;
  late final AnimationController _colorController;
  late final ValueNotifier<double> _renderedProgress;

  late double _fromProgress;
  late double _toProgress;
  late Curve _progressCurve;
  late double _lastInputTarget;
  late Color _fromColor;
  late Color _toColor;

  @override
  void initState() {
    super.initState();
    final initial = (widget.progressListenable?.value ?? widget.progress)
        .clamp(0.0, 1.0);
    _fromProgress = initial;
    _toProgress = initial;
    _lastInputTarget = initial;
    _progressCurve = Curves.linear;
    _renderedProgress = ValueNotifier<double>(initial);
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..value = 1.0;
    _progressController.addListener(_onProgressFrame);

    _fromColor = widget.ringColor;
    _toColor = widget.ringColor;
    _colorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..value = 1.0;

    widget.progressListenable?.addListener(_onExternalProgressChanged);
  }

  @override
  void didUpdateWidget(covariant _SmoothRingTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.progressListenable != oldWidget.progressListenable) {
      oldWidget.progressListenable?.removeListener(_onExternalProgressChanged);
      widget.progressListenable?.addListener(_onExternalProgressChanged);
    }

    final nextTarget = (widget.progressListenable?.value ?? widget.progress)
        .clamp(0.0, 1.0);
    final phaseChanged =
        widget.plannedSeconds != oldWidget.plannedSeconds ||
        widget.isCompleted != oldWidget.isCompleted;
    final stateStarted = !oldWidget.isRunning && widget.isRunning;
    final stateEnded = oldWidget.isRunning && !widget.isRunning;

    if (phaseChanged || stateEnded) {
      _applyProgressTarget(nextTarget, forceUpdate: true);
    } else if (stateStarted) {
      _startContinuousSweep(nextTarget);
    } else if (widget.progress != oldWidget.progress) {
      _applyProgressTarget(nextTarget);
    }

    if (widget.ringColor != oldWidget.ringColor) {
      _fromColor = _currentColor();
      _toColor = widget.ringColor;
      _colorController.forward(from: 0.0);
    }
  }

  void _onExternalProgressChanged() {
    final value = widget.progressListenable?.value;
    if (value == null) return;
    _applyProgressTarget(value);
  }

  void _onProgressFrame() {
    final t = _progressCurve.transform(_progressController.value);
    _renderedProgress.value =
        (_fromProgress + (_toProgress - _fromProgress) * t).clamp(0.0, 1.0);
  }

  void _animateProgress({
    required double from,
    required double to,
    required Duration duration,
    required Curve curve,
  }) {
    if ((to - from).abs() < 1e-7) {
      _progressController.stop();
      _renderedProgress.value = to;
      return;
    }
    _fromProgress = from;
    _toProgress = to;
    _progressCurve = curve;
    _progressController.duration = duration;
    _progressController.forward(from: 0.0);
  }

  ({double to, Duration duration, double backwardTolerance})
  _computeRunningSweep(double current, double target) {
    final planned = widget.plannedSeconds;
    final leadSeconds = math.min(0.26, math.max(0.12, planned * 0.14));
    final desiredStep = leadSeconds / planned;
    final backwardTolerance = math.max(0.005, desiredStep * 1.15);
    final rawLookAhead = target - desiredStep;
    if (rawLookAhead <= 0.0) {
      final remainingSec = (current * planned).clamp(0.016, 0.26);
      return (
        to: 0.0,
        duration: Duration(
          milliseconds: math.max(16, (remainingSec * 1000).round()),
        ),
        backwardTolerance: backwardTolerance,
      );
    }
    final clampedTo = math.min(current, rawLookAhead).clamp(0.0, 1.0);
    final actualSec = ((current - clampedTo) * planned).clamp(0.016, 0.26);
    return (
      to: clampedTo,
      duration: Duration(
        milliseconds: math.max(16, (actualSec * 1000).round()),
      ),
      backwardTolerance: backwardTolerance,
    );
  }

  void _startContinuousSweep(double target) {
    _lastInputTarget = target;
    if (!widget.isRunning || widget.plannedSeconds <= 0) {
      _applyProgressTarget(target, forceUpdate: true);
      return;
    }
    final current = _renderedProgress.value;
    final sweep = _computeRunningSweep(current, target);
    _animateProgress(
      from: current,
      to: sweep.to,
      duration: sweep.duration,
      curve: Curves.linear,
    );
  }

  void _applyProgressTarget(double rawTarget, {bool forceUpdate = false}) {
    final target = rawTarget.clamp(0.0, 1.0);
    final inputChanged = (target - _lastInputTarget).abs() >= 1e-7;
    if (!forceUpdate && !inputChanged) return;
    _lastInputTarget = target;

    final current = _renderedProgress.value;
    if (widget.isRunning && widget.plannedSeconds > 0 && !forceUpdate) {
      // Countdown progress moves monotonically downward from 1.0 -> 0.0.
      final sweep = _computeRunningSweep(current, target);
      final delta = current - target;
      if (delta < -sweep.backwardTolerance || delta > 0.05) {
        _animateProgress(
          from: current,
          to: target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      _animateProgress(
        from: current,
        to: sweep.to,
        duration: sweep.duration,
        curve: Curves.linear,
      );
      return;
    }

    if (widget.isPaused &&
        !forceUpdate &&
        (target - current).abs() < 1e-4) {
      _progressController.stop();
      return;
    }

    _animateProgress(
      from: current,
      to: target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  Color _currentColor() {
    final t = Curves.easeOutCubic.transform(_colorController.value);
    return Color.lerp(_fromColor, _toColor, t) ?? _toColor;
  }

  @override
  void dispose() {
    widget.progressListenable?.removeListener(_onExternalProgressChanged);
    _progressController.dispose();
    _colorController.dispose();
    _renderedProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _colorController,
        child: widget.child,
        builder: (context, child) {
          return CustomPaint(
            painter: _RingPainter(
              progressListenable: _renderedProgress,
              trackColor: widget.trackColor,
              progressColor: _currentColor(),
              isCompleted: widget.isCompleted,
            ),
            child: child,
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progressListenable,
    required this.trackColor,
    required this.progressColor,
    required this.isCompleted,
  }) : super(repaint: progressListenable);

  final ValueListenable<double> progressListenable;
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

    final clamped = progressListenable.value.clamp(0.0, 1.0);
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
    return oldDelegate.progressListenable != progressListenable ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.isCompleted != isCompleted;
  }
}
