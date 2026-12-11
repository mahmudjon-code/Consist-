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
                _tr(tr(context, tr(context, 'Не удалось загрузить спортивные данные.', 'Could not load workout data.'), 'Could not load workout data.'), 'Could not load sports data.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: _text),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () =>
                    ref.read(sportProvider.notifier).refresh(),
                child: Text(_tr(tr(context, tr(context, 'Повторить', 'Retry'), 'Retry'), 'Retry')),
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
          const SizedBox(height: 26),
          _sectionTitle(_tr(tr(context, tr(context, 'Сегодня', 'Today'), 'Today'), 'Today'), _tr(tr(context, tr(context, 'Твои упражнения', 'Your exercises'), 'Your exercises'), 'Your exercises')),
          const SizedBox(height: 12),
          if (data.exercises.isEmpty)
            _emptyCard(_tr(tr(context, tr(context, 'Пока нет упражнений.', 'No exercises yet.'), 'No exercises yet.'), 'No exercises yet.'))
          else
            ...data.exercises.map(
              (exercise) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _exerciseCard(exercise, data),
              ),
            ),
          const SizedBox(height: 22),
          _sectionTitle(_tr(tr(context, tr(context, 'Новое упражнение', 'New exercise'), 'New exercise'), 'New exercise'), _tr(tr(context, tr(context, 'Добавь своё упражнение', 'Add your own exercise'), 'Add your own exercise'), 'Add your own exercise')),
          const SizedBox(height: 12),
          _addExerciseCard(),
          const SizedBox(height: 28),
          _sectionTitle(_tr(tr(context, tr(context, 'История', 'History'), 'History'), 'History'), _tr(tr(context, tr(context, 'Результаты тренировок', 'Workout results'), 'Workout results'), 'Workout results')),
          const SizedBox(height: 12),
          _history(data),
        ],
      ),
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
                _tr(tr(context, tr(context, 'Спорт', 'Sport'), 'Sport'), 'Sport'),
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
                _tr(tr(context, tr(context, 'АКТИВНОСТЬ СЕГОДНЯ', 'TODAY\'S ACTIVITY'), 'TODAY\'S ACTIVITY'), 'ACTIVITY TODAY'),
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
                  _tr(tr(context, tr(context, 'из $totalExercises упражнений', 'of $totalExercises exercises'), 'of $totalExercises exercises'), 'of $totalExercises exercises'),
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
                _tr(tr(context, tr(context, 'Записей сегодня: $totalEntries', 'Today\'s entries: $totalEntries'), 'Today\'s entries: $totalEntries'), 'Entries today: $totalEntries'),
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

    final currentEntries = data.entries.where((entry) {
      final date = DateTime.tryParse(entry.date);
      return date != null &&
          !date.isBefore(currentStart) &&
          date.isBefore(nextStart);
    }).toList();

    final previousEntries = data.entries.where((entry) {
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
                _tr(tr(context, tr(context, 'Эта неделя', 'This week'), 'This week'), 'This week'),
                _tr(tr(context, tr(context, 'Твой спортивный прогресс', 'Your fitness progress'), 'Your fitness progress'), 'Your fitness progress'),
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
                _tr(tr(context, tr(context, '7 дней', '7 days'), '7 days'), '7 days'),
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
                label: _tr(tr(context, tr(context, 'Активные дни', 'Active days'), 'Active days'), 'Active days'),
                value: '${stats.activeDays}',
                unit: _tr(tr(context, tr(context, 'из 7 дней', 'of 7 days'), 'of 7 days'), 'of 7 days'),
                current: stats.activeDays.toDouble(),
                previous: stats.previousActiveDays.toDouble(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statCard(
                icon: Icons.repeat_rounded,
                label: _tr(tr(context, tr(context, 'Повторения', 'Repetitions'), 'Repetitions'), 'Repetitions'),
                value: _compactNumber(stats.repetitions),
                unit: _tr(tr(context, tr(context, 'за неделю', 'this week'), 'this week'), 'this week'),
                current: stats.repetitions,
                previous: stats.previousRepetitions,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _statCard(
          icon: Icons.timer_outlined,
          label: _tr(tr(context, tr(context, 'Время упражнений', 'Exercise time'), 'Exercise time'), 'Exercise time'),
          value: _formatMinutes(stats.minutes),
          unit: _tr(tr(context, tr(context, 'за неделю', 'this week'), 'this week'), 'this week'),
          current: stats.minutes,
          previous: stats.previousMinutes,
          fullWidth: true,
        ),
        const SizedBox(height: 9),
        Text(
          _tr(tr(context, tr(context, 'Сравнение показателей — с предыдущей неделей.', 'Comparison with the previous week.'), 'Comparison with the previous week.'), 'Compared with the previous week.'),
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
        ? (current == 0 ? _tr(tr(context, tr(context, 'Без изменений', 'No change'), 'No change'), 'No change') : _tr(tr(context, tr(context, 'Больше, чем раньше', 'More than before'), 'More than before'), 'More than before'))
        : difference == 0
            ? _tr(tr(context, tr(context, 'Без изменений', 'No change'), 'No change'), 'No change')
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
        color: _card,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _border),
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
                      '${_tr(tr(context, tr(context, 'Сегодня', 'Today'), 'Today'), 'Today')}: ${_formatAmount(exercise, total)}',
                      style: TextStyle(
                        color: _accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: _tr(tr(context, tr(context, 'Отменить последнюю запись', 'Undo last entry'), 'Undo last entry'), 'Undo last entry'),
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
                  tooltip: _tr(tr(context, tr(context, 'Удалить упражнение', 'Delete exercise'), 'Delete exercise'), 'Delete exercise'),
                  onPressed: () => _deleteExercise(exercise),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: _muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 13),
          if (exercise.usesReps)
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
                    decoration: _inputDecoration(_tr(tr(context, tr(context, 'Количество', 'Amount'), 'Amount'), 'Amount')),
                  ),
                ),
                const SizedBox(width: 9),
                FilledButton(
                  onPressed: () => _addReps(exercise, controller),
                  child: Text(_tr(tr(context, tr(context, 'Добавить', 'Add'), 'Add'), 'Add')),
                ),
              ],
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isRunning
                          ? '${_tr(tr(context, tr(context, 'Таймер', 'Timer'), 'Timer'), 'Timer')}: ${_formatStopwatch(_timerSeconds)}'
                          : _tr(tr(context, tr(context, 'Запиши время упражнения', 'Record exercise time'), 'Record exercise time'), 'Record exercise time'),
                      style: TextStyle(
                        color: isRunning ? _accent : _muted,
                        fontSize: 12,
                        fontWeight: isRunning
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () =>
                        isRunning ? _stopTimer() : _startTimer(exercise),
                    icon: Icon(
                      isRunning
                          ? Icons.stop_rounded
                          : Icons.play_arrow_rounded,
                      size: 18,
                    ),
                    label: Text(isRunning ? _tr(tr(context, tr(context, 'Стоп', 'Stop'), 'Stop'), 'Stop') : _tr(tr(context, tr(context, 'Таймер', 'Timer'), 'Timer'), 'Timer')),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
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
            decoration: _inputDecoration(_tr(tr(context, tr(context, 'Название упражнения', 'Exercise name'), 'Exercise name'), 'Exercise name')).copyWith(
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
                  decoration: _inputDecoration(_tr(tr(context, tr(context, 'Единица', 'Unit'), 'Unit'), 'Unit')),
                  items: [
                    DropdownMenuItem(
                      value: 'reps',
                      child: Text(_tr(tr(context, tr(context, 'Повторения', 'Repetitions'), 'Repetitions'), 'Repetitions')),
                    ),
                    DropdownMenuItem(
                      value: 'min',
                      child: Text(_tr(tr(context, tr(context, 'Минуты', 'Minutes'), 'Minutes'), 'Minutes')),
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
                child: Text(_tr(tr(context, tr(context, 'Добавить', 'Add'), 'Add'), 'Add')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _history(SportData data) {
    final periods = [
      ('week', _tr(tr(context, tr(context, 'Неделя', 'Week'), 'Week'), 'Week')),
      ('month', _tr(tr(context, tr(context, 'Месяц', 'Month'), 'Month'), 'Month')),
      ('3m', _tr(tr(context, tr(context, '3 мес.', '3 months'), '3 months'), '3 months')),
      ('6m', _tr(tr(context, tr(context, '6 мес.', '6 months'), '6 months'), '6 months')),
      ('year', _tr(tr(context, tr(context, 'Год', 'Year'), 'Year'), 'Year')),
    ];

    final start = _periodStart(_historyPeriod);

    final entries = data.entries.where((entry) {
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
                  _tr(tr(context, tr(context, 'За этот период записей пока нет.', 'No entries for this period yet.'), 'No entries for this period yet.'), 'No entries for this period yet.'),
                  style: TextStyle(color: _muted),
                )
              : Column(
                  children: data.exercises
                      .where((exercise) =>
                          (totals[exercise.id] ?? 0) > 0)
                      .map((exercise) {
                    final total = totals[exercise.id] ?? 0;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _exerciseName(exercise),
                              style: TextStyle(
                                color: _text,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Text(
                            _formatAmount(exercise, total),
                            style: TextStyle(
                              color: _accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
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
            _tr(tr(context, tr(context, 'Последние записи', 'Recent entries'), 'Recent entries'), 'Recent entries'),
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
                          '${entry.date} · ${_timeOnly(entry.createdAt)}',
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
                  IconButton(
                    tooltip: _tr(tr(context, tr(context, 'Удалить запись', 'Delete entry'), 'Delete entry'), 'Delete entry'),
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
      _message(_tr(tr(context, tr(context, 'Введи корректное количество.', 'Enter a valid amount.'), 'Enter a valid amount.'), 'Enter a valid amount.'));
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
      _message(_tr(tr(context, tr(context, 'Введи название упражнения.', 'Enter an exercise name.'), 'Enter an exercise name.'), 'Enter an exercise name.'));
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
        title: Text(_tr(tr(context, tr(context, 'Отменить запись?', 'Undo entry?'), 'Undo entry?'), 'Undo entry?')),
        content: Text(
          '${_tr('Удалить последнюю сегодняшнюю запись для упражнения', 'Delete the latest entry today for')} «${_exerciseName(exercise)}»?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_tr(tr(context, tr(context, 'Нет', 'No'), 'No'), 'No')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_tr(tr(context, tr(context, 'Отменить', 'Undo'), 'Undo'), 'Undo')),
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
        title: Text(_tr(tr(context, tr(context, 'Удалить упражнение?', 'Delete exercise?'), 'Delete exercise?'), 'Delete exercise?')),
        content: Text(
          '${_tr('Упражнение', 'Exercise')} «${_exerciseName(exercise)}» ${_tr('и все его записи будут удалены.', 'and all its entries will be deleted.')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_tr(tr(context, tr(context, 'Отмена', 'Cancel'), 'Cancel'), 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_tr(tr(context, tr(context, 'Удалить', 'Delete'), 'Delete'), 'Delete')),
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
        title: Text(_tr(tr(context, tr(context, 'Удалить запись?', 'Delete entry?'), 'Delete entry?'), 'Delete entry?')),
        content: Text(_tr(tr(context, tr(context, 'Эта запись будет удалена из истории.', 'This entry will be removed from history.'), 'This entry will be removed from history.'), 'This entry will be removed from history.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_tr(tr(context, tr(context, 'Отмена', 'Cancel'), 'Cancel'), 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_tr(tr(context, tr(context, 'Удалить', 'Delete'), 'Delete'), 'Delete')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _perform(
      () => ref.read(sportProvider.notifier).deleteEntry(entry.id),
    );
  }

  void _startTimer(SportExercise exercise) {
    _timer?.cancel();
    _stopwatch?.stop();

    setState(() {
      _timerExerciseId = exercise.id;
      _timerSeconds = 0;
      _stopwatch = Stopwatch()..start();
    });

    _timer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) {
        if (!mounted || _stopwatch == null) return;

        setState(() {
          _timerSeconds = _stopwatch!.elapsed.inSeconds;
        });
      },
    );
  }

  Future<void> _stopTimer() async {
    _timer?.cancel();
    _stopwatch?.stop();

    final exerciseId = _timerExerciseId;
    final seconds = _stopwatch?.elapsed.inSeconds ?? 0;

    setState(() {
      _timerExerciseId = null;
      _timerSeconds = 0;
      _stopwatch = null;
    });

    if (exerciseId == null) return;

    if (seconds < 1) {
      _message(_tr(tr(context, tr(context, 'Слишком короткая запись.', 'The recorded time is too short.'), 'The recorded time is too short.'), 'The recorded time is too short.'));
      return;
    }

    final minutes = seconds / 60.0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_tr(tr(context, tr(context, 'Сохранить время?', 'Save time?'), 'Save time?'), 'Save time?')),
        content: Text(
          '${_tr('Продолжительность', 'Duration')}: ${_formatStopwatch(seconds)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_tr(tr(context, tr(context, 'Отмена', 'Cancel'), 'Cancel'), 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_tr(tr(context, 'Сохранить', 'Save'), 'Save')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _perform(
      () => ref.read(sportProvider.notifier).addEntry(
            exerciseId: exerciseId,
            amount: minutes,
          ),
    );
  }

  Future<void> _perform(Future<void> Function() action) async {
    try {
      await action();

      if (mounted) {
        _message(_tr('Сохранено.', 'Saved.'));
      }
    } catch (error) {
      if (!mounted) return;

      final message = error.toString().contains(
        'sport_exercise_already_exists',
      )
          ? _tr('Такое упражнение уже существует.', 'This exercise already exists.')
          : error.toString().contains('sport_exercise_not_found')
              ? _tr('Упражнение не найдено.', 'Exercise not found.')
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
