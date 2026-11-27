import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/workout_stats.dart';
import '../utils/duration_formatter.dart';

class WorkoutCelebrationDialog extends StatefulWidget {
  const WorkoutCelebrationDialog({
    super.key,
    required this.reward,
    required this.onAcknowledge,
    required this.onRestart,
    required this.onQuickRest,
  });

  final WorkoutReward reward;
  final VoidCallback onAcknowledge;
  final VoidCallback onRestart;
  final VoidCallback onQuickRest;

  @override
  State<WorkoutCelebrationDialog> createState() =>
      _WorkoutCelebrationDialogState();
}

class _WorkoutCelebrationDialogState extends State<WorkoutCelebrationDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _confettiController;
  late final List<_ConfettiPiece> _pieces;

  @override
  void initState() {
    super.initState();
    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();

    final rng = math.Random(42);
    const palette = [
      Color(0xFFF97316),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFF3B82F6),
      Color(0xFFEC4899),
    ];
    _pieces = List.generate(26, (index) {
      final angle = -math.pi + (rng.nextDouble() * math.pi);
      return _ConfettiPiece(
        angle: angle,
        speed: 80 + rng.nextDouble() * 140,
        size: 5 + rng.nextDouble() * 5,
        color: palette[index % palette.length],
        spin: (rng.nextDouble() - 0.5) * 8,
      );
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final reward = widget.reward;
    final record = reward.record;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _confettiController,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _ConfettiPainter(
                        progress: _confettiController.value,
                        pieces: _pieces,
                      ),
                    );
                  },
                ),
              ),
            ),
            SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          colorScheme.primary,
                          colorScheme.secondary,
                        ],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      reward.goalJustReached
                          ? Icons.emoji_events_rounded
                          : Icons.local_fire_department_rounded,
                      size: 32,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    reward.goalJustReached ? '今日目标达成！' : '运动打卡成功！',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '“${record.title}” 完成 ${DurationFormatter.formatHumanDuration(record.actualDurationSeconds)}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _RewardBadgeChip(
                        icon: Icons.bolt_rounded,
                        label: '+${reward.earnedXp} XP',
                        color: colorScheme.primary,
                      ),
                      _RewardBadgeChip(
                        icon: Icons.local_fire_department_rounded,
                        label: '连胜 ${reward.currentStreak} 天',
                        color: Colors.deepOrange,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer.withValues(
                        alpha: 0.45,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      reward.encouragement,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (reward.newlyUnlockedBadges.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    ...reward.newlyUnlockedBadges.map(
                      (badge) => Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: badge.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: badge.color.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(badge.icon, color: badge.color, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '新解锁成就 · ${badge.title}',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: badge.color,
                                    ),
                                  ),
                                  Text(
                                    badge.description,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        OutlinedButton(
          onPressed: widget.onAcknowledge,
          child: const Text('知道了'),
        ),
        FilledButton.tonalIcon(
          onPressed: widget.onQuickRest,
          icon: const Icon(Icons.self_improvement_rounded, size: 18),
          label: const Text('休息 1 分钟'),
        ),
        FilledButton.icon(
          onPressed: widget.onRestart,
          icon: const Icon(Icons.replay_rounded, size: 18),
          label: const Text('再来一组'),
        ),
      ],
    );
  }
}

class _RewardBadgeChip extends StatelessWidget {
  const _RewardBadgeChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfettiPiece {
  const _ConfettiPiece({
    required this.angle,
    required this.speed,
    required this.size,
    required this.color,
    required this.spin,
  });

  final double angle;
  final double speed;
  final double size;
  final Color color;
  final double spin;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({
    required this.progress,
    required this.pieces,
  });

  final double progress;
  final List<_ConfettiPiece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final origin = Offset(size.width / 2, 32);
    final opacity = (1.0 - progress).clamp(0.0, 1.0);

    for (final piece in pieces) {
      final dx = math.cos(piece.angle) * piece.speed * progress;
      final dy =
          math.sin(piece.angle) * piece.speed * progress +
          180 * progress * progress;
      final pos = origin.translate(dx, dy);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(piece.spin * progress);
      final paint = Paint()..color = piece.color.withValues(alpha: opacity);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: piece.size,
            height: piece.size * 0.55,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
