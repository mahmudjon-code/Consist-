import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'core/strings.dart';
import 'features/settings/settings_provider.dart';
import 'features/shell/home_shell.dart';

class ConsistApp extends ConsumerWidget {
  const ConsistApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.valueOrNull;
    final english = s?.lang == 'en';
    final accent = accentById(s?.accent ?? 'violet');
    final mode = switch (s?.theme) {
      'light' => ThemeMode.light,
      'auto' => ThemeMode.system,
      _ => ThemeMode.dark,
    };

    return MaterialApp(
      title: 'Consist',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(accent, Brightness.light),
      darkTheme: buildTheme(accent, Brightness.dark),
      themeMode: mode,
      home: settings.when(
        data: (_) => const HomeShell(),
        loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (e, _) => Scaffold(body: Center(child: Text(english ? 'Database error: $e' : 'Ошибка базы данных: $e'))),
      ),
    );
  }
}
