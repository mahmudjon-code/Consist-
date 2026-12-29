import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/branding/const_splash_gate.dart';
import 'core/theme.dart';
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
        data: (_) => const ConstSplashGate(child: HomeShell()),
        loading: () => const _StartupLoadingView(),
        error: (e, _) => Scaffold(
          body: Center(
            child: Text(
              english ? 'Database error: $e' : 'Ошибка базы данных: $e',
            ),
          ),
        ),
      ),
    );
  }
}

class _StartupLoadingView extends StatelessWidget {
  const _StartupLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF07060B),
      body: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      ),
    );
  }
}
