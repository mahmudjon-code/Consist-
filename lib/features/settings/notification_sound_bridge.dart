import 'package:flutter/services.dart';

class NotificationSoundBridge {
  NotificationSoundBridge._();

  static const MethodChannel _channel =
      MethodChannel('com.mahmudjon.consist/app_icon');

  static Future<String?> pickCustomAudio() {
    return _channel.invokeMethod<String>('pickNotificationSound');
  }

  static Future<void> ensureNotificationChannel({
    required String channelId,
    required String name,
    required String description,
    required String resourceName,
    required String customUri,
  }) {
    return _channel.invokeMethod<void>(
      'ensureNotificationChannel',
      {
        'channelId': channelId,
        'name': name,
        'description': description,
        'resourceName': resourceName,
        'customUri': customUri,
      },
    );
  }

  static Future<bool> canReadCustomAudio(String uri) async {
    try {
      return await _channel.invokeMethod<bool>(
            'canReadNotificationSound',
            {'uri': uri},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> preview({
    required String soundId,
    required String customUri,
  }) {
    return _channel.invokeMethod<void>(
      'previewNotificationSound',
      {'soundId': soundId, 'customUri': customUri},
    );
  }

  static Future<void> stopPreview() {
    return _channel.invokeMethod<void>('stopNotificationSoundPreview');
  }
}
