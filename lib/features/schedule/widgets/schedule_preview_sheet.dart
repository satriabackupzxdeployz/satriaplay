import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/models/anime_detail_models.dart';
import '../../../core/models/anime_models.dart';
import '../../../core/theme/omnime_colors.dart';
import '../../../core/widgets/liquid_glass.dart';
import '../../../core/widgets/omnime_artwork.dart';
import '../../../core/widgets/omnime_icons.dart';
import '../../../core/widgets/omnime_shimmer.dart';
import '../../../core/widgets/omnime_toast.dart';
import '../../detail/providers/anime_detail_provider.dart';
import '../../profile/providers/profile_providers.dart';
import '../../settings/providers/settings_providers.dart';

/// Opens the schedule preview bottom sheet with 16:9 banner art, airing slot
/// details, SWR synopsis from `/anime/detail`, and Detail/Simpan actions.
Future<void> showSchedulePreviewSheet(
  BuildContext context, {
  required ScheduleItem item,
  required ScheduleDaySpec daySpec,
  required VoidCallback onOpenDetail,
  required VoidCallback onWatch,
}) {
  HapticFeedback.lightImpact();
  return showOmnimeGlassSheet<void>(
    context: context,
    maxWidth: 460,
    builder: (sheetContext) {
      return _SchedulePreviewSheet(
        item: item,
        daySpec: daySpec,
        onOpenDetail: () {
          Navigator.of(sheetContext).pop();
          onOpenDetail();
        },
        onWatch: () {
          Navigator.of(sheetContext).pop();
          onWatch();
        },
      );
    },
  );
}

class _SchedulePreviewSheet extends ConsumerWidget {
  const _SchedulePreviewSheet({
    required this.item,
    required this.daySpec,
    required this.onOpenDetail,
    required this.onWatch,
  });

  final ScheduleItem item;
  final ScheduleDaySpec daySpec;
  final VoidCallback onOpenDetail;
  final VoidCallback onWatch;

