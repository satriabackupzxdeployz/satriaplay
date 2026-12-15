import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/anime_models.dart';
import '../../../../core/theme/omnime_colors.dart';
import '../../../../core/widgets/omnime_artwork.dart';
import '../../../../core/widgets/omnime_shimmer.dart';
import '../../../settings/providers/settings_providers.dart';
import 'discover_hero_summary.dart';

class DiscoverScheduleSelectorSection extends StatelessWidget {
  const DiscoverScheduleSelectorSection({
    super.key,
    required this.selectedDaySlug,
    required this.scheduleAsync,
    required this.timezone,
    required this.onSelectDay,
    required this.onOpenFullSchedule,
    required this.onTapScheduleItem,
  });

  final String selectedDaySlug;
  final AsyncValue<ScheduleDayGroup> scheduleAsync;
  final ScheduleTimezoneOption timezone;
  final ValueChanged<String> onSelectDay;
  final VoidCallback onOpenFullSchedule;
  final ValueChanged<ScheduleItem> onTapScheduleItem;

  @override
  Widget build(BuildContext context) {
    final daysWindow = ScheduleDaySpec.windowAround(DateTime.now());
    final selectedSpec = ScheduleDaySpec.bySlug(selectedDaySlug);
    final count = scheduleAsync.value?.items.length;
    final subtitle = count != null
        ? 'Hari ${selectedSpec.label} (${timezone.shortCode}) · $count anime'
        : 'Hari ${selectedSpec.label} (${timezone.shortCode})';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DiscoverSectionHeader(
          title: 'Jadwal Tayang',
          subtitle: subtitle,
          actionLabel: 'Jadwal lengkap ›',
          onAction: onOpenFullSchedule,
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            height: 42,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: OmnimeColors.surfaceCard,
              borderRadius: BorderRadius.circular(9999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final activeIdx = daysWindow
                    .indexWhere((d) => d.slug == selectedDaySlug)
                    .clamp(0, daysWindow.length - 1);
                final pillWidth = constraints.maxWidth / daysWindow.length;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 320),
                      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                      left: activeIdx * pillWidth,
                      top: 0,
                      bottom: 0,
                      width: pillWidth,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: OmnimeColors.primaryBlue,
                          borderRadius: BorderRadius.circular(9999),
                          boxShadow: [
                            BoxShadow(
                              color: OmnimeColors.primaryBlue.withValues(
                                alpha: 0.35,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: daysWindow.map((day) {
                        final active = day.slug == selectedDaySlug;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () {
                              if (!active) {
                                HapticFeedback.selectionClick();
                                onSelectDay(day.slug);
                              }
                            },
                            behavior: HitTestBehavior.opaque,
                            child: Center(
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 220),
                                style: TextStyle(
                                  color: active
                                      ? Colors.white
                                      : OmnimeColors.textMuted,
                                  fontSize: 12,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                                child: Text(day.shortLabel, maxLines: 1),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: scheduleAsync.when(
            loading: () => OmnimeShimmerScope(
              child: Column(
                children: List<Widget>.generate(
                  3,
                  (i) => Padding(
                    padding: EdgeInsets.only(bottom: i < 2 ? 10 : 0),
                    child: const OmnimeScheduleRowSkeleton(
                      height: 84,
                      thumbWidth: 56,
                    ),
                  ),
                ),
              ),
            ),
            error: (_, _) => Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: OmnimeColors.surfaceCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: const Text(
                'Jadwal hari ini gagal dimuat. Coba pilih hari lain atau tarik untuk muat ulang.',
                style: TextStyle(color: OmnimeColors.textMuted, fontSize: 12.5),
              ),
            ),
            data: (group) {
              if (group.items.isEmpty) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: OmnimeColors.surfaceCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Text(
                    'Belum ada jadwal tayang tercatat untuk hari ${group.dayLabel}.',
                    style: const TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                );
              }

              final preview = group.items.take(4).toList();
              final topViews = preview
                  .map((e) => e.views)
                  .fold<int>(0, (a, b) => a > b ? a : b);

              return Column(
                children: List<Widget>.generate(preview.length, (i) {
                  final item = preview[i];
                  final isHighlight =
                      (topViews > 0 && item.views == topViews) ||
                      (topViews == 0 && i == 0);
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: i < preview.length - 1 ? 10 : 0,
                    ),
                    child: _ScheduleRowCard(
                      item: item,
                      timezone: timezone,
                      isHighlight: isHighlight,
                      onTap: () => onTapScheduleItem(item),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ScheduleRowCard extends StatelessWidget {
  const _ScheduleRowCard({
    required this.item,
    required this.timezone,
    required this.isHighlight,
    required this.onTap,
  });

  final ScheduleItem item;
  final ScheduleTimezoneOption timezone;
  final bool isHighlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final formattedTime = item.formatTimeWithTimezone(
      timezone.shortCode,
      timezone.hourOffsetFromWib,
    );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 84,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: 84,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    OmnimeArtwork(
                      imageUrl: item.posterUrl,
                      assetPath: item.assetPoster,
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      width: 28,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            stops: const [0.0, 0.55, 1.0],
                            colors: [
                              OmnimeColors.surfaceCard.withValues(alpha: 0.0),
                              OmnimeColors.surfaceCard.withValues(alpha: 0.72),
                              OmnimeColors.surfaceCard,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.clock,
                            size: 11.5,
                            color: isHighlight
                                ? OmnimeColors.accentBlue
                                : OmnimeColors.textMuted,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              isHighlight
                                  ? '$formattedTime · Populer'
                                  : formattedTime,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isHighlight
                                    ? OmnimeColors.accentBlue
                                    : OmnimeColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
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
                        item.shortGenreLine,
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
              ),
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isHighlight
                            ? OmnimeColors.primaryBlue
                            : OmnimeColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        item.episodeBadge,
                        style: TextStyle(
                          color: isHighlight
                              ? Colors.white
                              : OmnimeColors.textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      '›',
                      style: TextStyle(
                        color: OmnimeColors.textMuted,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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

class DiscoverErrorView extends StatelessWidget {
  const DiscoverErrorView({
    super.key,
    this.title = 'Koneksi Terputus',
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: OmnimeColors.surfaceCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: OmnimeColors.borderMedium),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: OmnimeColors.surfaceElevated,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  LucideIcons.wifi_off,
                  size: 22,
                  color: OmnimeColors.accentBlue,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: OmnimeColors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: OmnimeColors.textMuted,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 44,
                width: double.infinity,
                child: FilledButton(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: OmnimeColors.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Coba Lagi',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
