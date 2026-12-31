
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Loads the one approved CONST artwork. Every placement uses these same bytes.
class ConstBrandAsset {
  ConstBrandAsset._();

  static Future<Uint8List>? _cached;
  static Future<Uint8List>? _cachedMark;

  static Future<Uint8List> load() {
    return _cached ??= rootBundle.load('assets/const_logo_user.png').then((data) =>
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  }

  static Future<Uint8List> loadMark() {
    return _cachedMark ??= rootBundle.load('assets/const_mark_original.png').then((data) =>
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  }
}

class ConstLogo extends StatelessWidget {
  const ConstLogo({
    super.key,
    this.markSize = 72,
    this.wordmarkSize = 38,
    this.compact = false,
    this.textColor = Colors.white,
  });

  final double markSize;
  final double wordmarkSize;
  final bool compact;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final width = markSize * 3.31;
    return FutureBuilder<Uint8List>(
      future: ConstBrandAsset.load(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return SizedBox(width: width, height: width / 3.31);
        }
        return Image.memory(
          snapshot.data!,
          width: width,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
          semanticLabel: 'CONST',
        );
      },
    );
  }
}
