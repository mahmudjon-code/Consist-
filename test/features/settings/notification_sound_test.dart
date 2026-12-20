import 'package:flutter_test/flutter_test.dart';
import 'package:consist/features/settings/notification_sound.dart';

void main() {
  group('NotificationSoundSelection', () {
    test('exposes all eight built-in sounds in the agreed order', () {
      expect(
        notificationSoundOptions.map((sound) => sound.id).toList(),
        ['calm', 'pulse', 'focus', 'orbit', 'rise', 'drift', 'bloom', 'signal'],
      );
    });

    test('uses the v5 channel namespace so stale Android channel settings cannot be reused', () {
      final channelId = NotificationSoundSelection(soundId: 'calm').channelId('reminders');
      expect(channelId, startsWith('consist_reminders_v5_'));
    });

    test('uses a distinct channel ID for each built-in sound', () {
      final channelIds = notificationSoundOptions
          .map((sound) => NotificationSoundSelection(soundId: sound.id)
              .channelId('reminders'))
          .toSet();

      expect(channelIds, hasLength(8));
    });

    test('uses a stable channel ID for the same custom URI', () {
      final first = NotificationSoundSelection(
        soundId: 'custom',
        customUri: 'content://media/audio/42',
      );
      final second = NotificationSoundSelection(
        soundId: 'custom',
        customUri: 'content://media/audio/42',
      );

      expect(first.channelId('reminders'), second.channelId('reminders'));
    });

    test('uses different channel IDs for different custom URIs', () {
      final first = NotificationSoundSelection(
        soundId: 'custom',
        customUri: 'content://media/audio/42',
      );
      final second = NotificationSoundSelection(
        soundId: 'custom',
        customUri: 'content://media/audio/43',
      );

      expect(first.channelId('reminders'), isNot(second.channelId('reminders')));
    });

    test('normalizes missing custom URI and unknown IDs to Calm', () {
      expect(
        NotificationSoundSelection.fromSettings(
          soundId: 'custom',
          customUri: '',
        ).soundId,
        'calm',
      );
      expect(
        NotificationSoundSelection.fromSettings(
          soundId: 'not-a-sound',
          customUri: '',
        ).soundId,
        'calm',
      );
    });
  });
}
