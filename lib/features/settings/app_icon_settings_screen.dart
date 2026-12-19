import '../../core/strings.dart';
import 'package:flutter/material.dart';

import 'app_icon_service.dart';

class AppIconSettingsScreen extends StatefulWidget {
  const AppIconSettingsScreen({super.key});

  @override
  State<AppIconSettingsScreen> createState() =>
      _AppIconSettingsScreenState();
}

class _AppIconSettingsScreenState extends State<AppIconSettingsScreen> {
  String _currentIcon = 'default';
  String _pendingIcon = 'default';
  bool _loading = true;
  bool _changing = false;

  final List<Map<String, String>> _icons = [
    {'id': 'default', 'name': 'Consist Original', 'asset': 'assets/icon.jpg'},
    {'id': 'aura', 'name': 'Aura', 'asset': 'assets/icon_aura.png'},
    {'id': 'cube', 'name': 'Cube', 'asset': 'assets/icon_cube.png'},
    {'id': 'lunar', 'name': 'Lunar', 'asset': 'assets/icon_lunar.png'},
    {'id': 'prism', 'name': 'Prism', 'asset': 'assets/icon_prism.png'},
    {'id': 'halo', 'name': 'Halo', 'asset': 'assets/icon_halo.png'},
    {'id': 'vertex', 'name': 'Vertex', 'asset': 'assets/icon_vertex.png'},
    {'id': 'orbit', 'name': 'Orbit', 'asset': 'assets/icon_orbit.png'},
    {'id': 'nova', 'name': 'Nova', 'asset': 'assets/icon_nova.png'},
    {'id': 'eclipse', 'name': 'Eclipse', 'asset': 'assets/icon_eclipse.png'},
    {'id': 'flow', 'name': 'Flow', 'asset': 'assets/icon_flow.png'},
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
      _currentIcon = icon;
      _pendingIcon = icon;
      _loading = false;
    });
  }

  Future<void> _applySelectedIcon() async {
    if (_changing || _pendingIcon == _currentIcon) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Изменить иконку?', 'Change app icon?')),
        content: const Text(
          'Consist применит выбранную иконку и закроется. '
          'После этого новый значок должен появиться в меню приложений.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr(context, 'Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr(context, 'Изменить', 'Apply')),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _changing = true);

    final result = await AppIconService.setAppIcon(_pendingIcon);
    final verifiedIcon = result == 'OK'
        ? await AppIconService.getCurrentIcon()
        : _currentIcon;

    if (!mounted) return;

    if (result == 'OK' && verifiedIcon == _pendingIcon) {
      setState(() {
        _currentIcon = _pendingIcon;
        _changing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            tr(context, 'Иконка подтверждена Android. Consist сейчас закроется.', 'Android confirmed the icon. Consist will now close.'),
          ),
        ),
      );
    } else {
      setState(() => _changing = false);

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr(context, 'Не удалось изменить иконку', 'Could not change app icon')),
          content: SelectableText(result == 'OK' ? tr(context, 'Android не подтвердил выбранную иконку после переключения.', 'Android did not confirm the selected icon after switching.') : result),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(tr(context, 'Закрыть', 'Close')),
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
        title: Text(tr(context, 'Иконка приложения', 'App icon')),
      ),
      body: Column(
        children: [
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              itemCount: _icons.length,
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: 0.92,
              ),
              itemBuilder: (context, index) {
                final item = _icons[index];
                final id = item['id'] as String;
                final selected = _pendingIcon == id;
                final isCurrent = _currentIcon == id;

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
                    onTap: _changing
                        ? null
                        : () => setState(() => _pendingIcon = id),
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
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(23),
                            child: Image.asset(
                              item['asset']!,
                              width: 76,
                              height: 76,
                              fit: BoxFit.cover,
                            ),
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
                        if (isCurrent)
                          Text(
                            tr(context, 'Текущая', 'Current'),
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else if (selected)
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
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _changing || _pendingIcon == _currentIcon
                      ? null
                      : _applySelectedIcon,
                  icon: _changing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.check),
                  label: Text(_changing ? tr(context, 'Применение...', 'Applying...') : tr(context, 'Применить', 'Apply')),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
