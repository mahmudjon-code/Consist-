import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'const_logo.dart';

/// Reveals the exact logo cropped from the user's approved reference image.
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

  // Coordinates are measured against the exact 1102 × 276 crop of the
  // reference image supplied by the user. Nothing is redrawn or re-typeset.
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
      body: LayoutBuilder(
        builder: (context, constraints) {
          final groupWidth = math.min(constraints.maxWidth * .90, 640.0);
          final artworkHeight = groupWidth * _sourceHeight / _sourceWidth;
          final symbolWidth = groupWidth * _symbolWidth / _sourceWidth;
          final symbolHeight = artworkHeight;
          final wordmarkWidth = groupWidth * _wordmarkWidth / _sourceWidth;
          final wordmarkHeight =
              artworkHeight * _wordmarkHeight / _sourceHeight;
          final wordmarkOffsetX = groupWidth * _wordmarkLeft / _sourceWidth;
          final wordmarkOffsetY = artworkHeight * _wordmarkTop / _sourceHeight;
          final groupLeft = (constraints.maxWidth - groupWidth) / 2;
          final groupTop = (constraints.maxHeight - artworkHeight) / 2;

          final scaleAnimation = Tween<double>(begin: 1.68, end: 1.0).animate(
            CurvedAnimation(
              parent: animation,
              curve: const Interval(0.0, 0.58, curve: Curves.easeOutCubic),
            ),
          );
          final moveAnimation = CurvedAnimation(
            parent: animation,
            curve: const Interval(0.20, 0.72, curve: Curves.easeInOutCubic),
          );
          final wordmarkAnimation = CurvedAnimation(
            parent: animation,
            curve: const Interval(0.68, 0.96, curve: Curves.easeOutCubic),
          );
          final symbolFade = CurvedAnimation(
            parent: animation,
            curve: const Interval(0.0, 0.12, curve: Curves.easeOut),
          );

          return AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              final scale = scaleAnimation.value;
              final startLeft =
                  (constraints.maxWidth - symbolWidth * scale) / 2;
              final startTop =
                  (constraints.maxHeight - symbolHeight * scale) / 2;
              final finalSymbolLeft = groupLeft;
              final finalSymbolTop = groupTop;
              final symbolLeft = startLeft +
                  (finalSymbolLeft - startLeft) * moveAnimation.value;
              final symbolTop = startTop +
                  (finalSymbolTop - startTop) * moveAnimation.value;
              final currentSymbolWidth = symbolWidth * scale;
              final currentSymbolHeight = symbolHeight * scale;

              return Stack(
                fit: StackFit.expand,
                children: [
                  const _ConstAtmosphere(),
                  // The C is the exact left-hand pixel region from the
                  // reference artwork. The clip ends in the natural gap.
                  Positioned(
                    left: symbolLeft,
                    top: symbolTop,
                    width: currentSymbolWidth,
                    height: currentSymbolHeight,
                    child: Opacity(
                      opacity: symbolFade.value,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.centerLeft,
                          minWidth: currentSymbolWidth * _sourceWidth /
                              _symbolWidth,
                          maxWidth: currentSymbolWidth * _sourceWidth /
                              _symbolWidth,
                          minHeight: currentSymbolHeight,
                          maxHeight: currentSymbolHeight,
                          child: Image.memory(
                            _logoBytes(context),
                            width: currentSymbolWidth * _sourceWidth /
                                _symbolWidth,
                            height: currentSymbolHeight,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.high,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // The original complete wordmark is revealed as one unit.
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
                            offset: Offset(-wordmarkOffsetX, -wordmarkOffsetY),
                            child: Image.memory(
                              _logoBytes(context),
                              width: groupWidth,
                              height: artworkHeight,
                              fit: BoxFit.fill,
                              filterQuality: FilterQuality.high,
                              gaplessPlayback: true,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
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
      ),
    );
  }

  Uint8List _logoBytes(BuildContext context) {
    // The brand asset is cached by ConstBrandAsset and supplied below.
    return _ConstLogoCache.read(context);
  }
}

class _ConstLogoCache {
  static Uint8List read(BuildContext context) =>
      (context.findAncestorStateOfType<_ConstLogoAssetState>()?._bytes) ??
      Uint8List(0);
}

class _ConstLogoAsset extends StatefulWidget {
  const _ConstLogoAsset({required this.child});

  final Widget child;

  @override
  State<_ConstLogoAsset> createState() => _ConstLogoAssetState();
}

class _ConstLogoAssetState extends State<_ConstLogoAsset> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    ConstBrandAsset.load().then((bytes) {
      if (mounted) setState(() => _bytes = bytes);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ConstAtmosphere extends StatelessWidget {
  const _ConstAtmosphere();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF24103D),
            Color(0xFF180D2B),
            Color(0xFF211039),
            Color(0xFF120A22),
          ],
          stops: [0.0, 0.42, 0.76, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-0.92, -0.88),
                radius: 0.92,
                colors: [Color(0x995F22C7), Color(0x005F22C7)],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.96, 0.94),
                radius: 0.94,
                colors: [Color(0x884B1D9B), Color(0x004B1D9B)],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.12, 0.42),
                radius: 0.82,
                colors: [Color(0x332D1550), Color(0x002D1550)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
