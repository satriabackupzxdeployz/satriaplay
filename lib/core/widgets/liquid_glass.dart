import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Shared compiled GLSL FragmentProgram cache for true GPU iOS 26 Liquid Glass.
abstract final class LiquidGlassShaderCache {
  static ui.FragmentProgram? _program;
  static Future<ui.FragmentProgram?>? _loading;

  static ui.FragmentProgram? get program => _program;

  static Future<ui.FragmentProgram?> ensureLoaded() {
    if (_program != null) return Future<ui.FragmentProgram?>.value(_program);
    if (!ui.ImageFilter.isShaderFilterSupported) {
      return Future<ui.FragmentProgram?>.value(null);
    }
    return _loading ??= ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag')
        .then<ui.FragmentProgram?>((prog) {
      _program = prog;
      return prog;
    }).catchError((Object _) => null);
  }
}

/// GPU-accelerated frosted glass surface using `shaders/liquid_glass.frag` on
/// Impeller and cleanly falling back to `ImageFilter.blur` in software/Skia tests.
class LiquidGlassSurface extends StatefulWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(9999)),
    this.padding = EdgeInsets.zero,
    this.tintColor = const Color(0x42121521),
    this.borderWidth = 1.25,
    this.blurSigma = 4.8,
    this.refraction = 0.85,
    this.dispersion = 0.55,
    this.tintAlpha = 0.28,
    this.showShadow = true,
    this.enableRefractionShader = true,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final Color tintColor;
  final double borderWidth;
  final double blurSigma;
  final double refraction;
  final double dispersion;
  final double tintAlpha;
  final bool showShadow;
  final bool enableRefractionShader;

  @override
  State<LiquidGlassSurface> createState() => _LiquidGlassSurfaceState();
}

class _LiquidGlassSurfaceState extends State<LiquidGlassSurface> {
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _initShader();
  }

  Future<void> _initShader() async {
    if (!widget.enableRefractionShader) return;
    final program = await LiquidGlassShaderCache.ensureLoaded();
    if (program == null || !mounted || !widget.enableRefractionShader) return;
    setState(() {
      _shader = program.fragmentShader();
    });
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  ui.ImageFilter _buildFilter(double dpr) {
    final shader = widget.enableRefractionShader ? _shader : null;
    if (shader == null || !ui.ImageFilter.isShaderFilterSupported) {
      return ui.ImageFilter.blur(
        sigmaX: widget.blurSigma * 2.0,
        sigmaY: widget.blurSigma * 2.0,
      );
    }

    final radiusPx = (widget.borderRadius.topLeft.x * dpr).clamp(4.0, 200.0);
    final blurPx = (widget.blurSigma * dpr * 0.65).clamp(1.0, 12.0);
    // indices 0 & 1 are u_size (populated automatically by Impeller)
    shader.setFloat(2, radiusPx);
    shader.setFloat(3, widget.refraction);
    shader.setFloat(4, widget.dispersion);
    shader.setFloat(5, widget.tintAlpha);
    shader.setFloat(6, blurPx);

    // Single-pass shader filter avoids Impeller compose(shader, blur) origin
    // mismatch that caused edge slivers on compact circular buttons.
    return ui.ImageFilter.shader(shader);
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final usesGpuShader = widget.enableRefractionShader &&
        _shader != null &&
        ui.ImageFilter.isShaderFilterSupported;

    return Container(
      decoration: widget.showShadow
          ? BoxDecoration(
              borderRadius: widget.borderRadius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.54),
                  blurRadius: 28,
                  spreadRadius: -4,
                  offset: const Offset(0, 14),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.24),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            )
          : null,
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: BackdropFilter(
          filter: _buildFilter(dpr),
          child: CustomPaint(
            foregroundPainter: _SingleSpecularRimPainter(
              borderRadius: widget.borderRadius,
              strokeWidth: widget.borderWidth,
              rimGradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: [0.0, 0.26, 0.70, 1.0],
                colors: [
                  Color(0xD4FFFFFF), // 83% crisp top-left glass catchlight
                  Color(0x38FFFFFF), // 22% smooth falloff
                  Color(0x21FFFFFF), // 13% lower mid
                  Color(0x8FCCE3FF), // 56% cool ice-blue refraction catchlight
                ],
              ),
            ),
            child: Container(
              padding: widget.padding,
              decoration: BoxDecoration(
                color: usesGpuShader ? Colors.transparent : widget.tintColor,
                borderRadius: widget.borderRadius,
                gradient: LinearGradient(
                  begin: const Alignment(-0.22, -1.0),
                  end: const Alignment(0.24, 1.0),
                  stops: const [0.0, 0.44, 1.0],
                  colors: [
                    Colors.white.withValues(alpha: usesGpuShader ? 0.11 : 0.14),
                    Colors.white.withValues(alpha: 0.02),
                    const Color(0xFF7CB2FF)
                        .withValues(alpha: usesGpuShader ? 0.08 : 0.10),
                  ],
                ),
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Elongated luminous convex iOS 26 active glass droplet (`4294969366`) with
/// real-time refraction sheen and specular rim.
class LiquidGlassActiveLens extends StatelessWidget {
  const LiquidGlassActiveLens({
    super.key,
    this.borderRadius = const BorderRadius.all(Radius.circular(9999)),
    this.isPressed = false,
  });

  final BorderRadius borderRadius;
  final bool isPressed;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _SingleSpecularRimPainter(
        borderRadius: borderRadius,
        strokeWidth: isPressed ? 1.2 : 1.0,
        rimGradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.50, 1.0],
          colors: [
            Colors.white.withValues(alpha: isPressed ? 0.90 : 0.80),
            Colors.white.withValues(alpha: 0.20),
            const Color(0xFFB3DBFF).withValues(alpha: isPressed ? 0.68 : 0.52),
          ],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF4C8DFF).withValues(
                alpha: isPressed ? 0.28 : 0.14,
              ),
              blurRadius: isPressed ? 14 : 8,
              spreadRadius: -2,
              offset: const Offset(0, 2),
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.52, 1.0],
            colors: [
              Colors.white.withValues(alpha: isPressed ? 0.42 : 0.34),
              const Color(0xFF9AC2FF).withValues(alpha: isPressed ? 0.24 : 0.16),
              const Color(0xFF5498FF).withValues(alpha: isPressed ? 0.32 : 0.25),
            ],
          ),
        ),
      ),
    );
  }
}

