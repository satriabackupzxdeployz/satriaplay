import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/omnime_logogram.dart';
import 'widgets/onboarding_backdrop.dart';

/// Post-login swipe CTA screen matching Figma frame 02b / Onboarding - Slide.
class OnboardingSlideScreen extends StatefulWidget {
  const OnboardingSlideScreen({super.key});

  @override
  State<OnboardingSlideScreen> createState() => _OnboardingSlideScreenState();
}

class _OnboardingSlideScreenState extends State<OnboardingSlideScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final Animation<double> _contentOpacity;
  late final Animation<Offset> _contentSlide;
  late final Animation<double> _ctaOpacity;
  late final Animation<Offset> _ctaSlide;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );

    _contentOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.70, curve: Curves.easeOut),
    );
    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.78, curve: Curves.easeOutCubic),
      ),
    );

    _ctaOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.22, 0.92, curve: Curves.easeOut),
    );
    _ctaSlide = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: OmnimeColors.obsidian,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const OnboardingBackdrop(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 16, 28, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(),
                  FadeTransition(
                    opacity: _contentOpacity,
                    child: SlideTransition(
                      position: _contentSlide,
                      child: Column(
                        children: [
                          const OmnimeLogogram(
                            size: 64,
                            fillProgress: 1.0,
                            strokeProgress: 0.0,
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Akun sudah siap,\nyuk mulai nonton',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineLarge
                                ?.copyWith(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  height: 1.16,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Pilih anime atau donghua yang mau\nkamu tonton sekarang.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: OmnimeColors.textSecondary,
                                  height: 1.45,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  FadeTransition(
                    opacity: _ctaOpacity,
                    child: SlideTransition(
                      position: _ctaSlide,
                      child: _SwipeStartButton(
                        onCompleted: () {
                          if (!mounted) return;
                          context.go('/welcome');
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwipeStartButton extends StatefulWidget {
  const _SwipeStartButton({required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<_SwipeStartButton> createState() => _SwipeStartButtonState();
}

class _SwipeStartButtonState extends State<_SwipeStartButton>
    with TickerProviderStateMixin {
  static const double _trackHeight = 60.0;
  static const double _inset = 6.0;
  static const double _knobSize = _trackHeight - (_inset * 2); // 48.0 exact circle
  static const double _dragAutoCompleteThreshold = 0.96;
  static const double _releaseCompleteThreshold = 0.90;

  late final AnimationController _physicsController;
  late final AnimationController _settleController;
  double _dragOffset = 0.0;
  double _maxTravel = 1.0;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _physicsController = AnimationController.unbounded(vsync: this)
      ..addListener(_onPhysicsTick);
    _settleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addStatusListener(_onSettleStatus);
  }

  void _onPhysicsTick() {
    if (!mounted) return;
    setState(() {
      _dragOffset = _physicsController.value.clamp(0.0, _maxTravel);
    });
  }

  void _onSettleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      widget.onCompleted();
    }
  }

  @override
  void dispose() {
    _physicsController
      ..removeListener(_onPhysicsTick)
      ..dispose();
    _settleController
      ..removeStatusListener(_onSettleStatus)
      ..dispose();
    super.dispose();
  }

  void _springTo(double target, {double velocity = 0.0, VoidCallback? onDone}) {
    _physicsController.stop();
    final simulation = SpringSimulation(
      const SpringDescription(mass: 1.0, stiffness: 320.0, damping: 28.0),
      _dragOffset,
      target,
      velocity,
    );
    _physicsController.animateWith(simulation).whenComplete(() {
      if (mounted) onDone?.call();
    });
  }

  void _handleDragStart(DragStartDetails details) {
    if (_completed) return;
    _physicsController.stop();
    HapticFeedback.selectionClick();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_completed) return;
    final next = (_dragOffset + details.delta.dx).clamp(0.0, _maxTravel);
    setState(() => _dragOffset = next);

    if (next / _maxTravel >= _dragAutoCompleteThreshold) {
      _completeSwipe();
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_completed) return;
    final progress = (_dragOffset / _maxTravel).clamp(0.0, 1.0);

    if (progress >= _releaseCompleteThreshold) {
      _completeSwipe(velocity: (details.primaryVelocity ?? 0.0) * 0.25);
    } else {
      _springTo(0.0);
    }
  }

  void _handleDragCancel() {
    if (_completed) return;
    _springTo(0.0);
  }

  void _completeSwipe({double velocity = 0.0}) {
    if (_completed) return;
    setState(() => _completed = true);
    HapticFeedback.mediumImpact();
    _springTo(
      _maxTravel,
      velocity: velocity,
      onDone: () {
        if (mounted) {
          _settleController.forward(from: 0);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;
        _maxTravel = (trackWidth - _knobSize - (_inset * 2))
            .clamp(1.0, double.infinity);
        final clampedOffset = _dragOffset.clamp(0.0, _maxTravel);
        final progress = (clampedOffset / _maxTravel).clamp(0.0, 1.0);
        final labelOpacity = (1.0 - progress * 1.45).clamp(0.0, 1.0);
        final activeCapsuleWidth =
            (_knobSize + clampedOffset).clamp(_knobSize, trackWidth - (_inset * 2));

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: _handleDragStart,
          onHorizontalDragUpdate: _handleDragUpdate,
          onHorizontalDragEnd: _handleDragEnd,
          onHorizontalDragCancel: _handleDragCancel,
          child: Container(
            height: _trackHeight,
            decoration: BoxDecoration(
              color: const Color(0xEEF2F6FD),
              borderRadius: BorderRadius.circular(9999),
              border: Border.all(
                color: const Color(0x33FFFFFF),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                // Centered label smoothly fading away as the blue capsule sweeps across
                IgnorePointer(
                  child: Opacity(
                    opacity: labelOpacity,
                    child: const Padding(
                      padding: EdgeInsets.only(left: 18),
                      child: Text(
                        'Geser untuk mulai',
                        style: TextStyle(
                          color: Color(0xFF060A14),
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                ),
                // Single seamless blue capsule: perfect 48x48 circle at rest, smooth expanding pill on drag
                Positioned(
                  left: _inset,
                  top: _inset,
                  bottom: _inset,
                  width: activeCapsuleWidth,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9999),
                      gradient: const LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          OmnimeColors.logoGradEnd,
                          OmnimeColors.logoGradStart,
                        ],
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: _knobSize,
                        height: _knobSize,
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: Icon(
                              _completed
                                  ? Icons.check_rounded
                                  : Icons.keyboard_double_arrow_right_rounded,
                              key: ValueKey<bool>(_completed),
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
