import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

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
      duration: const Duration(milliseconds: 2450),
    )..forward();

    _exitTimer = Timer(const Duration(milliseconds: 2850), () {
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
          final markSize = math.min(constraints.maxWidth * .34, 142.0);
          final groupWidth = math.min(constraints.maxWidth * .88, 560.0);
          final moveLeft = groupWidth * .31;
          final markScale = Tween<double>(begin: 1.65, end: 1.0).animate(
            CurvedAnimation(
              parent: animation,
              curve: const Interval(0.0, 0.48, curve: Curves.easeOutCubic),
            ),
          );
          final moveProgress = CurvedAnimation(
            parent: animation,
            curve: const Interval(0.28, 0.76, curve: Curves.easeInOutCubic),
          );
          final wordProgress = CurvedAnimation(
            parent: animation,
            curve: const Interval(0.58, 0.92, curve: Curves.easeOutCubic),
          );

          return AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-.65, -.55),
                        radius: 1.2,
                        colors: [
                          const Color(0xFF4B12B5)
                              .withOpacity(.27 * animation.value),
                          const Color(0xFF07060B),
                        ],
                      ),
                    ),
                  ),
                  Center(
                    child: SizedBox(
                      width: groupWidth,
                      height: markSize * 1.35,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          Transform.translate(
                            offset: Offset(-moveLeft * moveProgress.value, 0),
                            child: Transform.scale(
                              scale: markScale.value,
                              child: Image.asset(
                                'assets/icon.jpg',
                                width: markSize,
                                height: markSize,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                semanticLabel: 'CONST symbol',
                              ),
                            ),
                          ),
                          Opacity(
                            opacity: wordProgress.value,
                            child: Transform.translate(
                              offset: Offset(
                                22 * (1 - wordProgress.value),
                                0,
                              ),
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  'CONST',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: (markSize * .49).clamp(38.0, 68.0).toDouble(),
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 1.0,
                                    height: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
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
}
