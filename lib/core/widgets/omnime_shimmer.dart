import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/omnime_colors.dart';

part 'shimmer/shimmer_main_skeletons.dart';
part 'shimmer/shimmer_browse_skeletons.dart';
part 'shimmer/shimmer_search_catalog_skeletons.dart';

/// Modulates linear phase [raw] into a continuous slow-fast-slow loop with no
/// slope discontinuity at wrap-around boundaries.
double omnimeShimmerWavePhase(double raw) {
  final t = raw.clamp(0.0, 1.0);
  const twoPi = 2.0 * math.pi;
  return t - (0.52 * math.sin(twoPi * t) / twoPi);
}

/// Coordinates a single shared horizontal shimmer clock across descendant skeletons.
class OmnimeShimmerScope extends StatefulWidget {
  const OmnimeShimmerScope({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<OmnimeShimmerScope> createState() => _OmnimeShimmerScopeState();
}

class _OmnimeShimmerScopeState extends State<OmnimeShimmerScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _ShimmerAnimationInherited(
      animation: _controller,
      child: widget.child,
    );
  }
}

class _ShimmerAnimationInherited extends InheritedWidget {
  const _ShimmerAnimationInherited({
    required this.animation,
    required super.child,
  });

  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_ShimmerAnimationInherited>()
        ?.animation;
  }

  @override
  bool updateShouldNotify(covariant _ShimmerAnimationInherited oldWidget) =>
      oldWidget.animation != animation;
}

/// Aligns a repeating horizontal shimmer gradient to global screen-X
/// coordinates so adjacent surfaces sweep together as one wave.
class OmnimeShimmerSurface extends StatelessWidget {
  const OmnimeShimmerSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.peakAlpha = 0.115,
    this.wavePeriod = 360.0,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final double peakAlpha;
  final double wavePeriod;

  @override
  Widget build(BuildContext context) {
    final animation = _ShimmerAnimationInherited.maybeOf(context);
    if (animation == null) {
      return OmnimeShimmerScope(
        child: OmnimeShimmerSurface(
          borderRadius: borderRadius,
          peakAlpha: peakAlpha,
          wavePeriod: wavePeriod,
          child: child,
        ),
      );
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: _GlobalContinuousShimmerOverlay(
        animation: animation,
        peakAlpha: peakAlpha,
        wavePeriod: wavePeriod,
        child: child,
      ),
    );
  }
}

class _GlobalContinuousShimmerOverlay extends StatelessWidget {
  const _GlobalContinuousShimmerOverlay({
    required this.animation,
    required this.peakAlpha,
    required this.wavePeriod,
    required this.child,
  });

  final Animation<double> animation;
  final double peakAlpha;
  final double wavePeriod;
  final Widget child;

