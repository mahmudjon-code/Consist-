import 'package:flutter/material.dart';

import 'app_icon_service.dart';

class AppIconSettingsScreen extends StatefulWidget {
  const AppIconSettingsScreen({super.key});

  @override
  State<AppIconSettingsScreen> createState() =>
      _AppIconSettingsScreenState();
}

class _AppIconSettingsScreenState
    extends State<AppIconSettingsScreen> {
  String _selectedIcon = 'default';
  bool _loading = true;
  bool _changing = false;

  final List<Map<String, Object>> _icons = [
    {'id': 'default', 'name': 'Original', 'icon': Icons.auto_awesome},
    {'id': 'orbit', 'name': 'Orbit', 'icon': Icons.blur_circular},
    {'id': 'focus', 'name': 'Focus', 'icon': Icons.center_focus_strong},
    {'id': 'wave', 'name': 'Wave', 'icon': Icons.waves},
    {'id': 'spark', 'name': 'Spark', 'icon': Icons.flare},
    {'id': 'mono', 'name': 'Mono', 'icon': Icons.circle_outlined},
    {'id': 'aura', 'name': 'Aura', 'icon': Icons.brightness_7},
    {'id': 'cube', 'name': 'Cube', 'icon': Icons.view_in_ar},
    {'id': 'lunar', 'name': 'Lunar', 'icon': Icons.nightlight_round},
    {'id': 'helix', 'name': 'Helix', 'icon': Icons.all_inclusive},
    {'id': 'nova', 'name': 'Nova', 'icon': Icons.stars},
    {'id': 'eclipse', 'name': 'Eclipse', 'icon': Icons.brightness_2},
    {'id': 'flow', 'name': 'Flow', 'icon': Icons.water_drop},
  ];

  @override
  void initState() {
    super.initState();
    _loadCurrentIcon();
  }

  Future<void> _loadCurrentIcon() async {
    final icon = await AppIconService.getCurrentIcon();

    if (!mounted) return;

    setState(() {
      _selectedIcon = icon;
      _loading = false;
    });
  }

  Future<void> _changeIcon(String id) async {
    if (_changing || id == _selectedIcon) return;

    setState(() => _changing = true);

    final result = await AppIconService.setAppIcon(id);

    if (!mounted) return;

    setState(() {
      if (result == 'OK') {
        _selectedIcon = id;
      }
      _changing = false;
    });

    if (result == 'OK') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Иконка приложения изменена.'),
        ),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Ошибка смены иконки'),
          content: SelectableText(result),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Иконка приложения'),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _icons.length,
        gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: 1.05,
        ),
        itemBuilder: (context, index) {
          final item = _icons[index];
          final id = item['id'] as String;
          final selected = _selectedIcon == id;

          return Card(
            clipBehavior: Clip.antiAlias,
            color: selected
                ? scheme.primary.withOpacity(0.10)
                : scheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: selected
                    ? scheme.primary
                    : scheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            child: InkWell(
              onTap: _changing ? null : () => _changeIcon(id),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(23),
                    ),
                    child: Icon(
                      item['icon'] as IconData,
                      color: scheme.onPrimary,
                      size: 42,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    item['name'] as String,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (selected)
                    Icon(
                      Icons.check_circle,
                      color: scheme.primary,
                    )
                  else
                    Icon(
                      Icons.circle_outlined,
                      color: scheme.onSurface.withOpacity(0.35),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
