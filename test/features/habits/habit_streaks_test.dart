import 'package:flutter_test/flutter_test.dart';
import 'package:consist/features/habits/habit_streaks.dart';

void main() {
  group('HabitStreaks', () {
    test('ignores unscheduled weekdays', () {
      final streak = HabitStreaks.current(
        completedDates: {'2026-12-21', '2026-12-23'},
        scheduledWeekdays: {1, 3, 5},
        today: DateTime(2026, 12, 23),
      );
      expect(streak, 2);
    });

    test('breaks when a scheduled day is missed', () {
      final streak = HabitStreaks.current(
        completedDates: {'2026-12-21', '2026-12-25'},
        scheduledWeekdays: {1, 3, 5},
        today: DateTime(2026, 12, 25),
      );
      expect(streak, 1);
    });

    test('pause dates neither add to nor break a streak', () {
      final streak = HabitStreaks.current(
        completedDates: {'2026-12-21', '2026-12-25'},
        scheduledWeekdays: {1, 3, 5},
        today: DateTime(2026, 12, 25),
        pauses: [
          HabitPausePeriod(
            startedOn: DateTime(2026, 12, 22),
            endedOn: DateTime(2026, 12, 24),
          ),
        ],
      );
      expect(streak, 2);
    });

    test('best streak is calculated across all recorded scheduled days', () {
      final best = HabitStreaks.best(
        completedDates: {'2026-12-14', '2026-12-16', '2026-12-18', '2026-12-21'},
        scheduledWeekdays: {1, 3, 5},
      );
      expect(best, 4);
    });
  });
}
