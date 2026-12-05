import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'today_provider.dart';
import 'today_repository.dart';

const _bg = Color(0xFF0E0D12);
const _card = Color(0xFF211E2B);
const _border = Color(0xFF302B3B);
const _purple = Color(0xFF8B6CF0);
const _green = Color(0xFF34D399);
const _mainText = Color(0xFFF1EFF6);
const _muted = Color(0xFF8E8A9C);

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);

    return today.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: _purple),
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

    return Stack(
      children: [
        RefreshIndicator(
          color: _purple,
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
                style: const TextStyle(
                  color: _purple,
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

              const Row(
                children: [
                  Icon(
                    Icons.local_fire_department_outlined,
                    color: _green,
                    size: 19,
                  ),
                  SizedBox(width: 7),
                  Text(
                    'Серия: —',
                    style: TextStyle(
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

              _weekStrip(now),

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
            color: _purple,
            elevation: 8,
            shadowColor: _purple.withOpacity(0.4),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _addTask(context, notifier),
              child: const SizedBox(
                width: 56,
                height: 56,
                child: Icon(
                  Icons.add,
                  color: Colors.white,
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

  Widget _weekStrip(DateTime now) {
    const letters = ['П', 'В', 'С', 'Ч', 'П', 'С', 'В'];

    final monday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));

    return Row(
      children: List.generate(7, (index) {
        final day = monday.add(Duration(days: index));
        final selected = day.day == now.day &&
            day.month == now.month &&
            day.year == now.year;

        return Expanded(
          child: Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFF287D68)
                      : _card,
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: _purple, width: 2)
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    color: selected ? Colors.white : _muted,
                    fontSize: 13,
                    fontWeight: selected
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                letters[index],
                style: const TextStyle(
                  color: _muted,
                  fontSize: 12,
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
        child: const Icon(Icons.event, color: _green),
      ),
      secondaryBackground: Container(
        color: Colors.red.withOpacity(0.18),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 18),
        child: const Icon(Icons.delete_outline, color: Colors.red),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          await _confirmDelete(context, notifier, task);
          return false;
        }

        _message(
          context,
          'Перенос на завтра появится в следующем этапе.',
        );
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
              onPressed: () => _message(
                context,
                'Фокус будет подключён на следующем этапе.',
              ),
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
                color: task.starred ? _purple : _muted,
                size: 20,
              ),
            ),

            IconButton(
              constraints: const BoxConstraints(
                minWidth: 30,
                minHeight: 32,
              ),
              padding: EdgeInsets.zero,
              onPressed: () =>
                  _confirmDelete(context, notifier, task),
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
              Expanded(
                child: _smallValue(
                  'Часы',
                  data.sleepMinutes == null
                      ? '—'
                      : (data.sleepMinutes! / 60)
                          .toStringAsFixed(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _smallValue(
                  'Отбой',
                  data.bedtime ?? '—',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _smallValue(
                  'Подъём',
                  data.wakeTime ?? '—',
                ),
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
              onPressed: () =>
                  _showWrapUp(context, notifier, data),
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
        onPressed: () => _run(
          context,
          notifier.toggleSkip,
        ),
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
    final minutesController = TextEditingController(text: '30');
    final formKey = GlobalKey<FormState>();

    int category = 1;
    int difficulty = 1;

    final result = await showDialog<Map<String, Object>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: _card,
          title: const Text(
            'Новая задача',
            style: TextStyle(color: _mainText),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: titleController,
                    style: const TextStyle(color: _mainText),
                    decoration: const InputDecoration(
                      labelText: 'Название задачи',
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Введи название'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: category,
                    decoration: const InputDecoration(
                      labelText: 'Категория',
                    ),
                    items: List.generate(
                      _categories.length,
                      (i) => DropdownMenuItem(
                        value: i,
                        child: Text(_categories[i]),
                      ),
                    ),
                    onChanged: (v) {
                      if (v != null) setState(() => category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: difficulty,
                    decoration: const InputDecoration(
                      labelText: 'Сложность',
                    ),
                    items: List.generate(
                      _difficulties.length,
                      (i) => DropdownMenuItem(
                        value: i,
                        child: Text(_difficulties[i]),
                      ),
                    ),
                    onChanged: (v) {
                      if (v != null) setState(() => difficulty = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: minutesController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Минуты',
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n == null || n < 0
                          ? 'Некорректное число'
                          : null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'title': titleController.text.trim(),
                  'category': category,
                  'difficulty': difficulty,
                  'minutes': int.parse(minutesController.text),
                });
              },
              child: const Text('Добавить'),
            ),
          ],
        ),
      ),
    );

    titleController.dispose();
    minutesController.dispose();

    if (result == null) return;

    await _run(
      context,
      () => notifier.addTask(
        title: result['title'] as String,
        category: result['category'] as int,
        difficulty: result['difficulty'] as int,
        minutes: result['minutes'] as int,
      ),
    );
  }

  Future<void> _showWrapUp(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) async {
    final sleep = TextEditingController(
      text: data.sleepMinutes == null
          ? ''
          : (data.sleepMinutes! / 60).toStringAsFixed(1),
    );
    final bedtime = TextEditingController(text: data.bedtime ?? '');
    final wake = TextEditingController(text: data.wakeTime ?? '');
    final note = TextEditingController(text: data.note);
    final mood = TextEditingController(text: data.mood?.toString() ?? '');
    final energy = TextEditingController(text: data.energy?.toString() ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        title: const Text(
          'Итоги дня',
          style: TextStyle(color: _mainText),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dialogField(sleep, 'Сон в часах'),
              _dialogField(bedtime, 'Отбой (например 22:30)'),
              _dialogField(wake, 'Подъём (например 06:00)'),
              _dialogField(mood, 'Настроение (1–5)'),
              _dialogField(energy, 'Энергия (1–5)'),
              _dialogField(note, 'Как прошёл день?', lines: 3),
            ],
          ),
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

    if (result == true) {
      final hours = double.tryParse(sleep.text);
      final m = int.tryParse(mood.text);
      final e = int.tryParse(energy.text);

      await _run(
        context,
        () => notifier.saveWrapUp(
          sleepMinutes: hours == null ? null : (hours * 60).round(),
          bedtime: bedtime.text.trim().isEmpty ? null : bedtime.text.trim(),
          wakeTime: wake.text.trim().isEmpty ? null : wake.text.trim(),
          mood: m != null && m >= 1 && m <= 5 ? m : null,
          energy: e != null && e >= 1 && e <= 5 ? e : null,
          note: note.text,
        ),
      );
    }

    sleep.dispose();
    bedtime.dispose();
    wake.dispose();
    note.dispose();
    mood.dispose();
    energy.dispose();
  }

  Widget _dialogField(
    TextEditingController controller,
    String label, {
    int lines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        maxLines: lines,
        style: const TextStyle(color: _mainText),
        decoration: InputDecoration(labelText: label),
      ),
    );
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
