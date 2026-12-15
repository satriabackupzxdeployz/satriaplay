import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_service.dart';
import '../../core/data/home_cache_store.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_toast.dart';
import '../downloads/downloads_screen.dart';
import '../downloads/providers/downloads_providers.dart';
import '../notifications/providers/notifications_providers.dart';
import '../profile/providers/profile_providers.dart';
import '../search/providers/search_providers.dart';
import 'providers/settings_providers.dart';

enum _ClearDataScope {
  watchHistory,
  savedBookmarks,
  imageAndDataCache,
  allLocalData,
}

/// App settings screen with quality & timezone pickers, destructive data
/// confirmation sheets, Firestore/cache cleanup, and legal info.
class AppSettingsScreen extends ConsumerStatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  ConsumerState<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends ConsumerState<AppSettingsScreen> {
  void _openQualityPicker(DefaultVideoQuality current) {
    HapticFeedback.lightImpact();
    showOmnimeGlassSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmnimeGlassSheetGrabber(),
              const SizedBox(height: 12),
              OmnimeGlassSheetHeader(
                title: 'Kualitas Video Default',
                subtitle: 'Resolusi bawaan saat memutar episode baru',
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: 14),
                for (final option in DefaultVideoQuality.values) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref
                          .read(appSettingsProvider.notifier)
                          .setDefaultQuality(option);
                      Navigator.of(sheetContext).pop();
                      showOmnimeToast(
                        context,
                        message: 'Kualitas default: ${option.label}',
                        icon: LucideIcons.check,
                        tone: OmnimeToastTone.success,
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: option == current
                            ? OmnimeColors.primaryBlue.withValues(alpha: 0.16)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: option == current
                            ? Border.all(
                                color: OmnimeColors.primaryBlue
                                    .withValues(alpha: 0.45),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  option.label,
                                  style: TextStyle(
                                    color: option == current
                                        ? OmnimeColors.accentBlue
                                        : OmnimeColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: option == current
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  option.description,
                                  style: const TextStyle(
                                    color: OmnimeColors.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (option == current)
                            const Icon(
                              LucideIcons.check,
                              size: 16,
                              color: OmnimeColors.accentBlue,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
              ],
            ),
          );
      },
    );
  }

  void _openTimezonePicker(ScheduleTimezoneOption current) {
    HapticFeedback.lightImpact();
    showOmnimeGlassSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmnimeGlassSheetGrabber(),
              const SizedBox(height: 12),
              OmnimeGlassSheetHeader(
                title: 'Zona Waktu Jadwal',
                subtitle: 'Konversi otomatis jam tayang anime sesuai wilayahmu',
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: 14),
                for (final option in ScheduleTimezoneOption.values) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref
                          .read(appSettingsProvider.notifier)
                          .setTimezone(option);
                      Navigator.of(sheetContext).pop();
                      showOmnimeToast(
                        context,
                        message: 'Zona waktu: ${option.label}',
                        icon: LucideIcons.clock,
                        tone: OmnimeToastTone.success,
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: option == current
                            ? OmnimeColors.primaryBlue.withValues(alpha: 0.16)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: option == current
                            ? Border.all(
                                color: OmnimeColors.primaryBlue
                                    .withValues(alpha: 0.45),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  option.label,
                                  style: TextStyle(
                                    color: option == current
                                        ? OmnimeColors.accentBlue
                                        : OmnimeColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: option == current
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  option.description,
                                  style: const TextStyle(
                                    color: OmnimeColors.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (option == current)
                            const Icon(
                              LucideIcons.check,
                              size: 16,
                              color: OmnimeColors.accentBlue,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
              ],
            ),
          );
      },
    );
  }

