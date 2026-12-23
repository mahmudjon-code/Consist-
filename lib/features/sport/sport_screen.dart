import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import 'sport_provider.dart';
import 'sport_repository.dart';

class SportScreen extends ConsumerStatefulWidget {
  const SportScreen({super.key});

  @override
  ConsumerState<SportScreen> createState() => _SportScreenState();
}

class _SportScreenState extends ConsumerState<SportScreen> {
  final Map<String, TextEditingController> _controllers = {};
  final TextEditingController _exerciseNameController =
      TextEditingController();

  String _newUnit = 'reps';
  String _historyPeriod = 'week';

  Timer? _timer;
  Stopwatch? _stopwatch;
  String? _timerExerciseId;
  int _timerSeconds = 0;
  int _timerTargetSeconds = 0;

  Color get _accent => Theme.of(context).colorScheme.primary;
  Color get _surface => Theme.of(context).colorScheme.surface;
  Color get _card => Theme.of(context).colorScheme.surfaceContainerHighest;
  Color get _border => Theme.of(context).colorScheme.outlineVariant;
  Color get _text => Theme.of(context).colorScheme.onSurface;
  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;

  @override
  void dispose() {
    _timer?.cancel();
    _stopwatch?.stop();

    for (final controller in _controllers.values) {
      controller.dispose();
    }

    _exerciseNameController.dispose();
    super.dispose();
  }

  TextEditingController _controllerFor(String id) {
    return _controllers.putIfAbsent(
      id,
      () => TextEditingController(),
    );
  }

  bool get _ru => ref.read(stringsProvider).ru;

  String _tr(String ru, String en) => _ru ? ru : en;

