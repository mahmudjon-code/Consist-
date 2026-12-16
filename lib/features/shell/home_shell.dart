
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/data_refresh.dart';
import '../today/today_provider.dart';
import '../sport/sport_provider.dart';
import '../growth/growth_screen.dart';
import '../habits/habits_screen.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';
import '../sport/sport_screen.dart';
import '../today/today_screen.dart';
import '../settings/notification_service.dart';
import '../settings/settings_provider.dart';
import '../../data/settings_repository.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  Timer? _dayTimer;
  String _lastDateKey = '';
  bool _notificationConsentStarted = false;

  String _dateKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  void _refreshAll() {
    ref.invalidate(todayProvider);
    ref.invalidate(sportProvider);
    notifyAppDataChanged();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastDateKey = _dateKey();
    _dayTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final current = _dateKey();
      if (current != _lastDateKey) {
        _lastDateKey = current;
        _refreshAll();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showNotificationConsent();
    });
  }

  Future<void> _showNotificationConsent() async {
    if (_notificationConsentStarted) return;
    _notificationConsentStarted = true;

    final repository = SettingsRepository();
    final saved = await repository.all();
    if (!mounted) return;

    if (saved['notifications_prompted'] == 'true') {
      if (saved['notifications_enabled'] != 'true' &&
          await NotificationService.notificationsAreEnabled()) {
        await ref.read(settingsProvider.notifier).setNotificationsEnabled(true);
      }
      return;
    }

    if (saved['notifications_enabled'] == 'true') {
      await repository.set('notifications_prompted', 'true');
      return;
    }

    // If Android permission was granted previously, silently restore the
    // app preference and schedule reminders instead of showing another dialog.
    final alreadyAllowed =
        await NotificationService.notificationsAreEnabled();
    if (!mounted) return;
    if (alreadyAllowed) {
      await repository.set('notifications_prompted', 'true');
      await ref.read(settingsProvider.notifier).setNotificationsEnabled(true);
      return;
    }

    // Persist the one-time decision before opening UI, so rebuilding or
    // returning from Android settings cannot trigger the question again.
    await repository.set('notifications_prompted', 'true');
    if (!mounted) return;

    final english = !ref.read(stringsProvider).ru;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(english ? 'Enable reminders?' : 'Включить уведомления?'),
        content: Text(
          english
              ? 'Consist can send 3 daily reminders, with a possible fourth reminder, to help you review your plans and progress. Times and messages will vary.'
              : 'Consist может отправлять 3 напоминания в день, иногда — четвёртое, чтобы помогать проверять планы и прогресс. Время и текст напоминаний будут меняться.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(english ? 'Not now' : 'Не сейчас'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(english ? 'Enable' : 'Включить'),
          ),
        ],
      ),
    );

    if (!mounted || accepted != true) return;

    final enabled =
        await ref.read(settingsProvider.notifier).setNotificationsEnabled(true);
    if (!enabled && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            english
                ? 'Notification permission was not granted. You can enable it in Android settings.'
                : 'Разрешение на уведомления не получено. Их можно включить в настройках Android.',
          ),
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _lastDateKey = _dateKey();
      _refreshAll();
      final settings = ref.read(settingsProvider).valueOrNull;
      if (settings?.notificationsEnabled == true) {
        unawaited(() async {
          if (await NotificationService.notificationsAreEnabled()) {
            await NotificationService.scheduleSmartReminders(
              english: settings!.lang == 'en',
            );
          }
        }());
      }
    }
  }

  @override
  void dispose() {
    _dayTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    final pages = <Widget>[
      const TodayScreen(),
      const HabitsScreen(),
      const SportScreen(),
      const GrowthScreen(),
      const ProfileScreen(),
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
                'assets/icon.jpg',
                width: 30,
                height: 30,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Consist',
              style: TextStyle(
                fontWeight: FontWeight.w700,
              ),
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
          _refreshAll();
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
