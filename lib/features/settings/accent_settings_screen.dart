
import 'package:flutter/material.dart';
import '../../core/strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import 'settings_provider.dart';

class AccentSettingsScreen extends ConsumerWidget {
  const AccentSettingsScreen({super.key});

  static Map<String, String> _names(BuildContext context) => {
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
    'carmine': tr(context, 'Кармин', 'Carmine'),
    'periwinkle': tr(context, 'Барвинок', 'Periwinkle'),
    'emerald': tr(context, 'Изумрудный', 'Emerald'),
    'indigo': tr(context, 'Индиго', 'Indigo'),
    'saffron': tr(context, 'Шафрановый', 'Saffron'),
    'magenta': tr(context, 'Маджента', 'Magenta'),
    'terracotta': tr(context, 'Терракотовый', 'Terracotta'),
    'burgundy': tr(context, 'Бургундия', 'Burgundy'),
    'slate': tr(context, 'Сланцевый', 'Slate'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(stringsProvider);
    final settings = ref.watch(settingsProvider).valueOrNull;
    final scheme = Theme.of(context).colorScheme;

    if (settings == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Акцентный цвет', 'Accent color')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr(context, 'Выбери цвет интерфейса', 'Choose an interface color'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            tr(context, 'Цвет будет применён ко всему приложению.', 'This color will be applied throughout the app.'),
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
                            _names(context)[accent.id] ?? accent.id,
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
