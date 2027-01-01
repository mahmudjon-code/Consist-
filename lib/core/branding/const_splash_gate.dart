import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import 'const_logo.dart';

/// Reveals the approved original CONST artwork without changing its geometry.
class ConstSplashGate extends StatefulWidget {
  const ConstSplashGate({super.key, required this.child});

  final Widget child;

  @override
  State<ConstSplashGate> createState() => _ConstSplashGateState();
}

class _ConstSplashGateState extends State<ConstSplashGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _exitTimer;
  bool _showApp = false;
  late final AudioPlayer _brandPlayer;

  @override
  void initState() {
    super.initState();
    _brandPlayer = AudioPlayer();
    unawaited(_playBrandSound());
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..forward();
    _exitTimer = Timer(const Duration(milliseconds: 3600), () {
      if (mounted) setState(() => _showApp = true);
    });
  }

  Future<void> _playBrandSound() async {
    try {
      await _brandPlayer.setReleaseMode(ReleaseMode.stop);
      await _brandPlayer.play(
        AssetSource('sounds/const_sonic_logo.wav'),
        volume: 0.42,
      );
    } catch (_) {
      // Audio must never prevent the app from opening.
    }
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    _controller.dispose();
    unawaited(_brandPlayer.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _showApp
          ? KeyedSubtree(
              key: const ValueKey('consist-home'),
              child: widget.child,
            )
          : _ConstBrandReveal(
              key: const ValueKey('const-brand-reveal'),
              animation: _controller,
            ),
    );
  }
}

class _ConstBrandReveal extends StatelessWidget {
  const _ConstBrandReveal({super.key, required this.animation});

  final Animation<double> animation;

