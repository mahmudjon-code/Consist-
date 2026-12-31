import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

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

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..forward();
    _exitTimer = Timer(const Duration(milliseconds: 3600), () {
      if (mounted) setState(() => _showApp = true);
    });
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    _controller.dispose();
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
      body: FutureBuilder<Uint8List>(
        future: ConstBrandAsset.load(),
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null) return const _ConstAtmosphere();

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
                        child: Opacity(
                          opacity: symbolFade.value,
                          child: ClipPath(
                            clipper: _ConstMarkSilhouetteClipper(),
                            child: ClipRect(
                              child: OverflowBox(
                                alignment: Alignment.centerLeft,
                                minWidth: groupWidth * scale,
                                maxWidth: groupWidth * scale,
                                minHeight: artworkHeight * scale,
                                maxHeight: artworkHeight * scale,
                                child: Image.memory(
                                  bytes,
                                  width: groupWidth * scale,
                                  height: artworkHeight * scale,
                                  fit: BoxFit.fill,
                                  filterQuality: FilterQuality.high,
                                  gaplessPlayback: true,
                                ),
                              ),
                            ),
                          ),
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

/// Rounded polygon follows the outer silhouette of the original ribbon C.
/// The original image pixels remain untouched inside this silhouette.
class _ConstMarkSilhouetteClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final p = Path()
      ..moveTo(w * .34, h * .015)
      ..cubicTo(w * .27, h * .015, w * .22, h * .055, w * .16, h * .14)
      ..lineTo(w * .045, h * .36)
      ..cubicTo(-w * .01, h * .45, -w * .01, h * .55, w * .045, h * .64)
      ..lineTo(w * .17, h * .88)
      ..cubicTo(w * .22, h * .96, w * .28, h * .99, w * .36, h * .99)
      ..lineTo(w * .78, h * .99)
      ..cubicTo(w * .85, h * .99, w * .89, h * .96, w * .93, h * .89)
      ..lineTo(w * .99, h * .79)
      ..cubicTo(w * 1.02, h * .74, w * .99, h * .70, w * .94, h * .70)
      ..lineTo(w * .60, h * .70)
      ..cubicTo(w * .54, h * .70, w * .49, h * .68, w * .45, h * .63)
      ..lineTo(w * .39, h * .57)
      ..cubicTo(w * .35, h * .53, w * .35, h * .47, w * .39, h * .43)
      ..lineTo(w * .57, h * .28)
      ..cubicTo(w * .62, h * .24, w * .66, h * .22, w * .71, h * .22)
      ..lineTo(w * .98, h * .22)
      ..cubicTo(w * 1.02, h * .22, w * 1.02, h * .17, w * .99, h * .12)
      ..lineTo(w * .91, h * .04)
      ..cubicTo(w * .87, h * .01, w * .83, h * .01, w * .78, h * .01)
      ..close();
    return p;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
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
