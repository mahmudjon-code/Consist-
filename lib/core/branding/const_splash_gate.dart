import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'const_logo.dart';

/// Plays the CONST brand reveal once each time the app process starts.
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
      duration: const Duration(milliseconds: 1850),
    )..forward();

    _exitTimer = Timer(const Duration(milliseconds: 2250), () {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07060B),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final logoWidth = math.min(constraints.maxWidth * .88, 620.0);
          final logoHeight = logoWidth / 3.31;
          final markWidth = logoWidth * .37;

          return FutureBuilder<Uint8List>(
            future: ConstBrandAsset.load(),
            builder: (context, imageSnapshot) {
              if (!imageSnapshot.hasData) {
                return const SizedBox.expand();
              }
              return AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  // The original C begins centered, glides left, and reveals
                  // the original wordmark from the same master artwork.
                  final t = Curves.easeInOutCubic.transform(
                    ((animation.value - .27) / .73).clamp(0.0, 1.0).toDouble(),
                  );
                  final offset = markWidth * .84 * (1 - t);
                  final revealWidth =
                      markWidth + offset + (logoWidth - markWidth) * t;
                  final entrance = Curves.easeOutBack.transform(
                    (animation.value / .30).clamp(0.0, 1.0).toDouble(),
                  );

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(-.7, -.55),
                            radius: 1.15,
                            colors: [
                              const Color(0xFF4B12B5)
                                  .withOpacity(.24 * animation.value),
                              const Color(0xFF07060B),
                            ],
                          ),
                        ),
                      ),
                      Center(
                        child: Opacity(
                          opacity: animation.value.clamp(0.0, 1.0).toDouble(),
                          child: Transform.scale(
                            scale: .78 + .22 * entrance,
                            child: SizedBox(
                              width: logoWidth,
                              height: logoHeight,
                              child: ClipRect(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  widthFactor:
                                      (revealWidth / logoWidth).clamp(0.0, 1.0).toDouble(),
                                  child: Transform.translate(
                                    offset: Offset(offset, 0),
                                    child: Image.memory(
                                      imageSnapshot.data!,
                                      width: logoWidth,
                                      height: logoHeight,
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.high,
                                      gaplessPlayback: true,
                                      semanticLabel: 'CONST',
                                    ),
                                  ),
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
