import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/branding/const_logo.dart';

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
import 'notification_service.dart';
import 'app_icon_settings_screen.dart';
import 'notification_sound_screen.dart';
import 'notification_sound.dart';

class SettingsScreen extends ConsumerWidget {
  static const MethodChannel _focusSoundChannel =
      MethodChannel('com.mahmudjon.consist/app_icon');
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final settings = ref.watch(settingsProvider).valueOrNull;
    final notifier = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final selectedNotificationSound = notificationSoundOptions.firstWhere(
      (sound) => sound.id == settings?.notificationSoundId,
      orElse: () => notificationSoundOptions.first,
    );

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
              'violet': tr(context, 'Фиолетовый', 'Violet'),
              'blue': tr(context, 'Синий', 'Blue'),
              'teal': tr(context, 'Бирюзовый', 'Turquoise'),
              'mint': tr(context, 'Мятный', 'Mint'),
              'lime': tr(context, 'Лаймовый', 'Lime'),
              'cyan': tr(context, 'Голубой', 'Light blue'),
              'gold': tr(context, 'Золотой', 'Gold'),
              'orange': tr(context, 'Оранжевый', 'Orange'),
              'rose': tr(context, 'Розовый', 'Pink'),
              'coral': tr(context, 'Коралловый', 'Coral'),
              'malachite': tr(context, 'Малахитовый', 'Malachite'),
              'carmine': tr(context, 'Карминовый', 'Carmine'),
              'periwinkle': tr(context, 'Барвинок', 'Periwinkle'),
              'emerald': tr(context, 'Изумрудный', 'Emerald'),
              'indigo': tr(context, 'Индиго', 'Indigo'),
              'saffron': tr(context, 'Шафрановый', 'Saffron'),
              'magenta': tr(context, 'Маджента', 'Magenta'),
              'terracotta': tr(context, 'Терракотовый', 'Terracotta'),
              'burgundy': tr(context, 'Бордовый', 'Burgundy'),
              'slate': tr(context, 'Сланцевый', 'Slate'),
            }[settings.accent] ?? tr(context, 'Фиолетовый', 'Violet')),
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
            segments: [
              ButtonSegment(
                value: 'ru',
                label: Text(tr(context, 'Русский', 'Russian')),
              ),
              ButtonSegment(
                value: 'en',
                label: Text(tr(context, 'Английский', 'English')),
              ),
            ],
            selected: {settings.lang},
            onSelectionChanged: (v) {
              notifier.setLang(v.first);
            },
          ),

          const SizedBox(height: 18),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.apps_rounded),
            title: Text(tr(context, 'Иконка приложения', 'App icon')),
            subtitle: Text(tr(context, 'Выбрать значок Consist', 'Choose the Consist launcher icon')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AppIconSettingsScreen(),
                ),
              );
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.settings_outlined),
            title: Text(tr(context, 'Настройки уведомлений Android', 'Android notification settings')),
            subtitle: Text(tr(context, 'Проверить разрешение и звук Consist', 'Check Consist permission and sound')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              try {
                await _focusSoundChannel.invokeMethod<void>('openNotificationSettings');
              } on PlatformException catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(error.message ?? 'Could not open Android settings')),
                );
              }
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.music_note_rounded),
            title: Text(tr(context, 'Звук уведомлений', 'Notification sound')),
            subtitle: Text(
              settings.notificationSoundId == 'custom'
                  ? tr(context, 'Свой аудиофайл', 'Custom audio file')
                  : (settings.lang == 'ru'
                  ? selectedNotificationSound.titleRu
                  : selectedNotificationSound.titleEn),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NotificationSoundSettingsScreen(
                    initialSoundId: settings.notificationSoundId,
                    initialCustomUri: settings.notificationCustomSoundUri,
                  ),
                ),
              );
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications_active_outlined),
            title: Text(tr(context, 'Проверить уведомления', 'Test notifications')),
            subtitle: Text(tr(context, 'Отправить тестовый сигнал на телефон', 'Send a test alert to this phone')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              // A manual test should also offer the Android permission
              // dialog when permission has not yet been granted.
              var permissionGranted =
                  await NotificationService.notificationsAreEnabled();
              if (!permissionGranted) {
                permissionGranted =
                    await NotificationService.requestPermission();
              }
              if (!permissionGranted) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      tr(context, 'Android не разрешил уведомления. Проверь настройки приложения.', 'Android has not allowed notifications. Check app settings.'),
                    ),
                  ),
                );
                return;
              }
              await ref.read(settingsProvider.notifier)
                  .setNotificationsEnabled(true);
              final delivered = await NotificationService.showTestNotification(
                english: settings.lang == 'en',
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    delivered
                        ? tr(context, 'Тестовое уведомление отправлено.', 'Test notification sent.')
                        : tr(context, 'Уведомления отключены в Android. Разреши их в настройках приложения.', 'Android notifications are disabled. Enable them in app settings.'),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, 'Быстрые задачи', 'Quick tasks')),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bolt_outlined),
            title: Text(tr(context, 'Управление быстрыми задачами', 'Manage quick tasks')),
            subtitle: Text(
              tr(context, 'Добавление, редактирование и сортировка', 'Add, edit and reorder tasks'),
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
          _sectionTitle(context, tr(context, 'Фокусировка', 'Focus')),
          const SizedBox(height: 8),
          _durationTile(
            context: context,
            title: tr(context, 'Рабочий интервал', 'Work interval'),
            subtitle: tr(context, 'Продолжительность одной сессии', 'Duration of one session'),
            value: settings.focusWorkMinutes,
            options: const [15, 20, 25, 30, 45, 50, 60, 90],
            onChanged: notifier.setFocusWorkMinutes,
          ),
          const Divider(height: 1),
          _durationTile(
            context: context,
            title: tr(context, 'Перерыв', 'Break'),
            subtitle: tr(context, 'Продолжительность отдыха', 'Break duration'),
            value: settings.focusBreakMinutes,
            options: const [5, 10, 15, 20, 25, 30],
            onChanged: notifier.setFocusBreakMinutes,
          ),

          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.music_note_rounded),
            title: Text(tr(context, 'Звук завершения фокусировки', 'Focus completion sound')),
            subtitle: Text({
              'alarm': tr(context, 'Будильник', 'Alarm'),
              'notification': tr(context, 'Уведомление', 'Notification'),
              'ringtone': tr(context, 'Мелодия звонка', 'Ringtone'),
              'custom': tr(context, 'Свой звук', 'Custom sound'),
            }[settings.focusSound] ?? tr(context, 'Будильник', 'Alarm')),
            trailing: DropdownButton<String>(
              value: const ['alarm', 'notification', 'ringtone', 'custom']
                      .contains(settings.focusSound)
                  ? settings.focusSound
                  : 'alarm',
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: 'alarm', child: Text(tr(context, 'Будильник', 'Alarm'))),
                DropdownMenuItem(value: 'notification', child: Text(tr(context, 'Уведомление', 'Notification'))),
                DropdownMenuItem(value: 'ringtone', child: Text(tr(context, 'Мелодия', 'Ringtone'))),
                DropdownMenuItem(value: 'custom', child: Text(tr(context, 'Свой', 'Custom'))),
              ],
              onChanged: (value) async {
                if (value == null) return;
                if (value == 'custom') {
                  await _pickFocusSound(context, ref);
                } else {
                  await notifier.setFocusSound(value);
                }
              },
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.folder_open_rounded),
            title: Text(tr(context, 'Выбрать свой аудиофайл', 'Choose your audio file')),
            subtitle: Text(
              settings.focusCustomSoundUri.isEmpty
                  ? tr(context, 'Выбери звук из памяти телефона', 'Choose a sound from your phone')
                  : tr(context, 'Свой звук выбран', 'Custom sound selected'),
            ),
            onTap: () => _pickFocusSound(context, ref),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.play_circle_outline_rounded),
            title: Text(tr(context, 'Проверить звук', 'Preview sound')),
            onTap: () => _previewFocusSound(context, settings.focusSound, settings.focusCustomSoundUri),
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, 'Планирование', 'Planning')),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr(context, 'Автоматический перенос задач', 'Automatically carry over tasks')),
            subtitle: Text(
              tr(context, 'Переносить незавершённые задачи на следующий день', 'Move unfinished tasks to the next day'),
            ),
            value: settings.autoCarryTasks,
            onChanged: notifier.setAutoCarryTasks,
          ),

          const SizedBox(height: 32),
          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, 'Данные', 'Data')),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.backup_outlined),
            title: Text(tr(context, 'Создать резервную копию', 'Create backup')),
            subtitle: Text(tr(context, 'Сохранить все данные Consist в JSON-файл', 'Save all Consist data to a JSON file')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _createBackup(context, ref),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restore_outlined),
            title: Text(tr(context, 'Восстановить данные', 'Restore data')),
            subtitle: Text(tr(context, 'Загрузить данные из резервной копии', 'Load data from a backup')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _restoreBackup(context, ref),
          ),

          const SizedBox(height: 32),
          const SizedBox(height: 20),
          Center(
            child: Column(
              children: [
                const ConstLogo(
                  markSize: 27,
                  wordmarkSize: 16,
                  compact: true,
                  textColor: Color(0xFFB98AFF),
                ),
                const SizedBox(height: 7),
                Text(
                  'A CONST PRODUCT',
                  style: TextStyle(
                    color: scheme.onSurface.withOpacity(0.42),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tr(context, 'Consist · Версия 1.5.0', 'Consist · Version 1.5.0'),
                  style: TextStyle(
                    color: scheme.onSurface.withOpacity(0.48),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  s.dbReady(AppDatabase.schemaVersion),
                  style: TextStyle(
                    color: scheme.onSurface.withOpacity(0.35),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickFocusSound(BuildContext context, WidgetRef ref) async {
    try {
      final uri = await _focusSoundChannel.invokeMethod<String>('pickFocusSound');
      if (!context.mounted || uri == null || uri.isEmpty) return;
      await ref.read(settingsProvider.notifier).setFocusCustomSoundUri(uri);
      await ref.read(settingsProvider.notifier).setFocusSound('custom');
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'Не удалось выбрать звук: ${error.message}', 'Could not select sound: ${error.message}'))),
      );
    }
  }

  Future<void> _previewFocusSound(
    BuildContext context,
    String sound,
    String customUri,
  ) async {
    try {
      await _focusSoundChannel.invokeMethod<void>(
        'previewFocusAlarm',
        {'sound': sound, 'customUri': customUri},
      );
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr(context, 'Проверка звука', 'Sound preview')),
          content: Text(tr(context, 'Звук воспроизводится. Остановить?', 'The sound is playing. Stop it?')),
          actions: [
            TextButton(
              onPressed: () async {
                await _focusSoundChannel.invokeMethod<void>('stopFocusAlarm');
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
              child: Text(tr(context, 'Остановить', 'Stop')),
            ),
          ],
        ),
      );
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr(context, 'Не удалось воспроизвести звук: ${error.message}', 'Could not play sound: ${error.message}'))),
      );
    }
  }

  Future<void> _createBackup(BuildContext context, WidgetRef ref) async {
    try {
      final path = await BackupService.createBackup(english: !ref.read(settingsProvider).valueOrNull!.lang.startsWith('ru'));

      if (!context.mounted || path == null) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Резервная копия успешно сохранена.', 'Backup saved successfully.')),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Ошибка создания копии: $error', 'Backup creation error: $error')),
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
        title: Text(tr(context, 'Восстановить данные?', 'Restore data?')),
        content: Text(
          tr(
            context,
            'Текущие данные приложения будут заменены данными из выбранной резервной копии. Перед продолжением убедись, что у тебя есть актуальная резервная копия.',
            'Current app data will be replaced with data from the selected backup. Before continuing, make sure you have a recent backup.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(context, 'Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(context, 'Продолжить', 'Continue')),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      final restored = await BackupService.restoreBackup(english: !ref.read(settingsProvider).valueOrNull!.lang.startsWith('ru'));

      if (!context.mounted || !restored) return;

      ref.invalidate(settingsProvider);
      ref.invalidate(todayProvider);
      ref.invalidate(quickTasksProvider);
      ref.invalidate(sportProvider);
      notifyAppDataChanged();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(context, 'Данные восстановлены. Все разделы обновлены.', 'Data restored. All sections have been refreshed.'),
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Ошибка восстановления: $error', 'Restore error: $error')),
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
              child: Text(tr(context, '$minutes мин', '$minutes min')),
            ),
        ],
        onChanged: (minutes) {
          if (minutes != null) onChanged(minutes);
        },
      ),
    );
  }
}
