import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/system_notification_service.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_icons.dart';
import '../../core/widgets/omnime_logogram.dart';
import '../../core/widgets/omnime_toast.dart';
import 'models/download_item.dart';
import 'providers/downloads_providers.dart';

/// Interactive lockscreen notification preview backed by live `downloadsProvider`
/// state and native Android 16 `ProgressStyle` / `< A16` custom remote views.
class LiveNotifPreviewScreen extends ConsumerWidget {
  const LiveNotifPreviewScreen({super.key});

  String _formatClock(DateTime now) {
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _formatDate(DateTime now) {
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final d = days[(now.weekday - 1).clamp(0, 6)];
    final m = months[(now.month - 1).clamp(0, 11)];
    return '$d, ${now.day} $m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final allItems = ref.watch(downloadsProvider);
    final activeQueue = allItems
        .where((e) => e.status != DownloadStatus.completed)
        .toList(growable: false);
    final completedList = allItems
        .where((e) => e.status == DownloadStatus.completed)
        .toList(growable: false);

    final activeItem = activeQueue.isNotEmpty ? activeQueue.first : null;
    final completedItem =
        completedList.isNotEmpty ? completedList.first : null;

    final now = DateTime.now();
    final isPaused = activeItem?.status == DownloadStatus.paused;
    final displayPct = activeItem?.progressPercent ?? 68;
    final displayTitle = activeItem != null
        ? (isPaused
            ? 'Unduhan Dijeda ($displayPct%)'
            : 'Mengunduh Episode ($displayPct%)')
        : 'Mengunduh Episode (68%)';
    final displayOverline = activeItem != null
        ? 'EP ${activeItem.episodeNumber} · ${activeItem.qualityLabel.split(' ').first.toUpperCase()}'
        : 'EP 13 · 1080P';
    final displayMeta = activeItem != null
        ? (isPaused
            ? '${activeItem.animeTitle} · Dijeda (${activeItem.downloadedMb.round()}/${activeItem.totalMb.round()} MB)'
            : '${activeItem.animeTitle} · 4.8 MB/s · ~${activeItem.estimatedSecondsRemaining}d lagi')
        : 'Steel Ball Run · 4.8 MB/s · ~9d lagi';

    final bgPoster = activeItem?.posterUrl ?? completedItem?.posterUrl;
    final bgAsset = activeItem?.assetPoster ??
        completedItem?.assetPoster ??
        'assets/images/home/hero_poster.jpg';

    return Scaffold(
      backgroundColor: OmnimeColors.obsidian,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Dimmed artwork lockscreen backdrop
          Opacity(
            opacity: 0.22,
            child: OmnimeArtwork(
              imageUrl: bgPoster,
              assetPath: bgAsset,
              fit: BoxFit.cover,
            ),
          ),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    OmnimeColors.obsidian.withValues(alpha: 0.72),
                    OmnimeColors.obsidian.withValues(alpha: 0.88),
                    OmnimeColors.obsidian.withValues(alpha: 0.96),
                  ],
                ),
              ),
            ),
          ),

          // Main Lockscreen Preview Layout
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                  const SizedBox(height: 12),

                  // Status Chip Pill (matching Android 16 Live Update chip)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: OmnimeColors.primaryBlue,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Text(
                          isPaused ? 'Dijeda' : '↓ $displayPct%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () async {
                          HapticFeedback.lightImpact();
                          final granted =
                              await SystemNotificationService.ensurePermission();
                          if (!granted) {
                            if (context.mounted) {
                              showOmnimeToast(
                                context,
                                message: 'Izin notifikasi belum aktif',
                                subtitle:
                                    'Izinkan notifikasi agar Live Update tampil di status bar.',
                                icon: LucideIcons.bell_off,
                                tone: OmnimeToastTone.warning,
                              );
                            }
                            return;
                          }
                          await SystemNotificationService.showDownloadProgress(
                            downloadId: activeItem?.id ?? 'preview_live_dl',
                            animeTitle:
                                activeItem?.animeTitle ?? 'Steel Ball Run',
                            episodeNumber: activeItem?.episodeNumber ?? 13,
                            qualityLabel:
                                activeItem?.qualityLabel ?? '1080p Full HD',
                            progress: displayPct,
                            downloadedMb:
                                activeItem?.downloadedMb.round() ?? 95,
                            totalMb: activeItem?.totalMb.round() ?? 140,
                            etaSeconds:
                                activeItem?.estimatedSecondsRemaining ?? 9,
                            isPaused: isPaused,
                            posterUrl: activeItem?.posterUrl,
                          );
                          if (context.mounted) {
                            showOmnimeToast(
                              context,
                              message: 'Notifikasi Live Update dikirim',
                              subtitle:
                                  'Tarik panel notifikasi HP kamu untuk melihat hasilnya.',
                              icon: LucideIcons.bell_ring,
                              tone: OmnimeToastTone.success,
                            );
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: OmnimeColors.surfaceCard,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: const Text(
                            'Kirim ke Status Bar',
                            style: TextStyle(
                              color: OmnimeColors.accentBlue,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // Lockscreen Clock & Summary
                  Text(
                    _formatClock(now),
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 48,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.5,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_formatDate(now)} · ${activeQueue.isNotEmpty ? '${activeQueue.length} Live Update aktif' : 'Pratinjau Live Update'}',
                    style: const TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Card 1: Android Live Update Progress Notification
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xEE141824),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF1B2336),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Center(
                                    child: OmnimeLogogram(
                                      size: 13,
                                      strokeProgress: 1.0,
                                      fillProgress: 1.0,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'SatriaPlay',
                                  style: TextStyle(
                                    color: OmnimeColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isPaused ? '· Dijeda' : '· Live Update',
                                  style: TextStyle(
                                    color: isPaused
                                        ? OmnimeColors.textMuted
                                        : OmnimeColors.accentBlue,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                LucideIcons.chevron_up,
                                size: 14,
                                color: OmnimeColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayOverline,
                                    style: const TextStyle(
                                      color: OmnimeColors.textMuted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    displayTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 17.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    displayMeta,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OmnimeColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: OmnimeColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: OmnimeArtwork(
                                imageUrl: activeItem?.posterUrl,
                                assetPath: activeItem?.assetPoster ??
                                    'assets/images/home/hero_poster.jpg',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // ProgressStyle segmented tracker bar
                        _ProgressStyleTracker(
                          progress: displayPct,
                          isPaused: isPaused,
                        ),
                        const SizedBox(height: 16),

                        // Action Buttons Row (Jeda, Batal, Daftar Unduhan ›)
                        Row(
                          children: [
                            GestureDetector(
                              onTap: activeItem == null
                                  ? null
                                  : () {
                                      HapticFeedback.selectionClick();
                                      ref
                                          .read(downloadsProvider.notifier)
                                          .togglePause(activeItem.id);
                                    },
                              child: Container(
                                height: 34,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1F2433),
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: Center(
                                  child: Text(
                                    isPaused ? 'Lanjut' : 'Jeda',
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: activeItem == null
                                  ? null
                                  : () {
                                      HapticFeedback.lightImpact();
                                      ref
                                          .read(downloadsProvider.notifier)
                                          .removeItem(activeItem.id);
                                    },
                              child: Container(
                                height: 34,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1F2433),
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: const Center(
                                  child: Text(
                                    'Batal',
                                    style: TextStyle(
                                      color: OmnimeColors.dangerText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  final router = GoRouter.maybeOf(context);
                                  if (router != null && router.canPop()) {
                                    router.pop();
                                  } else {
                                    Navigator.of(context).maybePop();
                                  }
                                },
                                child: Container(
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: OmnimeColors.primaryBlue
                                        .withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                  child: const Center(
                                    child: Text(
                                      'Daftar Unduhan ›',
                                      style: TextStyle(
                                        color: OmnimeColors.accentBlue,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Card 2: Completed Offline Notification Preview
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xEE141824),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF1B2336),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Center(
                                    child: OmnimeLogogram(
                                      size: 12,
                                      strokeProgress: 1.0,
                                      fillProgress: 1.0,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'SatriaPlay · Baru saja',
                                  style: TextStyle(
                                    color: OmnimeColors.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const Row(
                              children: [
                                SizedBox(
                                  width: 7,
                                  height: 7,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: OmnimeColors.successEmerald,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Selesai Offline',
                                  style: TextStyle(
                                    color: OmnimeColors.successEmerald,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    completedItem != null
                                        ? 'Episode ${completedItem.episodeNumber} Siap Ditonton Offline'
                                        : 'Episode 12 Siap Ditonton Offline',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    completedItem != null
                                        ? '${completedItem.animeTitle} · ${completedItem.qualityLabel} (${formatDownloadSizeMb(completedItem.totalMb)}) · Ketuk untuk putar'
                                        : 'JoJo: Steel Ball Run · 1080p (142 MB) · Ketuk untuk putar',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OmnimeColors.textMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: OmnimeColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: OmnimeArtwork(
                                imageUrl: completedItem?.posterUrl,
                                assetPath: completedItem?.assetPoster ??
                                    'assets/images/home/hero_poster.jpg',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Bottom Pill CTA: ‹ Kembali ke Daftar Unduhan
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
                    child: LiquidGlassSurface(
                      borderRadius: BorderRadius.circular(9999),
                      showShadow: false,
                      blurSigma: 8,
                      tintAlpha: 0.30,
                      borderWidth: 1.15,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                      child: const Text(
                        '‹ Kembali ke Daftar Unduhan',
                        style: TextStyle(
                          color: OmnimeColors.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: (bottomInset > 0 ? 12 : 24) + (topInset > 0 ? 0 : 0)),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Segmented progress bar with moving tracker and Verify / Play end nodes.
class _ProgressStyleTracker extends StatelessWidget {
  const _ProgressStyleTracker({
    required this.progress,
    required this.isPaused,
  });

  final int progress;
  final bool isPaused;

  @override
  Widget build(BuildContext context) {
    final activeColor =
        isPaused ? const Color(0xFF64748B) : OmnimeColors.primaryBlue;

    return SizedBox(
      height: 28,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          const badgeSize = 22.0;
          const trackerSize = 28.0;
          final playLeft = w - badgeSize;
          final verifyLeft = (playLeft - 58.0).clamp(120.0, playLeft - 32.0);
          final maxTrackerLeft =
              (verifyLeft - trackerSize - 10.0).clamp(0.0, verifyLeft);
          final trackerLeft =
              (maxTrackerLeft * (progress.clamp(0, 100) / 100.0))
                  .clamp(0.0, maxTrackerLeft);

          final activeWidth = (trackerLeft - 5.0).clamp(0.0, w);
          final rem1Left = trackerLeft + trackerSize + 5.0;
          final rem1Width = (verifyLeft - rem1Left - 5.0).clamp(0.0, w);
          final rem2Left = verifyLeft + badgeSize + 5.0;
          final rem2Width = (playLeft - rem2Left - 5.0).clamp(0.0, w);

          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              if (activeWidth > 2)
                Positioned(
                  left: 0,
                  top: 11.5,
                  width: activeWidth,
                  height: 5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: activeColor,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                  ),
                ),
              if (rem1Width > 2)
                Positioned(
                  left: rem1Left,
                  top: 11.5,
                  width: rem1Width,
                  height: 5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xFFE4EAF6),
                      borderRadius: BorderRadius.circular(9999),
                    ),
                  ),
                ),
              if (rem2Width > 2)
                Positioned(
                  left: rem2Left,
                  top: 11.5,
                  width: rem2Width,
                  height: 5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xFFE4EAF6),
                      borderRadius: BorderRadius.circular(9999),
                    ),
                  ),
                ),
              Positioned(
                left: trackerLeft,
                top: 0,
                width: trackerSize,
                height: trackerSize,
                child: Container(
                  decoration: BoxDecoration(
                    color: activeColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: OmnimeColors.textPrimary,
                      width: 1.8,
                    ),
                  ),
                  child: Icon(
                    isPaused ? LucideIcons.pause : LucideIcons.arrow_down,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
              ),
              Positioned(
                left: verifyLeft,
                top: 3,
                width: badgeSize,
                height: badgeSize,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4EAF6),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Icon(
                    LucideIcons.check,
                    size: 13,
                    color: Color(0xFF1B1E28),
                  ),
                ),
              ),
              Positioned(
                left: playLeft,
                top: 3,
                width: badgeSize,
                height: badgeSize,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4EAF6),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Center(
                    child: OmnimePlayIcon(
                      size: 9,
                      color: Color(0xFF1B1E28),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