  double _resolveGlobalDx(BuildContext context) {
    final renderObj = context.findRenderObject();
    if (renderObj is RenderBox && renderObj.attached && renderObj.hasSize) {
      final dx = renderObj.localToGlobal(Offset.zero).dx;
      if (dx.isFinite) return dx;
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, _) {
                final globalDx = _resolveGlobalDx(context);
                return CustomPaint(
                  painter: _ContinuousShimmerPainter(
                    phase: animation.value,
                    globalDx: globalDx,
                    wavePeriod: wavePeriod,
                    peakAlpha: peakAlpha,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ContinuousShimmerPainter extends CustomPainter {
  const _ContinuousShimmerPainter({
    required this.phase,
    required this.globalDx,
    required this.wavePeriod,
    required this.peakAlpha,
  });

  final double phase;
  final double globalDx;
  final double wavePeriod;
  final double peakAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final easedPhase = omnimeShimmerWavePhase(phase);
    final startX = (easedPhase * wavePeriod) - globalDx;
    final shader = ui.Gradient.linear(
      Offset(startX, 0),
      Offset(startX + wavePeriod, 0),
      <Color>[
        Colors.white.withValues(alpha: 0.0),
        Colors.white.withValues(alpha: peakAlpha * 0.24),
        Colors.white.withValues(alpha: peakAlpha),
        Colors.white.withValues(alpha: peakAlpha * 0.24),
        Colors.white.withValues(alpha: 0.0),
      ],
      const <double>[0.0, 0.24, 0.50, 0.76, 1.0],
      TileMode.repeated,
    );

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _ContinuousShimmerPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.globalDx != globalDx ||
      oldDelegate.wavePeriod != wavePeriod ||
      oldDelegate.peakAlpha != peakAlpha;
}

class _Bone extends StatelessWidget {
  const _Bone({
    this.width,
    required this.height,
    this.radius = 6,
    this.color = const Color(0xFF1F2433),
  });

  final double? width;
  final double height;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _ShimmerBone extends StatelessWidget {
  const _ShimmerBone({
    this.width,
    required this.height,
    this.radius = 6,
    double? surfaceRadius,
    this.peakAlpha = 0.115,
    this.color = const Color(0xFF1F2433),
  }) : surfaceRadius = surfaceRadius ?? radius;

  final double? width;
  final double height;
  final double radius;
  final double surfaceRadius;
  final double peakAlpha;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerSurface(
      borderRadius: BorderRadius.circular(surfaceRadius),
      peakAlpha: peakAlpha,
      child: _Bone(width: width, height: height, radius: radius, color: color),
    );
  }
}

class _ShimmerCardBox extends StatelessWidget {
  const _ShimmerCardBox({
    this.width,
    this.height,
    this.radius = 18,
    this.peakAlpha = 0.115,
    this.borderAlpha = 0.08,
    this.padding,
    required this.child,
  });

  final double? width;
  final double? height;
  final double radius;
  final double peakAlpha;
  final double borderAlpha;
  final EdgeInsetsGeometry? padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerSurface(
      borderRadius: BorderRadius.circular(radius),
      peakAlpha: peakAlpha,
      child: Container(
        width: width,
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: Colors.white.withValues(alpha: borderAlpha)),
        ),
        child: child,
      ),
    );
  }
}

class _ShimmerGroupedCard extends StatelessWidget {
  const _ShimmerGroupedCard({
    required this.rowCount,
    required this.rowBuilder,
    required this.dividerMargin,
    this.radius = 18,
    this.peakAlpha = 0.115,
    this.borderAlpha = 0.08,
    this.dividerAlpha = 0.06,
  });

  final int rowCount;
  final Widget Function(int index) rowBuilder;
  final EdgeInsetsGeometry dividerMargin;
  final double radius;
  final double peakAlpha;
  final double borderAlpha;
  final double dividerAlpha;

  @override
  Widget build(BuildContext context) {
    return _ShimmerCardBox(
      width: double.infinity,
      radius: radius,
      peakAlpha: peakAlpha,
      borderAlpha: borderAlpha,
      child: Column(
        children: List<Widget>.generate(rowCount, (index) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              rowBuilder(index),
              if (index < rowCount - 1)
                Container(
                  height: 1,
                  margin: dividerMargin,
                  color: Colors.white.withValues(alpha: dividerAlpha),
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _ShimmerSpotlightCardSkeleton extends StatelessWidget {
  const _ShimmerSpotlightCardSkeleton({
    required this.height,
    required this.badge1Width,
    this.badge1Height = 22,
    this.badge1Color = const Color(0xFF1F2B46),
    required this.badge2Width,
    required this.rightPillWidth,
    required this.titleWidth,
    required this.sub1Width,
    this.sub1Height = 12,
    required this.sub2Width,
    this.ctaSpacer = 10,
    required this.ctaPrimaryWidth,
    required this.ctaSecondaryWidth,
    this.ctaHeight = 32,
  });

  final double height;
  final double badge1Width;
  final double badge1Height;
  final Color badge1Color;
  final double badge2Width;
  final double rightPillWidth;
  final double titleWidth;
  final double sub1Width;
  final double sub1Height;
  final double sub2Width;
  final double ctaSpacer;
  final double ctaPrimaryWidth;
  final double ctaSecondaryWidth;
  final double ctaHeight;

  @override
  Widget build(BuildContext context) {
    return _ShimmerCardBox(
      width: double.infinity,
      height: height,
      radius: 22,
      peakAlpha: 0.115,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _Bone(
                    width: badge1Width,
                    height: badge1Height,
                    radius: 9999,
                    color: badge1Color,
                  ),
                  const SizedBox(width: 6),
                  _Bone(
                    width: badge2Width,
                    height: 22,
                    radius: 9999,
                    color: const Color(0xFF1A2030),
                  ),
                ],
              ),
              _Bone(
                width: rightPillWidth,
                height: 24,
                radius: 9999,
                color: const Color(0xFF1A2030),
              ),
            ],
          ),
          const Spacer(),
          _Bone(width: titleWidth, height: 20, radius: 6),
          const SizedBox(height: 6),
          _Bone(
            width: sub1Width,
            height: sub1Height,
            radius: 4,
            color: const Color(0xFF191E2D),
          ),
          const SizedBox(height: 5),
          _Bone(
            width: sub2Width,
            height: 12,
            radius: 4,
            color: const Color(0xFF1A2338),
          ),
          SizedBox(height: ctaSpacer),
          Row(
            children: [
              _Bone(
                width: ctaPrimaryWidth,
                height: ctaHeight,
                radius: 9999,
                color: const Color(0xFF1F2A42),
              ),
              const SizedBox(width: 8),
              _Bone(
                width: ctaSecondaryWidth,
                height: ctaHeight,
                radius: 9999,
                color: const Color(0xFF1B2132),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
