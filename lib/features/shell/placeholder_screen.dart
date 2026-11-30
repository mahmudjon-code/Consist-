import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../../core/strings.dart';

/// Temporary screen for sections that are built in later phases.
class PlaceholderScreen extends ConsumerWidget {
  const PlaceholderScreen({super.key, required this.title, required this.icon, this.showDate = false});

  final String title;
  final IconData icon;
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: scheme.primary),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            if (showDate) ...[
              const SizedBox(height: 6),
              Text(todayKey(), style: TextStyle(color: scheme.onSurface.withOpacity(0.6))),
            ],
            const SizedBox(height: 12),
            Text(
              s.comingSoon,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurface.withOpacity(0.6)),
            ),
          ],
        ),
      ),
    );
  }
}