  String _exerciseName(SportExercise exercise) {
    if (exercise.isCustom) return exercise.name;
    const names = <String, List<String>>{
      'pushups': ['Отжимания', 'Push-ups'],
      'squats': ['Приседания', 'Squats'],
      'halfpush': ['Отжимания с колен', 'Knee push-ups'],
      'dumbbell': ['Подъём гантелей', 'Dumbbell lifts'],
      'plank': ['Планка', 'Plank'],
      'pullups': ['Подтягивания', 'Pull-ups'],
      'lunges': ['Выпады', 'Lunges'],
      'crunches': ['Скручивания', 'Crunches'],
      'burpees': ['Берпи', 'Burpees'],
      'jumping_jacks': ['Прыжки «джампинг-джек»', 'Jumping jacks'],
    };
    final pair = names[exercise.id];
    return pair == null ? exercise.name : pair[_ru ? 0 : 1];
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(stringsProvider);
    final sport = ref.watch(sportProvider);

    return sport.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: _accent),
      ),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, color: _muted, size: 36),
              const SizedBox(height: 12),
              Text(
                tr(context, 'Не удалось загрузить спортивные данные.', 'Could not load workout data.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: _text),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () =>
                    ref.read(sportProvider.notifier).refresh(),
                child: Text(tr(context, 'Повторить', 'Retry')),
              ),
            ],
          ),
        ),
      ),
      data: _buildContent,
    );
  }

  Widget _buildContent(SportData data) {
    final stats = _weeklyStats(data);

    return RefreshIndicator(
      color: _accent,
      onRefresh: () => ref.read(sportProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _header(),
          const SizedBox(height: 20),
          _todaySummary(data),
          const SizedBox(height: 20),
          _weeklyStatistics(stats),
          const SizedBox(height: 20),
          _achievementsPanel(data),
          const SizedBox(height: 26),
          _sectionTitle(tr(context, 'Сегодня', 'Today'), tr(context, 'Твои упражнения', 'Your exercises')),
          const SizedBox(height: 12),
          if (data.exercises.isEmpty)
            _emptyCard(tr(context, 'Пока нет упражнений.', 'No exercises yet.'))
          else
            ...data.exercises.map(
              (exercise) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _exerciseCard(exercise, data),
              ),
            ),
          const SizedBox(height: 22),
          _sectionTitle(tr(context, 'Новое упражнение', 'New exercise'), tr(context, 'Добавь своё упражнение', 'Add your own exercise')),
          const SizedBox(height: 12),
          _addExerciseCard(),
          const SizedBox(height: 28),
          _sectionTitle(tr(context, 'История', 'History'), tr(context, 'Результаты тренировок', 'Workout results')),
          const SizedBox(height: 12),
          _history(data),
        ],
      ),
    );
  }

  Widget _achievementsPanel(SportData data) {
    final exerciseMap = {
      for (final exercise in data.exercises) exercise.id: exercise,
    };
    final totalRepetitions = data.allEntries.fold<double>(0, (sum, entry) {
      final exercise = exerciseMap[entry.exerciseId];
      return sum + (exercise?.usesReps == true ? entry.amount : 0);
    });
    final activeDays = data.allEntries.map((entry) => entry.date).toSet().length;
    final hasTraining = data.allEntries.isNotEmpty;
    final hasTimedTest = data.timedRecords.isNotEmpty;

    Widget achievement({
      required IconData icon,
      required String title,
      required String description,
      required bool unlocked,
    }) {
      return Expanded(
        child: Container(
          constraints: const BoxConstraints(minHeight: 94),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: unlocked ? _accent.withOpacity(0.10) : _card,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: unlocked ? _accent.withOpacity(0.28) : _border,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                unlocked ? icon : Icons.lock_outline_rounded,
                color: unlocked ? _accent : _muted,
                size: 21,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: _text,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          _tr('Достижения', 'Achievements'),
          _tr('Твои спортивные этапы', 'Your fitness milestones'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            achievement(
              icon: Icons.flag_rounded,
              title: _tr('Первый шаг', 'First step'),
              description: _tr('Первая запись о тренировке', 'First workout entry'),
              unlocked: hasTraining,
            ),
            const SizedBox(width: 9),
            achievement(
              icon: Icons.calendar_month_rounded,
              title: _tr('Ритм', 'Consistency'),
              description: _tr('Тренировки в 3 разных дня', 'Train on 3 different days'),
              unlocked: activeDays >= 3,
            ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            achievement(
              icon: Icons.repeat_rounded,
              title: _tr('100 повторений', '100 repetitions'),
              description: _tr('Всего 100 повторений', '100 total repetitions'),
              unlocked: totalRepetitions >= 100,
            ),
            const SizedBox(width: 9),
            achievement(
              icon: Icons.workspace_premium_rounded,
              title: _tr('500 повторений', '500 repetitions'),
              description: _tr('Всего 500 повторений', '500 total repetitions'),
              unlocked: totalRepetitions >= 500,
            ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            achievement(
              icon: Icons.timer_rounded,
              title: _tr('Первый тест', 'First timed test'),
              description: _tr('Сохрани результат на время', 'Save your first timed result'),
              unlocked: hasTimedTest,
            ),
            const SizedBox(width: 9),
            achievement(
              icon: Icons.local_fire_department_rounded,
              title: _tr('10 активных дней', '10 active days'),
              description: _tr('Тренировки в 10 разных дней', 'Train on 10 different days'),
              unlocked: activeDays >= 10,
            ),
          ],
        ),
      ],
    );
  }

  Widget _header() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context, 'Спорт', 'Sport'),
                style: TextStyle(
                  color: _text,
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _formattedDate(DateTime.now()),
                style: TextStyle(
                  color: _muted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: _accent.withOpacity(0.13),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: _accent.withOpacity(0.25),
            ),
          ),
          child: Icon(
            Icons.fitness_center_rounded,
            color: _accent,
            size: 22,
          ),
        ),
      ],
    );
  }

  Widget _todaySummary(SportData data) {
    final totalExercises = data.exercises.length;

    final completedExercises = data.exercises.where((exercise) {
      return data.totalForExerciseToday(exercise.id) > 0;
    }).length;

    final totalEntries = data.todayEntries.length;

    final progress = totalExercises == 0
        ? 0.0
        : completedExercises / totalExercises;

    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _accent.withOpacity(0.20),
            _card,
            _card,
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _accent.withOpacity(0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.bolt_rounded,
                color: _accent,
                size: 19,
              ),
              const SizedBox(width: 7),
              Text(
                tr(context, 'АКТИВНОСТЬ СЕГОДНЯ', 'TODAY\'S ACTIVITY'),
                style: TextStyle(
                  color: _muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$completedExercises',
                style: TextStyle(
                  color: _text,
                  fontSize: 46,
                  height: 0.95,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(
                  left: 8,
                  bottom: 5,
                ),
                child: Text(
                  tr(context, 'из $totalExercises упражнений', 'of $totalExercises exercises'),
                  style: TextStyle(
                    color: _muted,
                    fontSize: 13,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  color: _accent,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: progress,
              backgroundColor: _border.withOpacity(0.6),
              valueColor: AlwaysStoppedAnimation<Color>(_accent),
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                color: _muted,
                size: 15,
              ),
              const SizedBox(width: 6),
              Text(
                tr(context, 'Записей сегодня: $totalEntries', 'Today\'s entries: $totalEntries'),
                style: TextStyle(
                  color: _muted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  _SportWeekStats _weeklyStats(SportData data) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final currentStart = today.subtract(
      Duration(days: today.weekday - 1),
    );

    final previousStart = currentStart.subtract(
      const Duration(days: 7),
    );

    final nextStart = currentStart.add(
      const Duration(days: 7),
    );

    final exerciseMap = {
      for (final exercise in data.exercises) exercise.id: exercise,
    };

    final currentEntries = data.allEntries.where((entry) {
      final date = DateTime.tryParse(entry.date);
      return date != null &&
          !date.isBefore(currentStart) &&
          date.isBefore(nextStart);
    }).toList();

    final previousEntries = data.allEntries.where((entry) {
      final date = DateTime.tryParse(entry.date);
      return date != null &&
          !date.isBefore(previousStart) &&
          date.isBefore(currentStart);
    }).toList();

    double repetitions(List<SportEntry> entries) {
      return entries.fold<double>(0, (sum, entry) {
        final exercise = exerciseMap[entry.exerciseId];

        if (exercise == null || !exercise.usesReps) {
          return sum;
        }

        return sum + entry.amount;
      });
    }

    double minutes(List<SportEntry> entries) {
      return entries.fold<double>(0, (sum, entry) {
        final exercise = exerciseMap[entry.exerciseId];

        if (exercise == null || !exercise.usesMinutes) {
          return sum;
        }

        return sum + entry.amount;
      });
    }

    final currentDays = currentEntries
        .map((entry) => entry.date)
        .toSet()
        .length;

    final previousDays = previousEntries
        .map((entry) => entry.date)
        .toSet()
        .length;

    return _SportWeekStats(
      activeDays: currentDays,
      previousActiveDays: previousDays,
      repetitions: repetitions(currentEntries),
      previousRepetitions: repetitions(previousEntries),
      minutes: minutes(currentEntries),
      previousMinutes: minutes(previousEntries),
    );
  }

  Widget _weeklyStatistics(_SportWeekStats stats) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _sectionTitle(
                tr(context, 'Эта неделя', 'This week'),
                tr(context, 'Твой спортивный прогресс', 'Your fitness progress'),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: _accent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                tr(context, '7 дней', '7 days'),
                style: TextStyle(
                  color: _accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _statCard(
                icon: Icons.calendar_month_rounded,
                label: tr(context, 'Активные дни', 'Active days'),
                value: '${stats.activeDays}',
                unit: tr(context, 'из 7 дней', 'of 7 days'),
                current: stats.activeDays.toDouble(),
                previous: stats.previousActiveDays.toDouble(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statCard(
                icon: Icons.repeat_rounded,
                label: tr(context, 'Повторения', 'Repetitions'),
                value: _compactNumber(stats.repetitions),
                unit: tr(context, 'за неделю', 'this week'),
                current: stats.repetitions,
                previous: stats.previousRepetitions,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _statCard(
          icon: Icons.timer_outlined,
          label: tr(context, 'Время упражнений', 'Exercise time'),
          value: _formatMinutes(stats.minutes),
          unit: tr(context, 'за неделю', 'this week'),
          current: stats.minutes,
          previous: stats.previousMinutes,
          fullWidth: true,
        ),
        const SizedBox(height: 9),
        Text(
          tr(context, 'Сравнение показателей — с предыдущей неделей.', 'Comparison with the previous week.'),
          style: TextStyle(
            color: _muted,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    required String unit,
    required double current,
    required double previous,
    bool fullWidth = false,
  }) {
    final difference = current - previous;

    final comparison = previous == 0
        ? (current == 0 ? tr(context, 'Без изменений', 'No change') : tr(context, 'Больше, чем раньше', 'More than before'))
        : difference == 0
            ? tr(context, 'Без изменений', 'No change')
            : '${difference > 0 ? '+' : ''}${_compactNumber(difference)} ${_tr('к прошлой неделе', 'vs. last week')}';

    final comparisonColor = difference > 0
        ? const Color(0xFF34D399)
        : difference < 0
            ? const Color(0xFFF59E0B)
            : _muted;

    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 31,
                height: 31,
                decoration: BoxDecoration(
                  color: _accent.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: _accent,
                  size: 17,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _text,
                    fontSize: fullWidth ? 27 : 25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  unit,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                difference > 0
                    ? Icons.trending_up_rounded
                    : difference < 0
                        ? Icons.trending_down_rounded
                        : Icons.remove_rounded,
                color: comparisonColor,
                size: 15,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  comparison,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: comparisonColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: _text,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: TextStyle(
            color: _muted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _exerciseCard(SportExercise exercise, SportData data) {
    final total = data.totalForExerciseToday(exercise.id);
    final controller = _controllerFor(exercise.id);
    final isRunning = _timerExerciseId == exercise.id;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_card, _surface],
        ),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: _accent.withOpacity(0.16)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  exercise.usesReps
                      ? Icons.fitness_center_rounded
                      : Icons.timer_outlined,
                  color: _accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _exerciseName(exercise),
                            style: TextStyle(
                              color: _text,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (exercise.isCustom) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.edit_outlined,
                            size: 13,
                            color: _muted,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${tr(context, 'Сегодня', 'Today')}: ${_formatAmount(exercise, total)}',
                      style: TextStyle(
                        color: _accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_tr('За последние 7 дней', 'Last 7 days')}: ${_formatAmount(exercise, data.totalForExerciseLastDays(exercise.id))}',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: tr(context, 'Отменить последнюю запись', 'Undo last entry'),
                onPressed: total <= 0 ? null : () => _undo(exercise),
                icon: Icon(
                  Icons.undo_rounded,
                  color: total <= 0
                      ? _muted.withOpacity(0.35)
                      : _muted,
                ),
              ),
              if (exercise.isCustom)
                IconButton(
                  tooltip: tr(context, 'Удалить упражнение', 'Delete exercise'),
                  onPressed: () => _deleteExercise(exercise),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: _muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _accent.withOpacity(0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _accent.withOpacity(0.12)),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_view_week_rounded, color: _accent, size: 17),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_tr('За 7 дней', '7-day total')}: ${_formatAmount(exercise, data.totalForExerciseLastDays(exercise.id))}',
                    style: TextStyle(
                      color: _text,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${data.activeDaysForExercise(exercise.id)} ${_tr('дн.', 'days')}',
                  style: TextStyle(
                    color: _accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          if (exercise.usesReps)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: TextStyle(color: _text),
                        decoration: _inputDecoration(tr(context, 'Количество', 'Amount')),
                      ),
                    ),
                    const SizedBox(width: 9),
                    FilledButton(
                      onPressed: () => _addReps(exercise, controller),
                      child: Text(tr(context, 'Добавить', 'Add')),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _timedRecordPanel(exercise, data),
              ],
            )
          else
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _border),
              ),
              child: isRunning
                  ? Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${tr(context, 'Осталось', 'Remaining')}: ${_formatStopwatch((_timerTargetSeconds - _timerSeconds).clamp(0, _timerTargetSeconds).toInt())}',
                            style: TextStyle(
                              color: _accent,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: _stopTimer,
                          icon: const Icon(Icons.stop_rounded, size: 18),
                          label: Text(tr(context, 'Стоп', 'Stop')),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _tr('Выбери длительность подхода', 'Choose set duration'),
                          style: TextStyle(color: _muted, fontSize: 12),
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            for (final seconds in [60, 120, 300]) ...[
                              if (seconds != 60) const SizedBox(width: 7),
                              Expanded(
                                child: FilledButton.tonal(
                                  onPressed: () => _startTimer(exercise, seconds),
                                  child: Text(_formatStopwatch(seconds)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }

  Widget _timedRecordPanel(SportExercise exercise, SportData data) {
    final thirtySeconds = data.bestTimedRecord(exercise.id, 30);
    final oneMinute = data.bestTimedRecord(exercise.id, 60);
    final twoMinutes = data.bestTimedRecord(exercise.id, 120);

    Widget record(String label, int? value) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: _muted, fontSize: 10)),
            const SizedBox(height: 3),
            Text(
              value == null ? '—' : '$value ${_tr('повт.', 'reps')}',
              style: TextStyle(color: _accent, fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: _accent.withOpacity(0.06),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _accent.withOpacity(0.13)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.emoji_events_outlined, color: _accent, size: 17),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _tr('Личные рекорды', 'Personal records'),
                  style: TextStyle(color: _text, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: () => _showTimedRepTest(exercise),
                child: Text(_tr('Тест', 'Test')),
              ),
            ],
          ),
          Row(
            children: [
              record(_tr('30 сек', '30 sec'), thirtySeconds),
              const SizedBox(width: 6),
              record(_tr('1 мин', '1 min'), oneMinute),
              const SizedBox(width: 6),
              record(_tr('2 мин', '2 min'), twoMinutes),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showTimedRepTest(SportExercise exercise) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _TimedRepTestDialog(
        exerciseName: _exerciseName(exercise),
        isRussian: _ru,
        onSave: (durationSeconds, repetitions) async {
          await ref.read(sportProvider.notifier).addTimedRecord(
                exerciseId: exercise.id,
                durationSeconds: durationSeconds,
                repetitions: repetitions,
              );
        },
      ),
    );
    if (saved == true && mounted) {
      _message(_tr('Личный рекорд сохранён.', 'Personal record saved.'));
    }
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: _muted),
      isDense: true,
      filled: true,
      fillColor: _surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 13,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _accent),
      ),
    );
  }

  Widget _addExerciseCard() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          TextField(
            controller: _exerciseNameController,
            maxLength: 40,
            style: TextStyle(color: _text),
            decoration: _inputDecoration(tr(context, 'Название упражнения', 'Exercise name')).copyWith(
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _newUnit,
                  dropdownColor: _card,
                  style: TextStyle(
                    color: _text,
                    fontSize: 13,
                  ),
                  decoration: _inputDecoration(tr(context, 'Единица', 'Unit')),
                  items: [
                    DropdownMenuItem(
                      value: 'reps',
                      child: Text(tr(context, 'Повторения', 'Repetitions')),
                    ),
                    DropdownMenuItem(
                      value: 'min',
                      child: Text(tr(context, 'Минуты', 'Minutes')),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _newUnit = value);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: _addExercise,
                child: Text(tr(context, 'Добавить', 'Add')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _history(SportData data) {
    final periods = [
      ('week', tr(context, 'Неделя', 'Week')),
      ('month', tr(context, 'Месяц', 'Month')),
      ('3m', tr(context, '3 мес.', '3 months')),
      ('6m', tr(context, '6 мес.', '6 months')),
      ('year', tr(context, 'Год', 'Year')),
    ];

    final start = _periodStart(_historyPeriod);

    final entries = data.allEntries.where((entry) {
      return entry.date.compareTo(start) >= 0 &&
          entry.date.compareTo(data.today) <= 0;
    }).toList();

    final totals = <String, double>{};

    for (final entry in entries) {
      totals[entry.exerciseId] =
          (totals[entry.exerciseId] ?? 0) + entry.amount;
    }

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: periods.map((period) {
              final selected = _historyPeriod == period.$1;

              return Padding(
                padding: const EdgeInsets.only(right: 7),
                child: ChoiceChip(
                  label: Text(period.$2),
                  selected: selected,
                  onSelected: (_) {
                    setState(() => _historyPeriod = period.$1);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _border),
          ),
          child: totals.isEmpty
              ? Text(
                  tr(context, 'За этот период записей пока нет.', 'No entries for this period yet.'),
                  style: TextStyle(color: _muted),
                )
              : Column(
                  children: data.exercises
                      .where((exercise) =>
                          (totals[exercise.id] ?? 0) > 0)
                      .map((exercise) {
                    final total = totals[exercise.id] ?? 0;

                    final exerciseEntries = entries
                        .where((entry) => entry.exerciseId == exercise.id)
                        .toList();
                    final trainingDays = exerciseEntries
                        .map((entry) => entry.date)
                        .toSet()
                        .length;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _showExerciseHistory(
                            data,
                            exercise,
                            exerciseEntries,
                            total,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 9,
                              horizontal: 4,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _exerciseName(exercise),
                                        style: TextStyle(
                                          color: _text,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${_tr('за', 'over')} $trainingDays ${_tr('тренировочных дней', 'training days')} · ${exerciseEntries.length} ${_tr('записей', 'records')}',
                                        style: TextStyle(
                                          color: _muted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  _formatAmount(exercise, total),
                                  style: TextStyle(
                                    color: _accent,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Icon(Icons.chevron_right, color: _muted, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 12),
        if (entries.isNotEmpty) _historyEntries(data, entries),
      ],
    );
  }

  Future<void> _showExerciseHistory(
    SportData data,
    SportExercise exercise,
    List<SportEntry> sourceEntries,
    double total,
  ) async {
    final entries = [...sourceEntries]
      ..sort((a, b) {
        final date = b.date.compareTo(a.date);
        if (date != 0) return date;
        return b.createdAt.compareTo(a.createdAt);
      });
    if (entries.isEmpty) return;

    final trainingDays = entries.map((entry) => entry.date).toSet().length;
    final maxSet = entries.map((entry) => entry.amount).reduce(
      (a, b) => a > b ? a : b,
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _muted.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _exerciseName(exercise),
                  style: TextStyle(
                    color: _text,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${_tr('Подробная статистика за выбранный период', 'Detailed statistics for the selected period')}',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(child: _historyMetric(
                      _formatAmount(exercise, total),
                      _tr('Всего', 'Total'),
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: _historyMetric(
                      '$trainingDays',
                      _tr('Тренировочных дней', 'Training days'),
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: _historyMetric(
                      _formatAmount(exercise, maxSet),
                      _tr('Лучший результат', 'Best result'),
                    )),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      _tr('Записи', 'Records'),
                      style: TextStyle(
                        color: _text,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${entries.length} ${_tr('записей', 'entries')}',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: entries.length,
                      separatorBuilder: (_, __) => Divider(
                        color: _border.withOpacity(0.55),
                        height: 1,
                      ),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final date = DateTime.tryParse(entry.date);
                        final dateLabel = date == null
                            ? entry.date
                            : _formattedDate(date);
                        final durationLabel = entry.durationSeconds == null
                            ? ''
                            : ' · ${switch (entry.durationSeconds) { 30 => _tr('тест 30 сек', '30-sec test'), 60 => _tr('тест 1 мин', '1-min test'), 120 => _tr('тест 2 мин', '2-min test'), _ => _tr('тест по времени', 'timed test') }}';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 15,
                            backgroundColor: _accent.withOpacity(0.13),
                            child: Text(
                              '${entries.length - index}',
                              style: TextStyle(
                                color: _accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(
                            _formatAmount(exercise, entry.amount),
                            style: TextStyle(
                              color: _text,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            '$dateLabel · ${entry.createdAt.length >= 16 ? entry.createdAt.substring(11, 16) : ''}$durationLabel',
                            style: TextStyle(color: _muted, fontSize: 11),
                          ),
                          trailing: index == 0
                              ? Text(
                                  _tr('Последний', 'Latest'),
                                  style: TextStyle(color: _accent, fontSize: 10),
                                )
                              : null,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _historyMetric(String value, String label) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _accent,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 2,
            style: TextStyle(color: _muted, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _historyEntries(
    SportData data,
    List<SportEntry> entries,
  ) {
    final sorted = [...entries]
      ..sort((a, b) {
        final date = b.date.compareTo(a.date);
        if (date != 0) return date;
        return b.createdAt.compareTo(a.createdAt);
      });

    final exercises = {
      for (final exercise in data.exercises) exercise.id: exercise,
    };

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, 'Последние записи', 'Recent entries'),
            style: TextStyle(
              color: _text,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ...sorted.take(30).map((entry) {
            final exercise = exercises[entry.exerciseId];

            if (exercise == null) {
              return const SizedBox.shrink();
            }
            final durationLabel = entry.durationSeconds == null
                ? ''
                : ' · ${switch (entry.durationSeconds) { 30 => _tr('30 сек', '30 sec'), 60 => _tr('1 мин', '1 min'), 120 => _tr('2 мин', '2 min'), _ => _tr('по времени', 'timed') }}';

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _exerciseName(exercise),
                          style: TextStyle(
                            color: _text,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${entry.date} · ${_timeOnly(entry.createdAt)}$durationLabel',
                          style: TextStyle(
                            color: _muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatAmount(exercise, entry.amount),
                    style: TextStyle(
                      color: _accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (entry.date == data.today)
                    IconButton(
                      tooltip: tr(context, 'Удалить запись за сегодня', 'Delete today\'s entry'),
                      onPressed: () => _deleteEntry(entry),
                      icon: Icon(
                        Icons.close_rounded,
                        color: _muted,
                        size: 18,
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _emptyCard(String message) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
      ),
      child: Text(
        message,
        style: TextStyle(color: _muted),
        textAlign: TextAlign.center,
      ),
    );
  }

  Future<void> _addReps(
    SportExercise exercise,
    TextEditingController controller,
  ) async {
    final amount = double.tryParse(
      controller.text.trim().replaceAll(',', '.'),
    );

    if (amount == null || !amount.isFinite || amount <= 0) {
      _message(tr(context, 'Введи корректное количество.', 'Enter a valid amount.'));
      return;
    }

    await _perform(() async {
      await ref.read(sportProvider.notifier).addEntry(
            exerciseId: exercise.id,
            amount: amount,
          );

      controller.clear();
    });
  }

  Future<void> _addExercise() async {
    final name = _exerciseNameController.text.trim();

    if (name.isEmpty) {
      _message(tr(context, 'Введи название упражнения.', 'Enter an exercise name.'));
      return;
    }

    await _perform(() async {
      await ref.read(sportProvider.notifier).addExercise(
            name: name,
            unit: _newUnit,
          );

      _exerciseNameController.clear();
      FocusScope.of(context).unfocus();
    });
  }

  Future<void> _undo(SportExercise exercise) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Отменить запись?', 'Undo entry?')),
        content: Text(
          '${_tr('Удалить последнюю сегодняшнюю запись для упражнения', 'Delete the latest entry today for')} «${_exerciseName(exercise)}»?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(context, 'Нет', 'No')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(context, 'Отменить', 'Undo')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _perform(
      () => ref.read(sportProvider.notifier)
          .undoLastEntry(exercise.id),
    );
  }

  Future<void> _deleteExercise(SportExercise exercise) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Удалить упражнение?', 'Delete exercise?')),
        content: Text(
          '${_tr('Упражнение', 'Exercise')} «${_exerciseName(exercise)}» ${_tr('и все его записи будут удалены.', 'and all its entries will be deleted.')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(context, 'Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(context, 'Удалить', 'Delete')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _perform(
      () => ref.read(sportProvider.notifier)
          .deleteExercise(exercise.id),
    );
  }

  Future<void> _deleteEntry(SportEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Удалить запись?', 'Delete entry?')),
        content: Text(tr(context, 'Эта запись будет удалена из истории.', 'This entry will be removed from history.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(context, 'Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(context, 'Удалить', 'Delete')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _perform(
      () => ref.read(sportProvider.notifier).deleteEntry(entry.id),
    );
  }

  void _startTimer(SportExercise exercise, int targetSeconds) {
    _timer?.cancel();
    _stopwatch?.stop();

    setState(() {
      _timerExerciseId = exercise.id;
      _timerSeconds = 0;
      _timerTargetSeconds = targetSeconds;
      _stopwatch = Stopwatch()..start();
    });

    _timer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) {
        if (!mounted || _stopwatch == null) return;
        final elapsed = _stopwatch!.elapsed.inSeconds;
        if (elapsed >= _timerTargetSeconds) {
          unawaited(_stopTimer(completed: true));
          return;
        }
        setState(() => _timerSeconds = elapsed);
      },
    );
  }

  Future<void> _stopTimer({bool completed = false}) async {
    _timer?.cancel();
    _stopwatch?.stop();

    final exerciseId = _timerExerciseId;
    final targetSeconds = _timerTargetSeconds;
    final elapsedSeconds = _stopwatch?.elapsed.inSeconds ?? 0;
    final seconds = completed ? targetSeconds : elapsedSeconds;

    if (mounted) {
      setState(() {
        _timerExerciseId = null;
        _timerSeconds = 0;
        _timerTargetSeconds = 0;
        _stopwatch = null;
      });
    }

    if (exerciseId == null) return;
    if (seconds < 1) return;

    if (!completed) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr(context, 'Сохранить время?', 'Save time?')),
          content: Text(
            '${_tr('Продолжительность', 'Duration')}: ${_formatStopwatch(seconds)}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr(context, 'Отмена', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr(context, 'Сохранить', 'Save')),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    await _perform(
      () => ref.read(sportProvider.notifier).addEntry(
            exerciseId: exerciseId,
            amount: seconds / 60.0,
          ),
    );
  }

  Future<void> _perform(Future<void> Function() action) async {
    try {
      await action();

      if (mounted) {
        _message(tr(context, 'Сохранено.', 'Saved.'));
      }
    } catch (error) {
      if (!mounted) return;

      final message = error.toString().contains(
        'sport_exercise_already_exists',
      )
          ? tr(context, 'Такое упражнение уже существует.', 'This exercise already exists.')
          : error.toString().contains('sport_exercise_not_found')
              ? tr(context, 'Упражнение не найдено.', 'Exercise not found.')
              : error.toString().contains('sport_entry_not_today')
                  ? tr(context, 'Старые записи нельзя удалять. Удаление доступно только сегодня.', 'Older workout entries cannot be deleted. Deletion is available only today.')
                  : '${_tr('Не удалось выполнить действие', 'Action failed')}: $error';

      _message(message);
    }
  }

  String _formatAmount(SportExercise exercise, double amount) {
    if (exercise.usesReps) {
      final value = amount == amount.roundToDouble()
          ? amount.toInt().toString()
          : amount.toStringAsFixed(1);

      return '$value ${_tr('повт.', 'reps')}';
    }

    final totalSeconds = (amount * 60).round();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return _ru ? '$hours ч $minutes мин' : '$hours h $minutes min';
    }

    if (seconds > 0) {
      return _ru ? '$minutes мин $seconds с' : '$minutes min $seconds sec';
    }

    return _ru ? '$minutes мин' : '$minutes min';
  }

  String _formatStopwatch(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}';
  }

  String _compactNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(1);
  }

  String _formatMinutes(double value) {
    final totalMinutes = value.floor();
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;

    if (hours > 0) {
      return _ru ? '${hours}ч ${minutes}м' : '${hours}h ${minutes}m';
    }

    return '${_compactNumber(value)} ${_tr('мин', 'min')}';
  }

  String _formattedDate(DateTime date) {
    final months = _ru
        ? ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря']
        : ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _timeOnly(String value) {
    if (value.length >= 16) {
      return value.substring(11, 16);
    }

    return '';
  }

  String _periodStart(String period) {
    final now = DateTime.now();

    late DateTime start;

    switch (period) {
      case 'month':
        start = DateTime(now.year, now.month, 1);
        break;
      case '3m':
        start = DateTime(now.year, now.month - 3, now.day);
        break;
      case '6m':
        start = DateTime(now.year, now.month - 6, now.day);
        break;
      case 'year':
        start = DateTime(now.year, 1, 1);
        break;
      default:
        start = now.subtract(const Duration(days: 6));
    }

    return '${start.year.toString().padLeft(4, '0')}-'
        '${start.month.toString().padLeft(2, '0')}-'
        '${start.day.toString().padLeft(2, '0')}';
  }

  void _message(String value) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(value),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}

class _TimedRepTestDialog extends StatefulWidget {
  const _TimedRepTestDialog({
    required this.exerciseName,
    required this.isRussian,
    required this.onSave,
  });
  final String exerciseName;
  final bool isRussian;
  final Future<void> Function(int durationSeconds, int repetitions) onSave;

  @override
  State<_TimedRepTestDialog> createState() => _TimedRepTestDialogState();
}

class _TimedRepTestDialogState extends State<_TimedRepTestDialog> {
  final TextEditingController _repetitionsController = TextEditingController();
  Timer? _ticker;
  Stopwatch? _stopwatch;
  int _durationSeconds = 60;
  int _remainingSeconds = 60;
  bool _running = false;
  bool _finished = false;
  bool _saving = false;
  String? _error;

  bool get _ru => widget.isRussian;
  String _tr(String ru, String en) => _ru ? ru : en;

  @override
  void dispose() {
    _ticker?.cancel();
    _stopwatch?.stop();
    _repetitionsController.dispose();
    super.dispose();
  }

  void _start() {
    _ticker?.cancel();
    _stopwatch = Stopwatch()..start();
    setState(() {
      _remainingSeconds = _durationSeconds;
      _running = true;
      _finished = false;
      _error = null;
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final elapsed = _stopwatch?.elapsed.inMilliseconds ?? 0;
      final remaining = _durationSeconds - (elapsed / 1000).ceil();
      if (!mounted) return;
      if (remaining <= 0) {
        _ticker?.cancel();
        _stopwatch?.stop();
        setState(() {
          _remainingSeconds = 0;
          _running = false;
          _finished = true;
        });
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });
  }

  Future<void> _save() async {
    final repetitions = int.tryParse(_repetitionsController.text.trim());
    if (repetitions == null || repetitions <= 0) {
      setState(() => _error = _tr(
        'Введи корректное количество повторений.',
        'Enter a valid repetition count.',
      ));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_durationSeconds, repetitions);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _tr(
          'Не удалось сохранить результат. Попробуй ещё раз.',
          'Could not save the result. Please try again.',
        );
      });
    }
  }

  String get _clock {
    final minutes = _remainingSeconds ~/ 60;
    final seconds = _remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final text = Theme.of(context).colorScheme.onSurface;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return AlertDialog(
      title: Text(_tr('Тест на повторения', 'Timed repetition test')),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.exerciseName,
              style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            if (!_running && !_finished) ...[
              Text(_tr('Выбери продолжительность', 'Choose duration'),
                style: TextStyle(color: text, fontSize: 13)),
              const SizedBox(height: 9),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 30, label: Text(_tr('30 сек', '30 sec'))),
                  ButtonSegment(value: 60, label: Text(_tr('1 мин', '1 min'))),
                  ButtonSegment(value: 120, label: Text(_tr('2 мин', '2 min'))),
                ],
                selected: {_durationSeconds},
                onSelectionChanged: (value) {
                  setState(() {
                    _durationSeconds = value.first;
                    _remainingSeconds = value.first;
                  });
                },
              ),
              const SizedBox(height: 16),
              Text(
                _tr(
                  'После завершения введи количество выполненных повторений.',
                  'When the timer ends, enter the number of repetitions completed.',
                ),
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
            if (_running || _finished) ...[
              Center(
                child: Text(
                  _clock,
                  style: TextStyle(color: color, fontSize: 48, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _finished
                    ? _tr('Время завершено. Введи результат.', 'Time is up. Enter your result.')
                    : _tr('Выполняй упражнение в комфортном темпе и сохраняй правильную технику.', 'Use a comfortable pace and maintain proper form.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
            if (_finished) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _repetitionsController,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _tr('Количество повторений', 'Repetitions completed'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
            ],
            const SizedBox(height: 12),
            Text(
              _tr(
                'Остановись, если чувствуешь боль, головокружение или теряешь правильную технику.',
                'Stop if you feel pain, dizziness, or can no longer maintain proper form.',
              ),
              style: TextStyle(color: muted, fontSize: 11),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(_tr('Отмена', 'Cancel')),
        ),
        if (!_running && !_finished)
          FilledButton(onPressed: _start, child: Text(_tr('Начать', 'Start'))),
        if (_finished)
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_tr('Сохранить рекорд', 'Save record')),
          ),
      ],
    );
  }
}

class _SportWeekStats {
  const _SportWeekStats({
    required this.activeDays,
    required this.previousActiveDays,
    required this.repetitions,
    required this.previousRepetitions,
    required this.minutes,
    required this.previousMinutes,
  });

  final int activeDays;
  final int previousActiveDays;
  final double repetitions;
  final double previousRepetitions;
  final double minutes;
  final double previousMinutes;
}
