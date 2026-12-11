import 'package:flutter/material.dart';
import '../../core/strings.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/app_database.dart';

class GrowthExtraSections extends StatefulWidget {
  const GrowthExtraSections({
    super.key,
    required this.selectedDate,
  });

  final DateTime selectedDate;

  @override
  State<GrowthExtraSections> createState() =>
      _GrowthExtraSectionsState();
}

class _GrowthExtraSectionsState
    extends State<GrowthExtraSections> {
  List<Map<String, Object?>> _goals = [];
  Map<String, Object?> _day = {};

  bool _loading = true;

  Color get accent => Theme.of(context).colorScheme.primary;
  Color get card =>
      Theme.of(context).colorScheme.surfaceContainerHighest;
  Color get border => Theme.of(context).colorScheme.outlineVariant;
  Color get text => Theme.of(context).colorScheme.onSurface;
  Color get muted => Theme.of(context).colorScheme.onSurfaceVariant;

  String _key(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  DateTime get _weekStart {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.subtract(Duration(days: today.weekday - 1));
  }

  DateTime get _weekEnd =>
      _weekStart.add(const Duration(days: 6));

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant GrowthExtraSections oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_key(oldWidget.selectedDate) !=
        _key(widget.selectedDate)) {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final db = await AppDatabase.instance.database;

      final goals = await db.query(
        'weekly_goals',
        where: 'active = 1 AND start_date = ? AND end_date = ?',
        whereArgs: [_key(_weekStart), _key(_weekEnd)],
        orderBy: 'position ASC',
      );

      final date = _key(widget.selectedDate);

      await db.insert(
        'days',
        {'date': date},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      final rows = await db.query(
        'days',
        where: 'date = ?',
        whereArgs: [date],
        limit: 1,
      );

      if (!mounted) return;

      setState(() {
        _goals = goals;
        _day = rows.isEmpty ? {} : rows.first;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'Ошибка загрузки: $e', 'Loading error: $e'))),
      );
    }
  }

  Future<void> _saveGoal({
    String? id,
    required String title,
    required double target,
    required double current,
    required String unit,
  }) async {
    final db = await AppDatabase.instance.database;

    if (id == null) {
      await db.insert('weekly_goals', {
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'title': title,
        'target': target,
        'current': current,
        'unit': unit,
        'start_date': _key(_weekStart),
        'end_date': _key(_weekEnd),
        'active': 1,
        'position': _goals.length,
      });
    } else {
      await db.update(
        'weekly_goals',
        {
          'title': title,
          'target': target,
          'current': current,
          'unit': unit,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    }

    await _load();
  }

  Future<void> _editGoal([
    Map<String, Object?>? goal,
  ]) async {
    final title = TextEditingController(
      text: goal?['title'] as String? ?? '',
    );
    final target = TextEditingController(
      text: goal?['target']?.toString() ?? '',
    );
    final current = TextEditingController(
      text: goal?['current']?.toString() ?? '0',
    );
    final unit = TextEditingController(
      text: goal?['unit'] as String? ?? tr(context, 'раз', 'times'),
    );

    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: card,
        title: Text(
          goal == null ? tr(context, 'Новая цель', 'New goal') : tr(context, 'Изменить цель', 'Edit goal'),
          style: TextStyle(color: text),
        ),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(title, tr(context, tr(context, 'Название', 'Name'), 'Name'), required: true),
                const SizedBox(height: 10),
                _field(target, tr(context, 'Целевое значение', 'Target value'),
                    number: true, required: true),
                const SizedBox(height: 10),
                _field(current, tr(context, 'Уже выполнено', 'Already completed'), number: true),
                const SizedBox(height: 10),
                _field(unit, tr(context, 'Единица измерения', 'Unit')),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(tr(context, tr(context, 'Отмена', 'Cancel'), 'Cancel')),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              final t = double.tryParse(
                    target.text.replaceAll(',', '.'),
                  ) ??
                  0;

              final c = double.tryParse(
                    current.text.replaceAll(',', '.'),
                  ) ??
                  0;

              if (t <= 0 || c < 0) return;

              Navigator.pop(dialogContext);

              await _saveGoal(
                id: goal?['id'] as String?,
                title: title.text.trim(),
                target: t,
                current: c,
                unit: unit.text.trim().isEmpty
                    ? tr(context, 'раз', 'times')
                    : unit.text.trim(),
              );
            },
            child: const Text(tr(context, tr(context, 'Сохранить', 'Save'), 'Save')),
          ),
        ],
      ),
    );

    title.dispose();
    target.dispose();
    current.dispose();
    unit.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool number = false,
    bool required = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      style: TextStyle(color: text),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: muted),
      ),
      validator: (value) {
        if (required &&
            (value == null || value.trim().isEmpty)) {
          return tr(context, 'Заполни поле', 'Fill in the field');
        }

        if (number && value != null && value.isNotEmpty) {
          final parsed = double.tryParse(
            value.replaceAll(',', '.'),
          );

          if (parsed == null || parsed < 0) {
            return tr(context, 'Некорректное число', 'Invalid number');
          }
        }

        return null;
      },
    );
  }

  Future<void> _changeProgress(
    Map<String, Object?> goal,
    double change,
  ) async {
    final db = await AppDatabase.instance.database;

    final current = (goal['current'] as num).toDouble();
    final next = (current + change).clamp(0.0, double.infinity);

    await db.update(
      'weekly_goals',
      {'current': next},
      where: 'id = ?',
      whereArgs: [goal['id']],
    );

    await _load();
  }

  Future<void> _deleteGoal(
    Map<String, Object?> goal,
  ) async {
    final db = await AppDatabase.instance.database;

    await db.delete(
      'weekly_goals',
      where: 'id = ?',
      whereArgs: [goal['id']],
    );

    await _load();
  }

  Future<void> _editDay() async {
    final sleep = TextEditingController(
      text: _day['sleep_minutes'] == null
          ? ''
          : ((_day['sleep_minutes'] as num) / 60)
              .toStringAsFixed(1),
    );

    final note = TextEditingController(
      text: _day['note'] as String? ?? '',
    );

    final summary = TextEditingController(
      text: _day['summary'] as String? ?? '',
    );

    int? mood = _day['mood'] as int?;
    int? energy = _day['energy'] as int?;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: card,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Запись за ${_key(widget.selectedDate)}',
                    style: TextStyle(
                      color: text,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(tr(context, 'Сон в часах', 'Sleep in hours'),
                      style: TextStyle(color: muted)),
                  TextField(
                    controller: sleep,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                            decimal: true),
                    style: TextStyle(color: text),
                    decoration: const InputDecoration(
                      hintText: tr(context, 'Например, 8.0', 'For example, 8.0'),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _rating(
                    tr(context, 'Настроение', 'Mood'),
                    mood,
                    (v) => setSheetState(() => mood = v),
                  ),
                  const SizedBox(height: 16),
                  _rating(
                    tr(context, 'Энергия', 'Energy'),
                    energy,
                    (v) => setSheetState(() => energy = v),
                  ),
                  const SizedBox(height: 18),
                  Text(tr(context, 'Заметка', 'Note'),
                      style: TextStyle(color: muted)),
                  TextField(
                    controller: note,
                    maxLines: 3,
                    style: TextStyle(color: text),
                    decoration: const InputDecoration(
                      hintText: tr(context, 'Что произошло за день?', 'What happened today?'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(tr(context, 'Итог дня', 'Daily reflection'),
                      style: TextStyle(color: muted)),
                  TextField(
                    controller: summary,
                    maxLines: 3,
                    style: TextStyle(color: text),
                    decoration: const InputDecoration(
                      hintText: tr(context, 'Что получилось? Что улучшить?', 'What went well? What can improve?'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final hours = double.tryParse(
                          sleep.text.trim().replaceAll(',', '.'),
                        );

                        if (hours != null &&
                            (hours < 0 || hours > 24)) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(
                            const SnackBar(
                              content: Text(
                                tr(context, 'Сон должен быть от 0 до 24 часов.', 'Sleep must be between 0 and 24 hours.'),
                              ),
                            ),
                          );
                          return;
                        }

                        final db =
                            await AppDatabase.instance.database;

                        await db.update(
                          'days',
                          {
                            'sleep_minutes': hours == null
                                ? null
                                : (hours * 60).round(),
                            'mood': mood,
                            'energy': energy,
                            'note': note.text.trim(),
                            'summary': summary.text.trim(),
                          },
                          where: 'date = ?',
                          whereArgs: [_key(widget.selectedDate)],
                        );

                        if (sheetContext.mounted) {
                          Navigator.pop(sheetContext);
                        }

                        await _load();
                      },
                      child: const Text(tr(context, tr(context, 'Сохранить', 'Save'), 'Save')),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    sleep.dispose();
    note.dispose();
    summary.dispose();
  }

  Widget _rating(
    String title,
    int? value,
    ValueChanged<int?> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(color: muted)),
        const SizedBox(height: 8),
        Row(
          children: List.generate(5, (i) {
            final number = i + 1;
            final selected = value == number;

            return Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 5),
                child: InkWell(
                  onTap: () => onChanged(
                    selected ? null : number,
                  ),
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? accent.withOpacity(0.2)
                          : Theme.of(context)
                              .colorScheme.surface,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: selected ? accent : border,
                      ),
                    ),
                    child: Text(
                      '$number',
                      style: TextStyle(
                        color: selected ? accent : muted,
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

  Widget _panel(Widget child) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: accent),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(context, 'Недельные цели', 'Weekly goals'),
                      style: TextStyle(
                        color: text,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _editGoal(),
                    icon: Icon(
                      Icons.add_circle_outline,
                      color: accent,
                    ),
                  ),
                ],
              ),
              Text(
                '${_key(_weekStart)} — ${_key(_weekEnd)}',
                style: TextStyle(color: muted, fontSize: 11),
              ),
              const SizedBox(height: 14),
              if (_goals.isEmpty)
                Text(
                  tr(context, 'На эту неделю целей пока нет.', 'No goals for this week yet.'),
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              for (final goal in _goals)
                _goalItem(goal),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(context, 'Сон, настроение и энергия', 'Sleep, mood and energy'),
                      style: TextStyle(
                        color: text,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _editDay,
                    icon: Icon(Icons.edit_outlined, color: accent),
                  ),
                ],
              ),
              _infoRow(
                Icons.bedtime_outlined,
                tr(context, 'Сон', 'Sleep'),
                _day['sleep_minutes'] == null
                    ? tr(context, 'Нет записи', 'No entry')
                    : '${((_day['sleep_minutes'] as num) / 60).toStringAsFixed(1)} ч',
              ),
              _infoRow(
                Icons.mood_outlined,
                tr(context, 'Настроение', 'Mood'),
                _day['mood'] == null
                    ? '—'
                    : '${_day['mood']}/5',
              ),
              _infoRow(
                Icons.bolt_outlined,
                tr(context, 'Энергия', 'Energy'),
                _day['energy'] == null
                    ? '—'
                    : '${_day['energy']}/5',
              ),
              if ((_day['note'] as String? ?? '').isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(tr(context, 'Заметка', 'Note'),
                    style: TextStyle(color: muted, fontSize: 11)),
                const SizedBox(height: 4),
                Text(_day['note'] as String,
                    style: TextStyle(color: text, fontSize: 13)),
              ],
              if ((_day['summary'] as String? ?? '').isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(tr(context, 'Итог дня', 'Daily reflection'),
                    style: TextStyle(color: muted, fontSize: 11)),
                const SizedBox(height: 4),
                Text(_day['summary'] as String,
                    style: TextStyle(color: text, fontSize: 13)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _goalItem(Map<String, Object?> goal) {
    final target = (goal['target'] as num).toDouble();
    final current = (goal['current'] as num).toDouble();
    final unit = goal['unit'] as String? ?? '';
    final progress =
        target <= 0 ? 0.0 : (current / target).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  goal['title'] as String,
                  style: TextStyle(
                    color: text,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz, color: muted),
                onSelected: (value) async {
                  if (value == 'edit') {
                    await _editGoal(goal);
                  } else {
                    await _deleteGoal(goal);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text(tr(context, tr(context, 'Изменить', 'Edit'), 'Edit')),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(tr(context, tr(context, 'Удалить', 'Delete'), 'Delete')),
                  ),
                ],
              ),
            ],
          ),
          Text(
            '$current / $target $unit',
            style: TextStyle(color: muted, fontSize: 11),
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress.toDouble(),
              minHeight: 8,
              backgroundColor:
                  Theme.of(context).colorScheme.surface,
              color: accent,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _progressButton(
                Icons.remove,
                () => _changeProgress(goal, -1),
              ),
              const SizedBox(width: 8),
              _progressButton(
                Icons.add,
                () => _changeProgress(goal, 1),
              ),
              const SizedBox(width: 8),
              Text(
                tr(context, '${(progress * 100).round()}% выполнено', '${(progress * 100).round()}% completed'),
                style: TextStyle(color: muted, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _progressButton(
    IconData icon,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 30,
        height: 28,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: border),
        ),
        child: Icon(icon, size: 16, color: accent),
      ),
    );
  }

  Widget _infoRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: text,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
