/// Schedule-aware habit streak calculation.
///
/// A streak advances only on scheduled weekdays. Unscheduled days and dates
/// covered by a recorded pause do not break or increase the streak.
class HabitPausePeriod {
  const HabitPausePeriod({required this.startedOn, this.endedOn});

  final DateTime startedOn;
  /// Inclusive. A null end date means the pause is still active.
  final DateTime? endedOn;

  bool contains(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final start = DateTime(startedOn.year, startedOn.month, startedOn.day);
    final end = endedOn == null
        ? DateTime.now()
        : DateTime(endedOn!.year, endedOn!.month, endedOn!.day);
    return !day.isBefore(start) && !day.isAfter(end);
  }
}

class HabitStreaks {
  const HabitStreaks._();

  static int current({
    required Set<String> completedDates,
    required Set<int> scheduledWeekdays,
    required DateTime today,
    List<HabitPausePeriod> pauses = const [],
  }) {
    if (completedDates.isEmpty || scheduledWeekdays.isEmpty) return 0;
    final completed = completedDates.map(_parseDate).whereType<DateTime>().toSet();
    if (completed.isEmpty) return 0;

    final first = completed.reduce((a, b) => a.isBefore(b) ? a : b);
    final end = _date(today);
    if (first.isAfter(end)) return 0;

    var streak = 0;
    for (var day = first; !day.isAfter(end); day = day.add(const Duration(days: 1))) {
      if (_isPaused(day, pauses) || !scheduledWeekdays.contains(day.weekday)) {
        continue;
      }
      if (completed.contains(day)) {
        streak++;
      } else {
        streak = 0;
      }
    }
    return streak;
  }

  static int best({
    required Set<String> completedDates,
    required Set<int> scheduledWeekdays,
    List<HabitPausePeriod> pauses = const [],
  }) {
    if (completedDates.isEmpty || scheduledWeekdays.isEmpty) return 0;
    final completed = completedDates.map(_parseDate).whereType<DateTime>().toSet();
    if (completed.isEmpty) return 0;

    final first = completed.reduce((a, b) => a.isBefore(b) ? a : b);
    final last = completed.reduce((a, b) => a.isAfter(b) ? a : b);
    var streak = 0;
    var record = 0;
    for (var day = first; !day.isAfter(last); day = day.add(const Duration(days: 1))) {
      if (_isPaused(day, pauses) || !scheduledWeekdays.contains(day.weekday)) {
        continue;
      }
      if (completed.contains(day)) {
        streak++;
        if (streak > record) record = streak;
      } else {
        streak = 0;
      }
    }
    return record;
  }

  static bool _isPaused(DateTime date, List<HabitPausePeriod> pauses) =>
      pauses.any((period) => period.contains(date));

  static DateTime _date(DateTime value) => DateTime(value.year, value.month, value.day);

  static DateTime? _parseDate(String value) {
    final parts = value.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    try {
      return DateTime(year, month, day);
    } on ArgumentError {
      return null;
    }
  }
}
