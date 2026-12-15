import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/omnime_colors.dart';
import '../../../core/widgets/liquid_glass.dart';

const String kOmnimeTosAcceptedKey = 'omnime_tos_accepted_v1';

/// Modal bottom sheet displaying Terms of Service and Privacy Policy consent,
/// shared by onboarding sign-in and first-run Home entry.
Future<bool> showTermsAndPrivacySheet(
  BuildContext context, {
  VoidCallback? onAccepted,
  VoidCallback? onDeferred,
}) async {
  bool accepted = false;

  await showOmnimeGlassSheet<void>(
    context: context,
    builder: (sheetContext) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const OmnimeGlassSheetGrabber(),
            const SizedBox(height: 12),
            OmnimeGlassSheetHeader(
              title: 'Ketentuan & Privasi',
              subtitle: 'Ringkasan penggunaan akun & data di SatriaPlay',
              onClose: () {
                Navigator.of(sheetContext).pop();
                onDeferred?.call();
              },
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.09),
                ),
              ),
              padding: const EdgeInsets.all(15),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ToSPoint(
                    title: '1. Data akun & sinkronisasi',
                    body:
                        'SatriaPlay menyimpan bookmark, riwayat tontonan, dan preferensi lewat akun Google agar tersinkronisasi antar perangkat, serta cache ringan di perangkat ini.',
                  ),
                  _ToSDivider(),
                  _ToSPoint(
                    title: '2. Sumber video & hak cipta',
                    body:
                        'Metadata dan tautan streaming berasal dari penyedia pihak ketiga. SatriaPlay tidak menghosting berkas video di server sendiri dan menindaklanjuti klaim hak cipta resmi.',
                  ),
                  _ToSDivider(),
                  _ToSPoint(
                    title: '3. Batasan usia 17+',
                    body:
                        'Sebagian katalog memuat adegan kekerasan atau tema dewasa yang hanya ditujukan untuk penonton berusia 17 tahun ke atas.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      onDeferred?.call();
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.06),
                      foregroundColor: OmnimeColors.textPrimary,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Nanti Saja'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      accepted = true;
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool(kOmnimeTosAcceptedKey, true);
                      } catch (_) {}
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                      onAccepted?.call();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: OmnimeColors.primaryBlue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Setuju'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );

  return accepted;
}

class _ToSPoint extends StatelessWidget {
  const _ToSPoint({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: OmnimeColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          body,
          style: const TextStyle(
            color: OmnimeColors.textSecondary,
            fontSize: 12,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _ToSDivider extends StatelessWidget {
  const _ToSDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Divider(
        height: 1,
        color: Colors.white.withValues(alpha: 0.08),
      ),
    );
  }
}
