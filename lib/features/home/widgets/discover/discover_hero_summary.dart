import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/models/anime_models.dart';
import '../../../../core/models/user_profile_models.dart';
import '../../../settings/providers/settings_providers.dart';
import '../../../../core/theme/omnime_colors.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/omnime_artwork.dart';
import '../../../../core/widgets/omnime_icons.dart';
import '../../../../core/widgets/omnime_logogram.dart';

class DiscoverSectionHeader extends StatelessWidget {
  const DiscoverSectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: OmnimeColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.35,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OmnimeColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: onAction,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Text(
                actionLabel,
                style: const TextStyle(
                  color: OmnimeColors.accentBlue,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DiscoverHeroCarousel extends StatelessWidget {
  const DiscoverHeroCarousel({
    super.key,
    required this.items,
    required this.controller,
    required this.currentIndex,
    required this.onDragStateChanged,
    required this.onPageChanged,
    required this.onWatch,
    required this.onDetail,
  });

  final List<AnimeItem> items;
  final PageController controller;
  final int currentIndex;
  final ValueChanged<bool> onDragStateChanged;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<AnimeItem> onWatch;
  final ValueChanged<AnimeItem> onDetail;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final activeItem = items.isNotEmpty ? items[currentIndex] : null;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (items.isNotEmpty)
          Listener(
            onPointerDown: (_) => onDragStateChanged(true),
            onPointerUp: (_) => onDragStateChanged(false),
            onPointerCancel: (_) => onDragStateChanged(false),
            child: PageView.builder(
              controller: controller,
              itemCount: items.length,
              onPageChanged: onPageChanged,
              itemBuilder: (context, index) {
                final item = items[index];
                return OmnimeArtwork(
                  imageUrl: item.posterUrl ?? item.bannerUrl,
                  assetPath: item.assetBanner ?? item.assetPoster,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                );
              },
            ),
          )
        else
          Container(color: OmnimeColors.surfaceCard),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: topPadding + 116,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.48, 1.0],
                  colors: [
                    OmnimeColors.obsidian.withValues(alpha: 0.70),
                    OmnimeColors.obsidian.withValues(alpha: 0.28),
                    OmnimeColors.obsidian.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 320,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.40, 0.76, 1.0],
                  colors: [
                    OmnimeColors.obsidian.withValues(alpha: 0.0),
                    OmnimeColors.obsidian.withValues(alpha: 0.78),
                    OmnimeColors.obsidian.withValues(alpha: 0.96),
                    OmnimeColors.obsidian,
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: topPadding + 10,
          left: 20,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OmnimeLogogram(size: 27),
              SizedBox(width: 9),
              Text(
                'SatriaPlay',
                style: TextStyle(
                  color: OmnimeColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
        if (activeItem != null)
          Positioned(
            left: 20,
            right: 20,
            bottom: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.primaryBlue,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        activeItem.heroBadgeLabel ??
                            'Populer #${currentIndex + 1} · ${activeItem.type}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.surfaceCard,
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Text(
                        '★ ${activeItem.displayRating}',
                        style: const TextStyle(
                          color: OmnimeColors.warningAmber,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        activeItem.episodeCountLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFB8C8E3),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  activeItem.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFF6F9FF),
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    height: 1.18,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  activeItem.genreLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFB8C8E3),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 22,
                      child: SizedBox(
                        height: 46,
                        child: FilledButton.icon(
                          onPressed: () => onWatch(activeItem),
                          style: FilledButton.styleFrom(
                            backgroundColor: OmnimeColors.primaryBlue,
                            foregroundColor: Colors.white,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            textStyle: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          icon: const OmnimePlayIcon(size: 14),
                          label: Text(
                            activeItem.primaryCtaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 10,
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          onDetail(activeItem);
                        },
                        child: SizedBox(
                          height: 46,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            showShadow: false,
                            blurSigma: 10,
                            tintColor: const Color(0x4D12141F),
                            borderWidth: 1.2,
                            child: const Center(
                              child: Text(
                                'Detail',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List<Widget>.generate(items.length, (i) {
                    final active = i == currentIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 24 : 7,
                      height: 5,
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFF4D8BFF)
                            : Colors.white.withValues(alpha: 0.30),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class DiscoverQuickSummarySection extends StatelessWidget {
  const DiscoverQuickSummarySection({
    super.key,
    required this.activeContinue,
    required this.fallbackItem,
    required this.todaySchedule,
    required this.timezone,
    required this.onTapContinue,
    required this.onTapSchedule,
  });

  final WatchProgressEntry? activeContinue;
  final AnimeItem? fallbackItem;
  final ScheduleDayGroup todaySchedule;
  final ScheduleTimezoneOption timezone;
  final VoidCallback onTapContinue;
  final VoidCallback onTapSchedule;

  @override
  Widget build(BuildContext context) {
    final firstSched = todaySchedule.items.isNotEmpty
        ? todaySchedule.items.first
        : null;
    final dayUpper = todaySchedule.dayLabel.toUpperCase();
    final schedOverline = '$dayUpper · ${todaySchedule.items.length} TAYANG';
    final schedSubtext = firstSched != null
        ? '${firstSched.title} · ${firstSched.formatTimeWithTimezone(timezone.shortCode, timezone.hourOffsetFromWib)} ›'
        : 'Lihat jadwal lengkap hari ini ›';

    final entry = activeContinue;
    final String leftOverline;
    final String leftTitle;
    final String? leftPosterUrl;
    final String? leftAssetPoster;
    final Widget leftFooter;

    if (entry != null) {
      leftPosterUrl = entry.posterUrl ?? entry.bannerUrl;
      leftAssetPoster = null;
      leftOverline = 'LANJUT · ${entry.episodeLabel}';
      leftTitle = entry.title;
      final progress = entry.positionSeconds > 0
          ? entry.progressFactor.clamp(0.04, 1.0)
          : 0.0;
      final remainingSec =
          (entry.durationSeconds - entry.positionSeconds).clamp(
        0,
        entry.durationSeconds,
      );
      final remainingMin = (remainingSec / 60).ceil();
      final String timeText;
      if (entry.durationSeconds <= 0) {
        timeText = 'Lanjut';
      } else if (remainingMin > 0) {
        timeText = 'Sisa $remainingMin mnt';
      } else {
        timeText = 'Selesai';
      }
      leftFooter = Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9999),
              child: SizedBox(
                height: 4,
                child: Stack(
                  children: [
                    Container(color: const Color(0xFF22283C)),
                    FractionallySizedBox(
                      widthFactor: progress,
                      child: Container(color: OmnimeColors.primaryBlue),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            timeText,
            style: const TextStyle(
              color: OmnimeColors.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
    } else {
      leftPosterUrl = fallbackItem?.posterUrl;
      leftAssetPoster = fallbackItem?.assetPoster;
      leftOverline = fallbackItem != null ? 'MULAI · EP 1' : 'MULAI TONTON';
      leftTitle = fallbackItem?.title ?? 'Lanjut Nonton';
      leftFooter = Row(
        children: [
          const OmnimePlayIcon(size: 8.5, color: OmnimeColors.accentBlue),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              fallbackItem != null
                  ? '${fallbackItem!.type} · Sub Indo ›'
                  : 'Belum ada tontonan berjalan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: OmnimeColors.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _QuickSummaryCard(
              posterUrl: leftPosterUrl,
              assetPoster: leftAssetPoster,
              overline: leftOverline,
              title: leftTitle,
              onTap: onTapContinue,
              footer: leftFooter,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _QuickSummaryCard(
              posterUrl: firstSched?.posterUrl,
              assetPoster: firstSched?.assetPoster ?? fallbackItem?.assetPoster,
              overline: schedOverline,
              title: 'Jadwal Hari Ini',
              onTap: onTapSchedule,
              footer: Text(
                schedSubtext,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: OmnimeColors.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickSummaryCard extends StatelessWidget {
  const _QuickSummaryCard({
    required this.posterUrl,
    required this.assetPoster,
    required this.overline,
    required this.title,
    required this.footer,
    required this.onTap,
  });

  final String? posterUrl;
  final String? assetPoster;
  final String overline;
  final String title;
  final Widget footer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 76,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 58,
                child: OmnimeArtwork(
                  imageUrl: posterUrl,
                  assetPath: assetPoster,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 64,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: const [0.0, 0.45, 0.80, 1.0],
                      colors: [
                        OmnimeColors.surfaceCard.withValues(alpha: 0.0),
                        OmnimeColors.surfaceCard.withValues(alpha: 0.52),
                        OmnimeColors.surfaceCard.withValues(alpha: 0.94),
                        OmnimeColors.surfaceCard,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 56,
                right: 10,
                top: 10,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      overline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.accentBlue,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.25,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    footer,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
