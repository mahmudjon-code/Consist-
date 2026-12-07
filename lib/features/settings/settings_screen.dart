import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../today/today_provider.dart';
import 'app_icon_settings.dart';
import 'backup_service.dart';
import 'quick_tasks_provider.dart';
import 'quick_tasks_screen.dart';
import 'settings_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final settings = ref.watch(settingsProvider).valueOrNull;
    final notifier = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    if (settings == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            s.accent,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final a in accents)
                GestureDetector(
                  onTap: () => notifier.setAccent(a.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: a.color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: settings.accent == a.id
                            ? scheme.onSurface
                            : Colors.transparent,
                        width: 3,
                      ),
                      boxShadow: settings.accent == a.id
                          ? [
                              BoxShadow(
                                color: a.color.withOpacity(0.35),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: settings.accent == a.id
                        ? Icon(
                            Icons.check,
                            color: a.onColor,
                            size: 22,
                          )
                        : null,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 28),
          _sectionTitle(context, 'Иконка приложения'),
          const SizedBox(height: 8),
          const AppIconSettings(),

          const SizedBox(height: 28),
          Text(
            s.theme,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'dark',
                label: Text(s.themeDark),
              ),
              ButtonSegment(
                value: 'light',
                label: Text(s.themeLight),
              ),
              ButtonSegment(
                value: 'auto',
                label: Text(s.themeAuto),
              ),
            ],
            selected: {settings.theme},
            onSelectionChanged: (v) {
              notifier.setTheme(v.first);
            },
          ),

          const SizedBox(height: 28),
          Text(
            s.language,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'ru',
                label: Text('Русский'),
              ),
              ButtonSegment(
                value: 'en',
                label: Text('English'),
              ),
            ],
            selected: {settings.lang},
            onSelectionChanged: (v) {
              notifier.setLang(v.first);
            },
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, 'Быстрые задачи'),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bolt_outlined),
            title: const Text('Управление быстрыми задачами'),
            subtitle: const Text(
              'Добавление, редактирование и сортировка',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const QuickTasksScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 24),
          _sectionTitle(context, 'Фокусировка'),
          const SizedBox(height: 8),
          _durationTile(
            context: context,
            title: 'Рабочий интервал',
            subtitle: 'Продолжительность одной сессии',
            value: settings.focusWorkMinutes,
            options: const [15, 20, 25, 30, 45, 50, 60, 90],
            onChanged: notifier.setFocusWorkMinutes,
          ),
          const Divider(height: 1),
          _durationTile(
            context: context,
            title: 'Перерыв',
            subtitle: 'Продолжительность отдыха',
            value: settings.focusBreakMinutes,
            options: const [5, 10, 15, 20, 25, 30],
            onChanged: notifier.setFocusBreakMinutes,
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, 'Планирование'),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Автоматический перенос задач'),
            subtitle: const Text(
              'Переносить незавершённые задачи на следующий день',
            ),
            value: settings.autoCarryTasks,
            onChanged: notifier.setAutoCarryTasks,
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, 'Уведомления'),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ежедневное напоминание'),
            subtitle: const Text(
              'Напоминать проверить планы и задачи',
            ),
            value: settings.notificationsEnabled,
            onChanged: (enabled) async {
              final success =
                  await notifier.setNotificationsEnabled(enabled);

              if (!context.mounted || success) return;

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Разреши уведомления для Consist в настройках Android.',
                  ),
                ),
              );
            },
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.access_time),
            title: const Text('Время напоминания'),
            subtitle: Text(
              TimeOfDay(
                hour: settings.notificationHour,
                minute: settings.notificationMinute,
              ).format(context),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: settings.notificationHour,
                  minute: settings.notificationMinute,
                ),
              );

              if (picked == null || !context.mounted) return;

              final success = await notifier.setNotificationTime(
                hour: picked.hour,
                minute: picked.minute,
              );

              if (!context.mounted || success) return;

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Не удалось включить напоминание. Проверь разрешения Android.',
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, 'Данные'),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.backup_outlined),
            title: const Text('Создать резервную копию'),
            subtitle: const Text('Сохранить все данные Consist в JSON-файл'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _createBackup(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restore_outlined),
            title: const Text('Восстановить данные'),
            subtitle: const Text('Загрузить данные из резервной копии'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _restoreBackup(context, ref),
          ),

          const SizedBox(height: 32),
          Text(
            s.dbReady(AppDatabase.schemaVersion),
            style: TextStyle(
              color: scheme.onSurface.withOpacity(0.55),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createBackup(BuildContext context) async {
    try {
      final path = await BackupService.createBackup();

      if (!context.mounted || path == null) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Резервная копия успешно сохранена.'),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка создания копии: $error'),
        ),
      );
    }
  }

  Future<void> _restoreBackup(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Восстановить данные?'),
        content: const Text(
          'Текущие данные приложения будут заменены '
          'данными из выбранной резервной копии. '
          'Перед продолжением убедись, что у тебя есть '
          'актуальная резервная копия.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Продолжить'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      final restored = await BackupService.restoreBackup();

      if (!context.mounted || !restored) return;

      ref.invalidate(settingsProvider);
      ref.invalidate(todayProvider);
      ref.invalidate(quickTasksProvider);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Данные восстановлены. Перезапусти приложение '
            'для обновления всех экранов.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка восстановления: $error'),
        ),
      );
    }
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }

  Widget _durationTile({
    required BuildContext context,
    required String title,
    required String subtitle,
    required int value,
    required List<int> options,
    required ValueChanged<int> onChanged,
  }) {
    final selectedValue = options.contains(value)
        ? value
        : options.first;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: DropdownButton<int>(
        value: selectedValue,
        underline: const SizedBox.shrink(),
        items: [
          for (final minutes in options)
            DropdownMenuItem(
              value: minutes,
              child: Text('$minutes мин'),
            ),
        ],
        onChanged: (minutes) {
          if (minutes != null) onChanged(minutes);
        },
      ),
    );
  }
}
