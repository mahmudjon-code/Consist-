import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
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
      return const Scaffold(body: SizedBox());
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

          const SizedBox(height: 36),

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
}
