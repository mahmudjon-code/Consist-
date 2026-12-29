import 'package:flutter/material.dart';

/// Displays the single master CONST artwork from assets/logo.png.
/// No vector redraws or separately typeset wordmarks are used.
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
    final width = markSize * 3.75;
    return Image.asset(
      'assets/logo.png',
      width: width,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'CONST',
    );
  }
}
