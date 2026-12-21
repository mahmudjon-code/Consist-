
import 'package:flutter/services.dart';

class AppIconService {
  static const MethodChannel _channel =
      MethodChannel('com.mahmudjon.consist/app_icon');

  static const List<String> iconIds = [
    'default',
    'focus',
    'wave',
    'spark',
    'mono',
    'aura',
    'cube',
    'lunar',
    'helix',
    'nova',
    'eclipse',
    'flow',
    'crystal',
  ];

  static Future<String> getCurrentIcon() async {
    try {
      final result =
          await _channel.invokeMethod<String>('getCurrentIcon');

      return result ?? 'default';
    } on PlatformException {
      return 'default';
    }
  }

  static Future<String> setAppIcon(String iconId) async {
    if (!iconIds.contains(iconId)) {
      return 'Invalid icon ID: $iconId';
    }

    try {
      final result = await _channel.invokeMethod<String>(
        'setAppIcon',
        {'iconId': iconId},
      );

      return result ?? 'Unknown Android error';
    } on PlatformException catch (e) {
      return '${e.code}: ${e.message}';
    } catch (e) {
      return e.toString();
    }
  }
}