  // Source coordinates are from the user's exact approved reference artwork.
  static const double _sourceWidth = 1102;
  static const double _sourceHeight = 276;
  static const double _symbolWidth = 338;
  static const double _wordmarkLeft = 380;
  static const double _wordmarkTop = 50;
  static const double _wordmarkWidth = 722;
  static const double _wordmarkHeight = 163;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF030207),
      body: FutureBuilder<List<Uint8List>>(
        future: Future.wait([
          ConstBrandAsset.load(),
          ConstBrandAsset.loadMark(),
        ]),
        builder: (context, snapshot) {
          final assets = snapshot.data;
          if (assets == null) return const _ConstAtmosphere();
          final bytes = assets[0];
          final markBytes = assets[1];

          return LayoutBuilder(
            builder: (context, constraints) {
              final groupWidth = math.min(constraints.maxWidth * .90, 640.0);
              final artworkHeight = groupWidth * _sourceHeight / _sourceWidth;
              final symbolWidth = groupWidth * _symbolWidth / _sourceWidth;
              final wordmarkWidth =
                  groupWidth * _wordmarkWidth / _sourceWidth;
              final wordmarkHeight =
                  artworkHeight * _wordmarkHeight / _sourceHeight;
              final wordmarkOffsetX =
                  groupWidth * _wordmarkLeft / _sourceWidth;
              final wordmarkOffsetY =
                  artworkHeight * _wordmarkTop / _sourceHeight;
              final groupLeft = (constraints.maxWidth - groupWidth) / 2;
              final groupTop = (constraints.maxHeight - artworkHeight) / 2;

              final scaleAnimation =
                  Tween<double>(begin: 1.68, end: 1.0).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: const Interval(0.0, 0.58, curve: Curves.easeOutCubic),
                ),
              );
              final moveAnimation = CurvedAnimation(
                parent: animation,
                curve: const Interval(0.20, 0.72,
                    curve: Curves.easeInOutCubic),
              );
              final wordmarkAnimation = CurvedAnimation(
                parent: animation,
                curve: const Interval(0.68, 0.96,
                    curve: Curves.easeOutCubic),
              );
              final symbolFade = CurvedAnimation(
                parent: animation,
                curve: const Interval(0.0, 0.12, curve: Curves.easeOut),
              );

              return AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  final scale = scaleAnimation.value;
                  final currentSymbolWidth = symbolWidth * scale;
                  final currentSymbolHeight = artworkHeight * scale;
                  final startLeft =
                      (constraints.maxWidth - currentSymbolWidth) / 2;
                  final startTop =
                      (constraints.maxHeight - currentSymbolHeight) / 2;
                  final symbolLeft = startLeft +
                      (groupLeft - startLeft) * moveAnimation.value;
                  final symbolTop = startTop +
                      (groupTop - startTop) * moveAnimation.value;

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      const _ConstAtmosphere(),
                      // The C is revealed through its own rounded ribbon
                      // silhouette, never through a rectangular crop edge.
                      Positioned(
                        left: symbolLeft,
                        top: symbolTop,
                        width: currentSymbolWidth,
                        height: currentSymbolHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Opacity(
                              opacity: symbolFade.value,
                              child: Image.memory(
                                markBytes,
                                width: currentSymbolWidth,
                                height: currentSymbolHeight,
                                fit: BoxFit.fill,
                                filterQuality: FilterQuality.high,
                                gaplessPlayback: true,
                                semanticLabel: 'CONST symbol',
                              ),
                            ),
                            Positioned(
                              // Option 3 is a real, readable crown above the
                              // C — not a tiny sticker placed on its upper tip.
                              left: currentSymbolWidth * .28,
                              top: -currentSymbolHeight * .19,
                              width: currentSymbolWidth * .44,
                              height: currentSymbolHeight * .32,
                              child: Opacity(
                                opacity: symbolFade.value,
                                child: const CustomPaint(
                                  painter: _ConstCrownPainter(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // The exact original wordmark fades in as one unit.
                      Positioned(
                        left: groupLeft + wordmarkOffsetX,
                        top: groupTop + wordmarkOffsetY,
                        width: wordmarkWidth,
                        height: wordmarkHeight,
                        child: Opacity(
                          opacity: wordmarkAnimation.value,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.topLeft,
                              minWidth: groupWidth,
                              maxWidth: groupWidth,
                              minHeight: artworkHeight,
                              maxHeight: artworkHeight,
                              child: Transform.translate(
                                offset: Offset(
                                  -wordmarkOffsetX,
                                  -wordmarkOffsetY,
                                ),
                                child: Image.memory(
                                  bytes,
                                  width: groupWidth,
                                  height: artworkHeight,
                                  fit: BoxFit.fill,
                                  filterQuality: FilterQuality.high,
                                  gaplessPlayback: true,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _ConstCrownPainter extends CustomPainter {
  const _ConstCrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Approved option 3: a prominent, symmetrical three-point crown with
    // a taller central peak, centered above the original C ribbon.
    final crown = Path()
      ..moveTo(size.width * .08, size.height * .28)
      ..lineTo(size.width * .29, size.height * .55)
      ..lineTo(size.width * .43, size.height * .20)
      ..lineTo(size.width * .50, size.height * .02)
      ..lineTo(size.width * .59, size.height * .20)
      ..lineTo(size.width * .72, size.height * .55)
      ..lineTo(size.width * .92, size.height * .28)
      ..lineTo(size.width * .82, size.height * .82)
      ..quadraticBezierTo(size.width * .50, size.height * .98,
          size.width * .18, size.height * .82)
      ..close();

    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFEAD9FF),
          Color(0xFFC99BFF),
          Color(0xFF8A43E8),
          Color(0xFF4B168F),
        ],
        stops: [0.0, 0.28, 0.68, 1.0],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.fill;
    final outline = Paint()
      ..color = const Color(0xFFCFA6FF).withOpacity(.98)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * .022
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(crown, fill);
    canvas.drawPath(crown, outline);

    // Fine inner facets give the crown a cut-crystal finish.
    final facet = Paint()
      ..color = const Color(0xFFF8EFFF).withOpacity(.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * .012
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * .29, size.height * .55),
      Offset(size.width * .43, size.height * .20),
      facet,
    );
    canvas.drawLine(
      Offset(size.width * .50, size.height * .02),
      Offset(size.width * .50, size.height * .76),
      facet,
    );
    canvas.drawLine(
      Offset(size.width * .72, size.height * .55),
      Offset(size.width * .59, size.height * .20),
      facet,
    );

    final base = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * .16, size.height * .78,
          size.width * .68, size.height * .14),
      Radius.circular(size.height * .045),
    );
    canvas.drawRRect(
      base,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEEDCFF), Color(0xFF8E4CE8), Color(0xFF4C1C9D)],
        ).createShader(base.outerRect),
    );
    canvas.drawRRect(
      base,
      Paint()
        ..color = const Color(0xFFE9D5FF).withOpacity(.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * .012,
    );
  }

  @override
  bool shouldRepaint(covariant _ConstCrownPainter oldDelegate) => false;
}

/// Variant 3: near-black base with two restrained diagonal violet light accents.
class _ConstAtmosphere extends StatelessWidget {
  const _ConstAtmosphere();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF030207)),
            Positioned(
              left: -width * .28,
              top: -height * .12,
              child: Transform.rotate(
                angle: -.58,
                child: Container(
                  width: width * .92,
                  height: height * .22,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0x00000000),
                        const Color(0x333F0A9A),
                        const Color(0x665B16D8),
                        const Color(0x003B087C),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0x443F0A9A),
                        blurRadius: height * .10,
                        spreadRadius: height * .012,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: -width * .30,
              bottom: -height * .13,
              child: Transform.rotate(
                angle: -.58,
                child: Container(
                  width: width * .92,
                  height: height * .20,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0x003B087C),
                        const Color(0x665B16D8),
                        const Color(0x333F0A9A),
                        const Color(0x00000000),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0x443F0A9A),
                        blurRadius: height * .11,
                        spreadRadius: height * .01,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
