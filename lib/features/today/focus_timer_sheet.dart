import 'dart:ui' show FontFeature;
import '../../core/strings.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class FocusTimerSheet extends StatefulWidget {
  const FocusTimerSheet({
    super.key,
    required this.taskTitle,
    required this.initialWorkMinutes,
    required this.initialBreakMinutes,
    required this.onSave,
    required this.onComplete,
    required this.initialFocusSound,
    required this.initialCustomSoundUri,
    required this.english,
  });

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
  static const _background = Color(0xFF17151D);
  static const _surface = Color(0xFF211E2B);
  static const _muted = Color(0xFF8E8A9C);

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
  int _overtimeSeconds = 0;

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

  void _start() {
    if (_running || (!_isStopwatch && _remaining <= 0) || _finished) return;
    final now = DateTime.now();

    setState(() {
      _running = true;
      if (_elapsed == 0) _saved = false;
      _finished = false;
      _startedAt = now;
      _elapsedAtStart = _elapsed;
      _deadline = _isStopwatch ? null : now.add(Duration(seconds: _remaining));
    });

    if (!_isStopwatch) {
      unawaited(_alarmChannel.invokeMethod<void>('startFocusCountdown', {
        'seconds': _remaining,
        'taskTitle': widget.taskTitle,
        'english': widget.english,
      }));
    }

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
  }

  void _selectMode(bool stopwatch) {
    if (_running || _elapsed > 0 || _finished) return;
    setState(() {
      _isStopwatch = stopwatch;
      _remaining = _duration;
      _overtimeSeconds = 0;
    });
  }

  void _pause() {
    if (_running) _tick();
    _timer?.cancel();
    _timer = null;
    _startedAt = null;
    _deadline = null;
    _alarmChannel.invokeMethod<void>('stopFocusCountdown');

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

    _start();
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

    setState(() {
      _remaining = _duration;
      _elapsed = 0;
      _overtimeSeconds = 0;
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
      _overtimeSeconds = 0;
      _saved = false;
    });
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
    await _stopAlarm();
    _pause();
    await _save();

    if (mounted) {
      Navigator.of(context).pop();
    }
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

    return WillPopScope(
      onWillPop: () async {
        _pause();
        await _save();
        return true;
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        decoration: const BoxDecoration(
          color: _background,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(26),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: _muted.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                _isBreak ? tr(context, 'Перерыв', 'Break') : tr(context, 'Фокусировка', 'Focus'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                widget.taskTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 18),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(tr(context, 'По времени', 'Countdown')),
                    icon: const Icon(Icons.timer_outlined),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(tr(context, 'Без лимита', 'Open timer')),
                    icon: const Icon(Icons.av_timer_rounded),
                  ),
                ],
                selected: {_isStopwatch},
                onSelectionChanged: (selection) => _selectMode(selection.first),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: accent.withOpacity(0.18)),
                ),
                child: SizedBox(
                width: 204,
                height: 204,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: _isStopwatch ? null : _progress,
                        strokeWidth: 9,
                        strokeCap: StrokeCap.round,
                        backgroundColor: _surface,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _time,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _isBreak
                              ? (_finished
                                  ? tr(context, 'Перерыв завершён', 'Break finished')
                                  : _running
                                      ? tr(context, 'Время отдыха', 'Break time')
                                      : tr(context, 'Перерыв на паузе', 'Break paused'))
                              : (_finished
                                  ? tr(context, 'Фокусировка завершена', 'Focus session completed')
                                  : _running
                                      ? tr(context, 'Идёт фокусировка', 'Focus session in progress')
                                      : _elapsed > 0
                                          ? tr(context, 'Пауза', 'Paused')
                                          : tr(context, 'Готов к работе', 'Ready to work')),
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                ),
              ),
              const SizedBox(height: 26),
              if (!_isBreak && !_isStopwatch)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _durationButton(15),
                    const SizedBox(width: 10),
                    _durationButton(25),
                    const SizedBox(width: 10),
                    _durationButton(50),
                  ],
                ),
              const SizedBox(height: 24),
              if (!_isBreak && !_finished && _elapsed > 0) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isStopwatch ? _finishStopwatch : _finishCountdown,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: Text(tr(context, 'Завершить и отметить задачу', 'Finish and complete task')),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isBreak
                          ? (_remaining == _breakDuration ? null : _reset)
                          : (_elapsed == 0 && !_running ? null : _reset),
                      icon: const Icon(Icons.refresh),
                      label: Text(tr(context, 'Сбросить', 'Reset')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: _surface),
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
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
                            ? (_isBreak ? Icons.work_outline : Icons.coffee)
                            : _running
                                ? Icons.pause
                                : Icons.play_arrow,
                      ),
                      label: Text(
                        _isStopwatch
                            ? (_finished
                                ? tr(context, 'Закрыть', 'Close')
                                : _running
                                    ? tr(context, 'Пауза', 'Pause')
                                    : tr(context, 'Продолжить', 'Resume'))
                            : _finished
                                ? (_isBreak ? tr(context, 'К фокусу', 'Back to focus') : tr(context, 'Начать перерыв', 'Start break'))
                                : _running
                                    ? tr(context, 'Пауза', 'Pause')
                                    : tr(context, 'Начать', 'Start'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor:
                            Theme.of(context).colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_alarmPlaying) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _stopAlarm,
                    icon: const Icon(Icons.volume_off_rounded),
                    label: Text(tr(context, 'Остановить сигнал', 'Stop alarm')),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red.shade700,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              TextButton(
                onPressed: _close,
                child: Text(
                  tr(context, 'Закрыть', 'Close'),
                  style: TextStyle(color: _muted),
                ),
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
