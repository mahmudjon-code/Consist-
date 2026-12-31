import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'const_logo.dart';

/// Plays the approved, original CONST artwork as a short brand reveal.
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
      duration: const Duration(milliseconds: 3000),
    )..forward();

    _exitTimer = Timer(const Duration(milliseconds: 3400), () {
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

  // The original complete logo is used as one immutable image. A reveal mask
  // exposes the C first, then the exact original wordmark; no redrawing,
  // substitute font, recoloring, or image slicing is involved.
  final Animation<double> animation;

  static const double _artworkAspectRatio = 640 / 180;
  static const double _symbolCenterX = 0.203;
  static const double _symbolVisibleWidth = 0.39;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<Uint8List>(
        future: ConstBrandAsset.load(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const SizedBox.expand();
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              final groupWidth = math.min(
                constraints.maxWidth * .94,
                640.0,
              );
              final markScale = Tween<double>(begin: 1.72, end: 1.0).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: const Interval(
                    0.0,
                    0.58,
                    curve: Curves.easeOutCubic,
                  ),
                ),
              );
              final moveProgress = CurvedAnimation(
                parent: animation,
                curve: const Interval(
                  0.20,
                  0.72,
                  curve: Curves.easeInOutCubic,
                ),
              );
              final wordmarkProgress = CurvedAnimation(
                parent: animation,
                curve: const Interval(
                  0.66,
                  0.96,
                  curve: Curves.easeOutCubic,
                ),
              );
              final artworkFade = CurvedAnimation(
                parent: animation,
                curve: const Interval(
                  0.0,
                  0.16,
                  curve: Curves.easeOut,
                ),
              );

              return AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  final scale = markScale.value;
                  final artworkWidth = groupWidth * scale;
                  final artworkHeight = artworkWidth / _artworkAspectRatio;
                  final clipFraction = _symbolVisibleWidth +
                      (1 - _symbolVisibleWidth) * wordmarkProgress.value;
                  final clipWidth = artworkWidth * clipFraction;

                  final centerX = constraints.maxWidth / 2;
                  final initialLeft = centerX -
                      (_symbolCenterX * artworkWidth);
                  final finalLeft = centerX - groupWidth / 2;
                  final artworkLeft = initialLeft +
                      (finalLeft - initialLeft) * moveProgress.value;
                  final top = (constraints.maxHeight - artworkHeight) / 2;

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: Colors.black),
                      Positioned(
                        left: 0,
                        top: 0,
                        right: 0,
                        height: constraints.maxHeight * .28,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(-.92, -.92),
                                radius: 1.15,
                                colors: [
                                  const Color(0xFF5210C8)
                                      .withOpacity(.15),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        bottom: 0,
                        right: 0,
                        height: constraints.maxHeight * .28,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(.95, .95),
                                radius: 1.15,
                                colors: [
                                  const Color(0xFF5210C8)
                                      .withOpacity(.13),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: artworkLeft,
                        top: top,
                        width: clipWidth,
                        height: artworkHeight,
                        child: Opacity(
                          opacity: artworkFade.value,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.centerLeft,
                              minWidth: artworkWidth,
                              maxWidth: artworkWidth,
                              minHeight: artworkHeight,
                              maxHeight: artworkHeight,
                              child: Image.memory(
                                snapshot.data!,
                                width: artworkWidth,
                                height: artworkHeight,
                                fit: BoxFit.fill,
                                filterQuality: FilterQuality.high,
                                gaplessPlayback: true,
                                semanticLabel: 'Original CONST logo',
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
