import 'package:flutter/material.dart';

import 'timer_record.dart';

enum WorkoutBadgeId {
  firstWorkout,
  streak3,
  streak7,
  total60m,
  total300m,
  endurance30m,
  earlyBird,
  tenCompleted,
}

@immutable
class WorkoutBadge {
  const WorkoutBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.unlocked,
    required this.currentProgress,
    required this.targetProgress,
    required this.unitLabel,
  });

  final WorkoutBadgeId id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final bool unlocked;
  final int currentProgress;
  final int targetProgress;
  final String unitLabel;

  double get progressRatio => targetProgress <= 0
      ? 1.0
      : (currentProgress / targetProgress).clamp(0.0, 1.0);

  Color adaptiveColor(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return Color.lerp(color, Colors.white, 0.35) ?? color;
    }
    return color;
  }
}

@immutable
class WorkoutLevelInfo {
  const WorkoutLevelInfo({
    required this.level,
    required this.title,
    required this.totalXp,
    required this.currentLevelMinXp,
    required this.nextLevelMinXp,
  });

  final int level;
  final String title;
  final int totalXp;
  final int currentLevelMinXp;
  final int? nextLevelMinXp;

  double get progress {
    final next = nextLevelMinXp;
    if (next == null || next <= currentLevelMinXp) return 1.0;
    return ((totalXp - currentLevelMinXp) / (next - currentLevelMinXp)).clamp(
      0.0,
      1.0,
    );
  }

  int get xpToNextLevel {
    final next = nextLevelMinXp;
    if (next == null) return 0;
    return (next - totalXp).clamp(0, next);
  }
}

@immutable
class DailyCheckinDay {
  const DailyCheckinDay({
    required this.date,
    required this.totalSeconds,
    required this.sessionCount,
    required this.goalMet,
  });

  final DateTime date;
  final int totalSeconds;
  final int sessionCount;
  final bool goalMet;

  bool get hasWorkout => sessionCount > 0;
}

@immutable
class WorkoutSummary {
  const WorkoutSummary({
    required this.dailyGoalMinutes,
    required this.todaySeconds,
    required this.todaySessionCount,
    required this.todayGoalMet,
    required this.currentStreak,
    required this.longestStreak,
    required this.totalCheckedDays,
    required this.levelInfo,
    required this.badges,
    required this.recent28Days,
  });

  final int dailyGoalMinutes;
  final int todaySeconds;
  final int todaySessionCount;
  final bool todayGoalMet;
  final int currentStreak;
  final int longestStreak;
  final int totalCheckedDays;
  final WorkoutLevelInfo levelInfo;
  final List<WorkoutBadge> badges;
  final List<DailyCheckinDay> recent28Days;

  int get unlockedBadgeCount => badges.where((b) => b.unlocked).length;

  double get todayGoalProgress {
    final targetSeconds = dailyGoalMinutes * 60;
    if (targetSeconds <= 0) return 1.0;
    return (todaySeconds / targetSeconds).clamp(0.0, 1.0);
  }
}

@immutable
class WorkoutReward {
  const WorkoutReward({
    required this.record,
    required this.earnedXp,
    required this.newlyUnlockedBadges,
    required this.goalJustReached,
    required this.currentStreak,
    required this.encouragement,
  });

  final TimerRecord record;
  final int earnedXp;
  final List<WorkoutBadge> newlyUnlockedBadges;
  final bool goalJustReached;
  final int currentStreak;
  final String encouragement;
}

class WorkoutCalculator {
  const WorkoutCalculator._();

  static const List<({int minXp, int level, String title})> _levelTiers = [
    (minXp: 0, level: 1, title: '热身萌新'),
    (minXp: 100, level: 2, title: '活力起步'),
    (minXp: 300, level: 3, title: '坚持达人'),
    (minXp: 700, level: 4, title: '燃脂先锋'),
    (minXp: 1500, level: 5, title: '运动健将'),
    (minXp: 3000, level: 6, title: '自律大师'),
    (minXp: 6000, level: 7, title: '传奇行者'),
  ];

  static const List<String> dailyQuotes = [
    '每一次出汗，都是身体在感谢你的坚持。',
    '不必等到状态完美才出发，动起来状态自然来。',
    '今天的 15 分钟，是送给明天更好的自己。',
    '自律不是苦行，而是对健康生活的热爱。',
    '哪怕只坚持一组，也胜过原地犹豫的百次念头。',
    '心跳加速的时刻，多巴胺正在悄悄为你充电。',
    '进步从不喧哗，它藏在一天天的打卡记录里。',
  ];

  static int xpForRecord(TimerRecord record) {
    final minutesXp = (record.actualDurationSeconds / 60).ceil().clamp(1, 999) * 10;
    final completionBonus =
        record.status == TimerRecordStatus.completed ? 20 : 0;
    return minutesXp + completionBonus;
  }

