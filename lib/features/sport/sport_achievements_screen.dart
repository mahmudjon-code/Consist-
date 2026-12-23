import 'package:flutter/material.dart';

import 'sport_repository.dart';

class SportAchievementsScreen extends StatelessWidget {
  const SportAchievementsScreen({super.key, required this.data, required this.isRussian});

  final SportData data;
  final bool isRussian;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final exercises = {for (final item in data.exercises) item.id: item};
    final pushups = data.allEntries
        .where((entry) =>
            entry.exerciseId == 'pushups' &&
            exercises[entry.exerciseId]?.usesReps == true)
        .fold<double>(0, (sum, entry) => sum + entry.amount);
    final totalReps = data.allEntries
        .where((entry) => exercises[entry.exerciseId]?.usesReps == true)
        .fold<double>(0, (sum, entry) => sum + entry.amount);
    final activeDays = data.allEntries.map((entry) => entry.date).toSet().length;
    final totalTimedTests = data.timedRecords.length;
    final totalMinutes = data.allEntries
        .where((entry) => exercises[entry.exerciseId]?.usesMinutes == true)
        .fold<double>(0, (sum, entry) => sum + entry.amount);

    final achievements = <_Achievement>[
      _Achievement('Первый шаг', 'First step', 'Сохрани первую тренировку', 'Save your first workout', Icons.flag_rounded, 1, data.allEntries.isNotEmpty ? 1 : 0),
      _Achievement('100 отжиманий', '100 push-ups', 'Набери 100 отжиманий суммарно', 'Complete 100 push-ups in total', Icons.fitness_center_rounded, 100, pushups),
      _Achievement('500 отжиманий', '500 push-ups', 'Набери 500 отжиманий суммарно', 'Complete 500 push-ups in total', Icons.fitness_center_rounded, 500, pushups),
      _Achievement('1000 отжиманий', '1000 push-ups', 'Набери 1000 отжиманий суммарно', 'Complete 1,000 push-ups in total', Icons.military_tech_rounded, 1000, pushups),
      _Achievement('100 повторений', '100 repetitions', 'Набери 100 повторений во всех упражнениях', 'Complete 100 repetitions across exercises', Icons.repeat_rounded, 100, totalReps),
      _Achievement('500 повторений', '500 repetitions', 'Набери 500 повторений во всех упражнениях', 'Complete 500 repetitions across exercises', Icons.repeat_rounded, 500, totalReps),
      _Achievement('1000 повторений', '1000 repetitions', 'Набери 1000 повторений во всех упражнениях', 'Complete 1,000 repetitions across exercises', Icons.workspace_premium_rounded, 1000, totalReps),
      _Achievement('3 активных дня', '3 active days', 'Тренируйся в три разных дня', 'Train on three different days', Icons.calendar_month_rounded, 3, activeDays.toDouble()),
      _Achievement('10 активных дней', '10 active days', 'Тренируйся в десять разных дней', 'Train on ten different days', Icons.local_fire_department_rounded, 10, activeDays.toDouble()),
      _Achievement('Первый тест', 'First timed test', 'Сохрани первый результат на время', 'Save your first timed test', Icons.timer_rounded, 1, totalTimedTests.toDouble()),
      _Achievement('10 тестов', '10 timed tests', 'Сохрани десять результатов на время', 'Save ten timed test results', Icons.speed_rounded, 10, totalTimedTests.toDouble()),
      _Achievement('60 минут', '60 minutes', 'Набери час упражнений с таймером', 'Accumulate one hour of timed exercise', Icons.hourglass_bottom_rounded, 60, totalMinutes),
    ];

    final unlocked = achievements.where((item) => item.progress >= item.target).length;
    final isRu = isRussian;

    return Scaffold(
      appBar: AppBar(title: Text(isRu ? 'Достижения' : 'Achievements')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(Icons.emoji_events_rounded, color: colors.onPrimaryContainer, size: 34),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isRu ? 'Открыто достижений' : 'Achievements unlocked',
                          style: TextStyle(color: colors.onPrimaryContainer, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text('$unlocked / ${achievements.length}',
                          style: TextStyle(color: colors.onPrimaryContainer, fontSize: 25, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (final item in achievements)
            _AchievementTile(item: item, isRussian: isRu),
        ],
      ),
    );
  }
}

class _Achievement {
  const _Achievement(
    this.titleRu,
    this.titleEn,
    this.descriptionRu,
    this.descriptionEn,
    this.icon,
    this.target,
    this.progress,
  );

  final String titleRu;
  final String titleEn;
  final String descriptionRu;
  final String descriptionEn;
  final IconData icon;
  final double target;
  final double progress;
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.item, required this.isRussian});

  final _Achievement item;
  final bool isRussian;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final unlocked = item.progress >= item.target;
    final progress = (item.progress / item.target).clamp(0.0, 1.0).toDouble();
    final current = item.progress >= item.target
        ? item.target.toInt().toString()
        : item.progress.toInt().toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: unlocked ? colors.primary.withOpacity(0.09) : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: unlocked ? colors.primary.withOpacity(0.35) : colors.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: unlocked ? colors.primary.withOpacity(0.14) : colors.surface,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(unlocked ? item.icon : Icons.lock_outline_rounded,
                color: unlocked ? colors.primary : colors.onSurfaceVariant),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isRussian ? item.titleRu : item.titleEn,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(isRussian ? item.descriptionRu : item.descriptionEn,
                    style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12)),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: colors.outlineVariant.withOpacity(0.5),
                  ),
                ),
                const SizedBox(height: 4),
                Text('$current / ${item.target.toInt()}',
                    style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11)),
              ],
            ),
          ),
          if (unlocked) ...[
            const SizedBox(width: 8),
            Icon(Icons.check_circle_rounded, color: colors.primary),
          ],
        ],
      ),
    );
  }
}
