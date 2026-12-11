
import 'package:flutter/material.dart';
import '../../core/strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import 'settings_provider.dart';

class AccentSettingsScreen extends ConsumerWidget {
  const AccentSettingsScreen({super.key});

  static const Map<String, String> _names = {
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
        'malachite': tr(context, tr(context, 'Малахитовый', 'Malachite'), 'Malachite'),
    'carmine': tr(context, tr(context, 'Кармин', 'Carmine'), 'Carmine'),
    'periwinkle': tr(context, tr(context, 'Барвинок', 'Periwinkle'), 'Periwinkle'),
    'emerald': tr(context, tr(context, 'Изумрудный', 'Emerald'), 'Emerald'),
    'indigo': tr(context, tr(context, 'Индиго', 'Indigo'), 'Indigo'),
    'saffron': tr(context, tr(context, 'Шафрановый', 'Saffron'), 'Saffron'),
    'magenta': tr(context, tr(context, 'Маджента', 'Magenta'), 'Magenta'),
    'terracotta': tr(context, tr(context, 'Терракотовый', 'Terracotta'), 'Terracotta'),
    'burgundy': tr(context, tr(context, 'Бургундия', 'Burgundy'), 'Burgundy'),
    'slate': tr(context, tr(context, 'Сланцевый', 'Slate'), 'Slate'),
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
        title: const Text(tr(context, tr(context, 'Акцентный цвет', 'Accent color'), 'Accent color')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr(context, tr(context, 'Выбери цвет интерфейса', 'Choose an interface color'), 'Choose an interface color'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            tr(context, tr(context, 'Цвет будет применён ко всему приложению.', 'This color will be applied throughout the app.'), 'This color will be applied throughout the app.'),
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
