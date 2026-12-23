import 'package:flutter_test/flutter_test.dart';
import 'package:consist/features/sport/sport_repository.dart';

void main() {
  const exercise = SportExercise(
    id: 'pushups',
    name: 'Push-ups',
    unit: 'reps',
    isCustom: false,
    position: 0,
  );

  const manualEntry = SportEntry(
    id: 1,
    exerciseId: 'pushups',
    date: '2026-12-23',
    amount: 20,
    createdAt: '2026-12-23T10:00:00.000',
  );

  const oneMinuteRecord = SportTimedRecord(
    id: 1,
    exerciseId: 'pushups',
    date: '2026-12-23',
    durationSeconds: 60,
    repetitions: 55,
    createdAt: '2026-12-23T11:00:00.000',
  );

  const thirtySecondRecord = SportTimedRecord(
    id: 2,
    exerciseId: 'pushups',
    date: '2026-12-23',
    durationSeconds: 30,
    repetitions: 10,
    createdAt: '2026-12-23T11:30:00.000',
  );

  const twoMinuteRecord = SportTimedRecord(
    id: 3,
    exerciseId: 'pushups',
    date: '2026-12-23',
    durationSeconds: 120,
    repetitions: 90,
    createdAt: '2026-12-23T11:45:00.000',
  );

  const threeMinuteRecord = SportTimedRecord(
    id: 4,
    exerciseId: 'pushups',
    date: '2026-12-23',
    durationSeconds: 180,
    repetitions: 110,
    createdAt: '2026-12-23T12:00:00.000',
  );

  SportData sampleData() => const SportData(
        exercises: [exercise],
        entries: [manualEntry],
        timedRecords: [
          thirtySecondRecord,
          oneMinuteRecord,
          twoMinuteRecord,
          threeMinuteRecord,
        ],
        today: '2026-12-23',
      );

  test('timed test results are included in daily and weekly totals', () {
    final data = sampleData();

    expect(data.totalForExerciseToday('pushups'), 285);
    expect(data.totalForExerciseLastDays('pushups'), 285);
    expect(data.totalForExercise('pushups'), 285);
    expect(data.todayEntries, hasLength(5));
  });

  test('timed test results are represented once in unified history', () {
    final data = sampleData();
    final timedEntries = data.allEntries
        .where((entry) => entry.durationSeconds != null)
        .toList();

    expect(data.allEntries, hasLength(5));
    expect(timedEntries, hasLength(4));
    expect(timedEntries.map((entry) => entry.durationSeconds).toSet(),
        {30, 60, 120, 180});
    expect(timedEntries.map((entry) => entry.amount).toSet(),
        {10.0, 55.0, 90.0, 110.0});
  });

  test('timed test results contribute to active training days', () {
    final data = sampleData();

    expect(data.activeDaysForExercise('pushups'), 1);
  });
}
