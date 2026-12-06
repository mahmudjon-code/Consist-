import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../habits/habits_screen.dart';
import '../settings/settings_screen.dart';
import '../today/today_screen.dart';
import 'placeholder_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    final pages = <Widget>[
      const TodayScreen(),
      const HabitsScreen(),
      PlaceholderScreen(
        title: s.sport,
        icon: Icons.fitness_center_outlined,
      ),
      PlaceholderScreen(
        title: s.growth,
        icon: Icons.show_chart,
      ),
      PlaceholderScreen(
        title: s.profile,
        icon: Icons.person_outline,
      ),
    ];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/logo.png',
                width: 30,
                height: 30,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Consist',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: s.settings,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SettingsScreen(),
              ),
            ),
          ),
        ],
      ),
      body: Container(
        color: theme.scaffoldBackgroundColor,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -1.15),
                  radius: 1.35,
                  colors: [
                    accent.withOpacity(0.28),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.65],
                ),
              ),
            ),
            IndexedStack(
              index: _index,
              children: pages,
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          setState(() => _index = i);
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.today_outlined),
            label: s.today,
          ),
          NavigationDestination(
            icon: const Icon(Icons.repeat),
            label: s.habits,
          ),
          NavigationDestination(
            icon: const Icon(Icons.fitness_center_outlined),
            label: s.sport,
          ),
          NavigationDestination(
            icon: const Icon(Icons.show_chart),
            label: s.growth,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            label: s.profile,
          ),
        ],
      ),
    );
  }
}