  static WorkoutLevelInfo computeLevel(List<TimerRecord> records) {
    var totalXp = 0;
    for (final record in records) {
      totalXp += xpForRecord(record);
    }

    var currentTier = _levelTiers.first;
    int? nextMinXp;

    for (var i = 0; i < _levelTiers.length; i++) {
      final tier = _levelTiers[i];
      if (totalXp >= tier.minXp) {
        currentTier = tier;
        nextMinXp = i + 1 < _levelTiers.length ? _levelTiers[i + 1].minXp : null;
      } else {
        break;
      }
    }

    return WorkoutLevelInfo(
      level: currentTier.level,
      title: currentTier.title,
      totalXp: totalXp,
      currentLevelMinXp: currentTier.minXp,
      nextLevelMinXp: nextMinXp,
    );
  }

  static DateTime _dayKey(DateTime dt) => DateTime.utc(dt.year, dt.month, dt.day);

  static WorkoutSummary computeSummary({
    required List<TimerRecord> records,
    required int dailyGoalMinutes,
    required DateTime now,
  }) {
    final safeGoal = dailyGoalMinutes.clamp(5, 240);
    final goalSeconds = safeGoal * 60;
    final todayKey = _dayKey(now);

    final secondsByDay = <DateTime, int>{};
    final countByDay = <DateTime, int>{};

    var totalSeconds = 0;
    var completedCount = 0;
    var maxCompletedSingleSeconds = 0;
    var hasEarlyBird = false;

    for (final record in records) {
      totalSeconds += record.actualDurationSeconds;
      if (record.status == TimerRecordStatus.completed) {
        completedCount++;
        if (record.actualDurationSeconds > maxCompletedSingleSeconds) {
          maxCompletedSingleSeconds = record.actualDurationSeconds;
        }
      }
      final hour = record.endedAt.hour;
      if (hour >= 5 && hour < 9) {
        hasEarlyBird = true;
      }

      final key = _dayKey(record.endedAt);
      secondsByDay[key] = (secondsByDay[key] ?? 0) + record.actualDurationSeconds;
      countByDay[key] = (countByDay[key] ?? 0) + 1;
    }

    final todaySeconds = secondsByDay[todayKey] ?? 0;
    final todaySessionCount = countByDay[todayKey] ?? 0;
    final todayGoalMet = todaySeconds >= goalSeconds;

    final sortedDays = countByDay.keys.toList()..sort();
    var longestStreak = 0;
    var run = 0;
    DateTime? prevDay;
    for (final day in sortedDays) {
      if (prevDay != null && day.difference(prevDay).inDays == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > longestStreak) {
        longestStreak = run;
      }
      prevDay = day;
    }

    var currentStreak = 0;
    var cursor = countByDay.containsKey(todayKey)
        ? todayKey
        : todayKey.subtract(const Duration(days: 1));
    while (countByDay.containsKey(cursor)) {
      currentStreak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    final recent28Days = List<DailyCheckinDay>.generate(28, (index) {
      final offset = 27 - index;
      final utcDate = todayKey.subtract(Duration(days: offset));
      final sec = secondsByDay[utcDate] ?? 0;
      final cnt = countByDay[utcDate] ?? 0;
      return DailyCheckinDay(
        date: DateTime(utcDate.year, utcDate.month, utcDate.day),
        totalSeconds: sec,
        sessionCount: cnt,
        goalMet: sec >= goalSeconds,
      );
    });

    final totalMinutes = totalSeconds ~/ 60;
    final bestStreakEver =
        longestStreak > currentStreak ? longestStreak : currentStreak;

    final badges = <WorkoutBadge>[
      WorkoutBadge(
        id: WorkoutBadgeId.firstWorkout,
        title: '初次流汗',
        description: '完成第 1 次运动计时打卡',
        icon: Icons.directions_run_rounded,
        color: const Color(0xFF2563EB),
        unlocked: records.isNotEmpty,
        currentProgress: records.isNotEmpty ? 1 : 0,
        targetProgress: 1,
        unitLabel: '次',
      ),
      WorkoutBadge(
        id: WorkoutBadgeId.streak3,
        title: '三日连胜',
        description: '连续 3 天保持运动打卡',
        icon: Icons.local_fire_department_rounded,
        color: const Color(0xFF1D4ED8),
        unlocked: bestStreakEver >= 3,
        currentProgress: bestStreakEver.clamp(0, 3),
        targetProgress: 3,
        unitLabel: '天',
      ),
      WorkoutBadge(
        id: WorkoutBadgeId.streak7,
        title: '自律一周',
        description: '连续 7 天完成运动打卡',
        icon: Icons.whatshot_rounded,
        color: const Color(0xFF0284C7),
        unlocked: bestStreakEver >= 7,
        currentProgress: bestStreakEver.clamp(0, 7),
        targetProgress: 7,
        unitLabel: '天',
      ),
      WorkoutBadge(
        id: WorkoutBadgeId.total60m,
        title: '一小时达人',
        description: '累计运动时长达到 60 分钟',
        icon: Icons.bolt_rounded,
        color: const Color(0xFF0EA5E9),
        unlocked: totalMinutes >= 60,
        currentProgress: totalMinutes.clamp(0, 60),
        targetProgress: 60,
        unitLabel: '分钟',
      ),
      WorkoutBadge(
        id: WorkoutBadgeId.total300m,
        title: '燃脂先锋',
        description: '累计运动时长达到 300 分钟',
        icon: Icons.fitness_center_rounded,
        color: const Color(0xFF0891B2),
        unlocked: totalMinutes >= 300,
        currentProgress: totalMinutes.clamp(0, 300),
        targetProgress: 300,
        unitLabel: '分钟',
      ),
      WorkoutBadge(
        id: WorkoutBadgeId.endurance30m,
        title: '耐力挑战',
        description: '单次完整完成 30 分钟以上运动',
        icon: Icons.timer_rounded,
        color: const Color(0xFF3B82F6),
        unlocked: maxCompletedSingleSeconds >= 1800,
        currentProgress: (maxCompletedSingleSeconds ~/ 60).clamp(0, 30),
        targetProgress: 30,
        unitLabel: '分钟',
      ),
      WorkoutBadge(
        id: WorkoutBadgeId.earlyBird,
        title: '晨练唤醒',
        description: '在早上 5:00～9:00 完成运动打卡',
        icon: Icons.wb_sunny_rounded,
        color: const Color(0xFF0369A1),
        unlocked: hasEarlyBird,
        currentProgress: hasEarlyBird ? 1 : 0,
        targetProgress: 1,
        unitLabel: '次',
      ),
      WorkoutBadge(
        id: WorkoutBadgeId.tenCompleted,
        title: '十全十美',
        description: '累计完整完成 10 次运动倒计时',
        icon: Icons.emoji_events_rounded,
        color: const Color(0xFF4361EE),
        unlocked: completedCount >= 10,
        currentProgress: completedCount.clamp(0, 10),
        targetProgress: 10,
        unitLabel: '次',
      ),
    ];

    return WorkoutSummary(
      dailyGoalMinutes: safeGoal,
      todaySeconds: todaySeconds,
      todaySessionCount: todaySessionCount,
      todayGoalMet: todayGoalMet,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      totalCheckedDays: countByDay.length,
      levelInfo: computeLevel(records),
      badges: badges,
      recent28Days: recent28Days,
    );
  }

  static String buildEncouragement({
    required TimerRecord record,
    required WorkoutSummary summary,
    required bool goalJustReached,
    required List<WorkoutBadge> newlyUnlockedBadges,
  }) {
    if (newlyUnlockedBadges.isNotEmpty) {
      if (newlyUnlockedBadges.length > 1) {
        return '一次解锁「${newlyUnlockedBadges.first.title}」等 ${newlyUnlockedBadges.length} 项成就！你的坚持正在发光。';
      }
      return '解锁新成就「${newlyUnlockedBadges.first.title}」！你的每一次坚持都在发光。';
    }
    if (goalJustReached) {
      return '今日 ${summary.dailyGoalMinutes} 分钟打卡目标已达成！多巴胺正在为你欢呼。';
    }
    if (record.status == TimerRecordStatus.earlyCompleted) {
      return '动起来就胜过一切犹豫！这次运动已为身体充能。';
    }
    if (summary.currentStreak >= 7) {
      return '连续打卡第 ${summary.currentStreak} 天！自律已经成为你的超能力。';
    }
    if (summary.currentStreak >= 3) {
      return '连续打卡 ${summary.currentStreak} 天，节奏超稳，继续保持这股冲劲！';
    }
    if (record.actualDurationSeconds >= 1800) {
      return '整整 ${record.actualDurationSeconds ~/ 60} 分钟的高能耐力输出，给自己点个大大的赞！';
    }
    if (summary.todaySessionCount == 1 && summary.totalCheckedDays == 1) {
      return '迈出运动第一步最了不起！期待看到你明天的打卡记录。';
    }
    return '漂亮完成「${record.title}」！稳稳迈向更强更好的自己。';
  }

  static String activePhaseTip(double progress) {
    if (progress > 0.72) {
      return '起势热身中，调整呼吸节奏';
    }
    if (progress > 0.35) {
      return '状态正好，保持专注与核心稳定';
    }
    return '最后冲刺阶段，坚持就是胜利！';
  }
}
