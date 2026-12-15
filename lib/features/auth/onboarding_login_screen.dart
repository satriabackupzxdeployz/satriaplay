import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/auth/auth_service.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/omnime_toast.dart';
import '../../core/widgets/omnime_logogram.dart';
import 'widgets/onboarding_backdrop.dart';
import 'widgets/terms_privacy_sheet.dart';

/// Google Sign-In onboarding screen matching Figma frame 02 / Onboarding - Masuk.
class OnboardingLoginScreen extends ConsumerStatefulWidget {
  const OnboardingLoginScreen({super.key});

  @override
  ConsumerState<OnboardingLoginScreen> createState() =>
      _OnboardingLoginScreenState();
}

class _OnboardingLoginScreenState extends ConsumerState<OnboardingLoginScreen> {
  bool _isSigningIn = false;
  bool _tosAccepted = false;

  @override
  void initState() {
    super.initState();
    _loadTosState();
  }

  Future<void> _loadTosState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final accepted = prefs.getBool(kOmnimeTosAcceptedKey) ?? false;
      if (mounted && accepted != _tosAccepted) {
        setState(() => _tosAccepted = accepted);
      }
    } catch (_) {}
  }

  Future<void> _onTapGoogleLogin() async {
    if (_isSigningIn) return;
    if (!_tosAccepted) {
      await _openTermsAndPrivacySheet(proceedToLoginOnAccept: true);
      return;
    }
    await _handleGoogleSignIn();
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isSigningIn) return;
    setState(() => _isSigningIn = true);

    try {
      await ref.read(authServiceProvider).signInWithGoogle();
      if (!mounted) return;
      context.go('/slide');
    } on GoogleSignInException catch (e) {
      if (!mounted) return;
      if (e.code == GoogleSignInExceptionCode.canceled) return;
      _showFeedback(
        e.description?.isNotEmpty == true
            ? 'Gagal masuk dengan Google: ${e.description}'
            : 'Pastikan internet aktif dan akun Google terpasang di perangkat.',
      );
    } on AuthNotConfiguredException catch (e) {
      if (!mounted) return;
      _showFeedback(e.message);
    } catch (_) {
      if (!mounted) return;
      _showFeedback(
        'Gagal masuk dengan Google. Pastikan perangkat terhubung ke internet.',
      );
    } finally {
      if (mounted) {
        setState(() => _isSigningIn = false);
      }
    }
  }

  void _showFeedback(String message) {
    showOmnimeToast(
      context,
      message: message,
      tone: OmnimeToastTone.warning,
    );
  }

  Future<void> _openTermsAndPrivacySheet({
    bool proceedToLoginOnAccept = false,
  }) async {
    final accepted = await showTermsAndPrivacySheet(
      context,
      onAccepted: () {
        if (mounted) {
          setState(() => _tosAccepted = true);
        }
      },
    );
    if (accepted && proceedToLoginOnAccept && mounted) {
      await _handleGoogleSignIn();
    }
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
              padding: const EdgeInsets.fromLTRB(28, 16, 28, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(),
                  const Center(
                    child: OmnimeLogogram(
                      size: 64,
                      fillProgress: 1.0,
                      strokeProgress: 0.0,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Masuk ke SatriaPlay',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Riwayat nonton dan daftar simpanmu bakal ikut tersimpan di akun Google.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: OmnimeColors.textSecondary,
                          height: 1.45,
                        ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _isSigningIn ? null : _onTapGoogleLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: OmnimeColors.googleWhite,
                        foregroundColor: OmnimeColors.textDark,
                        disabledBackgroundColor:
                            OmnimeColors.googleWhite.withValues(alpha: 0.72),
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: _isSigningIn
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  OmnimeColors.textDark,
                                ),
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _GoogleBadge(size: 20),
                                SizedBox(width: 10),
                                Text(
                                  'Masuk dengan Google',
                                  style: TextStyle(
                                    color: OmnimeColors.textDark,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      Text(
                        'Dengan masuk, kamu menyetujui',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      GestureDetector(
                        onTap: () => _openTermsAndPrivacySheet(),
                        child: Text(
                          'Ketentuan & Privasi',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: OmnimeColors.accentBlue,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                    ],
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

class _GoogleBadge extends StatelessWidget {
  const _GoogleBadge({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleBadgePainter(),
    );
  }
}

class _GoogleBadgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.4;
    final stroke = size.width * 0.19;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.85, false, paint);

    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.38, 1.4, false, paint);

    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.72, false, paint);

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.04, 0.82, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(center.dx + radius + stroke * 0.15, center.dy),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
