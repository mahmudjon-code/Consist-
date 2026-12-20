import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import 'notification_service.dart';
import 'notification_sound.dart';
import 'notification_sound_bridge.dart';
import 'settings_provider.dart';

class NotificationSoundSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSoundSettingsScreen({
    super.key,
    required this.initialSoundId,
    required this.initialCustomUri,
  });

  final String initialSoundId;
  final String initialCustomUri;

  @override
  ConsumerState<NotificationSoundSettingsScreen> createState() =>
      _NotificationSoundSettingsScreenState();
}

class _NotificationSoundSettingsScreenState
    extends ConsumerState<NotificationSoundSettingsScreen> {
  late String _selectedSoundId;
  late String _customUri;
  bool _saving = false;
  bool _previewing = false;

  @override
  void initState() {
    super.initState();
    final selection = NotificationSoundSelection.fromSettings(
      soundId: widget.initialSoundId,
      customUri: widget.initialCustomUri,
    );
    _selectedSoundId = selection.soundId;
    _customUri = selection.customUri;
  }

  @override
  void dispose() {
    if (_previewing) {
      unawaited(NotificationSoundBridge.stopPreview());
    }
    super.dispose();
  }

  NotificationSoundSelection get _selection =>
      NotificationSoundSelection.fromSettings(
        soundId: _selectedSoundId,
        customUri: _customUri,
      );

  bool get _isCustomSelected => _selection.isCustom;

  Future<void> _stopPreview() async {
    try {
      await NotificationSoundBridge.stopPreview();
    } catch (_) {
      // Preview cleanup must not prevent the settings screen from closing.
    }
    if (mounted) setState(() => _previewing = false);
  }

  Future<void> _previewSelected() async {
    if (_previewing) {
      await _stopPreview();
      return;
    }
    try {
      await NotificationSoundBridge.preview(
        soundId: _selection.soundId,
        customUri: _selection.customUri,
      );
      if (mounted) setState(() => _previewing = true);
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              'Не удалось воспроизвести аудио. Выбери другой файл.',
              'Could not play this audio. Choose another file.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _pickCustomAudio() async {
    try {
      final uri = await NotificationSoundBridge.pickCustomAudio();
      if (!mounted || uri == null || uri.isEmpty) return;
      final readable = await NotificationSoundBridge.canReadCustomAudio(uri);
      if (!mounted) return;
      if (!readable) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Не удалось получить доступ к выбранному аудиофайлу.',
                'Could not access the selected audio file.',
              ),
            ),
          ),
        );
        return;
      }
      if (_previewing) await _stopPreview();
      setState(() {
        _selectedSoundId = 'custom';
        _customUri = uri;
      });
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(context, 'Не удалось открыть выбор аудио.', 'Could not open the audio picker.'),
          ),
        ),
      );
    }
  }

  Future<void> _applySelection() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (_previewing) await _stopPreview();
      await ref.read(settingsProvider.notifier).setNotificationSoundSelection(
            soundId: _selection.soundId,
            customUri: _selection.customUri,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(context, 'Звук уведомлений сохранён.', 'Notification sound saved.'),
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(context, 'Не удалось сохранить звук.', 'Could not save the sound.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _testSelection() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (_previewing) await _stopPreview();
      await ref.read(settingsProvider.notifier).setNotificationSoundSelection(
            soundId: _selection.soundId,
            customUri: _selection.customUri,
          );
      var permissionGranted =
          await NotificationService.notificationsAreEnabled();
      if (!permissionGranted) {
        permissionGranted = await NotificationService.requestPermission();
      }
      if (!permissionGranted) {
        throw PlatformException(
          code: 'NOTIFICATION_PERMISSION_DENIED',
          message: 'Android notification permission was not granted.',
        );
      }
      final english = ref.read(settingsProvider).valueOrNull?.lang == 'en';
      final delivered =
          await NotificationService.showTestNotification(english: english);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            delivered
                ? tr(context, 'Тестовое уведомление отправлено.', 'Test notification sent.')
                : tr(
                    context,
                    'Разреши уведомления Consist в настройках Android.',
                    'Enable Consist notifications in Android settings.',
                  ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final detail = error is PlatformException
          ? '${error.code}: ${error.message ?? 'no details'}'
          : error.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 7),
          content: Text(
            tr(
              context,
              'Не удалось отправить тестовое уведомление. Причина: $detail',
              'Could not send the test notification. Reason: $detail',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsProvider).valueOrNull;
    final english = settings?.lang == 'en';

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Звук уведомлений', 'Notification sound')),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                Text(
                  tr(
                    context,
                    'Выбери сигнал, который будет звучать в напоминаниях Consist.',
                    'Choose the signal used by Consist reminders.',
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                for (final option in notificationSoundOptions)
                  _soundCard(
                    option: option,
                    selected: _selectedSoundId == option.id,
                    english: english,
                    scheme: scheme,
                  ),
                const SizedBox(height: 8),
                Card(
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: _isCustomSelected
                          ? scheme.primary
                          : scheme.outlineVariant,
                      width: _isCustomSelected ? 2 : 1,
                    ),
                  ),
                  child: InkWell(
                    onTap: _pickCustomAudio,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(Icons.folder_open_rounded, color: scheme.primary),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(context, 'Свой аудиофайл', 'Custom audio file'),
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _isCustomSelected
                                      ? tr(context, 'Файл выбран', 'File selected')
                                      : tr(context, 'Импортировать аудио с телефона', 'Import audio from your phone'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (_isCustomSelected)
                            Icon(Icons.check_circle, color: scheme.primary)
                          else
                            const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_previewing)
                  OutlinedButton.icon(
                    onPressed: _stopPreview,
                    icon: const Icon(Icons.stop_rounded),
                    label: Text(tr(context, 'Остановить предпрослушивание', 'Stop preview')),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: _previewSelected,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(tr(context, 'Прослушать выбранный звук', 'Preview selected sound')),
                  ),
                const SizedBox(height: 8),
                Text(
                  tr(
                    context,
                    'Если звук канала уже изменён в настройках Android, системные настройки канала имеют приоритет.',
                    'If the channel sound was changed in Android settings, Android channel settings take priority.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _applySelection,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded),
                      label: Text(tr(context, 'Сохранить звук', 'Save sound')),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _saving ? null : _testSelection,
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: Text(tr(context, 'Отправить тестовое уведомление', 'Send test notification')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _soundCard({
    required NotificationSoundOption option,
    required bool selected,
    required bool english,
    required ColorScheme scheme,
  }) {
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: () {
          if (_previewing) unawaited(_stopPreview());
          setState(() {
            _selectedSoundId = option.id;
            _customUri = '';
          });
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      english ? option.titleEn : option.titleRu,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      english ? option.descriptionEn : option.descriptionRu,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle, color: scheme.primary)
              else
                const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
