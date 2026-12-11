import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../today/today_provider.dart';
import '../sport/sport_provider.dart';
import '../../core/data_refresh.dart';
import 'accent_settings_screen.dart';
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
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: accentById(settings.accent).color,
                shape: BoxShape.circle,
              ),
            ),
            title: Text(s.accent),
            subtitle: Text({
              'violet': tr(context, tr(context, 'Фиолетовый', 'Violet'), 'Violet'),
              'blue': tr(context, tr(context, 'Синий', 'Blue'), 'Blue'),
              'teal': tr(context, tr(context, 'Бирюзовый', 'Turquoise'), 'Turquoise'),
              'mint': tr(context, tr(context, 'Мятный', 'Mint'), 'Mint'),
              'lime': tr(context, tr(context, 'Лаймовый', 'Lime'), 'Lime'),
              'cyan': tr(context, tr(context, 'Голубой', 'Light blue'), 'Light blue'),
              'gold': tr(context, tr(context, 'Золотой', 'Gold'), 'Gold'),
              'orange': tr(context, tr(context, 'Оранжевый', 'Orange'), 'Orange'),
              'rose': tr(context, tr(context, 'Розовый', 'Pink'), 'Pink'),
              'coral': tr(context, tr(context, 'Коралловый', 'Coral'), 'Coral'),
            }[settings.accent] ?? tr(context, tr(context, 'Фиолетовый', 'Violet'), 'Violet')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AccentSettingsScreen(),
                ),
              );
            },
          ),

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
          _sectionTitle(context, tr(context, tr(context, 'Быстрые задачи', 'Quick tasks'), 'Quick tasks')),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bolt_outlined),
            title: const Text(tr(context, tr(context, 'Управление быстрыми задачами', 'Manage quick tasks'), 'Manage quick tasks')),
            subtitle: const Text(
              tr(context, tr(context, 'Добавление, редактирование и сортировка', 'Add, edit and reorder tasks'), 'Add, edit and reorder tasks'),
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
          _sectionTitle(context, tr(context, tr(context, 'Фокусировка', 'Focus'), 'Focus')),
          const SizedBox(height: 8),
          _durationTile(
            context: context,
            title: tr(context, tr(context, 'Рабочий интервал', 'Work interval'), 'Work interval'),
            subtitle: tr(context, tr(context, 'Продолжительность одной сессии', 'Duration of one session'), 'Duration of one session'),
            value: settings.focusWorkMinutes,
            options: const [15, 20, 25, 30, 45, 50, 60, 90],
            onChanged: notifier.setFocusWorkMinutes,
          ),
          const Divider(height: 1),
          _durationTile(
            context: context,
            title: tr(context, tr(context, 'Перерыв', 'Break'), 'Break'),
            subtitle: tr(context, tr(context, 'Продолжительность отдыха', 'Break duration'), 'Break duration'),
            value: settings.focusBreakMinutes,
            options: const [5, 10, 15, 20, 25, 30],
            onChanged: notifier.setFocusBreakMinutes,
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, tr(context, 'Планирование', 'Planning'), 'Planning')),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(tr(context, tr(context, 'Автоматический перенос задач', 'Automatically carry over tasks'), 'Automatically carry over tasks')),
            subtitle: const Text(
              tr(context, tr(context, 'Переносить незавершённые задачи на следующий день', 'Move unfinished tasks to the next day'), 'Move unfinished tasks to the next day'),
            ),
            value: settings.autoCarryTasks,
            onChanged: notifier.setAutoCarryTasks,
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, tr(context, 'Уведомления', 'Notifications'), 'Notifications')),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(tr(context, tr(context, 'Ежедневное напоминание', 'Daily reminder'), 'Daily reminder')),
            subtitle: const Text(
              tr(context, tr(context, 'Напоминать проверить планы и задачи', 'Remind me to review plans and tasks'), 'Remind me to review plans and tasks'),
            ),
            value: settings.notificationsEnabled,
            onChanged: (enabled) async {
              final success =
                  await notifier.setNotificationsEnabled(enabled);

              if (!context.mounted || success) return;

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    tr(context, tr(context, 'Разреши уведомления для Consist в настройках Android.', 'Allow notifications for Consist in Android settings.'), 'Allow notifications for Consist in Android settings.'),
                  ),
                ),
              );
            },
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.access_time),
            title: const Text(tr(context, tr(context, 'Время напоминания', 'Reminder time'), 'Reminder time')),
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
                    tr(context, tr(context, 'Не удалось включить напоминание. Проверь разрешения Android.', 'Could not enable reminders. Check Android permissions.'), 'Could not enable reminders. Check Android permissions.'),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, tr(context, 'Данные', 'Data'), 'Data')),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.backup_outlined),
            title: const Text(tr(context, tr(context, 'Создать резервную копию', 'Create backup'), 'Create backup')),
            subtitle: const Text(tr(context, tr(context, 'Сохранить все данные Consist в JSON-файл', 'Save all Consist data to a JSON file'), 'Save all Consist data to a JSON file')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _createBackup(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restore_outlined),
            title: const Text(tr(context, tr(context, 'Восстановить данные', 'Restore data'), 'Restore data')),
            subtitle: const Text(tr(context, tr(context, 'Загрузить данные из резервной копии', 'Load data from a backup'), 'Load data from a backup')),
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
          content: Text(tr(context, tr(context, 'Резервная копия успешно сохранена.', 'Backup saved successfully.'), 'Backup saved successfully.')),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, tr(context, 'Ошибка создания копии: $error', 'Backup creation error: $error'), 'Backup creation error: $error')),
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
        title: const Text(tr(context, tr(context, 'Восстановить данные?', 'Restore data?'), 'Restore data?')),
        content: const Text(
          tr(context, tr(context, 'Текущие данные приложения будут заменены ', 'Current app data will be replaced '), 'Current app data will be replaced ')
          tr(context, tr(context, 'данными из выбранной резервной копии. ', 'with data from the selected backup. '), 'with data from the selected backup. ')
          tr(context, tr(context, 'Перед продолжением убедись, что у тебя есть ', 'Before continuing, make sure you have '), 'Before continuing, make sure you have ')
          tr(context, tr(context, 'актуальная резервная копия.', 'a recent backup.'), 'a recent backup.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(tr(context, tr(context, 'Отмена', 'Cancel'), 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(tr(context, tr(context, 'Продолжить', 'Continue'), 'Continue')),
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
      ref.invalidate(sportProvider);
      notifyAppDataChanged();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            tr(context, tr(context, 'Данные восстановлены. Все разделы обновлены.', 'Data restored. All sections have been refreshed.'), 'Data restored. All sections have been refreshed.'),
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, tr(context, 'Ошибка восстановления: $error', 'Restore error: $error'), 'Restore error: $error')),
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
