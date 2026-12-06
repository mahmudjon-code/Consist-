import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'today_provider.dart';
import 'today_repository.dart';
import 'focus_timer_sheet.dart';

const _green = Color(0xFF34D399);

Color _card(BuildContext context) =>
    Theme.of(context).colorScheme.surfaceContainerHighest;

Color _border(BuildContext context) =>
    Theme.of(context).colorScheme.outlineVariant;

Color _mainText(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface;

Color _muted(BuildContext context) =>
    Theme.of(context).colorScheme.onSurfaceVariant;

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  static const _categories = [
    'Без категории',
    'Учёба',
    'Спорт',
    'Работа',
    'Здоровье',
    'Другое',
  ];

  static const _difficulties = [
    'Лёгкая',
    'Обычная',
    'Сложная',
    'Очень сложная',
  ];

  static const _quickTasks = [
    'Читать 10 минут',
    'Читать 15 минут',
    'Читать 15–40 минут',
    'Написать два изложения',
    'Пройти тест',
    'Снять один ролик для YouTube',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final accent = Theme.of(context).colorScheme.primary;

    return today.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: accent),
      ),
      error: (error, stack) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Не удалось загрузить данные',
              style: TextStyle(color: _mainText),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () =>
                  ref.read(todayProvider.notifier).refresh(),
              child: const Text('Повторить'),
            ),
          ],
        ),
      ),
      data: (data) => _content(context, ref, data),
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    TodayData data,
  ) {
    final notifier = ref.read(todayProvider.notifier);
    final now = DateTime.now();
    final accent = Theme.of(context).colorScheme.primary;

    return Stack(
      children: [
        RefreshIndicator(
          color: accent,
          backgroundColor: _card,
          onRefresh: notifier.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            children: [
              const SizedBox(height: 4),
              const Text(
                'Сегодня',
                style: TextStyle(
                  color: _mainText,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _dateText(now),
                style: const TextStyle(
                  color: _muted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                '${data.percent}%',
                style: TextStyle(
                  color: accent,
                  fontSize: 60,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -3,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${data.doneCount} выполнено · осталось ${data.remainingCount}',
                style: const TextStyle(
                  color: _muted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),

              // Реальная серия выполненных дней.
              Row(
                children: [
                  const Icon(
                    Icons.local_fire_department_outlined,
                    color: _green,
                    size: 19,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'Серия: ${data.streak} ${_streakWord(data.streak)}',
                    style: const TextStyle(
                      color: _green,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: data.percent / 100,
                  minHeight: 6,
                  backgroundColor: const Color(0xFF302C38),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(_green),
                ),
              ),
              const SizedBox(height: 24),

              // Календарь с реальными результатами дней.
              _weekStrip(context, now, data),

              const SizedBox(height: 36),
              const Text(
                'Задачи',
                style: TextStyle(
                  color: _mainText,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Свайп влево удаляет, вправо переносит на завтра.',
                style: TextStyle(
                  color: _muted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              if (data.tasks.isEmpty)
                _emptyTasks()
              else
                _taskList(context, notifier, data),
              const SizedBox(height: 36),
              const Text(
                'Итоги дня',
                style: TextStyle(
                  color: _mainText,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              _wrapUpCard(context, notifier, data),
              const SizedBox(height: 16),
              _skipButton(context, notifier, data),
            ],
          ),
        ),
        Positioned(
          right: 4,
          bottom: 18,
          child: Material(
            color: accent,
            elevation: 8,
            shadowColor: accent.withOpacity(0.4),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _addTask(context, notifier),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Icon(
                  Icons.add,
                  color: Theme.of(context).colorScheme.onPrimary,
                  size: 30,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _dateText(DateTime date) {
    const weekdays = [
      'понедельник',
      'вторник',
      'среда',
      'четверг',
      'пятница',
      'суббота',
      'воскресенье',
    ];

    const months = [
      'января',
      'февраля',
      'марта',
      'апреля',
      'мая',
      'июня',
      'июля',
      'августа',
      'сентября',
      'октября',
      'ноября',
      'декабря',
    ];

    return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]}';
  }

  // Правильное склонение слова «день».
  String _streakWord(int count) {
    final lastTwo = count % 100;
    final last = count % 10;

    if (lastTwo >= 11 && lastTwo <= 14) return 'дней';
    if (last == 1) return 'день';
    if (last >= 2 && last <= 4) return 'дня';
    return 'дней';
  }

  // Формат даты должен совпадать с форматом даты в базе данных.
  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Widget _weekStrip(
    BuildContext context,
    DateTime now,
    TodayData data,
  ) {
    const letters = ['П', 'В', 'С', 'Ч', 'П', 'С', 'В'];
    final accent = Theme.of(context).colorScheme.primary;

    final monday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));

    return Row(
      children: List.generate(7, (index) {
        final day = monday.add(Duration(days: index));
        final key = _dateKey(day);

        final selected = key == _dateKey(now);
        final completed = data.completedDates.contains(key);
        final skipped = data.skippedDates.contains(key);

        final circleColor = completed
            ? _green.withOpacity(0.22)
            : skipped
                ? accent.withOpacity(0.22)
                : selected
                    ? accent.withOpacity(0.35)
                    : _card;

        final textColor = completed
            ? _green
            : skipped || selected
                ? accent
                : _muted;

        return Expanded(
          child: Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: circleColor,
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: accent, width: 2)
                      : completed
                          ? Border.all(
                              color: _green.withOpacity(0.65),
                              width: 1,
                            )
                          : skipped
                              ? Border.all(
                                  color: accent.withOpacity(0.65),
                                  width: 1,
                                )
                              : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    color: completed
                        ? _green
                        : selected
                            ? Colors.white
                            : textColor,
                    fontSize: 13,
                    fontWeight: selected || completed
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                letters[index],
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: completed || skipped
                      ? FontWeight.w600
                      : FontWeight.w400,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _taskList(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < data.orderedTasks.length; i++) ...[
            _taskRow(
              context,
              notifier,
              data.orderedTasks[i],
            ),
            if (i != data.orderedTasks.length - 1)
              const Divider(
                height: 1,
                color: _border,
                indent: 14,
                endIndent: 14,
              ),
          ],
        ],
      ),
    );
  }

  Widget _taskRow(
    BuildContext context,
    TodayNotifier notifier,
    TodayTask task,
  ) {
    final accent = Theme.of(context).colorScheme.primary;

    final category = task.category >= 0 &&
            task.category < _categories.length
        ? _categories[task.category]
        : 'Другое';

    final difficulty = task.difficulty >= 0 &&
            task.difficulty < _difficulties.length
        ? _difficulties[task.difficulty]
        : 'Обычная';

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.horizontal,
      background: Container(
        color: _green.withOpacity(0.18),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 18),
        child: const Row(
          children: [
            Icon(Icons.event, color: _green),
            SizedBox(width: 8),
            Text(
              'На завтра',
              style: TextStyle(color: _green),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        color: Colors.red.withOpacity(0.18),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 18),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Удалить',
              style: TextStyle(color: Colors.red),
            ),
            SizedBox(width: 8),
            Icon(Icons.delete_outline, color: Colors.red),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          if (task.done) {
            _message(
              context,
              'Выполненную задачу переносить не нужно.',
            );
            return false;
          }

          try {
            await notifier.moveTaskToTomorrow(task.id);

            if (context.mounted) {
              _message(context, 'Задача перенесена на завтра.');
            }

            return true;
          } catch (error) {
            if (context.mounted) {
              _message(context, 'Не удалось перенести задачу: $error');
            }
            return false;
          }
        }

        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: _card,
            title: const Text(
              'Удалить задачу?',
              style: TextStyle(color: _mainText),
            ),
            content: Text(
              '«${task.title}» будет удалена.',
              style: const TextStyle(color: _muted),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, true),
                child: const Text('Удалить'),
              ),
            ],
          ),
        );

        if (confirmed == true) {
          await _run(
            context,
            () => notifier.deleteTask(task.id),
          );
          return true;
        }

        return false;
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => _run(
                context,
                () => notifier.toggleTask(task),
              ),
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: task.done ? _green : Colors.transparent,
                  border: Border.all(
                    color: task.done ? _green : _muted,
                    width: 1.7,
                  ),
                ),
                child: task.done
                    ? const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 17,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: TextStyle(
                      color: task.done ? _muted : _mainText,
                      fontSize: 15,
                      height: 1.3,
                      decoration: task.done
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 9,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: _border),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          difficulty,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Text(
                        category,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              constraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
              padding: EdgeInsets.zero,
              onPressed: task.done
                  ? null
                  : () => _openFocusTimer(context, notifier, task),
              icon: const Icon(
                Icons.play_arrow_outlined,
                color: _muted,
                size: 20,
              ),
            ),
            IconButton(
              constraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
              padding: EdgeInsets.zero,
              onPressed: () => _run(
                context,
                () => notifier.togglePriority(task),
              ),
              icon: Icon(
                task.starred ? Icons.star : Icons.star_border,
                color: task.starred ? accent : _muted,
                size: 20,
              ),
            ),
            IconButton(
              constraints: const BoxConstraints(
                minWidth: 30,
                minHeight: 32,
              ),
              padding: EdgeInsets.zero,
              onPressed: () => _confirmDelete(context, notifier, task),
              icon: const Icon(
                Icons.close,
                color: _muted,
                size: 19,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFocusTimer(
    BuildContext context,
    TodayNotifier notifier,
    TodayTask task,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return FocusTimerSheet(
          taskTitle: task.title,
          onSave: (seconds) =>
              notifier.addFocusSeconds(task.id, seconds),
        );
      },
    );
  }

  Widget _emptyTasks() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: const Text(
        'Задач пока нет. Нажми +, чтобы добавить первую.',
        textAlign: TextAlign.center,
        style: TextStyle(color: _muted, fontSize: 14),
      ),
    );
  }

  Widget _wrapUpCard(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) {
    final hours = data.sleepMinutes == null
        ? '—'
        : '${data.sleepMinutes! ~/ 60} ч ${data.sleepMinutes! % 60} мин';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Сон',
            style: TextStyle(color: _muted, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _smallValue('Продолжительность', hours)),
              const SizedBox(width: 8),
              Expanded(
                child: _smallValue('Отбой', data.bedtime ?? '—'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _smallValue('Подъём', data.wakeTime ?? '—'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _smallValue(
                  'Настроение',
                  data.mood?.toString() ?? '—',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _smallValue(
                  'Энергия',
                  data.energy?.toString() ?? '—',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            data.note.isEmpty ? 'Как прошёл день?' : data.note,
            style: const TextStyle(
              color: _muted,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => _showWrapUp(context, notifier, data),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFF292432),
                foregroundColor: _mainText,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Изменить итоги дня',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallValue(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _muted,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 11,
          ),
          decoration: BoxDecoration(
            color: _card,
            border: Border.all(color: _border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _mainText,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _skipButton(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) {
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: () => _run(context, notifier.toggleSkip),
        style: TextButton.styleFrom(
          backgroundColor: const Color(0xFF211E2B),
          foregroundColor: _mainText,
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: _border),
          ),
        ),
        child: Text(
          data.skipped
              ? 'День пропущен. Отменить'
              : 'Пропустить сегодня (серия сохранится)',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Future<void> _addTask(
    BuildContext context,
    TodayNotifier notifier,
  ) async {
    final titleController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    int category = 0;
    int difficulty = 1;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF17151D),
      barrierColor: Colors.black.withOpacity(0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(26),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final accent =
                Theme.of(sheetContext).colorScheme.primary;
            final bottomInset =
                MediaQuery.of(sheetContext).viewInsets.bottom;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                18,
                18,
                bottomInset + 18,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Новая задача',
                              style: TextStyle(
                                color: _mainText,
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                Navigator.pop(sheetContext),
                            icon: const Icon(
                              Icons.close,
                              color: _muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Быстро добавить',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final quickTask in _quickTasks)
                            ActionChip(
                              label: Text(
                                '+ $quickTask',
                                style: const TextStyle(
                                  color: _mainText,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              backgroundColor: _card,
                              side: const BorderSide(color: _border),
                              shape: const StadiumBorder(),
                              onPressed: () async {
                                await _run(
                                  context,
                                  () => notifier.addTask(
                                    title: quickTask,
                                    category: 0,
                                    difficulty: 1,
                                    minutes: _quickMinutes(quickTask),
                                  ),
                                );

                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: titleController,
                        autofocus: true,
                        style: const TextStyle(
                          color: _mainText,
                          fontSize: 17,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Название задачи',
                          hintStyle: const TextStyle(color: _muted),
                          filled: true,
                          fillColor: _card,
                          contentPadding:
                              const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide:
                                const BorderSide(color: _border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(
                              color: accent,
                              width: 2,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Введи название задачи';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: category,
                              isExpanded: true,
                              dropdownColor: _card,
                              style: const TextStyle(
                                color: _mainText,
                                fontSize: 14,
                              ),
                              decoration: _dropdownDecoration(accent),
                              items: List.generate(
                                _categories.length,
                                (i) => DropdownMenuItem(
                                  value: i,
                                  child: Text(
                                    _categories[i],
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              onChanged: (value) {
                                if (value != null) {
                                  setSheetState(() {
                                    category = value;
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: difficulty,
                              isExpanded: true,
                              dropdownColor: _card,
                              style: const TextStyle(
                                color: _mainText,
                                fontSize: 14,
                              ),
                              decoration: _dropdownDecoration(accent),
                              items: List.generate(
                                _difficulties.length,
                                (i) => DropdownMenuItem(
                                  value: i,
                                  child: Text(
                                    _difficulties[i],
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              onChanged: (value) {
                                if (value != null) {
                                  setSheetState(() {
                                    difficulty = value;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Theme.of(sheetContext)
                                .colorScheme.onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () {
                            if (!formKey.currentState!.validate()) {
                              return;
                            }

                            Navigator.pop(sheetContext);
                            _run(
                              context,
                              () => notifier.addTask(
                                title: titleController.text.trim(),
                                category: category,
                                difficulty: difficulty,
                                minutes: 30,
                              ),
                            );
                          },
                          child: const Text(
                            'Добавить задачу',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
  }

  int _quickMinutes(String title) {
    if (title.contains('10 минут')) return 10;
    if (title.contains('15 минут')) return 15;
    if (title.contains('15–40 минут')) return 40;
    return 30;
  }

  InputDecoration _dropdownDecoration(Color accent) {
    return InputDecoration(
      filled: true,
      fillColor: _card,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 14,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: accent),
      ),
    );
  }

  Future<void> _showWrapUp(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) async {
    TimeOfDay? bedtime = _parseTime(data.bedtime);
    TimeOfDay? wakeTime = _parseTime(data.wakeTime);

    int? mood = data.mood;
    int? energy = data.energy;

    final note = TextEditingController(text: data.note);

    int? calculateSleep() {
      if (bedtime == null || wakeTime == null) return null;

      final start = bedtime!.hour * 60 + bedtime!.minute;
      final end = wakeTime!.hour * 60 + wakeTime!.minute;

      var difference = end - start;
      if (difference <= 0) difference += 24 * 60;

      return difference;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final accent =
                Theme.of(dialogContext).colorScheme.primary;
            final sleepMinutes = calculateSleep();

            return AlertDialog(
              backgroundColor: _card,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 18),
              title: const Text(
                'Итоги дня',
                style: TextStyle(
                  color: _mainText,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Время сна',
                        style: TextStyle(
                          color: _mainText,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Выбери время отбоя и подъёма.',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _timeWheel(
                              label: 'Отбой',
                              value: bedtime,
                              accent: accent,
                              onChanged: (value) {
                                setDialogState(() {
                                  bedtime = value;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _timeWheel(
                              label: 'Подъём',
                              value: wakeTime,
                              accent: accent,
                              onChanged: (value) {
                                setDialogState(() {
                                  wakeTime = value;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF17151D),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _border),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'Продолжительность сна',
                              style: TextStyle(
                                color: _muted,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              sleepMinutes == null
                                  ? 'Выбери оба времени'
                                  : '${sleepMinutes ~/ 60} ч ${sleepMinutes % 60} мин',
                              style: TextStyle(
                                color: accent,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      _ratingSelector(
                        title: 'Настроение',
                        value: mood,
                        onChanged: (value) {
                          setDialogState(() => mood = value);
                        },
                        accent: accent,
                      ),
                      const SizedBox(height: 16),
                      _ratingSelector(
                        title: 'Энергия',
                        value: energy,
                        onChanged: (value) {
                          setDialogState(() => energy = value);
                        },
                        accent: accent,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Как прошёл день?',
                        style: TextStyle(
                          color: _mainText,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: note,
                        maxLines: 3,
                        style: const TextStyle(color: _mainText),
                        decoration: InputDecoration(
                          hintText: 'Краткие заметки о дне...',
                          hintStyle: const TextStyle(color: _muted),
                          filled: true,
                          fillColor: const Color(0xFF17151D),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: _border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: _border),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, false),
                  child: const Text('Отмена'),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, true),
                  child: const Text('Сохранить'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == true) {
      final sleepMinutes = calculateSleep();

      await _run(
        context,
        () => notifier.saveWrapUp(
          sleepMinutes: sleepMinutes ?? data.sleepMinutes,
          bedtime: bedtime == null ? null : _formatTime(bedtime!),
          wakeTime: wakeTime == null ? null : _formatTime(wakeTime!),
          mood: mood,
          energy: energy,
          note: note.text.trim(),
        ),
      );
    }

    note.dispose();
  }

  Widget _timeWheel({
    required String label,
    required TimeOfDay? value,
    required Color accent,
    required ValueChanged<TimeOfDay> onChanged,
  }) {
    final initial = value ?? const TimeOfDay(hour: 22, minute: 0);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF17151D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 132,
            child: CupertinoTheme(
              data: CupertinoThemeData(
                brightness: Brightness.dark,
                primaryColor: accent,
              ),
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                use24hFormat: true,
                initialDateTime: DateTime(
                  2024,
                  1,
                  1,
                  initial.hour,
                  initial.minute,
                ),
                onDateTimeChanged: (date) {
                  onChanged(
                    TimeOfDay(
                      hour: date.hour,
                      minute: date.minute,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ratingSelector({
    required String title,
    required int? value,
    required ValueChanged<int?> onChanged,
    required Color accent,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _mainText,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 9),
        Row(
          children: List.generate(5, (index) {
            final number = index + 1;
            final selected = value == number;

            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onChanged(
                    selected ? null : number,
                  ),
                  child: Container(
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? accent.withOpacity(0.22)
                          : const Color(0xFF17151D),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected ? accent : _border,
                      ),
                    ),
                    child: Text(
                      '$number',
                      style: TextStyle(
                        color: selected ? accent : _muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  TimeOfDay? _parseTime(String? value) {
    if (value == null || !value.contains(':')) return null;

    final parts = value.split(':');
    if (parts.length != 2) return null;

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }

    return TimeOfDay(hour: hour, minute: minute);
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    TodayNotifier notifier,
    TodayTask task,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        title: const Text(
          'Удалить задачу?',
          style: TextStyle(color: _mainText),
        ),
        content: Text(
          '«${task.title}» будет удалена.',
          style: const TextStyle(color: _muted),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _run(
        context,
        () => notifier.deleteTask(task.id),
      );
    }
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (!context.mounted) return;

      final message = error.toString().contains('priority_limit')
          ? 'Можно выбрать не более трёх приоритетов.'
          : 'Ошибка: $error';

      _message(context, message);
    }
  }

  void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _card,
      ),
    );
  }
}