  /// Opens the confirmation bottom sheet before clearing the selected data scope.
  void _openConfirmClearSheet(_ClearDataScope scope) {
    HapticFeedback.mediumImpact();

    final String title;
    final String subtitle;
    final String leadCopy;
    final List<String> bullets;
    final String confirmLabel;

    switch (scope) {
      case _ClearDataScope.watchHistory:
        title = 'Hapus Riwayat Tontonan?';
        subtitle = 'Progres & daftar episode selesai akan dibersihkan';
        leadCopy = 'Tindakan ini menghapus data berikut:';
        bullets = const <String>[
          '• Progres lanjutkan menonton yang sedang berjalan',
          '• Daftar riwayat episode yang sudah selesai ditonton',
        ];
        confirmLabel = 'Ya, Hapus Riwayat';
        break;
      case _ClearDataScope.savedBookmarks:
        title = 'Hapus Daftar Tersimpan?';
        subtitle = 'Seluruh anime & movie yang ditandai akan dihapus';
        leadCopy = 'Tindakan ini menghapus data berikut:';
        bullets = const <String>[
          '• Semua judul anime & movie di Daftar Tersimpan',
          '• Pengingat rilis untuk judul yang sebelumnya ditandai',
        ];
        confirmLabel = 'Ya, Hapus Koleksi';
        break;
      case _ClearDataScope.imageAndDataCache:
        title = 'Bersihkan Cache Aplikasi?';
        subtitle = 'Data sementara & poster tersimpan di perangkat';
        leadCopy = 'Tindakan ini membersihkan data sementara:';
        bullets = const <String>[
          '• Cache daftar katalog & jadwal tayang sementara',
          '• Cache poster gambar di memori perangkat',
          '• Riwayat pencarian lokal',
        ];
        confirmLabel = 'Ya, Bersihkan';
        break;
      case _ClearDataScope.allLocalData:
        title = 'Hapus Data Lokal?';
        subtitle = 'Data Profil Saya tersimpan di perangkat ini';
        leadCopy = 'Tindakan ini menghapus data dari penyimpanan perangkat:';
        bullets = const <String>[
          '• Riwayat tontonan & progres episode',
          '• Daftar tersimpan (koleksi)',
          '• Preferensi & cache sementara',
        ];
        confirmLabel = 'Ya, Hapus Data';
        break;
    }

    showOmnimeGlassSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmnimeGlassSheetGrabber(),
              const SizedBox(height: 12),
              OmnimeGlassSheetHeader(
                title: title,
                subtitle: subtitle,
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.09),
                  ),
                ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        leadCopy,
                        style: const TextStyle(
                          color: Color(0xFFC5CDDC),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final bullet in bullets)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            bullet,
                            style: const TextStyle(
                              color: Color(0xFFB3BCCF),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w400,
                              height: 1.4,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: const Color(0xFF191E2B),
                            foregroundColor: OmnimeColors.textPrimary,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'Batal',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: FilledButton(
                          onPressed: () async {
                            Navigator.of(sheetContext).pop();
                            await _executeClear(scope);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFE5384E),
                            foregroundColor: Colors.white,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            confirmLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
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
  }

  Future<void> _executeClear(_ClearDataScope scope) async {
    final user = ref.read(authStateProvider).value ??
        ref.read(authServiceProvider).currentUser;
    final repo = ref.read(userProfileRepositoryProvider);

    try {
      switch (scope) {
        case _ClearDataScope.watchHistory:
          if (user != null) {
            await repo.clearWatchHistory(user.uid);
          }
          if (mounted) {
            showOmnimeToast(
              context,
              message: 'Riwayat tontonan dibersihkan',
              icon: LucideIcons.check,
              tone: OmnimeToastTone.success,
            );
          }
          break;
        case _ClearDataScope.savedBookmarks:
          if (user != null) {
            await repo.clearSavedAnime(user.uid);
          }
          if (mounted) {
            showOmnimeToast(
              context,
              message: 'Daftar tersimpan dibersihkan',
              icon: LucideIcons.check,
              tone: OmnimeToastTone.success,
            );
          }
          break;
        case _ClearDataScope.imageAndDataCache:
          await HomeCacheStore.clearAll();
          await ref.read(recentSearchesProvider.notifier).clearAll();
          PaintingBinding.instance.imageCache.clear();
          PaintingBinding.instance.imageCache.clearLiveImages();
          if (mounted) {
            showOmnimeToast(
              context,
              message: 'Cache gambar & data dibersihkan',
              icon: LucideIcons.check,
              tone: OmnimeToastTone.success,
            );
          }
          break;
        case _ClearDataScope.allLocalData:
          if (user != null) {
            await Future.wait<void>([
              repo.clearWatchHistory(user.uid),
              repo.clearSavedAnime(user.uid),
            ]);
          }
          await HomeCacheStore.clearAll();
          await ref.read(downloadsProvider.notifier).clearAll();
          await ref.read(recentSearchesProvider.notifier).clearAll();
          await ref.read(appSettingsProvider.notifier).resetAllPreferences();
          await ref
              .read(releaseReminderEnabledProvider.notifier)
              .setEnabled(true);
          PaintingBinding.instance.imageCache.clear();
          PaintingBinding.instance.imageCache.clearLiveImages();
          if (mounted) {
            showOmnimeToast(
              context,
              message: 'Semua data lokal berhasil dihapus',
              icon: LucideIcons.check,
              tone: OmnimeToastTone.success,
            );
          }
          break;
      }
    } catch (_) {
      if (mounted) {
        showOmnimeToast(
          context,
          message: 'Gagal membersihkan data',
          subtitle: 'Periksa koneksi internet lalu coba lagi.',
          icon: LucideIcons.circle_alert,
          tone: OmnimeToastTone.error,
        );
      }
    }
  }

  void _openLegalSheet() {
    HapticFeedback.lightImpact();
    showOmnimeGlassSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmnimeGlassSheetGrabber(),
              const SizedBox(height: 12),
              OmnimeGlassSheetHeader(
                title: 'Ketentuan & Privasi',
                subtitle: 'Kebijakan akun, sinkronisasi & penyimpanan lokal',
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.09),
                  ),
                ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1. Akun & Sinkronisasi Cloud',
                        style: TextStyle(
                          color: OmnimeColors.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'SatriaPlay menggunakan autentikasi Akun Google untuk menyinkronkan Daftar Tersimpan, progres tontonan, dan riwayat episode kamu secara aman.',
                        style: TextStyle(
                          color: OmnimeColors.textMuted,
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        '2. Cache & Preferensi Perangkat',
                        style: TextStyle(
                          color: OmnimeColors.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Setelan kualitas video, pengingat rilis, dan cache katalog disimpan lokal di perangkat dan bisa dibersihkan kapan saja melalui menu Pengaturan.',
                        style: TextStyle(
                          color: OmnimeColors.textMuted,
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final settings = ref.watch(appSettingsProvider);
    final releaseReminderEnabled = ref.watch(releaseReminderEnabledProvider);
    final downloadStorageLabel = ref.watch(totalDownloadStorageLabelProvider);

    return Scaffold(
      backgroundColor: OmnimeColors.obsidian,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              // Clearance below the pinned top navigation bar
              SliverToBoxAdapter(
                child: SizedBox(height: topInset + 64),
              ),

              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Section 1: PEMUTARAN & UNDUHAN
                    const _SettingsSectionLabel('PEMUTARAN & UNDUHAN'),
                    const SizedBox(height: 8),
                    _SettingsGroupCard(
                      children: [
                        _SettingsActionRow(
                          title: 'Kualitas Video Default',
                          subtitle: 'Resolusi bawaan saat memutar video',
                          trailingLabel: '${settings.defaultQuality.label} ›',
                          trailingColor: const Color(0xFFB8C0D0),
                          onTap: () =>
                              _openQualityPicker(settings.defaultQuality),
                        ),
                        const _SettingsDivider(),
                        _SettingsToggleRow(
                          title: 'Putar Episode Berikutnya',
                          subtitle: 'Lanjut otomatis saat episode selesai',
                          value: settings.autoNextEpisode,
                          onChanged: (val) {
                            HapticFeedback.selectionClick();
                            ref
                                .read(appSettingsProvider.notifier)
                                .setAutoNextEpisode(val);
                          },
                        ),
                        const _SettingsDivider(),
                        _SettingsToggleRow(
                          title: 'Unduh Hanya di Wi-Fi',
                          subtitle: 'Hemat kuota seluler saat mengunduh',
                          value: settings.wifiOnlyDownload,
                          onChanged: (val) {
                            HapticFeedback.selectionClick();
                            ref
                                .read(appSettingsProvider.notifier)
                                .setWifiOnlyDownload(val);
                          },
                        ),
                        const _SettingsDivider(),
                        _SettingsActionRow(
                          title: 'Daftar Unduhan & Storage',
                          subtitle: 'Kelola antrean aktif & episode offline',
                          trailingLabel: '$downloadStorageLabel ›',
                          trailingColor: OmnimeColors.accentBlue,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            final router = GoRouter.maybeOf(context);
                            if (router != null) {
                              router.push('/downloads');
                            } else {
                              Navigator.of(context).push<void>(
                                MaterialPageRoute<void>(
                                  builder: (_) => const DownloadsScreen(),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Section 2: NOTIFIKASI & JADWAL
                    const _SettingsSectionLabel('NOTIFIKASI & JADWAL'),
                    const SizedBox(height: 8),
                    _SettingsGroupCard(
                      children: [
                        _SettingsToggleRow(
                          title: 'Pengingat Episode Baru',
                          subtitle: 'Info rilis untuk anime tersimpan',
                          value: releaseReminderEnabled,
                          onChanged: (val) {
                            HapticFeedback.selectionClick();
                            ref
                                .read(releaseReminderEnabledProvider.notifier)
                                .setEnabled(val);
                          },
                        ),
                        const _SettingsDivider(),
                        _SettingsActionRow(
                          title: 'Zona Waktu Jadwal',
                          subtitle: 'Sesuaikan jam tayang harian',
                          trailingLabel: '${settings.timezone.label} ›',
                          trailingColor: const Color(0xFFB8C0D0),
                          onTap: () => _openTimezonePicker(settings.timezone),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Section 3: CACHE & PENYIMPANAN PERANGKAT
                    const _SettingsSectionLabel(
                      'CACHE & PENYIMPANAN PERANGKAT',
                    ),
                    const SizedBox(height: 8),
                    _SettingsGroupCard(
                      children: [
                        _SettingsActionRow(
                          title: 'Riwayat Tontonan',
                          subtitle: 'Progres & daftar episode ditonton',
                          trailingLabel: 'Hapus',
                          trailingColor: OmnimeColors.accentBlue,
                          onTap: () => _openConfirmClearSheet(
                            _ClearDataScope.watchHistory,
                          ),
                        ),
                        const _SettingsDivider(),
                        _SettingsActionRow(
                          title: 'Daftar Tersimpan',
                          subtitle: 'Anime & movie tersimpan di lokal',
                          trailingLabel: 'Hapus',
                          trailingColor: OmnimeColors.accentBlue,
                          onTap: () => _openConfirmClearSheet(
                            _ClearDataScope.savedBookmarks,
                          ),
                        ),
                        const _SettingsDivider(),
                        _SettingsActionRow(
                          title: 'Cache Gambar & Data',
                          subtitle: 'Data poster & daftar sementara',
                          trailingLabel: 'Bersihkan ›',
                          trailingColor: const Color(0xFFB8C0D0),
                          onTap: () => _openConfirmClearSheet(
                            _ClearDataScope.imageAndDataCache,
                          ),
                        ),
                        const _SettingsDivider(),
                        _SettingsActionRow(
                          title: 'Hapus Semua Data Lokal',
                          subtitle: 'Hapus riwayat, tersimpan & setelan perangkat',
                          trailingLabel: 'Hapus Semua ›',
                          trailingColor: OmnimeColors.dangerText,
                          onTap: () => _openConfirmClearSheet(
                            _ClearDataScope.allLocalData,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Section 4: TENTANG OMNIME
                    const _SettingsSectionLabel('TENTANG OMNIME'),
                    const SizedBox(height: 8),
                    _SettingsGroupCard(
                      children: [
                        const _SettingsInfoRow(
                          title: 'Versi Aplikasi',
                          value: '1.0.0',
                        ),
                        const _SettingsDivider(),
                        const _SettingsInfoRow(
                          title: 'Sumber Katalog',
                          value: 'OmnifyAnime v1.3.0',
                        ),
                        const _SettingsDivider(),
                        const _SettingsInfoRow(
                          title: 'Bahasa Antarmuka',
                          value: 'Indonesia',
                        ),
                        const _SettingsDivider(),
                        _SettingsInfoRow(
                          title: 'Syarat & Privasi',
                          value: 'Baca ›',
                          valueColor: OmnimeColors.accentBlue,
                          onTap: _openLegalSheet,
                        ),
                      ],
                    ),

                    SizedBox(height: bottomInset + 36),
                  ]),
                ),
              ),
            ],
          ),

          // Top Header Scroll Fade
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topInset + 62,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.76, 1.0],
                    colors: [
                      OmnimeColors.obsidian.withValues(alpha: 0.98),
                      OmnimeColors.obsidian.withValues(alpha: 0.92),
                      OmnimeColors.obsidian.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Pinned top navigation bar
          Positioned(
            top: topInset + 6,
            left: 0,
            right: 0,
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      final router = GoRouter.maybeOf(context);
                      if (router != null && router.canPop()) {
                        router.pop();
                      } else {
                        Navigator.of(context).maybePop();
                      }
                    },
                    child: SizedBox(
                      width: 38,
                      height: 38,
                      child: LiquidGlassSurface(
                        borderRadius: BorderRadius.circular(9999),
                        showShadow: false,
                        blurSigma: 8,
                        tintAlpha: 0.28,
                        borderWidth: 1.1,
                        child: const Center(
                          child: Icon(
                            LucideIcons.chevron_left,
                            size: 19,
                            color: OmnimeColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Pengaturan',
                    style: TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      height: 28 / 22,
                    ),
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

class _SettingsSectionLabel extends StatelessWidget {
  const _SettingsSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: OmnimeColors.textMuted,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        height: 16 / 12,
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: OmnimeColors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

class _SettingsDivider extends StatelessWidget {
  const _SettingsDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 1,
        color: Colors.white.withValues(alpha: 0.06),
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    required this.title,
    required this.subtitle,
    required this.trailingLabel,
    required this.trailingColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String trailingLabel;
  final Color trailingColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 62,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                trailingLabel,
                style: TextStyle(
                  color: trailingColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsToggleRow extends StatelessWidget {
  const _SettingsToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _Ios26Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsInfoRow extends StatelessWidget {
  const _SettingsInfoRow({
    required this.title,
    required this.value,
    this.valueColor = OmnimeColors.textMuted,
    this.onTap,
  });

  final String title;
  final String value;
  final Color valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: OmnimeColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

/// Pill toggle switch used across settings rows.
class _Ios26Switch extends StatelessWidget {
  const _Ios26Switch({
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
        width: 48,
        height: 28,
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: value ? OmnimeColors.primaryBlue : const Color(0xFF252A3A),
          borderRadius: BorderRadius.circular(9999),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 220),
          curve: const Cubic(0.22, 1.0, 0.36, 1.0),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 23,
            height: 23,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x38000000),
                  blurRadius: 4,
                  offset: Offset(0, 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
