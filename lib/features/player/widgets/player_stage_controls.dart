import 'package:flutter/material.dart';

import '../../../core/theme/omnime_colors.dart';
import '../../../core/widgets/liquid_glass.dart';
import '../models/stream_models.dart';

class PlayerScrubberBar extends StatefulWidget {
  const PlayerScrubberBar({
    super.key,
    required this.position,
    required this.buffered,
    required this.duration,
    required this.introSkip,
    required this.endingSkip,
    required this.onSeek,
  });

  final Duration position;
  final Duration buffered;
  final Duration duration;
  final SkipInterval? introSkip;
  final SkipInterval? endingSkip;
  final ValueChanged<Duration> onSeek;

  @override
  State<PlayerScrubberBar> createState() => _PlayerScrubberBarState();
}

class _PlayerScrubberBarState extends State<PlayerScrubberBar> {
  double? _dragFraction;

  @override
  Widget build(BuildContext context) {
    final totalMs =
        widget.duration.inMilliseconds > 0 ? widget.duration.inMilliseconds : 1;
    final totalSec = widget.duration.inSeconds > 0 ? widget.duration.inSeconds : 1;
    final playedFraction = (_dragFraction ??
            (widget.position.inMilliseconds / totalMs))
        .clamp(0.0, 1.0);
    final bufferedFraction =
        (widget.buffered.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final opStartFraction = widget.introSkip != null
        ? (widget.introSkip!.startSeconds / totalSec).clamp(0.0, 1.0)
        : 0.0;
    final opEndFraction = widget.introSkip != null
        ? (widget.introSkip!.endSeconds / totalSec).clamp(0.0, 1.0)
        : 0.0;
    final edStartFraction = widget.endingSkip != null
        ? (widget.endingSkip!.startSeconds / totalSec).clamp(0.0, 1.0)
        : 0.0;
    final edEndFraction = widget.endingSkip != null
        ? (widget.endingSkip!.endSeconds / totalSec).clamp(0.0, 1.0)
        : 0.0;
    final isDragging = _dragFraction != null;
    final knobSize = isDragging ? 15.0 : 12.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 0 ? constraints.maxWidth : 1.0;

        double fractionFor(double dx) => (dx / width).clamp(0.0, 1.0);

        void commitSeek(double frac) {
          widget.onSeek(
            Duration(milliseconds: (totalMs * frac).round()),
          );
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            final frac = fractionFor(d.localPosition.dx);
            commitSeek(frac);
          },
          onHorizontalDragStart: (d) {
            setState(() => _dragFraction = fractionFor(d.localPosition.dx));
          },
          onHorizontalDragUpdate: (d) {
            setState(() => _dragFraction = fractionFor(d.localPosition.dx));
          },
          onHorizontalDragEnd: (_) {
            final frac = _dragFraction;
            setState(() => _dragFraction = null);
            if (frac != null) commitSeek(frac);
          },
          onHorizontalDragCancel: () {
            setState(() => _dragFraction = null);
          },
          child: SizedBox(
            height: 24,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 4.0,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.19),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  width: width * bufferedFraction,
                  height: 4.0,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.33),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                if (opEndFraction > opStartFraction)
                  Positioned(
                    left: width * opStartFraction,
                    width: (width * (opEndFraction - opStartFraction))
                        .clamp(4.0, width),
                    child: Container(
                      height: 4.0,
                      decoration: BoxDecoration(
                        color: OmnimeColors.warningAmber.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                if (edEndFraction > edStartFraction)
                  Positioned(
                    left: width * edStartFraction,
                    width: (width * (edEndFraction - edStartFraction))
                        .clamp(4.0, width),
                    child: Container(
                      height: 4.0,
                      decoration: BoxDecoration(
                        color: OmnimeColors.accentBlue.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                AnimatedContainer(
                  duration: isDragging
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  curve: Curves.linear,
                  width: width * playedFraction,
                  height: 4.0,
                  decoration: BoxDecoration(
                    color: OmnimeColors.primaryBlue,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                AnimatedPositioned(
                  duration: isDragging
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  curve: Curves.linear,
                  left: (width * playedFraction - knobSize / 2)
                      .clamp(0.0, (width - knobSize).clamp(0.0, width)),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    curve: Curves.easeOutCubic,
                    width: knobSize,
                    height: knobSize,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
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

class StageCircleButton extends StatelessWidget {
  const StageCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 34,
    this.iconSize = 16,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(9999),
          blurSigma: 5.2,
          refraction: 0.85,
          dispersion: 0.55,
          tintAlpha: 0.30,
          tintColor: const Color(0x660B0F1A),
          borderWidth: 1.2,
          showShadow: false,
          child: Center(
            child: Icon(icon, size: iconSize, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class StagePillButton extends StatelessWidget {
  const StagePillButton({
    super.key,
    required this.child,
    required this.onTap,
    this.fillColor,
  });

  final Widget child;
  final VoidCallback onTap;
  final Color? fillColor;

  @override
  Widget build(BuildContext context) {
    final resolvedTint = fillColor ?? const Color(0x660B0F1A);
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: 32,
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(9999),
          blurSigma: 5.2,
          refraction: 0.85,
          dispersion: 0.55,
          tintAlpha: fillColor != null ? 0.55 : 0.32,
          tintColor: resolvedTint,
          borderWidth: 1.2,
          showShadow: false,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class SeekCircleButton extends StatelessWidget {
  const SeekCircleButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(9999),
          blurSigma: 5.2,
          refraction: 0.85,
          dispersion: 0.55,
          tintAlpha: 0.32,
          tintColor: const Color(0x660B0F1A),
          borderWidth: 1.2,
          showShadow: false,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MiniHeaderPill extends StatelessWidget {
  const MiniHeaderPill({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: 30,
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(9999),
          blurSigma: 5.0,
          refraction: 0.85,
          dispersion: 0.55,
          tintAlpha: 0.26,
          borderWidth: 1.15,
          showShadow: false,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(
                color: OmnimeColors.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
