import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/anime_models.dart';
import '../../core/network/network_status_provider.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_refresh_pill.dart';
import '../../core/widgets/omnime_shimmer.dart';
import '../detail/anime_detail_screen.dart';
import '../home/providers/home_providers.dart';
import '../player/models/stream_models.dart';
import '../player/stream_player_screen.dart';
import '../settings/providers/settings_providers.dart';
import 'widgets/schedule_preview_sheet.dart';

/// Weekly airing schedule view backed by live `GET /anime/schedule?day=<slug>`
/// SWR providers, 7-day selector, spotlight cards, and time-of-day buckets.
class ScheduleView extends ConsumerStatefulWidget {
  const ScheduleView({super.key});

  @override
  ConsumerState<ScheduleView> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends ConsumerState<ScheduleView> {
  static const double _refreshTriggerOffset = 68.0;

  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;

  @override
  void dispose() {
    _pullOffset.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_manualRefreshing || notification.depth != 0) return false;
    final pixels = notification.metrics.pixels;

    if (notification is ScrollUpdateNotification) {
      final overscroll = pixels < 0 ? (-pixels).clamp(0.0, 140.0) : 0.0;
      if (overscroll != _pullOffset.value) {
        _pullOffset.value = overscroll;
      }
      if (_isPointerDown) {
        if (overscroll >= _refreshTriggerOffset && !_armedToRefresh) {
          _armedToRefresh = true;
          HapticFeedback.mediumImpact();
        } else if (overscroll < _refreshTriggerOffset * 0.72) {
          _armedToRefresh = false;
        }
      }
    } else if (notification is ScrollEndNotification) {
      if (!_isPointerDown && !_manualRefreshing) {
        _pullOffset.value = 0.0;
      }
    }
    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    final shouldRefresh = _armedToRefresh && !_manualRefreshing;
    _armedToRefresh = false;
    if (shouldRefresh) {
      _refreshSchedule();
    }
  }

  Future<void> _refreshSchedule() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;

