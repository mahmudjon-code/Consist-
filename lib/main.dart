
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/settings_repository.dart';
import 'features/settings/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await NotificationService.initialize();

    final settings = await SettingsRepository().all();

    if (settings['notifications_enabled'] == 'true') {
      final hour =
          int.tryParse(settings['notification_hour'] ?? '8') ?? 8;
      final minute =
          int.tryParse(settings['notification_minute'] ?? '0') ?? 0;

      await NotificationService.scheduleDailyReminder(
        hour: hour,
        minute: minute,
      );
    }
  } catch (_) {
    // Ошибка уведомлений не должна мешать запуску приложения.
  }

  runApp(const ProviderScope(child: ConsistApp()));
}
