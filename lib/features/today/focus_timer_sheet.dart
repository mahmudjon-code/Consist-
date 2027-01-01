import '../../core/strings.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings/notification_service.dart';

class FocusTimerSheet extends StatefulWidget {
  const FocusTimerSheet({
    super.key,
    required this.taskId,
    required this.taskTitle,
    required this.initialWorkMinutes,
    required this.initialBreakMinutes,
    required this.onSave,
    required this.onComplete,
    required this.initialFocusSound,
    required this.initialCustomSoundUri,
    required this.english,
  });

  final String taskId;
  final String taskTitle;
  final int initialWorkMinutes;
  final int initialBreakMinutes;
  final Future<void> Function(int seconds) onSave;
  final Future<void> Function() onComplete;
  final String initialFocusSound;
  final String initialCustomSoundUri;
  final bool english;

  @override
  State<FocusTimerSheet> createState() => _FocusTimerSheetState();
}

class _FocusTimerSheetState extends State<FocusTimerSheet> with WidgetsBindingObserver {
  static const MethodChannel _alarmChannel = MethodChannel('com.mahmudjon.consist/app_icon');
  static const _surface = Color(0xFF211E2B);

  Timer? _timer;
  DateTime? _startedAt;
  DateTime? _deadline;
  int _elapsedAtStart = 0;
  late int _duration;
  late int _remaining;
  late int _workDuration;
  late int _breakDuration;

  bool _isBreak = false;
  int _elapsed = 0;
  bool _running = false;
  bool _saved = false;
  bool _saving = false;
  bool _finished = false;
  bool _alarmPlaying = false;
  bool _isStopwatch = false;
  bool _restoring = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final work = widget.initialWorkMinutes.clamp(1, 180);
    final rest = widget.initialBreakMinutes.clamp(1, 60);

    _workDuration = work * 60;
    _breakDuration = rest * 60;

