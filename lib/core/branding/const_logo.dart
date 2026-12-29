import 'package:flutter/material.dart';

/// CONST's shared ribbon-C mark and wordmark.
/// Kept as vector artwork so it stays crisp at splash and settings sizes.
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: markSize,
          height: markSize,
          child: CustomPaint(painter: _ConstRibbonPainter()),
        ),
        SizedBox(width: compact ? 8 : 15),
        Text(
          'CONST',
          style: TextStyle(
            color: textColor,
            fontSize: wordmarkSize,
            height: 1,
            fontWeight: FontWeight.w700,
            letterSpacing: compact ? 1.4 : 2.2,
          ),
        ),
      ],
    );
  }
}

class _ConstRibbonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    final ribbon = Path()
      ..moveTo(w * .88, h * .17)
      ..lineTo(w * .64, h * .17)
      ..cubicTo(w * .51, h * .17, w * .39, h * .20, w * .30, h * .29)
      ..cubicTo(w * .20, h * .39, w * .17, h * .47, w * .17, h * .51)
      ..cubicTo(w * .17, h * .65, w * .27, h * .80, w * .42, h * .84)
      ..cubicTo(w * .57, h * .89, w * .73, h * .83, w * .87, h * .70)
      ..lineTo(w * .70, h * .57)
      ..cubicTo(w * .60, h * .68, w * .50, h * .72, w * .42, h * .67)
      ..cubicTo(w * .35, h * .63, w * .32, h * .57, w * .32, h * .51)
      ..cubicTo(w * .32, h * .42, w * .40, h * .34, w * .51, h * .34)
      ..lineTo(w * .88, h * .34)
      ..close();

    canvas.drawShadow(ribbon, const Color(0xFF7C2CFF), 10, true);
    canvas.drawPath(
      ribbon,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFD17BFF),
            Color(0xFF8B35FF),
            Color(0xFF4A08D8),
            Color(0xFFB45BFF),
          ],
          stops: [0, .38, .72, 1],
        ).createShader(rect),
    );

    // A darker folded underside gives the ribbon a subtle 3D overlap.
    final fold = Path()
      ..moveTo(w * .30, h * .66)
      ..cubicTo(w * .39, h * .76, w * .51, h * .80, w * .63, h * .75)
      ..lineTo(w * .70, h * .57)
      ..cubicTo(w * .60, h * .68, w * .50, h * .72, w * .42, h * .67)
      ..cubicTo(w * .36, h * .63, w * .33, h * .58, w * .32, h * .52)
      ..close();
    canvas.drawPath(
      fold,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3C08B7), Color(0xFF6A1BE8), Color(0xFF9D45FF)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