class _SingleSpecularRimPainter extends CustomPainter {
  const _SingleSpecularRimPainter({
    required this.borderRadius,
    required this.strokeWidth,
    required this.rimGradient,
  });

  final BorderRadius borderRadius;
  final double strokeWidth;
  final Gradient rimGradient;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final strokeRRect = borderRadius.toRRect(rect).deflate(strokeWidth / 2);
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = rimGradient.createShader(rect);
    canvas.drawRRect(strokeRRect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SingleSpecularRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.rimGradient != rimGradient;
  }
}

/// Shared bottom-docked iOS 26 dark frosted glass modal sheet container used
/// consistently across Player overlays, Schedule preview, Pengaturan, Profil,
/// Detail, Catalog, Downloads, Onboarding, and HomeShell sheets.
class OmnimeGlassSheetFrame extends StatelessWidget {
  const OmnimeGlassSheetFrame({
    super.key,
    required this.child,
    this.maxWidth = 460,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final isWide = screenWidth > 540;
    const topRadius = BorderRadius.vertical(top: Radius.circular(28));

    return SafeArea(
      top: false,
      bottom: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isWide ? maxWidth : double.infinity,
            maxHeight: screenHeight * (isWide ? 0.88 : 0.84),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: topRadius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 32,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: topRadius,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: CustomPaint(
                  foregroundPainter: _SheetTopRimPainter(
                    radius: 28,
                    color: Colors.white.withValues(alpha: 0.16),
                    sideColor: isWide
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.transparent,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF151A26).withValues(alpha: 0.90),
                          const Color(0xFF0E121C).withValues(alpha: 0.96),
                        ],
                      ),
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: bottomInset),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetTopRimPainter extends CustomPainter {
  const _SheetTopRimPainter({
    required this.radius,
    required this.color,
    required this.sideColor,
  });

  final double radius;
  final Color color;
  final Color sideColor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = radius.clamp(0.0, size.width * 0.5);
    final topPath = Path()
      ..moveTo(0.5, r)
      ..quadraticBezierTo(0.5, 0.5, r, 0.5)
      ..lineTo(size.width - r, 0.5)
      ..quadraticBezierTo(size.width - 0.5, 0.5, size.width - 0.5, r);

    canvas.drawPath(
      topPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = color,
    );

    if (sideColor.a > 0) {
      final sidePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = sideColor;
      canvas.drawLine(Offset(0.5, r), Offset(0.5, size.height), sidePaint);
      canvas.drawLine(
        Offset(size.width - 0.5, r),
        Offset(size.width - 0.5, size.height),
        sidePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SheetTopRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.color != color ||
      oldDelegate.sideColor != sideColor;
}

/// Centered top grab handle inside an iOS 26 [OmnimeGlassSheetFrame].
class OmnimeGlassSheetGrabber extends StatelessWidget {
  const OmnimeGlassSheetGrabber({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.24),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

/// Shared header row with title, optional subtitle, and glass pill `Tutup` button.
class OmnimeGlassSheetHeader extends StatelessWidget {
  const OmnimeGlassSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.onClose,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle?.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFFF6F8FC),
                  fontSize: 17.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              if (sub != null && sub.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: const TextStyle(
                    color: Color(0xFF919AB0),
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onClose,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: const Text(
              'Tutup',
              style: TextStyle(
                color: Color(0xFFF6F8FC),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Displays a floating iOS 26 Liquid Glass modal bottom sheet consistently across the app.
Future<T?> showOmnimeGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double maxWidth = 460,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    builder: (sheetContext) => OmnimeGlassSheetFrame(
      maxWidth: maxWidth,
      child: builder(sheetContext),
    ),
  );
}
