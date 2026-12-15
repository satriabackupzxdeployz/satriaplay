import 'package:flutter/material.dart';

import '../theme/omnime_colors.dart';
import 'liquid_glass.dart';
import 'omnime_logogram.dart';
import 'omnime_shimmer.dart';

enum _RefreshPillMode { idle, pulling, armed, refreshing }

/// Reusable floating iOS 26 Liquid Glass Pull-to-Refresh pill shared across
/// Home, Profile, and future scrollable tabs.
/// - Fixed `256 x 44` dimensions so there is zero width snap or BackdropFilter jank
/// - Calm filled Omnime logo while pulling/armed; symmetric
///   empty -> draw -> fill -> unfill -> undraw -> empty ping-pong loop while refreshing
///   with continuous slow-fast-slow rightward shimmer.
class OmnimeRefreshGlassPill extends StatelessWidget {
  const OmnimeRefreshGlassPill({
    super.key,
    required this.pullOffsetListenable,
    required this.triggerOffset,
    required this.isRefreshing,
    this.topOffsetExtra = 0.0,
  });

  final ValueNotifier<double> pullOffsetListenable;
  final double triggerOffset;
  final bool isRefreshing;
  final double topOffsetExtra;

  static const Curve _smoothCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return ValueListenableBuilder<double>(
      valueListenable: pullOffsetListenable,
      builder: (context, pull, _) {
        final bool isPulling = !isRefreshing && pull > 2.0;
        final bool armed = isPulling && pull >= triggerOffset;

        final _RefreshPillMode mode = isRefreshing
            ? _RefreshPillMode.refreshing
            : (armed
                ? _RefreshPillMode.armed
                : (isPulling ? _RefreshPillMode.pulling : _RefreshPillMode.idle));

        final double targetTop = isRefreshing
            ? topPadding + topOffsetExtra + 14.0
            : (isPulling
                ? topPadding +
                    topOffsetExtra +
                    6.0 +
                    (pull * 0.34).clamp(0.0, 44.0)
                : topPadding + topOffsetExtra - 10.0);

        final double targetOpacity = isRefreshing
            ? 1.0
            : (isPulling ? ((pull - 8.0) / 34.0).clamp(0.0, 1.0) : 0.0);

        final String label = switch (mode) {
          _RefreshPillMode.refreshing => 'Memperbarui halaman...',
          _RefreshPillMode.armed => 'Lepaskan untuk segarkan',
          _ => 'Tarik untuk segarkan',
        };

        final Duration motionDuration =
            isPulling ? Duration.zero : const Duration(milliseconds: 360);

        return AnimatedPositioned(
          duration: motionDuration,
          curve: _smoothCurve,
          top: targetTop,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: AnimatedOpacity(
                duration: isPulling
                    ? const Duration(milliseconds: 80)
                    : const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                opacity: targetOpacity,
                child: _AnimatedRefreshGlassCapsule(
                  mode: mode,
                  label: label,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AnimatedRefreshGlassCapsule extends StatefulWidget {
  const _AnimatedRefreshGlassCapsule({
    required this.mode,
    required this.label,
  });

  final _RefreshPillMode mode;
  final String label;

  @override
  State<_AnimatedRefreshGlassCapsule> createState() =>
      _AnimatedRefreshGlassCapsuleState();
}

class _AnimatedRefreshGlassCapsuleState
    extends State<_AnimatedRefreshGlassCapsule>
    with TickerProviderStateMixin {
  late final AnimationController _loopController;
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    );
    if (widget.mode == _RefreshPillMode.refreshing) {
      _loopController.value = 0.0;
      _loopController.repeat(reverse: true);
      _shimmerController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedRefreshGlassCapsule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) {
      if (widget.mode == _RefreshPillMode.refreshing) {
        _loopController.value = 0.0;
        _loopController.repeat(reverse: true);
        _shimmerController.repeat();
      } else {
        _loopController.stop();
        _shimmerController.stop();
      }
    }
  }

  @override
  void dispose() {
    _loopController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isRefreshing = widget.mode == _RefreshPillMode.refreshing;
    final highlightBlue = widget.mode == _RefreshPillMode.armed || isRefreshing;

    return SizedBox(
      width: 256,
      height: 44,
      child: LiquidGlassSurface(
        borderRadius: BorderRadius.circular(9999),
        blurSigma: 5.5,
        refraction: 0.85,
        dispersion: 0.55,
        tintAlpha: highlightBlue ? 0.30 : 0.24,
        borderWidth: 1.25,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9999),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Continuous slow-fast-slow rightward shimmer activates ONLY while refreshing
              if (isRefreshing)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _shimmerController,
                      builder: (context, _) {
                        final shift =
                            omnimeShimmerWavePhase(_shimmerController.value) *
                                2.0;
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(-1.0 + shift, 0),
                              end: Alignment(1.0 + shift, 0),
                              tileMode: TileMode.repeated,
                              stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
                              colors: [
                                Colors.white.withValues(alpha: 0.0),
                                Colors.white.withValues(alpha: 0.04),
                                Colors.white.withValues(alpha: 0.16),
                                Colors.white.withValues(alpha: 0.04),
                                Colors.white.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: _buildLogo(isRefreshing),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: isRefreshing
                            ? AnimatedBuilder(
                                key: ValueKey<String>(
                                  'shimmer_${widget.label}',
                                ),
                                animation: _shimmerController,
                                builder: (context, child) {
                                  final shift = omnimeShimmerWavePhase(
                                        _shimmerController.value,
                                      ) *
                                      2.0;
                                  return ShaderMask(
                                    blendMode: BlendMode.srcIn,
                                    shaderCallback: (bounds) {
                                      return LinearGradient(
                                        begin: Alignment(-1.0 + shift, 0),
                                        end: Alignment(1.0 + shift, 0),
                                        tileMode: TileMode.repeated,
                                        stops: const [
                                          0.0,
                                          0.25,
                                          0.5,
                                          0.75,
                                          1.0,
                                        ],
                                        colors: const [
                                          Color(0xFFC5D2E8),
                                          Color(0xFFDCE6F7),
                                          Color(0xFFFFFFFF),
                                          Color(0xFFDCE6F7),
                                          Color(0xFFC5D2E8),
                                        ],
                                      ).createShader(bounds);
                                    },
                                    child: child,
                                  );
                                },
                                child: Text(
                                  widget.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            : Text(
                                widget.label,
                                key: ValueKey<String>(
                                  'static_${widget.label}',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: highlightBlue
                                      ? Colors.white
                                      : OmnimeColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogo(bool isRefreshing) {
    if (!isRefreshing) {
      return const OmnimeLogogram(
        size: 22,
        strokeWidth: 1.1,
        strokeProgress: 0.0,
        fillProgress: 1.0,
      );
    }
    return AnimatedBuilder(
      animation: _loopController,
      builder: (context, _) {
        final v = _loopController.value;
        // Ping-pong timeline (1350ms per half-cycle, ~2.7s full loop):
        // Forward: empty -> draw -> fill -> ~810ms calm pause at full;
        // Reverse: unfill -> undraw -> brief empty rest.
        double stroke = 0.0;
        double fill = 0.0;
        if (v <= 0.07) {
          stroke = 0.0;
          fill = 0.0;
        } else if (v < 0.45) {
          stroke = Curves.easeInOutCubic.transform((v - 0.07) / 0.38);
          fill = 0.0;
        } else if (v < 0.70) {
          stroke = 1.0;
          fill = Curves.easeInOutCubic.transform((v - 0.45) / 0.25);
        } else {
          stroke = 1.0;
          fill = 1.0;
        }
        return OmnimeLogogram(
          size: 22,
          strokeWidth: 1.2,
          strokeProgress: stroke,
          fillProgress: fill,
        );
      },
    );
  }
}
