import 'package:flutter/services.dart';

class AppIconService {
  static const MethodChannel _channel =
      MethodChannel('com.mahmudjon.consist/app_icon');

  static const List<String> iconIds = [
    'default',
    'orbit',
    'focus',
    'wave',
    'spark',
    'mono',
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

  static Future<bool> setAppIcon(String iconId) async {
    if (!iconIds.contains(iconId)) return false;

    try {
      final result = await _channel.invokeMethod<bool>(
        'setAppIcon',
        {'iconId': iconId},
      );

      return result ?? false;
    } on PlatformException {
      return false;
    }
  }
}
