
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import 'settings_provider.dart';

class AccentSettingsScreen extends ConsumerWidget {
  const AccentSettingsScreen({super.key});

  static const Map<String, String> _names = {
    'violet': 'Фиолетовый',
    'blue': 'Синий',
    'teal': 'Бирюзовый',
    'mint': 'Мятный',
    'lime': 'Лаймовый',
    'cyan': 'Голубой',
    'gold': 'Золотой',
    'orange': 'Оранжевый',
    'rose': 'Розовый',
    'coral': 'Коралловый',
        'malachite': 'Малахитовый',
    'carmine': 'Кармин',
    'periwinkle': 'Барвинок',
    'emerald': 'Изумрудный',
    'indigo': 'Индиго',
    'saffron': 'Шафрановый',
    'magenta': 'Маджента',
    'terracotta': 'Терракотовый',
    'burgundy': 'Бургундия',
    'slate': 'Сланцевый',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).valueOrNull;
    final scheme = Theme.of(context).colorScheme;

    if (settings == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Акцентный цвет'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Выбери цвет интерфейса',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Цвет будет применён ко всему приложению.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface.withOpacity(0.6),
                ),
          ),
          const SizedBox(height: 24),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: accents.length,
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.55,
            ),
            itemBuilder: (context, index) {
              final accent = accents[index];
              final selected = settings.accent == accent.id;

              return Card(
                clipBehavior: Clip.antiAlias,
                color: selected
                    ? accent.color.withOpacity(0.13)
                    : scheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: selected
                        ? accent.color
                        : scheme.outlineVariant,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: InkWell(
                  onTap: () async {
                    await ref
                        .read(settingsProvider.notifier)
                        .setAccent(accent.id);

                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: accent.color,
                            shape: BoxShape.circle,
                          ),
                          child: selected
                              ? Icon(
                                  Icons.check,
                                  color: accent.onColor,
                                  size: 20,
                                )
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _names[accent.id] ?? accent.id,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
