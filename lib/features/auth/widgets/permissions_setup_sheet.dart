import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/system_notification_service.dart';
import '../../../core/theme/omnime_colors.dart';
import '../../../core/widgets/liquid_glass.dart';

const String kOmnimePermissionsPromptedKey = 'omnime_permissions_prompted_v1';

/// Post-login onboarding sheet that triggers native Android `POST_NOTIFICATIONS`
/// permission and initializes the app's offline downloads storage folder.
Future<bool> showPostLoginPermissionsSheet(BuildContext context) async {
  bool granted = false;

  await showSatriaPlayGlassSheet<void>(
    context: context,
    builder: (sheetContext) {
      bool busy = false;
      return StatefulBuilder(
        builder: (modalContext, setModalState) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SatriaPlayGlassSheetGrabber(),
                const SizedBox(height: 12),
                SatriaPlayGlassSheetHeader(
                  title: 'Izin Notifikasi & Penyimpanan',
                  subtitle:
                      'Aktifkan izin agar rilis anime baru & unduhan offline berjalan otomatis.',
                  onClose: () {
                    if (!busy) Navigator.of(sheetContext).pop();
                  },
                ),
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.09),
                    ),
                  ),
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    children: [
                      const _PermissionItemRow(
                        icon: LucideIcons.bell_ring,
                        title: 'Notifikasi Rilis & Live Update',
                        description:
                            'Menerima kabar otomatis saat episode baru rilis, pengingat jadwal tayang, serta progres unduhan di status bar.',
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      const _PermissionItemRow(
                        icon: LucideIcons.hard_drive_download,
                        title: 'Penyimpanan Offline & Cache',
                        description:
                            'Menyimpan berkas unduhan episode dan cache poster di ruang privat aplikasi sehingga penghapusan file di Daftar Unduhan bekerja penuh.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  try {
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    await prefs.setBool(
                                      kSatriaPlayPermissionsPromptedKey,
                                      true,
                                    );
                                  } catch (_) {}
                                  if (sheetContext.mounted) {
                                    Navigator.of(sheetContext).pop();
                                  }
                                },
                          style: OutlinedButton.styleFrom(
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.06),
                            foregroundColor: SatriaPlayColors.textPrimary,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'Nanti Saja',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  HapticFeedback.lightImpact();
                                  setModalState(() => busy = true);
                                  granted = await SystemNotificationService
                                      .requestPermission();
                                  if (!kIsWeb) {
                                    try {
                                      final docs =
                                          await getApplicationDocumentsDirectory();
                                      final dlDir = Directory(
                                        '${docs.path}/omnime_downloads',
                                      );
                                      if (!await dlDir.exists()) {
                                        await dlDir.create(recursive: true);
                                      }
                                    } catch (_) {}
                                  }
                                  try {
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    await prefs.setBool(
                                      kSatriaPlayPermissionsPromptedKey,
                                      true,
                                    );
                                  } catch (_) {}
                                  if (sheetContext.mounted) {
                                    Navigator.of(sheetContext).pop();
                                  }
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: SatriaPlayColors.primaryBlue,
                            foregroundColor: Colors.white,
                            shape: const StadiumBorder(),
                          ),
                          child: busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Aktifkan Izin',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );

  return granted;
}

class _PermissionItemRow extends StatelessWidget {
  const _PermissionItemRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: OmnimeColors.primaryBlue.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(
            child: Icon(
              icon,
              size: 18,
              color: OmnimeColors.accentBlue,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: OmnimeColors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(
                  color: OmnimeColors.textSecondary,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
