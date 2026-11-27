enum RecordDateFilter {
  all,
  today,
  last7Days;

  String get label {
    switch (this) {
      case RecordDateFilter.all:
        return '全部时间';
      case RecordDateFilter.today:
        return '今天';
      case RecordDateFilter.last7Days:
        return '近7天';
    }
  }
}

enum RecordStatusFilter {
  all,
  completed,
  earlyCompleted;

  String get label {
    switch (this) {
      case RecordStatusFilter.all:
        return '全部状态';
      case RecordStatusFilter.completed:
        return '已完成';
      case RecordStatusFilter.earlyCompleted:
        return '提前结束';
    }
  }
}

class DurationFormatter {
  const DurationFormatter._();

  static String formatCountdown(int totalSeconds) {
    final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final seconds = safeSeconds % 60;

    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  static String formatHumanDuration(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    if (safe == 0) return '0秒';

    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;

    final buffer = StringBuffer();
    if (hours > 0) buffer.write('$hours小时');
    if (minutes > 0) buffer.write('$minutes分钟');
    if (seconds > 0) buffer.write('$seconds秒');
    return buffer.toString();
  }

  static String formatClockTime(DateTime dateTime) {
    final hh = dateTime.hour.toString().padLeft(2, '0');
    final mm = dateTime.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatDateTimeRange(
    DateTime startedAt,
    DateTime endedAt, {
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    // Compare calendar days in UTC to avoid 23h/25h DST boundary shifts.
    final startDate = DateTime.utc(
      startedAt.year,
      startedAt.month,
      startedAt.day,
    );
    final today = DateTime.utc(reference.year, reference.month, reference.day);
    final diffDays = today.difference(startDate).inDays;

    final String dayPrefix;
    if (diffDays == 0) {
      dayPrefix = '今天';
    } else if (diffDays == 1) {
      dayPrefix = '昨天';
    } else if (startedAt.year == reference.year) {
      dayPrefix =
          '${startedAt.month.toString().padLeft(2, '0')}-${startedAt.day.toString().padLeft(2, '0')}';
    } else {
      dayPrefix =
          '${startedAt.year}-${startedAt.month.toString().padLeft(2, '0')}-${startedAt.day.toString().padLeft(2, '0')}';
    }

    return '$dayPrefix ${formatClockTime(startedAt)} - ${formatClockTime(endedAt)}';
  }
}