  String _buildRealScheduleSubline(AnimeDetail? fullDetail) {
    final parts = <String>[];
    final studio = fullDetail?.studio?.trim();
    final duration = fullDetail?.compactDuration?.trim();
    final uploadedAgo =
        (item.uploadedAgo?.trim().isNotEmpty == true)
            ? item.uploadedAgo!.trim()
            : fullDetail?.uploadedAgo?.trim();

    if (studio != null && studio.isNotEmpty) parts.add(studio);
    if (duration != null && duration.isNotEmpty) parts.add(duration);
    if (parts.isEmpty && uploadedAgo != null && uploadedAgo.isNotEmpty) {
      parts.add('Update $uploadedAgo');
    }
    parts.add('Sub Indo');
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seedItem = item.toAnimeItem();
    final detailAsync = ref.watch(
      animeDetailProvider(
        AnimeDetailArgs(animeId: item.id, seedItem: seedItem),
      ),
    );
    final AnimeDetail? fullDetail = detailAsync.valueOrNull;
    final isSaved = ref.watch(isAnimeSavedProvider(item.id));
    final user = ref.watch(authStateProvider).value ??
        ref.read(authServiceProvider).currentUser;

    final rating = fullDetail?.displayRating ?? seedItem.displayRating;
    final typeLineParts = <String>[
      fullDetail?.type ?? item.type,
      fullDetail?.status ?? 'Ongoing',
      if (fullDetail?.season != null && fullDetail!.season!.trim().isNotEmpty)
        fullDetail.season!.trim(),
    ];
    final viewsCount = (fullDetail?.views ?? 0) > 0
        ? fullDetail!.views
        : item.views;
    final favsCount = (fullDetail?.favorites ?? 0) > 0
        ? fullDetail!.favorites
        : item.favorites;
    final statsParts = <String>[
      if (viewsCount > 0) '${formatCompactCount(viewsCount)} ditonton',
      if (favsCount > 0) '${formatCompactCount(favsCount)} fav',
    ];
    final genres = (fullDetail != null && fullDetail.genres.isNotEmpty)
        ? fullDetail.genres
        : item.genres;

    final epNum = item.episode ?? fullDetail?.latestEpisodeNumber;
    final timezone = ref.watch(
      appSettingsProvider.select((s) => s.timezone),
    );
    final epLabel = (epNum != null && epNum > 0) ? 'Episode $epNum' : item.type;
    final scheduleMainLine = item.airMinutesOfDay != null
        ? '${item.formatTimeWithTimezone(timezone.shortCode, timezone.hourOffsetFromWib)} · $epLabel'
        : '${item.cleanTime} · $epLabel';
    final scheduleSubLine = _buildRealScheduleSubline(fullDetail);
    final rightBadgeText =
        item.airMinutesOfDay != null ? timezone.shortCode : daySpec.label;

    final watchLabel = (epNum != null && epNum > 0)
        ? 'Tonton Ep $epNum'
        : 'Tonton Sekarang';

    final bannerUrl =
        fullDetail?.bannerUrl ?? fullDetail?.posterUrl ?? item.posterUrl;
    final posterUrl = fullDetail?.posterUrl ?? item.posterUrl;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            // 1. Seamless Hero Banner dissolving directly into the Liquid Glass sheet
            SizedBox(
              height: 214,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ShaderMask(
                    shaderCallback: (bounds) {
                      return const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.46, 0.80, 1.0],
                        colors: [
                          Colors.white,
                          Color(0xCCFFFFFF),
                          Color(0x38FFFFFF),
                          Colors.transparent,
                        ],
                      ).createShader(bounds);
                    },
                    blendMode: BlendMode.dstIn,
                    child: OmnimeArtwork(
                      imageUrl: bannerUrl,
                      assetPath: fullDetail?.assetBanner ?? item.assetPoster,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                    ),
                  ),
                  // Soft top vignette for grabber legibility over bright skies
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 58,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.52),
                              Colors.black.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Gentle mid-lower contrast veil for title text (zero hard bottom edge)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.22, 0.68, 1.0],
                            colors: [
                              Colors.transparent,
                              const Color(0xFF0A0E18).withValues(alpha: 0.46),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Floating Grabber
                  Positioned(
                    top: 10,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(9999),
                        ),
                      ),
                    ),
                  ),
                  // Identity Overlap Row
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 6,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          width: 84,
                          height: 120,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: OmnimeColors.surfaceElevated,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.52),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          foregroundDecoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.22),
                              width: 1.1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: OmnimeArtwork(
                            imageUrl: posterUrl,
                            assetPath: item.assetPoster,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: OmnimeColors.primaryBlue,
                                        borderRadius: BorderRadius.circular(9999),
                                      ),
                                      child: Text(
                                        item.episodeBadge,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          height: 1.15,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        typeLineParts.join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.82,
                                          ),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  fullDetail?.title ?? item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OmnimeColors.textPrimary,
                                    fontSize: 17.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.25,
                                    height: 1.2,
                                    shadows: [
                                      Shadow(
                                        color: Color(0x88000000),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    Text(
                                      '★ $rating',
                                      style: const TextStyle(
                                        color: OmnimeColors.warningAmber,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (statsParts.isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          '· ${statsParts.join(' · ')}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.78,
                                            ),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (genres.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: genres.take(3).map((g) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.10,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            9999,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.14,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          g,
                                          style: const TextStyle(
                                            color: Color(0xFFE2E8F5),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w500,
                                            height: 1.15,
                                          ),
                                        ),
                                      );
                                    }).toList(growable: false),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Body Content Stack
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Frosted Glass Schedule Info Card harmonizing with Liquid Glass sheet
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.065),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.11),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: OmnimeColors.primaryBlue.withValues(
                              alpha: 0.18,
                            ),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: OmnimeColors.accentBlue.withValues(
                                alpha: 0.28,
                              ),
                            ),
                          ),
                          child: const Icon(
                            LucideIcons.clock_3,
                            size: 16,
                            color: OmnimeColors.accentBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'JADWAL TAYANG · ${daySpec.label.toUpperCase()}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OmnimeColors.accentBlue,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.35,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                scheduleMainLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OmnimeColors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                scheduleSubLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFA7B1C6),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5.5,
                          ),
                          decoration: BoxDecoration(
                            color: OmnimeColors.primaryBlue,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(
                            rightBadgeText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 15),

                  // 3. Synopsis Preview Block
                  Text(
                    'Sinopsis Singkat',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.58),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (fullDetail == null && detailAsync.isLoading)
                    OmnimeShimmerScope(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OmnimeShimmerSurface(
                            borderRadius: BorderRadius.circular(5),
                            child: Container(
                              width: double.infinity,
                              height: 13,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          OmnimeShimmerSurface(
                            borderRadius: BorderRadius.circular(5),
                            child: Container(
                              width: 240,
                              height: 13,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.07),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Text(
                      fullDetail?.cleanSynopsis ?? seedItem.synopsisPreview,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFCDD6E6),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w400,
                        height: 1.48,
                      ),
                    ),

                  const SizedBox(height: 18),

                  // 4. Action Row: Primary Watch + iOS 26 Liquid Glass Detail & Save
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: FilledButton.icon(
                            onPressed: onWatch,
                            style: FilledButton.styleFrom(
                              backgroundColor: OmnimeColors.primaryBlue,
                              foregroundColor: Colors.white,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                            ),
                            icon: const OmnimePlayIcon(size: 12.5),
                            label: Text(
                              watchLabel,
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
                      const SizedBox(width: 10),
                      // iOS 26 Liquid Glass Detail Button (matching Hero Detail CTA 551)
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          onOpenDetail();
                        },
                        child: SizedBox(
                          height: 46,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            showShadow: false,
                            blurSigma: 8,
                            tintAlpha: 0.30,
                            borderWidth: 1.25,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: const Center(
                              child: Text(
                                'Detail',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // iOS 26 Liquid Glass Save Orb (46x46)
                      GestureDetector(
                        onTap: () async {
                          HapticFeedback.selectionClick();
                          if (user == null) {
                            showOmnimeToast(
                              context,
                              message: 'Masuk dengan Google dulu',
                              subtitle: 'Supaya daftar tersimpan sinkron ke akunmu.',
                              icon: LucideIcons.bookmark,
                              tone: OmnimeToastTone.warning,
                            );
                            return;
                          }
                          try {
                            final saved = await ref
                                .read(userProfileRepositoryProvider)
                                .toggleSavedAnime(
                                  user.uid,
                                  fullDetail?.toAnimeItem() ?? seedItem,
                                );
                            if (context.mounted) {
                              showOmnimeToast(
                                context,
                                message: saved
                                    ? 'Disimpan ke Daftar Tersimpan'
                                    : 'Dihapus dari Daftar Tersimpan',
                                subtitle: item.title,
                                icon: saved
                                    ? LucideIcons.bookmark_check
                                    : LucideIcons.bookmark,
                                tone: saved
                                    ? OmnimeToastTone.success
                                    : OmnimeToastTone.info,
                              );
                            }
                          } catch (_) {
                            if (context.mounted) {
                              showOmnimeToast(
                                context,
                                message: 'Gagal menyimpan anime',
                                subtitle:
                                    'Pastikan Cloud Firestore & rules sudah aktif di Firebase.',
                                icon: LucideIcons.circle_alert,
                                tone: OmnimeToastTone.error,
                              );
                            }
                          }
                        },
                        child: SizedBox(
                          width: 46,
                          height: 46,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            showShadow: false,
                            blurSigma: 8,
                            tintAlpha: isSaved ? 0.36 : 0.30,
                            tintColor: const Color(0x4D12141F),
                            borderWidth: 1.25,
                            child: Center(
                              child: Icon(
                                isSaved
                                    ? LucideIcons.bookmark_check
                                    : LucideIcons.bookmark,
                                size: 17,
                                color: Colors.white,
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
          ],
        ),
      );
  }
}
