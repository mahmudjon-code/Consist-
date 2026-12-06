
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  @override
  Widget build(BuildContext context) {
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
                'Не удалось загрузить спортивные данные.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _text),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () =>
                    ref.read(sportProvider.notifier).refresh(),
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      ),
      data: (data) => _buildContent(data),
    );
  }

  Widget _buildContent(SportData data) {
    return RefreshIndicator(
      color: _accent,
      onRefresh: () => ref.read(sportProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(
            'Спорт',
            style: TextStyle(
              color: _text,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _formattedDate(DateTime.now()),
            style: TextStyle(color: _muted, fontSize: 13),
          ),
          const SizedBox(height: 24),
          _todaySummary(data),
          const SizedBox(height: 26),
          _sectionTitle('Сегодня', 'Твои упражнения'),
          const SizedBox(height: 12),
          if (data.exercises.isEmpty)
            _emptyCard('Пока нет упражнений.')
          else
            ...data.exercises.map(
              (exercise) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _exerciseCard(exercise, data),
              ),
            ),
          const SizedBox(height: 22),
          _sectionTitle('Новое упражнение', 'Добавь своё'),
          const SizedBox(height: 12),
          _addExerciseCard(),
          const SizedBox(height: 28),
          _sectionTitle('История', 'Результаты тренировок'),
          const SizedBox(height: 12),
          _history(data),
        ],
      ),
    );
  }

  Widget _todaySummary(SportData data) {
    final totalExercises = data.exercises.length;
    final completedExercises = data.exercises.where((exercise) {
      return data.totalForExerciseToday(exercise.id) > 0;
    }).length;

    final totalEntries = data.todayEntries.length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Активность сегодня',
            style: TextStyle(
              color: _muted,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$completedExercises',
                style: TextStyle(
                  color: _accent,
                  fontSize: 42,
                  height: 1,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 7),
                child: Text(
                  'из $totalExercises упражнений',
                  style: TextStyle(color: _muted, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              minHeight: 7,
              value: totalExercises == 0
                  ? 0
                  : completedExercises / totalExercises,
              backgroundColor: _border,
              valueColor: AlwaysStoppedAnimation<Color>(_accent),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Записей за сегодня: $totalEntries',
            style: TextStyle(color: _muted, fontSize: 12),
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
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: TextStyle(color: _muted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _exerciseCard(SportExercise exercise, SportData data) {
    final total = data.totalForExerciseToday(exercise.id);
    final controller = _controllerFor(exercise.id);
    final isRunning = _timerExerciseId == exercise.id;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            exercise.name,
                            style: TextStyle(
                              color: _text,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (exercise.isCustom) ...[
                          const SizedBox(width: 7),
                          Icon(
                            Icons.edit_outlined,
                            size: 14,
                            color: _muted,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Сегодня: ${_formatAmount(exercise, total)}',
                      style: TextStyle(
                        color: _accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Отменить последнюю запись',
                onPressed: total <= 0
                    ? null
                    : () => _undo(exercise),
                icon: Icon(
                  Icons.undo_rounded,
                  color: total <= 0 ? _muted.withOpacity(0.35) : _muted,
                ),
              ),
              if (exercise.isCustom)
                IconButton(
                  tooltip: 'Удалить упражнение',
                  onPressed: () => _deleteExercise(exercise),
                  icon: Icon(Icons.delete_outline, color: _muted),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (exercise.usesReps)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: TextStyle(color: _text),
                    decoration: InputDecoration(
                      hintText: 'Количество',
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
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                FilledButton(
                  onPressed: () => _addReps(exercise, controller),
                  child: const Text('Добавить'),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    isRunning
                        ? 'Таймер: ${_formatStopwatch(_timerSeconds)}'
                        : 'Запиши время упражнения',
                    style: TextStyle(color: _muted, fontSize: 13),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => isRunning
                      ? _stopTimer()
                      : _startTimer(exercise),
                  icon: Icon(
                    isRunning ? Icons.stop : Icons.play_arrow,
                    size: 18,
                  ),
                  label: Text(isRunning ? 'Стоп' : 'Таймер'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _addExerciseCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          TextField(
            controller: _exerciseNameController,
            maxLength: 40,
            style: TextStyle(color: _text),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Название упражнения',
              hintStyle: TextStyle(color: _muted),
              filled: true,
              fillColor: _surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: _border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: _border),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _newUnit,
                  dropdownColor: _card,
                  style: TextStyle(color: _text, fontSize: 14),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: _surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _border),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'reps',
                      child: Text('Повторения'),
                    ),
                    DropdownMenuItem(
                      value: 'min',
                      child: Text('Минуты'),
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
                child: const Text('Добавить'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _history(SportData data) {
    final periods = [
      ('week', 'Неделя'),
      ('month', 'Месяц'),
      ('3m', '3 мес.'),
      ('6m', '6 мес.'),
      ('year', 'Год'),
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
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: _border),
          ),
          child: totals.isEmpty
              ? Text(
                  'За этот период записей пока нет.',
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
                              exercise.name,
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Последние записи',
            style: TextStyle(
              color: _text,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ...sorted.take(30).map((entry) {
            final exercise = exercises[entry.exerciseId];

            if (exercise == null) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.name,
                          style: TextStyle(color: _text, fontSize: 13),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${entry.date} · ${_timeOnly(entry.createdAt)}',
                          style: TextStyle(color: _muted, fontSize: 11),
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
                    tooltip: 'Удалить запись',
                    onPressed: () => _deleteEntry(entry),
                    icon: Icon(
                      Icons.close,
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
        borderRadius: BorderRadius.circular(16),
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
      _message('Введи корректное количество.');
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
      _message('Введи название упражнения.');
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
        title: const Text('Отменить запись?'),
        content: Text(
          'Удалить последнюю сегодняшнюю запись для упражнения «${exercise.name}»?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Нет'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Отменить'),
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
        title: const Text('Удалить упражнение?'),
        content: Text(
          'Упражнение «${exercise.name}» и все его записи будут удалены.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Удалить'),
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
        title: const Text('Удалить запись?'),
        content: const Text(
          'Эта запись будет удалена из истории.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Удалить'),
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
      _message('Слишком короткая запись.');
      return;
    }

    final minutes = seconds / 60.0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Сохранить время?'),
        content: Text(
          'Продолжительность: ${_formatStopwatch(seconds)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Сохранить'),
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
        _message('Сохранено.');
      }
    } catch (error) {
      if (!mounted) return;

      final message = error.toString().contains(
        'sport_exercise_already_exists',
      )
          ? 'Такое упражнение уже существует.'
          : error.toString().contains('sport_exercise_not_found')
              ? 'Упражнение не найдено.'
              : 'Не удалось выполнить действие: $error';

      _message(message);
    }
  }

  String _formatAmount(SportExercise exercise, double amount) {
    if (exercise.usesReps) {
      final value = amount == amount.roundToDouble()
          ? amount.toInt().toString()
          : amount.toStringAsFixed(1);

      return '$value повт.';
    }

    final totalSeconds = (amount * 60).round();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return '$hours ч $minutes мин';
    }

    if (seconds > 0) {
      return '$minutes мин $seconds с';
    }

    return '$minutes мин';
  }

  String _formatStopwatch(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}';
  }

  String _formattedDate(DateTime date) {
    const months = [
      'января', 'февраля', 'марта', 'апреля',
      'мая', 'июня', 'июля', 'августа',
      'сентября', 'октября', 'ноября', 'декабря',
    ];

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