    _duration = _workDuration;
    _remaining = _duration;
    unawaited(_restoreNativeTimer());
  }

  Future<void> _restoreNativeTimer() async {
    try {
      final state = await _alarmChannel.invokeMapMethod<String, dynamic>(
        'getFocusTimerState', {'taskId': widget.taskId},
      );
      if (!mounted || state == null || state['exists'] != true) return;
      final mode = state['mode'] as String? ?? '';
      final running = state['running'] == true;
      final now = DateTime.now();
      setState(() {
        _isStopwatch = mode == 'stopwatch';
        _isBreak = false;
        _running = running;
        _finished = false;
        _saved = false;
        if (_isStopwatch) {
          _elapsed = (state['elapsed'] as num?)?.toInt() ?? 0;
          _elapsedAtStart = _elapsed;
          _startedAt = running ? now : null;
          _deadline = null;
        } else if (mode == 'countdown') {
          _duration = ((state['duration'] as num?)?.toInt() ?? _workDuration)
              .clamp(1, 10800);
          _workDuration = _duration;
          _remaining = ((state['remaining'] as num?)?.toInt() ?? _duration)
              .clamp(0, _duration);
          _elapsed = (_duration - _remaining).clamp(0, _duration);
          _elapsedAtStart = _elapsed;
          _startedAt = running ? now : null;
          _deadline = running ? now.add(Duration(seconds: _remaining)) : null;
        }
      });
      if (running) {
        _timer?.cancel();
        _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
      }
    } on PlatformException {
      // Keep the default idle timer if native state is unavailable.
    } catch (_) {
      // A missing or unavailable native bridge must not block the timer UI.
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  String _formatTime(int totalSeconds) {
    final value = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = value ~/ 3600;
    final minutes = (value % 3600) ~/ 60;
    final seconds = value % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${(value ~/ 60).toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String get _time => _formatTime(_isStopwatch ? _elapsed : _remaining);

  double get _progress {
    if (_isStopwatch) return 1;
    if (_duration <= 0) return 0;
    return 1 - (_remaining / _duration);
  }

  Future<void> _start() async {
    if (_restoring || _running || (!_isStopwatch && _remaining <= 0) || _finished) return;
    // Android 13+ can hide foreground-service notifications from the shade
    // until notification permission is granted. Ask at the moment the user
    // explicitly starts a focus session; never block the timer on denial.
    try {
      await NotificationService.requestPermission();
    } catch (_) {
      // The focus clock still works if notification permission is unavailable.
    }
    if (!mounted) return;
    final now = DateTime.now();

    setState(() {
      _running = true;
      if (_elapsed == 0) _saved = false;
      _finished = false;
      _startedAt = now;
      _elapsedAtStart = _elapsed;
      _deadline = _isStopwatch ? null : now.add(Duration(seconds: _remaining));
    });

    unawaited(_alarmChannel.invokeMethod<void>(
      _isStopwatch ? 'startFocusStopwatch' : 'startFocusCountdown',
      _isStopwatch
          ? {
              'elapsed': _elapsed,
              'taskId': widget.taskId,
              'taskTitle': widget.taskTitle,
              'english': widget.english,
            }
          : {
              'seconds': _remaining,
              'duration': _duration,
              'taskId': widget.taskId,
              'taskTitle': widget.taskTitle,
              'english': widget.english,
            },
    ));

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  void _tick() {
    if (!mounted || !_running) return;
    final now = DateTime.now();

    if (_isStopwatch && !_isBreak) {
      final startedAt = _startedAt;
      if (startedAt == null) return;
      final elapsed = _elapsedAtStart + now.difference(startedAt).inSeconds;
      if (elapsed != _elapsed) setState(() => _elapsed = elapsed);
      return;
    }

    final deadline = _deadline;
    if (deadline == null) return;
    final millisecondsLeft = deadline.difference(now).inMilliseconds;
    if (millisecondsLeft <= 0) {
      _timer?.cancel();
      _timer = null;
      setState(() {
        _remaining = 0;
        if (!_isBreak) _elapsed = _duration;
        _running = false;
        _finished = true;
        _startedAt = null;
        _deadline = null;
      });
      unawaited(_completeTimedSession());
      return;
    }

    final remaining = (millisecondsLeft / 1000).ceil();
    final elapsed = _duration - remaining;
    if (remaining != _remaining || (!_isBreak && elapsed != _elapsed)) {
      setState(() {
        _remaining = remaining;
        if (!_isBreak) _elapsed = elapsed;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  Future<void> _completeTimedSession() async {
    if (!_isBreak) {
      await _save();
      await widget.onComplete();
      await _clearPersistedSession();
    }
    await _startAlarm();
  }

  Future<void> _startAlarm() async {
    try {
      await _alarmChannel.invokeMethod<void>(
        'startFocusAlarm',
        {
          'sound': widget.initialFocusSound,
          'customUri': widget.initialCustomSoundUri,
          'english': widget.english,
        },
      );
      if (mounted) setState(() => _alarmPlaying = true);
    } on PlatformException {
      if (mounted) {
        setState(() => _alarmPlaying = false);
      }
    }
  }

  Future<void> _stopAlarm() async {
    try {
      await _alarmChannel.invokeMethod<void>('stopFocusAlarm');
    } catch (_) {
      // The timer UI must remain usable even if native audio is unavailable.
    }
    if (mounted) setState(() => _alarmPlaying = false);
  }

  Future<void> _finishStopwatch() async {
    if (!_isStopwatch || _finished || _elapsed <= 0) return;
    _pause();
    setState(() => _finished = true);
    await _save();
    await widget.onComplete();
    await _clearPersistedSession();
    await _stopAlarm();
  }

  Future<void> _finishCountdown() async {
    if (_isStopwatch || _isBreak || _finished || _elapsed <= 0) return;
    _pause();
    await _stopAlarm();
    setState(() {
      _remaining = 0;
      _finished = true;
    });
    await _save();
    await widget.onComplete();
    await _clearPersistedSession();
  }

  void _selectMode(bool stopwatch) {
    if (_restoring || _running || _elapsed > 0 || _finished) return;
    setState(() {
      _isStopwatch = stopwatch;
      _remaining = _duration;
    });
  }

  void _pause() {
    if (_running) _tick();
    _timer?.cancel();
    _timer = null;
    _startedAt = null;
    _deadline = null;
    unawaited(_alarmChannel.invokeMethod<void>(
      'pauseFocusTimer', {'taskId': widget.taskId},
    ));

    if (!mounted) return;

    setState(() {
      _running = false;
    });
  }

  void _startBreak() {
    _stopAlarm();
    _pause();

    setState(() {
      _isBreak = true;
      _duration = _breakDuration;
      _remaining = _breakDuration;
      _elapsed = 0;
      _saved = true;
      _finished = false;
    });

    unawaited(_start());
  }

  void _returnToWork() {
    _stopAlarm();
    _pause();

    setState(() {
      _isBreak = false;
      _duration = _workDuration;
      _remaining = _workDuration;
      _elapsed = 0;
      _saved = true;
      _finished = false;
    });
  }

  Future<void> _reset() async {
    await _stopAlarm();
    _pause();
    await _save();

    if (!mounted) return;

    await _clearPersistedSession();
    if (!mounted) return;
    setState(() {
      _remaining = _duration;
      _elapsed = 0;
      _saved = true;
      _finished = false;
    });
  }

  void _selectDuration(int minutes) {
    if (_running || _elapsed > 0 || _isBreak) return;

    setState(() {
      _workDuration = minutes * 60;
      _duration = _workDuration;
      _remaining = _duration;
      _finished = false;
      _saved = false;
    });
  }

  Future<void> _clearPersistedSession() async {
    try {
      await _alarmChannel.invokeMethod<void>(
        'clearFocusTimer', {'taskId': widget.taskId},
      );
    } on PlatformException {
      // Local task progress is still saved if native cleanup is unavailable.
    }
  }

  Future<void> _save() async {
    if (_isBreak || _saved || _saving || _elapsed <= 0) {
      return;
    }

    _saving = true;

    try {
      await widget.onSave(_elapsed);
      _saved = true;
    } finally {
      _saving = false;
    }
  }

  Future<void> _close() async {
    // Closing the sheet is not the same as ending or pausing a focus session.
    // The Android foreground service owns the live clock while the UI is hidden.
    await _stopAlarm();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _alarmChannel.invokeMethod<void>('stopFocusAlarm');
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final ringSize = (MediaQuery.sizeOf(context).width - 76)
        .clamp(220.0, 280.0)
        .toDouble();
    final phaseLabel = _isBreak
        ? tr(context, 'ВРЕМЯ ВОССТАНОВЛЕНИЯ', 'RECOVERY TIME')
        : _isStopwatch
            ? tr(context, 'СВОБОДНЫЙ РЕЖИМ', 'OPEN-ENDED SESSION')
            : tr(context, 'ГЛУБОКАЯ РАБОТА', 'DEEP WORK');
    final statusLabel = _isBreak
        ? (_finished
            ? tr(context, 'Перерыв завершён', 'Break completed')
            : _running
                ? tr(context, 'Отдыхай и восстановись', 'Take a moment to recharge')
                : tr(context, 'Перерыв на паузе', 'Break paused'))
        : (_finished
            ? tr(context, 'Отличная работа. Сессия завершена.', 'Well done. Session completed.')
            : _running
                ? tr(context, 'Оставайся в потоке', 'Stay in the flow')
                : _elapsed > 0
                    ? tr(context, 'Сессия приостановлена', 'Session paused')
                    : tr(context, 'Всё готово. Начни, когда будешь готов.', 'Everything is ready. Start when you are.'));

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF111827), Color(0xFF17152A), Color(0xFF20172D)],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.bolt_rounded, color: accent, size: 23),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(context, 'ФОКУС-СЕССИЯ', 'FOCUS SESSION'),
                          style: TextStyle(
                            color: accent,
                            fontSize: 11,
                            letterSpacing: 1.7,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _isBreak
                              ? tr(context, 'Время перезагрузки', 'Time to recharge')
                              : tr(context, 'Работай с намерением', 'Work with intention'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: tr(context, 'Закрыть', 'Close'),
                    onPressed: _close,
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.055),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.track_changes_rounded, color: accent, size: 21),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(context, 'ТЕКУЩАЯ ЗАДАЧА', 'CURRENT TASK'),
                            style: const TextStyle(
                              color: Color(0xFF9998AA),
                              fontSize: 10,
                              letterSpacing: 1.3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.taskTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.07)),
                ),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(tr(context, 'Обратный отсчёт', 'Countdown')),
                      icon: const Icon(Icons.hourglass_bottom_rounded, size: 17),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(tr(context, 'Секундомер', 'Stopwatch')),
                      icon: const Icon(Icons.av_timer_rounded, size: 17),
                    ),
                  ],
                  selected: {_isStopwatch},
                  onSelectionChanged: (selection) => _selectMode(selection.first),
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    textStyle: const WidgetStatePropertyAll(
                      TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 26),
              Text(
                phaseLabel,
                style: TextStyle(
                  color: accent.withOpacity(0.95),
                  fontSize: 10,
                  letterSpacing: 2.2,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 15),
              SizedBox(
                width: ringSize,
                height: ringSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: _isStopwatch ? null : _progress,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        backgroundColor: Colors.white.withOpacity(0.075),
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                    Container(
                      width: ringSize - 34,
                      height: ringSize - 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: [Color(0xFF28243B), Color(0xFF171827)],
                        ),
                        border: Border.all(color: Colors.white.withOpacity(0.055)),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withOpacity(0.10),
                            blurRadius: 34,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isBreak ? Icons.self_improvement_rounded : Icons.bolt_rounded,
                            color: accent,
                            size: 25,
                          ),
                          const SizedBox(height: 10),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Text(
                              _time,
                              key: ValueKey(_time),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 52,
                                height: 1,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.8,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              statusLabel,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: const TextStyle(
                                color: Color(0xFFAAA9BA),
                                fontSize: 11,
                                height: 1.3,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              if (!_isBreak && !_isStopwatch)
                Column(
                  children: [
                    Text(
                      tr(context, 'ДЛИТЕЛЬНОСТЬ СЕССИИ', 'SESSION LENGTH'),
                      style: const TextStyle(
                        color: Color(0xFF9998AA),
                        fontSize: 10,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _durationButton(15),
                        const SizedBox(width: 9),
                        _durationButton(25),
                        const SizedBox(width: 9),
                        _durationButton(50),
                      ],
                    ),
                  ],
                ),
              const SizedBox(height: 20),
              if (!_isBreak && !_finished && _elapsed > 0) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isStopwatch ? _finishStopwatch : _finishCountdown,
                    icon: const Icon(Icons.check_circle_rounded),
                    label: Text(tr(context, 'Завершить и отметить задачу', 'Finish and complete task')),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF237C68),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                const SizedBox(height: 11),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isBreak
                          ? (_remaining == _breakDuration ? null : _reset)
                          : (_elapsed == 0 && !_running ? null : _reset),
                      icon: const Icon(Icons.restart_alt_rounded),
                      label: Text(tr(context, 'Сброс', 'Reset')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: BorderSide(color: Colors.white.withOpacity(0.16)),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _isStopwatch
                          ? (_running ? _pause : (_finished ? _close : _start))
                          : _finished
                              ? (_isBreak ? _returnToWork : _startBreak)
                              : _running
                                  ? _pause
                                  : _start,
                      icon: Icon(
                        _finished
                            ? (_isBreak ? Icons.work_outline_rounded : Icons.coffee_rounded)
                            : _running
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                      ),
                      label: Text(
                        _isStopwatch
                            ? (_finished
                                ? tr(context, 'Закрыть', 'Close')
                                : _running
                                    ? tr(context, 'Пауза', 'Pause')
                                    : tr(context, 'Начать', 'Start'))
                            : _finished
                                ? (_isBreak ? tr(context, 'К фокусу', 'Back to focus') : tr(context, 'Начать перерыв', 'Start break'))
                                : _running
                                    ? tr(context, 'Пауза', 'Pause')
                                    : tr(context, 'Начать фокус', 'Start focus'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Theme.of(context).colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                ],
              ),
              if (_alarmPlaying) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _stopAlarm,
                    icon: const Icon(Icons.volume_off_rounded),
                    label: Text(tr(context, 'Остановить сигнал', 'Stop alarm')),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFB44351),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                tr(context, 'Один фокус. Одна задача. Шаг за шагом.', 'One focus. One task. One step at a time.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF77778B), fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _durationButton(int minutes) {
    final selected = _duration == minutes * 60;
    final accent = Theme.of(context).colorScheme.primary;

    return Expanded(
      child: OutlinedButton(
        onPressed: _running || _elapsed > 0
            ? null
            : () => _selectDuration(minutes),
        style: OutlinedButton.styleFrom(
          foregroundColor: selected ? accent : Colors.white,
          backgroundColor: selected
              ? accent.withOpacity(0.12)
              : _surface,
          side: BorderSide(
            color: selected ? accent : _surface,
          ),
          padding: const EdgeInsets.symmetric(vertical: 11),
        ),
        child: Text(tr(context, '$minutes мин', '$minutes min')),
      ),
    );
  }
}