    final selectedSlug = ref.read(selectedScheduleDayProvider);
    final todaySlug = ScheduleDaySpec.forDate(DateTime.now()).slug;
    try {
      await Future.wait<void>([
        ref.read(scheduleByDayProvider(selectedSlug).notifier).forceRefresh(),
        if (selectedSlug == todaySlug)
          ref.read(homeFeedProvider.notifier).forceRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 650)),
      ]);
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _manualRefreshing = false);
      }
    }
  }

  void _openAnimeDetail(ScheduleItem item) {
    if (item.id.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    final seed = item.toAnimeItem();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/anime/${Uri.encodeComponent(item.id)}', extra: seed);
    } else {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AnimeDetailScreen(
            animeId: item.id,
            seedItem: seed,
          ),
        ),
      );
    }
  }

  void _openSchedulePreview(ScheduleItem item, ScheduleDaySpec daySpec) {
    showSchedulePreviewSheet(
      context,
      item: item,
      daySpec: daySpec,
      onOpenDetail: () => _openAnimeDetail(item),
      onWatch: () {
        if (item.id.trim().isEmpty) return;
        HapticFeedback.lightImpact();
        final seed = item.toAnimeItem();
        final epNum =
            (seed.currentEpisode ?? 1) > 0 ? (seed.currentEpisode ?? 1) : 1;
        final args = StreamPlayerArgs(
          animeId: item.id,
          animeTitle: item.title,
          episodeNumber: epNum,
          seedItem: seed,
        );
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.push(
            '/watch/${Uri.encodeComponent(item.id)}?ep=$epNum',
            extra: args,
          );
        } else {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => StreamPlayerScreen(args: args),
            ),
          );
        }
      },
    );
  }

  /// Splits the day's schedule items into chronological time buckets:
  /// Dini Hari (`00:00-05:59`), Pagi & Siang (`06:00-14:59`), Sore (`15:00-17:59`),
  /// Malam Ini (`18:00-23:59`), plus a fallback bucket when time is unparsed.
  static List<_ScheduleTimeBucket> _groupByTimeOfDay(
    List<ScheduleItem> items,
    ScheduleTimezoneOption timezone,
  ) {
    final offset = timezone.hourOffsetFromWib;
    final code = timezone.shortCode;
    final sorted = List<ScheduleItem>.from(items)
      ..sort((a, b) {
        final am = a.airMinutesInOffset(offset) ?? 9999;
        final bm = b.airMinutesInOffset(offset) ?? 9999;
        if (am != bm) return am.compareTo(bm);
        return b.views.compareTo(a.views);
      });

    final early = <ScheduleItem>[];
    final daytime = <ScheduleItem>[];
    final afternoon = <ScheduleItem>[];
    final night = <ScheduleItem>[];
    final unscheduled = <ScheduleItem>[];

    for (final item in sorted) {
      final mins = item.airMinutesInOffset(offset);
      if (mins == null) {
        unscheduled.add(item);
      } else if (mins < 6 * 60) {
        early.add(item);
      } else if (mins < 15 * 60) {
        daytime.add(item);
      } else if (mins < 18 * 60) {
        afternoon.add(item);
      } else {
        night.add(item);
      }
    }

    String rangeLabel(List<ScheduleItem> list, String fallbackRange) {
      if (list.isEmpty) return fallbackRange;
      final first = list.first.clockInOffset(offset);
      final last = list.last.clockInOffset(offset);
      if (first == last) return '$first $code';
      return '$first - $last $code';
    }

    return <_ScheduleTimeBucket>[
      if (early.isNotEmpty)
        _ScheduleTimeBucket(
          title: 'Dini Hari',
          rangeLabel: '${rangeLabel(early, '00:00 - 05:59 $code')} · ${early.length} anime',
          items: early,
        ),
      if (daytime.isNotEmpty)
        _ScheduleTimeBucket(
          title: 'Pagi & Siang',
          rangeLabel:
              '${rangeLabel(daytime, '06:00 - 14:59 $code')} · ${daytime.length} anime',
          items: daytime,
        ),
      if (afternoon.isNotEmpty)
        _ScheduleTimeBucket(
          title: 'Sore',
          rangeLabel:
              '${rangeLabel(afternoon, '15:00 - 17:59 $code')} · ${afternoon.length} anime',
          items: afternoon,
        ),
      if (night.isNotEmpty)
        _ScheduleTimeBucket(
          title: 'Malam Ini',
          rangeLabel:
              '${rangeLabel(night, '18:00 - 23:59 $code')} · ${night.length} anime',
          items: night,
        ),
      if (unscheduled.isNotEmpty)
        _ScheduleTimeBucket(
          title: 'Jadwal Lainnya',
          rangeLabel: '${unscheduled.length} anime',
          items: unscheduled,
        ),
    ];
  }

  /// Picks the top 2 highest-engagement titles of the day for Flagship spotlight cards.
  static List<ScheduleItem> _pickFlagshipPair(List<ScheduleItem> items) {
    if (items.length < 2) return items;
    final ranked = List<ScheduleItem>.from(items)
      ..sort((a, b) {
        if (b.views != a.views) return b.views.compareTo(a.views);
        return b.favorites.compareTo(a.favorites);
      });
    return ranked.take(2).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todaySpec = ScheduleDaySpec.forDate(now);
    final selectedSlug = ref.watch(selectedScheduleDayProvider);
    final selectedSpec = ScheduleDaySpec.bySlug(selectedSlug);
    final timezone = ref.watch(
      appSettingsProvider.select((s) => s.timezone),
    );
    final isOffline = ref.watch(isOfflineProvider);
    final bottomInset = MediaQuery.of(context).padding.bottom + 108;

    // Reuse cached Home todaySchedule synchronously for zero flash when viewing today
    final homeToday = ref.watch(homeFeedProvider).valueOrNull?.todaySchedule;
    final dayAsync = ref.watch(scheduleByDayProvider(selectedSlug));
    final ScheduleDayGroup? resolvedGroup = dayAsync.valueOrNull ??
        (selectedSlug == todaySpec.slug &&
                homeToday != null &&
                homeToday.items.isNotEmpty
            ? homeToday
            : null);

    final bool showBodySkeleton =
        _manualRefreshing || (resolvedGroup == null && dayAsync.isLoading);
    final int count = resolvedGroup?.items.length ?? 0;

    final String subtitle = showBodySkeleton
        ? 'Memuat jadwal hari ${selectedSpec.label} (${timezone.shortCode})...'
        : '$count anime tayang hari ${selectedSpec.label} (${timezone.shortCode})';

    // Compute real Monday..Sunday dates for the current week
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final weekDates = List<DateTime>.generate(
      7,
      (i) => DateTime(monday.year, monday.month, monday.day + i),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        SafeArea(
          bottom: false,
          child: Listener(
            onPointerDown: (_) => _isPointerDown = true,
            onPointerUp: (_) => _handlePointerUpOrCancel(),
            onPointerCancel: (_) => _handlePointerUpOrCancel(),
            child: NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  // Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Jadwal Tayang',
                                  style: TextStyle(
                                    color: SatriaPlayColors.textPrimary,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.5,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: SatriaPlayColors.textMuted,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: SatriaPlayColors.surfaceCard,
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.09),
                              ),
                            ),
                            child: Text(
                              timezone.label,
                              style: const TextStyle(
                                color: Color(0xFFB8C0D0),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 7-day calendar strip
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
                      child: Row(
                        children: List<Widget>.generate(7, (i) {
                          final spec = ScheduleDaySpec.allDays[i];
                          final date = weekDates[i];
                          final isSelected = spec.slug == selectedSlug;
                          final dayNum = date.day.toString().padLeft(2, '0');

                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                left: i == 0 ? 0 : 3,
                                right: i == 6 ? 0 : 3,
                              ),
                              child: GestureDetector(
                                onTap: () {
                                  if (isSelected) return;
                                  HapticFeedback.selectionClick();
                                  ref
                                      .read(
                                        selectedScheduleDayProvider.notifier,
                                      )
                                      .state = spec.slug;
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                                  height: 58,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? SatriaPlayColors.primaryBlue
                                        : SatriaPlayColors.surfaceCard,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? SatriaPlayColors.primaryBlue
                                          : Colors.white.withValues(
                                              alpha: 0.08,
                                            ),
                                    ),
                                    boxShadow: isSelected
                                        ? [
                                            BoxShadow(
                                              color: SatriaPlayColors.primaryBlue
                                                  .withValues(alpha: 0.35),
                                              blurRadius: 14,
                                              offset: const Offset(0, 4),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        spec.slug == 'jumat'
                                            ? 'Jum'
                                            : spec.shortLabel,
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: isSelected
                                              ? Colors.white.withValues(
                                                  alpha: 0.88,
                                                )
                                              : SatriaPlayColors.textMuted,
                                          fontSize: 11,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          height: 1.15,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        dayNum,
                                        style: TextStyle(
                                          color: isSelected
                                              ? Colors.white
                                              : SatriaPlayColors.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          height: 1.1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),

                  // 3. Animated Body (Skeleton / Error / Empty / Flagship + Time Buckets)
                  if (showBodySkeleton)
                    const SliverToBoxAdapter(
                      child: SatriaPlayScheduleBodySkeleton(),
                    )
                  else if (resolvedGroup == null && dayAsync.hasError)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 28,
                        ),
                        child: _ScheduleStatusCard(
                          icon: LucideIcons.wifi_off,
                          title: isOffline
                              ? 'Anda tidak terhubung ke internet'
                              : 'Gagal memuat jadwal',
                          subtitle: isOffline
                              ? 'Periksa Wi-Fi atau data seluler lalu ketuk Coba Lagi.'
                              : 'Periksa koneksi internetmu lalu tarik layar untuk memuat ulang.',
                          actionLabel: 'Coba Lagi',
                          onAction: _refreshSchedule,
                        ),
                      ),
                    )
                  else if (resolvedGroup == null || resolvedGroup.items.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 28,
                        ),
                        child: _ScheduleStatusCard(
                          icon: LucideIcons.calendar_off,
                          title: 'Belum ada jadwal tayang',
                          subtitle:
                              'Belum ada episode yang dijadwalkan untuk hari ${selectedSpec.label}.',
                        ),
                      ),
                    )
                  else ..._buildLoadedSlivers(
                    resolvedGroup.items,
                    selectedSpec,
                    timezone,
                  ),

                  SliverToBoxAdapter(child: SizedBox(height: bottomInset)),
                ],
              ),
            ),
          ),
        ),

        // Floating iOS 26 Liquid Glass Pull-to-Refresh Pill
        SatriaPlayRefreshGlassPill(
          pullOffsetListenable: _pullOffset,
          triggerOffset: _refreshTriggerOffset,
          isRefreshing: _manualRefreshing,
        ),
      ],
    );
  }

  List<Widget> _buildLoadedSlivers(
    List<ScheduleItem> items,
    ScheduleDaySpec daySpec,
    ScheduleTimezoneOption timezone,
  ) {
    final flagship = _pickFlagshipPair(items);
    final buckets = _groupByTimeOfDay(items, timezone);
    final topIds = flagship.map((e) => e.id).toSet();

    return <Widget>[
      // Spotlight picks
      if (flagship.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        'Tayang Paling Dinanti',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: SatriaPlayColors.textPrimary,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.25,
                        ),
                      ),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Paling banyak ditonton hari ini',
                      style: TextStyle(
                        color: SatriaPlayColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _FlagshipScheduleCard(
                        item: flagship[0],
                        timezone: timezone,
                        isPrimaryHighlight: true,
                        onTap: () => _openSchedulePreview(flagship[0], daySpec),
                      ),
                    ),
                    if (flagship.length > 1) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: _FlagshipScheduleCard(
                          item: flagship[1],
                          timezone: timezone,
                          isPrimaryHighlight: false,
                          onTap: () =>
                              _openSchedulePreview(flagship[1], daySpec),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),

      // 4. Time-of-Day Grouped Sections (Dini Hari, Pagi & Siang, Sore, Malam Ini)
      for (final bucket in buckets)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        bucket.title,
                        style: const TextStyle(
                          color: SatriaPlayColors.textPrimary,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      bucket.rangeLabel,
                      style: const TextStyle(
                        color: SatriaPlayColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: SatriaPlayColors.surfaceCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.07),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: List<Widget>.generate(bucket.items.length, (i) {
                      final item = bucket.items[i];
                      final highlightBlue = topIds.contains(item.id);
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ScheduleGroupedRow(
                            item: item,
                            timezone: timezone,
                            highlightBlue: highlightBlue,
                            onTap: () => _openSchedulePreview(item, daySpec),
                          ),
                          if (i < bucket.items.length - 1)
                            Container(
                              height: 1,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              color: Colors.white.withValues(alpha: 0.06),
                            ),
                        ],
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

class _ScheduleTimeBucket {
  const _ScheduleTimeBucket({
    required this.title,
    required this.rangeLabel,
    required this.items,
  });

  final String title;
  final String rangeLabel;
  final List<ScheduleItem> items;
}

class _FlagshipScheduleCard extends StatelessWidget {
  const _FlagshipScheduleCard({
    required this.item,
    required this.timezone,
    required this.isPrimaryHighlight,
    required this.onTap,
  });

  final ScheduleItem item;
  final ScheduleTimezoneOption timezone;
  final bool isPrimaryHighlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final timePillText = item.airMinutesOfDay != null
        ? item.formatTimeWithTimezone(
            timezone.shortCode,
            timezone.hourOffsetFromWib,
          )
        : 'Segera';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 238,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(18),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isPrimaryHighlight
                ? OmnimeColors.primaryBlue.withValues(alpha: 0.65)
                : Colors.white.withValues(alpha: 0.09),
            width: isPrimaryHighlight ? 1.25 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            OmnimeArtwork(
              imageUrl: item.posterUrl,
              assetPath: item.assetPoster,
              fit: BoxFit.cover,
            ),
            // Bottom gradient scrim for crisp readability
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 118,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.48, 1.0],
                    colors: [
                      Colors.transparent,
                      OmnimeColors.obsidian.withValues(alpha: 0.72),
                      OmnimeColors.obsidian.withValues(alpha: 0.96),
                    ],
                  ),
                ),
              ),
            ),
            // Top-left Time Pill
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4.5,
                ),
                decoration: BoxDecoration(
                  color: isPrimaryHighlight
                      ? OmnimeColors.primaryBlue
                      : OmnimeColors.obsidian.withValues(alpha: 0.80),
                  borderRadius: BorderRadius.circular(9999),
                  border: isPrimaryHighlight
                      ? null
                      : Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                ),
                child: Text(
                  timePillText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ),
            ),
            // Top-right Episode Pill
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4.5,
                ),
                decoration: BoxDecoration(
                  color: OmnimeColors.obsidian.withValues(alpha: 0.80),
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Text(
                  item.episodeBadge,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ),
            ),
            // Bottom Title + Meta
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.flagshipMetaLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFB8C0D0),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleGroupedRow extends StatelessWidget {
  const _ScheduleGroupedRow({
    required this.item,
    required this.timezone,
    required this.highlightBlue,
    required this.onTap,
  });

  final ScheduleItem item;
  final ScheduleTimezoneOption timezone;
  final bool highlightBlue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            // Left Time Column (`00:06` + selected timezone badge)
            SizedBox(
              width: 48,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.clockInOffset(timezone.hourOffsetFromWib),
                    maxLines: 1,
                    style: TextStyle(
                      color: highlightBlue
                          ? OmnimeColors.accentBlue
                          : OmnimeColors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    timezone.shortCode,
                    style: const TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Poster Thumbnail (`42x58`, r=8)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 42,
                height: 58,
                child: OmnimeArtwork(
                  imageUrl: item.posterUrl,
                  assetPath: item.assetPoster,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Title + Meta
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.15,
                      height: 1.22,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.rowMetaLine,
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
            const SizedBox(width: 10),
            // Right Episode Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: highlightBlue
                    ? OmnimeColors.primaryBlue
                    : const Color(0xFF1D2233),
                borderRadius: BorderRadius.circular(9999),
                border: highlightBlue
                    ? null
                    : Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
              ),
              child: Text(
                item.episodeBadge,
                style: TextStyle(
                  color: highlightBlue
                      ? Colors.white
                      : const Color(0xFFC8D1E3),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleStatusCard extends StatelessWidget {
  const _ScheduleStatusCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: OmnimeColors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 32, color: OmnimeColors.textMuted),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: OmnimeColors.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: OmnimeColors.textMuted,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: OmnimeColors.primaryBlue,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
