import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/omnime_logogram.dart';

/// Animated welcome splash matching Figma frames 02c -> 02d -> 02e.
class WelcomeSplashScreen extends StatefulWidget {
  const WelcomeSplashScreen({super.key});

  @override
  State<WelcomeSplashScreen> createState() => _WelcomeSplashScreenState();
}

class _WelcomeSplashScreenState extends State<WelcomeSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _strokeProgress;
  late final Animation<double> _fillProgress;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2450),
    );

    _strokeProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeInOutCubic),
    );

    _fillProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.54, 0.84, curve: Curves.easeOutCubic),
    );

    _textOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.60, 0.88, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.60, 0.88, curve: Curves.easeOutCubic),
      ),
    );

    _controller.addStatusListener(_handleComplete);
    _controller.forward();
  }

  void _handleComplete(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      context.go('/home');
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleComplete);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.go('/home'),
      child: Scaffold(
        backgroundColor: OmnimeColors.obsidian,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OmnimeLogogram(
                      size: 86,
                      strokeProgress: _strokeProgress.value,
                      fillProgress: _fillProgress.value,
                      strokeWidth: 2.8,
                    ),
                    const SizedBox(height: 28),
                    FadeTransition(
                      opacity: _textOpacity,
                      child: SlideTransition(
                        position: _textSlide,
                        child: Column(
                          children: [
                            Text(
                              'Welcome to SatriaPlay',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(fontSize: 24),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Selamat datang kembali',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: OmnimeColors.textSecondary,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
