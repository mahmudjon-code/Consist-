import 'dart:async';

import 'package:flutter/material.dart';

import 'const_logo.dart';

/// Shows the CONST brand animation once each time the app process starts.
class ConstSplashGate extends StatefulWidget {
  const ConstSplashGate({super.key, required this.child});

  final Widget child;

  @override
  State<ConstSplashGate> createState() => _ConstSplashGateState();
}

class _ConstSplashGateState extends State<ConstSplashGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;
  late final Animation<double> _glow;
  Timer? _exitTimer;
  bool _showApp = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = Tween<double>(begin: 0, end: 1).animate(curve);
    _scale = Tween<double>(begin: .78, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _glow = Tween<double>(begin: .12, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _controller.forward();
    _exitTimer = Timer(const Duration(milliseconds: 1750), () {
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
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _showApp
          ? KeyedSubtree(key: const ValueKey('consist-home'), child: widget.child)
          : _SplashView(
              key: const ValueKey('const-splash'),
              opacity: _opacity,
              scale: _scale,
              glow: _glow,
            ),
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView({
    super.key,
    required this.opacity,
    required this.scale,
    required this.glow,
  });

  final Animation<double> opacity;
  final Animation<double> scale;
  final Animation<double> glow;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07060B),
      body: AnimatedBuilder(
        animation: glow,
        builder: (context, _) {
          return Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-.85, -.9),
                    radius: 1.2,
                    colors: [
                      const Color(0xFF5A16D6).withOpacity(.28 * glow.value),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(.95, .95),
                    radius: 1.1,
                    colors: [
                      const Color(0xFF321078).withOpacity(.24 * glow.value),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Center(
                child: FadeTransition(
                  opacity: opacity,
                  child: ScaleTransition(
                    scale: scale,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ConstLogo(
                          markSize: 82,
                          wordmarkSize: 43,
                          textColor: Colors.white,
                        ),
                        const SizedBox(height: 18),
                        Opacity(
                          opacity: .48 * glow.value,
                          child: const Text(
                            'A CONST PRODUCT',
                            style: TextStyle(
                              color: Color(0xFFD9C5FF),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 3.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
