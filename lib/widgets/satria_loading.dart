import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Branded loading state: the S/play emblem stays visible while its inner
/// whirl ring makes a clear, continuous rotation.
class SatriaLoading extends StatefulWidget {
  const SatriaLoading({super.key, this.size = 104, this.label = 'Memuat'});
  final double size;
  final String label;

  @override
  State<SatriaLoading> createState() => _SatriaLoadingState();
}

class _SatriaLoadingState extends State<SatriaLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  )..repeat();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      liveRegion: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _spin,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            children: [
              // A gently dimmed mark remains identifiable under the spinner.
              Opacity(
                opacity: .5,
                child: Image.asset(
                  'assets/images/satriaplay_mark.png',
                  width: widget.size * .82,
                  height: widget.size * .82,
                  fit: BoxFit.contain,
                ),
              ),
              CustomPaint(
                size: Size.square(widget.size),
                painter: _WhirlPainter(_spin.value),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WhirlPainter extends CustomPainter {
  const _WhirlPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * .31;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * .035
        ..color = const Color(0xff72c9ff).withOpacity(.18),
    );

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.shortestSide * .055
      ..shader = const SweepGradient(
        colors: [
          Color(0x0073caff),
          Color(0xff59d4ff),
          Color(0xff1688ff),
        ],
        stops: [0, .43, 1],
      ).createShader(rect);
    final start = -math.pi / 2 + progress * 2 * math.pi;
    canvas.drawArc(rect, start, math.pi * 1.42, false, arcPaint);

    final tip = Offset(
      center.dx + radius * math.cos(start + math.pi * 1.42),
      center.dy + radius * math.sin(start + math.pi * 1.42),
    );
    canvas.drawCircle(
      tip,
      size.shortestSide * .045,
      Paint()..color = const Color(0xffe9fbff),
    );
  }

  @override
  bool shouldRepaint(covariant _WhirlPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
