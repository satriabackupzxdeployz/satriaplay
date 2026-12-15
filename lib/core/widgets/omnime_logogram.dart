import 'package:flutter/material.dart';

import '../theme/omnime_colors.dart';

/// Native vector renderer for Omnime's official 3-path SVG logogram
/// (`assets/svg/omnime_logo.svg`, viewBox 679x679).
///
/// Supports optional [strokeProgress] and [fillProgress] for the animated
/// Welcome transition (`02c -> 02d -> 02e`) without external SVG dependencies.
class OmnimeLogogram extends StatelessWidget {
  const OmnimeLogogram({
    super.key,
    this.size = 64,
    this.strokeProgress = 0,
    this.fillProgress = 1,
    this.strokeWidth = 2.4,
  });

  final double size;
  final double strokeProgress;
  final double fillProgress;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _OmnimeLogogramPainter(
          strokeProgress: strokeProgress.clamp(0.0, 1.0),
          fillProgress: fillProgress.clamp(0.0, 1.0),
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _OmnimeLogogramPainter extends CustomPainter {
  _OmnimeLogogramPainter({
    required this.strokeProgress,
    required this.fillProgress,
    required this.strokeWidth,
  });

  final double strokeProgress;
  final double fillProgress;
  final double strokeWidth;

  static final List<Path> _basePaths = [
    _buildWingPath(),
    _buildCorePath(),
    _buildCrescentPath(),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 679.0;
    canvas.save();
    canvas.scale(scale, size.height / 679.0);

    final gradientShader = const LinearGradient(
      begin: Alignment(0.76, 0.66),
      end: Alignment(-0.76, -0.66),
      colors: [OmnimeColors.logoGradEnd, OmnimeColors.logoGradStart],
    ).createShader(const Rect.fromLTWH(0, 0, 679, 679));

    if (fillProgress > 0) {
      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..shader = gradientShader;
      if (fillProgress < 1) {
        fillPaint.colorFilter = ColorFilter.mode(
          Colors.white.withValues(alpha: fillProgress),
          BlendMode.modulate,
        );
      }
      for (final path in _basePaths) {
        canvas.drawPath(path, fillPaint);
      }
    }

    if (strokeProgress > 0 && fillProgress < 1) {
      final strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth / scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = gradientShader;

      for (final path in _basePaths) {
        for (final metric in path.computeMetrics()) {
          final partial = metric.extractPath(0, metric.length * strokeProgress);
          canvas.drawPath(partial, strokePaint);
        }
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OmnimeLogogramPainter oldDelegate) {
    return oldDelegate.strokeProgress != strokeProgress ||
        oldDelegate.fillProgress != fillProgress ||
        oldDelegate.strokeWidth != strokeWidth;
  }

  static Path _buildWingPath() {
    return Path()
      ..moveTo(641.5, 21.8)
      ..cubicTo(642.45, 23.1, 643.57, 23.87, 644.16, 25.46)
      ..cubicTo(645.6, 29.3, 644.63, 40.83, 644.64, 45.5)
      ..cubicTo(644.65, 52.12, 645.06, 58.9, 644.51, 65.5)
      ..cubicTo(643.29, 80.05, 634.36, 92.92, 621.51, 99.75)
      ..cubicTo(614.71, 103.37, 606.91, 104.37, 599.5, 106.04)
      ..cubicTo(588.8, 108.46, 578.09, 111.25, 567.5, 114.08)
      ..cubicTo(542.36, 120.81, 517.32, 127.84, 492.5, 135.68)
      ..cubicTo(482.1, 138.96, 471.63, 142.27, 461.5, 146.35)
      ..cubicTo(422.25, 162.17, 383.99, 183.03, 351.53, 210.4)
      ..cubicTo(340.01, 220.12, 329.12, 230.6, 318.7, 241.5)
      ..cubicTo(315.92, 244.42, 313.22, 247.43, 310.57, 250.47)
      ..cubicTo(308.91, 252.37, 307.34, 254.68, 305.4, 256.29)
      ..cubicTo(304.83, 256.76, 304.07, 256.95, 303.5, 257.42)
      ..cubicTo(303.36, 256.75, 302.86, 256.18, 302.71, 255.5)
      ..cubicTo(301.8, 251.25, 303.3, 239.22, 303.85, 234.51)
      ..cubicTo(306.26, 213.83, 311.76, 194.09, 321.55, 175.62)
      ..cubicTo(350.47, 121.1, 402.65, 91.54, 458.5, 70.63)
      ..cubicTo(471.04, 65.94, 483.66, 61, 496.5, 57.15)
      ..cubicTo(511.15, 52.77, 525.8, 48.37, 540.5, 44.14)
      ..cubicTo(563.94, 37.41, 587.74, 31.63, 611.5, 26.16)
      ..cubicTo(616.82, 24.93, 622.18, 23.85, 627.5, 22.61)
      ..cubicTo(630.69, 21.87, 634.12, 20.52, 637.41, 20.5)
      ..cubicTo(639.01, 20.48, 640.07, 21.34, 641.5, 21.8)
      ..close();
  }

  static Path _buildCorePath() {
    return Path()
      ..moveTo(301.82, 162.5)
      ..cubicTo(298.98, 167.44, 295.93, 172.33, 293.52, 177.5)
      ..cubicTo(287, 191.42, 282.68, 206.39, 280.1, 221.5)
      ..cubicTo(279.26, 226.44, 278.57, 231.51, 278.17, 236.5)
      ..cubicTo(277.82, 240.81, 277.71, 245.18, 277.54, 249.5)
      ..cubicTo(277.46, 251.39, 277.77, 253.65, 277.3, 255.49)
      ..cubicTo(277.15, 256.09, 276.65, 256.56, 276.5, 257.16)
      ..cubicTo(272.5, 256.6, 268.52, 255.74, 264.5, 255.15)
      ..cubicTo(254.28, 253.65, 243.79, 253.25, 233.5, 254.26)
      ..cubicTo(194.49, 258.08, 158.08, 280.78, 139.26, 315.49)
      ..cubicTo(130.56, 331.55, 125.51, 349.3, 124.26, 367.5)
      ..cubicTo(123.89, 372.87, 124.25, 378.17, 124.78, 383.5)
      ..cubicTo(128.2, 418.21, 144.69, 449.77, 173.49, 470.19)
      ..cubicTo(185.23, 478.52, 198.98, 485.37, 213.5, 486.73)
      ..cubicTo(253.59, 490.47, 273.12, 445.68, 284.5, 414.58)
      ..cubicTo(296.51, 381.76, 305.87, 347.49, 322.33, 316.5)
      ..cubicTo(349.84, 264.72, 389.45, 229.07, 445.45, 210.84)
      ..cubicTo(464.52, 204.63, 484.42, 200.48, 504.5, 199.82)
      ..cubicTo(508.67, 199.68, 521.19, 198.93, 524.5, 200.39)
      ..cubicTo(525.67, 200.91, 526.38, 201.85, 527.42, 202.5)
      ..cubicTo(527.91, 203.57, 528.67, 204.33, 529.04, 205.5)
      ..cubicTo(530.12, 208.95, 529.39, 220.24, 529.39, 224.5)
      ..cubicTo(529.42, 239.17, 529.34, 253.83, 529.34, 268.5)
      ..cubicTo(529.34, 276.07, 530.49, 284.21, 523.66, 289.38)
      ..cubicTo(518.9, 292.99, 513.12, 292.52, 507.5, 293)
      ..cubicTo(499.38, 293.7, 491.39, 295.1, 483.5, 297.1)
      ..cubicTo(457.79, 303.64, 438.19, 318.07, 422.62, 339.44)
      ..cubicTo(407.97, 359.55, 398.38, 382.75, 388.71, 405.5)
      ..cubicTo(362.64, 466.86, 335.76, 540.78, 270.5, 570.29)
      ..cubicTo(259.56, 575.23, 248.37, 578.53, 236.5, 580.2)
      ..cubicTo(221.47, 582.32, 206.34, 581.02, 191.5, 578.19)
      ..cubicTo(172.16, 574.5, 153.53, 566.74, 136.55, 556.86)
      ..cubicTo(56.96, 510.55, 18.57, 415.55, 37.01, 326.5)
      ..cubicTo(37.99, 321.78, 39.42, 317.12, 40.78, 312.5)
      ..cubicTo(48.69, 285.63, 61.08, 260.68, 78.34, 238.54)
      ..cubicTo(117.81, 187.95, 181.78, 153.7, 246.5, 154.05)
      ..cubicTo(260, 154.13, 273.25, 155.4, 286.5, 157.86)
      ..cubicTo(289.6, 158.44, 298.02, 159.67, 300.43, 161.11)
      ..cubicTo(300.99, 161.45, 301.26, 162.16, 301.82, 162.5)
      ..close();
  }

  static Path _buildCrescentPath() {
    return Path()
      ..moveTo(456.5, 350)
      ..cubicTo(457.01, 350.56, 457.88, 350.69, 458.39, 351.25)
      ..cubicTo(460.08, 353.09, 461.03, 356.22, 462.04, 358.49)
      ..cubicTo(465.66, 366.64, 468.81, 374.86, 471.18, 383.46)
      ..cubicTo(480.81, 418.54, 478.15, 455.79, 468.24, 490.5)
      ..cubicTo(457.74, 527.24, 438.55, 561.27, 412.78, 589.5)
      ..cubicTo(370.16, 636.22, 307.35, 665.69, 243.5, 655.94)
      ..cubicTo(233.92, 654.47, 224.6, 651.61, 215.5, 648.38)
      ..cubicTo(200.57, 643.07, 185.97, 635.55, 173.71, 625.5)
      ..cubicTo(174.38, 625.18, 174.73, 624.36, 175.41, 624.05)
      ..cubicTo(177.56, 623.03, 188.28, 623.05, 191.5, 622.68)
      ..cubicTo(203.54, 621.28, 215.7, 619.74, 227.5, 616.9)
      ..cubicTo(267.65, 607.26, 300.94, 592.07, 331.3, 563.39)
      ..cubicTo(363.42, 533.06, 387.82, 489.11, 404.63, 448.5)
      ..cubicTo(417.47, 417.49, 432.88, 373.76, 456.5, 350)
      ..close();
  }
}
