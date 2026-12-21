
import 'package:flutter/material.dart';

import 'app_icon_service.dart';

class AppIconSettings extends StatefulWidget {
  const AppIconSettings({super.key});

  @override
  State<AppIconSettings> createState() => _AppIconSettingsState();
}

class _AppIconSettingsState extends State<AppIconSettings> {
  String _selectedIcon = 'default';
  bool _loading = true;
  bool _changing = false;

  final List<Map<String, dynamic>> _icons = [
    {'id': 'default', 'name': 'Original', 'icon': Icons.auto_awesome},
    {'id': 'aura', 'name': 'Aura', 'icon': Icons.blur_on},
    {'id': 'cube', 'name': 'Cube', 'icon': Icons.view_in_ar},
    {'id': 'lunar', 'name': 'Lunar', 'icon': Icons.dark_mode_outlined},
    {'id': 'nova', 'name': 'Nova', 'icon': Icons.brightness_7_outlined},
    {'id': 'eclipse', 'name': 'Eclipse', 'icon': Icons.brightness_2_outlined},
    {'id': 'flow', 'name': 'Flow', 'icon': Icons.waves},
    {'id': 'crystal', 'name': 'Crystal', 'icon': Icons.diamond_outlined},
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
    final success = result == 'OK';

    if (!mounted) return;

    setState(() {
      if (success) {
        _selectedIcon = id;
      }
      _changing = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Иконка приложения изменена.'
              : 'Не удалось изменить иконку: $result',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return Column(
      children: [
        for (final item in _icons)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              child: Icon(item['icon'] as IconData),
            ),
            title: Text(item['name'] as String),
            trailing: _selectedIcon == item['id']
                ? const Icon(
                    Icons.check_circle,
                    color: Colors.green,
                  )
                : const Icon(Icons.chevron_right),
            enabled: !_changing,
            onTap: () => _changeIcon(item['id'] as String),
          ),
      ],
    );
  }
}
