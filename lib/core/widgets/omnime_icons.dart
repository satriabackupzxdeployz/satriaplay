import 'package:flutter/material.dart';

import '../theme/omnime_colors.dart';

enum OmnimeNavIconType {
  home,
  schedule,
  movie,
  notif,
  profile,
}

/// Optically balanced, uniform-weight iOS 26 / SF-style duotone vector icons:
/// - Active: crisp `2.0px` pure white vector + luminous `24%` inner glass fill
/// - Inactive: refined `1.7px` cool-white vector + subtle `10%` duotone fill
/// Every tab shares the same optical density so no icon looks heavier or mismatched.
class OmnimeNavIcon extends StatelessWidget {
  const OmnimeNavIcon({
    super.key,
    required this.type,
    required this.active,
    this.size = 21,
    this.showUnreadDot = false,
  });

  final OmnimeNavIconType type;
  final bool active;
  final double size;
  final bool showUnreadDot;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _NavIconPainter(
              type: type,
              active: active,
              color: active ? Colors.white : const Color(0xFFDCE5F4),
            ),
          ),
          if (showUnreadDot)
            Positioned(
              top: 0,
              right: 1,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: OmnimeColors.primaryBlue,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: OmnimeColors.primaryBlue.withValues(alpha: 0.7),
                      blurRadius: 5,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavIconPainter extends CustomPainter {
  const _NavIconPainter({
    required this.type,
    required this.active,
    required this.color,
  });

  final OmnimeNavIconType type;
  final bool active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = active ? 2.0 : 1.72
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final tintFill = Paint()
      ..color = color.withValues(alpha: active ? 0.24 : 0.08)
      ..style = PaintingStyle.fill;

    final accentFill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (type) {
      case OmnimeNavIconType.home:
        _paintHome(canvas, stroke, tintFill);
      case OmnimeNavIconType.schedule:
        _paintSchedule(canvas, stroke, tintFill, accentFill);
      case OmnimeNavIconType.movie:
        _paintMovie(canvas, stroke, tintFill, accentFill);
      case OmnimeNavIconType.notif:
        _paintNotif(canvas, stroke, tintFill);
      case OmnimeNavIconType.profile:
        _paintProfile(canvas, stroke, tintFill);
    }
  }

  void _paintHome(Canvas canvas, Paint stroke, Paint tintFill) {
    final house = Path()
      ..moveTo(10.7, 3.35)
      ..quadraticBezierTo(12.0, 2.35, 13.3, 3.35)
      ..lineTo(19.7, 8.4)
      ..quadraticBezierTo(20.5, 9.05, 20.5, 10.15)
      ..lineTo(20.5, 18.4)
      ..quadraticBezierTo(20.5, 20.3, 18.6, 20.3)
      ..lineTo(5.4, 20.3)
      ..quadraticBezierTo(3.5, 20.3, 3.5, 18.4)
      ..lineTo(3.5, 10.15)
      ..quadraticBezierTo(3.5, 9.05, 4.3, 8.4)
      ..close();

    canvas.drawPath(house, tintFill);
    canvas.drawPath(house, stroke);

    final door = Path()
      ..moveTo(9.5, 20.3)
      ..lineTo(9.5, 14.8)
      ..quadraticBezierTo(9.5, 13.3, 11.0, 13.3)
      ..lineTo(13.0, 13.3)
      ..quadraticBezierTo(14.5, 13.3, 14.5, 14.8)
      ..lineTo(14.5, 20.3);
    canvas.drawPath(door, stroke);
  }

  void _paintSchedule(
    Canvas canvas,
    Paint stroke,
    Paint tintFill,
    Paint accentFill,
  ) {
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3.4, 5.2, 17.2, 15.2),
      const Radius.circular(4.2),
    );
    canvas.drawRRect(body, tintFill);
    canvas.drawRRect(body, stroke);

    canvas.drawLine(const Offset(3.6, 9.8), const Offset(20.4, 9.8), stroke);
    canvas.drawLine(const Offset(8.2, 3.0), const Offset(8.2, 6.2), stroke);
    canvas.drawLine(const Offset(15.8, 3.0), const Offset(15.8, 6.2), stroke);

    canvas.drawCircle(const Offset(8.5, 14.6), active ? 1.25 : 1.05, accentFill);
    canvas.drawCircle(const Offset(12.0, 14.6), active ? 1.25 : 1.05, accentFill);
    canvas.drawCircle(const Offset(15.5, 14.6), active ? 1.25 : 1.05, accentFill);
  }

  void _paintMovie(
    Canvas canvas,
    Paint stroke,
    Paint tintFill,
    Paint accentFill,
  ) {
    final screen = RRect.fromRectAndRadius(
      const Rect.fromLTWH(2.8, 4.6, 18.4, 14.8),
      const Radius.circular(4.2),
    );
    canvas.drawRRect(screen, tintFill);
    canvas.drawRRect(screen, stroke);

    final play = Path()
      ..moveTo(10.1, 9.0)
      ..lineTo(15.4, 12.0)
      ..lineTo(10.1, 15.0)
      ..close();
    canvas.drawPath(play, accentFill);
  }

  void _paintNotif(Canvas canvas, Paint stroke, Paint tintFill) {
    final bell = Path()
      ..moveTo(12.0, 3.2)
      ..cubicTo(8.2, 3.2, 6.2, 5.8, 6.2, 9.5)
      ..lineTo(6.2, 12.6)
      ..cubicTo(6.2, 14.0, 5.3, 15.0, 4.3, 15.8)
      ..quadraticBezierTo(3.6, 16.4, 4.2, 17.3)
      ..quadraticBezierTo(4.6, 17.8, 5.4, 17.8)
      ..lineTo(18.6, 17.8)
      ..quadraticBezierTo(19.4, 17.8, 19.8, 17.3)
      ..quadraticBezierTo(20.4, 16.4, 19.7, 15.8)
      ..cubicTo(18.7, 15.0, 17.8, 14.0, 17.8, 12.6)
      ..lineTo(17.8, 9.5)
      ..cubicTo(17.8, 5.8, 15.8, 3.2, 12.0, 3.2)
      ..close();

    canvas.drawPath(bell, tintFill);
    canvas.drawPath(bell, stroke);

    final clapper = Path()
      ..moveTo(9.8, 20.0)
      ..quadraticBezierTo(12.0, 21.8, 14.2, 20.0);
    canvas.drawPath(clapper, stroke);
  }

  void _paintProfile(Canvas canvas, Paint stroke, Paint tintFill) {
    const headCenter = Offset(12.0, 7.7);
    const headRadius = 3.6;

    final shoulders = Path()
      ..moveTo(4.6, 19.4)
      ..cubicTo(4.6, 15.6, 7.9, 13.8, 12.0, 13.8)
      ..cubicTo(16.1, 13.8, 19.4, 15.6, 19.4, 19.4)
      ..quadraticBezierTo(19.4, 20.4, 18.2, 20.4)
      ..lineTo(5.8, 20.4)
      ..quadraticBezierTo(4.6, 20.4, 4.6, 19.4)
      ..close();

    canvas.drawCircle(headCenter, headRadius, tintFill);
    canvas.drawCircle(headCenter, headRadius, stroke);
    canvas.drawPath(shoulders, tintFill);
    canvas.drawPath(shoulders, stroke);
  }

  @override
  bool shouldRepaint(covariant _NavIconPainter oldDelegate) {
    return oldDelegate.type != type ||
        oldDelegate.active != active ||
        oldDelegate.color != color;
  }
}

