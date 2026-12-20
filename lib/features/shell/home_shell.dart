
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
import '../widgets/android_widget_service.dart';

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

  void _onDataRevision() {
    final settings = ref.read(settingsProvider).valueOrNull;
    unawaited(AndroidWidgetService.refresh(english: settings?.lang == 'en'));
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
    appDataRevision.addListener(_onDataRevision);
    _dayTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final current = _dateKey();
      if (current != _lastDateKey) {
        _lastDateKey = current;
        _refreshAll();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showNotificationConsent();
      final settings = ref.read(settingsProvider).valueOrNull;
      unawaited(AndroidWidgetService.refresh(english: settings?.lang == 'en'));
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
      builder: (dialogContext) {
        final scheme = Theme.of(dialogContext).colorScheme;
        return Dialog(
          backgroundColor: scheme.surface,
          insetPadding: const EdgeInsets.symmetric(horizontal: 26),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(color: scheme.primary.withOpacity(0.18)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          scheme.primary.withOpacity(0.24),
                          scheme.primary.withOpacity(0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(
                      Icons.notifications_active_rounded,
                      color: scheme.primary,
                      size: 30,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    english ? 'Stay on track' : 'Сохраняй свой ритм',
                    textAlign: TextAlign.center,
                    style: Theme.of(dialogContext).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  english
                      ? 'Consist will send a few thoughtful reminders during the day. You stay in control.'
                      : 'Consist будет ненавязчиво напоминать о планах в течение дня. Ты сам управляешь своим временем.',
                  textAlign: TextAlign.center,
                  style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: scheme.primary.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Column(
                    children: [
                      _notificationBenefit(
                        dialogContext,
                        Icons.wb_sunny_outlined,
                        english ? 'A clear start to the day' : 'Спокойное начало дня',
                      ),
                      const SizedBox(height: 11),
                      _notificationBenefit(
                        dialogContext,
                        Icons.track_changes_rounded,
                        english ? 'A quick progress check' : 'Короткая проверка прогресса',
                      ),
                      const SizedBox(height: 11),
                      _notificationBenefit(
                        dialogContext,
                        Icons.nights_stay_outlined,
                        english ? 'A simple evening review' : 'Небольшой вечерний итог',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: Text(english ? 'Not now' : 'Не сейчас'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        child: Text(english ? 'Enable' : 'Включить'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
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

  Widget _notificationBenefit(
    BuildContext context,
    IconData icon,
    String label,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, color: scheme.primary, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Icon(Icons.check_rounded, color: scheme.primary, size: 16),
      ],
    );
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
    appDataRevision.removeListener(_onDataRevision);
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
