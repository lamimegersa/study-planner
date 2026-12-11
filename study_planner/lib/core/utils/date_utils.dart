import 'package:intl/intl.dart';

class StudyDateUtils {
  StudyDateUtils._();

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static String isoDayKey(DateTime dt) {
    final d = dateOnly(dt);
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  /// 1-based current plan day clamped at minimum 1.
  static int planDayNumber(DateTime startDate, {DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final start = dateOnly(startDate);
    return today.difference(start).inDays + 1;
  }

  static String formatShortDate(DateTime dt) => DateFormat('MMM d').format(dt);

  static String formatWeekdayShort(DateTime dt) => DateFormat('E').format(dt);

  /// Computes consecutive active study days ending today or yesterday.
  static int computeStreak(Iterable<String> isoDayKeys, {DateTime? now}) {
    final set = isoDayKeys.toSet();
    if (set.isEmpty) return 0;

    var cursor = dateOnly(now ?? DateTime.now());
    if (!set.contains(isoDayKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!set.contains(isoDayKey(cursor))) return 0;
    }

    var streak = 0;
    while (set.contains(isoDayKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}