/// Bold optical search glyph for the circular Liquid Glass Search Island.
class OmnimeSearchIcon extends StatelessWidget {
  const OmnimeSearchIcon({
    super.key,
    this.size = 21,
    this.color = Colors.white,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _SearchIconPainter(color: color)),
    );
  }
}

class _SearchIconPainter extends CustomPainter {
  const _SearchIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.scale(s, s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawCircle(const Offset(10.6, 10.6), 6.5, paint);
    canvas.drawLine(const Offset(15.5, 15.5), const Offset(20.1, 20.1), paint);
  }

  @override
  bool shouldRepaint(covariant _SearchIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Plump cinema-grade rounded play triangle.
class OmnimePlayIcon extends StatelessWidget {
  const OmnimePlayIcon({
    super.key,
    this.size = 14,
    this.color = Colors.white,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PlayIconPainter(color: color)),
    );
  }
}

class _PlayIconPainter extends CustomPainter {
  const _PlayIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.scale(s, s);
    final path = Path()
      ..moveTo(7.4, 4.9)
      ..quadraticBezierTo(6.0, 4.1, 6.0, 5.7)
      ..lineTo(6.0, 18.3)
      ..quadraticBezierTo(6.0, 19.9, 7.4, 19.1)
      ..lineTo(18.8, 12.8)
      ..quadraticBezierTo(20.1, 12.0, 18.8, 11.2)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _PlayIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
