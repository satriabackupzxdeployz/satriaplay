import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/anime_models.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_icons.dart';
import '../../core/widgets/omnime_refresh_pill.dart';
import '../../core/widgets/omnime_shimmer.dart';
import '../detail/anime_detail_screen.dart';
import '../detail/providers/anime_detail_provider.dart';
import '../search/search_anime_screen.dart';
import 'providers/trending_providers.dart';

/// Trending & popularity rankings screen with period selector, Champion #1
/// spotlight, rank 2-3 podium, leaderboard rows (4+), infinite scroll, and refresh.
class TrendingPopularScreen extends ConsumerStatefulWidget {
  const TrendingPopularScreen({
    super.key,
    this.initialPeriod = TrendingPeriod.weekly,
  });

  final TrendingPeriod initialPeriod;

  @override
  ConsumerState<TrendingPopularScreen> createState() =>
      _TrendingPopularScreenState();
}

class _TrendingPopularScreenState extends ConsumerState<TrendingPopularScreen> {
  static const double _refreshTriggerOffset = 68.0;

  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = ref.read(selectedTrendingPeriodProvider);
      if (current != widget.initialPeriod) {
        ref.read(selectedTrendingPeriodProvider.notifier).state =
            widget.initialPeriod;
      }
    });
  }

  @override
  void dispose() {
    _pullOffset.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final metrics = notification.metrics;
    final pixels = metrics.pixels;

    if (!_manualRefreshing) {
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
    }

    if (notification is ScrollUpdateNotification &&
        metrics.maxScrollExtent > 0 &&
        pixels >= metrics.maxScrollExtent - 340) {
      final period = ref.read(selectedTrendingPeriodProvider);
      ref.read(trendingByPeriodProvider(period).notifier).loadMore();
    }

    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    final shouldRefresh = _armedToRefresh && !_manualRefreshing;
    _armedToRefresh = false;
    if (shouldRefresh) {
      _refreshPeriod();
    }
  }

  Future<void> _refreshPeriod() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;

    final period = ref.read(selectedTrendingPeriodProvider);
    try {
      await Future.wait<void>([
        ref.read(trendingByPeriodProvider(period).notifier).forceRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 650)),
      ]);
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _manualRefreshing = false);
      }
    }
  }

  void _openAnimeDetail(AnimeItem item) {
    if (item.id.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/anime/${Uri.encodeComponent(item.id)}', extra: item);
    } else {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AnimeDetailScreen(
            animeId: item.id,
            seedItem: item,
          ),
        ),
      );
    }
  }

  void _openQuickSearch() {
    HapticFeedback.lightImpact();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/search');
    } else {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const SearchAnimeScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final selectedPeriod = ref.watch(selectedTrendingPeriodProvider);
    final catalogAsync = ref.watch(trendingByPeriodProvider(selectedPeriod));
    final isLoadingMore =
        ref.watch(trendingLoadingMoreProvider(selectedPeriod));

    final catalog = catalogAsync.valueOrNull;
    final items = catalog?.items ?? const <AnimeItem>[];
    final champion = items.isNotEmpty ? items.first : null;
    final podium = items.length > 1
        ? items.skip(1).take(2).toList(growable: false)
        : const <AnimeItem>[];
    final rest = items.length > 3
        ? items.skip(3).toList(growable: false)
        : const <AnimeItem>[];

    return Scaffold(
      backgroundColor: OmnimeColors.obsidian,
      body: Listener(
        onPointerDown: (_) => _isPointerDown = true,
        onPointerUp: (_) => _handlePointerUpOrCancel(),
        onPointerCancel: (_) => _handlePointerUpOrCancel(),
        child: NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: Stack(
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

                  // 1. iOS Segmented Period Control (Hari Ini | Mingguan | Bulanan | Semua)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: _TrendingPeriodControl(
                        selected: selectedPeriod,
                        onSelect: (period) {
                          if (period == selectedPeriod) return;
                          HapticFeedback.selectionClick();
                          ref
                              .read(selectedTrendingPeriodProvider.notifier)
                              .state = period;
                        },
                      ),
                    ),
                  ),

                  // 2. Loading / Error / Empty / Full Leaderboard
                  if (catalog == null && catalogAsync.isLoading)
                    const SliverToBoxAdapter(
                      child: OmnimeTrendingBodySkeleton(),
                    )
                  else if (catalog == null && catalogAsync.hasError)
                    SliverToBoxAdapter(
                      child: _TrendingStateCard(
                        icon: LucideIcons.wifi_off,
                        title: 'Gagal Memuat Peringkat',
                        subtitle:
                            'Periksa koneksi internetmu lalu muat ulang daftar trending.',
                        buttonLabel: 'Muat Ulang',
                        onPressed: _refreshPeriod,
                      ),
                    )
                  else if (items.isEmpty)
                    SliverToBoxAdapter(
                      child: _TrendingStateCard(
                        icon: LucideIcons.flame,
                        title: 'Belum Ada Data Peringkat',
                        subtitle:
                            'Belum ada data anime populer untuk periode ${selectedPeriod.tabLabel}.',
                        buttonLabel: 'Segarkan',
                        onPressed: _refreshPeriod,
                      ),
                    )
                  else ...[
                    // Meta Info Bar
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${selectedPeriod.rangeLabel} · ${items.length} teratas',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: OmnimeColors.textMuted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              selectedPeriod.tagLabel,
                              style: const TextStyle(
                                color: OmnimeColors.accentBlue,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Section 1: Card / Champion #1
                    if (champion != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _ChampionSpotlightCard(
                            anime: champion,
                            period: selectedPeriod,
                            onWatch: () => _openAnimeDetail(champion),
                            onDetail: () => _openAnimeDetail(champion),
                          ),
                        ),
                      ),

                    // Section 2: Peringkat 2 & 3 (Podium Cards)
                    if (podium.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    podium.length == 2
                                        ? 'Peringkat 2 & 3'
                                        : 'Peringkat 2',
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const Text(
                                    'Teratas',
                                    style: TextStyle(
                                      color: OmnimeColors.textMuted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _PodiumCard(
                                      anime: podium[0],
                                      rank: 2,
                                      onTap: () => _openAnimeDetail(podium[0]),
                                    ),
                                  ),
                                  if (podium.length > 1) ...[
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _PodiumCard(
                                        anime: podium[1],
                                        rank: 3,
                                        onTap: () =>
                                            _openAnimeDetail(podium[1]),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Section 3: Peringkat 4 - N (Grouped Leaderboard Card)
                    if (rest.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Peringkat 4 - ${items.length}',
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  if (catalog?.hasNextPage == true)
                                    GestureDetector(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        ref
                                            .read(
                                              trendingByPeriodProvider(
                                                selectedPeriod,
                                              ).notifier,
                                            )
                                            .loadMore();
                                      },
                                      child: const Text(
                                        'Muat lagi ›',
                                        style: TextStyle(
                                          color: OmnimeColors.accentBlue,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    )
                                  else
                                    Text(
                                      '${items.length} anime',
                                      style: const TextStyle(
                                        color: OmnimeColors.textMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _GroupedLeaderboardCard(
                                items: rest,
                                startRank: 4,
                                onTapAnime: _openAnimeDetail,
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Infinite-scroll loading indicator
                    if (isLoadingMore)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(top: 18),
                          child: Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: OmnimeColors.accentBlue,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],

                  SliverToBoxAdapter(
                    child: SizedBox(height: bottomInset + 36),
                  ),
                ],
              ),

              // Top header scroll fade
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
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
                            'Trending & Populer',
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
                      GestureDetector(
                        onTap: _openQuickSearch,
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
                              child: OmnimeSearchIcon(size: 16),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // iOS 26 Liquid Glass Pull-to-Refresh Pill
              OmnimeRefreshGlassPill(
                pullOffsetListenable: _pullOffset,
                triggerOffset: _refreshTriggerOffset,
                isRefreshing: _manualRefreshing,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 4-slot period selector (`Hari Ini`, `Mingguan`, `Bulanan`, `Semua`).
class _TrendingPeriodControl extends StatelessWidget {
  const _TrendingPeriodControl({
    required this.selected,
    required this.onSelect,
  });

  final TrendingPeriod selected;
  final ValueChanged<TrendingPeriod> onSelect;

  @override
  Widget build(BuildContext context) {
    const periods = TrendingPeriod.values;
    final selectedIndex = periods.indexOf(selected).clamp(0, periods.length - 1);

    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(
        color: OmnimeColors.surfaceCard,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / periods.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 300),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                left: selectedIndex * slotWidth,
                top: 0,
                bottom: 0,
                width: slotWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: OmnimeColors.primaryBlue,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
              ),
              Row(
                children: periods.map((period) {
                  final active = period == selected;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(period),
                      child: Center(
                        child: Text(
                          period.tabLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: active
                                ? Colors.white
                                : OmnimeColors.textMuted,
                            fontSize: 12.5,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(growable: false),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Champion #1 spotlight card with right-aligned artwork and quick actions.
class _ChampionSpotlightCard extends ConsumerWidget {
  const _ChampionSpotlightCard({
    required this.anime,
    required this.period,
    required this.onWatch,
    required this.onDetail,
  });

  final AnimeItem anime;
  final TrendingPeriod period;
  final VoidCallback onWatch;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(
      animeDetailProvider(
        AnimeDetailArgs(animeId: anime.id, seedItem: anime),
      ),
    );
    final detail = detailAsync.valueOrNull;

    final artworkUrl =
        detail?.bannerUrl ?? anime.bannerUrl ?? detail?.posterUrl ?? anime.posterUrl;
    final rating = detail?.displayRating ?? anime.displayRating;
    final viewsCount = (detail?.views ?? 0) > 0 ? detail!.views : anime.views;
    final genres = (detail != null && detail.genres.isNotEmpty)
        ? detail.genres
        : anime.genres;
    final metaParts = <String>[
      detail?.type ?? anime.type,
      if (anime.currentEpisode != null && anime.currentEpisode! > 0)
        'EP ${anime.currentEpisode}',
      if (genres.isNotEmpty) genres.take(2).join(', '),
    ];

    return GestureDetector(
      onTap: onDetail,
      child: Container(
        height: 214,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF111521),
          borderRadius: BorderRadius.circular(22),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.10),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Right-aligned artwork spanning 66% width
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.66,
                heightFactor: 1.0,
                child: ColoredBox(
                  color: OmnimeColors.surfaceElevated,
                  child: OmnimeArtwork(
                    imageUrl: artworkUrl,
                    assetPath: detail?.assetBanner ??
                        anime.assetBanner ??
                        anime.assetPoster,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  ),
                ),
              ),
            ),

            // Horizontal Scrim blending left #111521 into right artwork (70% width)
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.70,
                heightFactor: 1.0,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0.0, 0.25, 0.62, 1.0],
                        colors: [
                          const Color(0xFF111521),
                          const Color(0xFF111521).withValues(alpha: 0.95),
                          const Color(0xFF111521).withValues(alpha: 0.52),
                          const Color(0xFF111521).withValues(alpha: 0.10),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Bottom Scrim
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 96,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xFF0D101B).withValues(alpha: 0.0),
                        const Color(0xFF0D101B).withValues(alpha: 0.90),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Top Badges Row
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: OmnimeColors.warningAmber,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Text(
                          period.championBadge,
                          style: const TextStyle(
                            color: OmnimeColors.obsidian,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 13 / 10.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: OmnimeColors.obsidian.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(9999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Text(
                          '★ $rating',
                          style: const TextStyle(
                            color: OmnimeColors.warningAmber,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            height: 14 / 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.obsidian.withValues(alpha: 0.80),
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        viewsCount > 0
                            ? '${formatCompactCount(viewsCount)} ditonton'
                            : 'Sub Indo HD',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFE4EAF6),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          height: 14 / 11,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Copy & CTAs (left 68% width so artwork breathes on right)
            Positioned(
              left: 16,
              right: 110,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    detail?.title ?? anime.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 23 / 18,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    metaParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFB8C0D0),
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    period.championSub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.accentBlue,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 34,
                        child: FilledButton.icon(
                          onPressed: onWatch,
                          style: FilledButton.styleFrom(
                            backgroundColor: OmnimeColors.primaryBlue,
                            foregroundColor: OmnimeColors.textPrimary,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 15),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const OmnimePlayIcon(size: 9.5),
                          label: const Text(
                            'Tonton',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: onDetail,
                        child: SizedBox(
                          height: 34,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            showShadow: false,
                            blurSigma: 8,
                            tintAlpha: 0.34,
                            tintColor: const Color(0xCC22293D),
                            borderWidth: 1.15,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: const Center(
                              child: Text(
                                'Detail ›',
                                style: TextStyle(
                                  color: OmnimeColors.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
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
          ],
        ),
      ),
    );
  }
}

/// Podium card for ranks #2 and #3.
class _PodiumCard extends StatelessWidget {
  const _PodiumCard({
    required this.anime,
    required this.rank,
    required this.onTap,
  });

  final AnimeItem anime;
  final int rank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isSilver = rank == 2;
    final metaParts = <String>[
      anime.type,
      if (anime.currentEpisode != null && anime.currentEpisode! > 0)
        'EP ${anime.currentEpisode}',
      if (anime.genres.isNotEmpty) anime.genres.first,
    ];

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 204,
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Artwork Frame (118px)
            SizedBox(
              height: 118,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: OmnimeColors.surfaceElevated,
                    child: OmnimeArtwork(
                      imageUrl: anime.bannerUrl ?? anime.posterUrl,
                      assetPath: anime.assetBanner ?? anime.assetPoster,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                    ),
                  ),
                  // Bottom fade dissolving seamlessly into #131620 body
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 64,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.65, 1.0],
                            colors: [
                              OmnimeColors.surfaceCard.withValues(alpha: 0.0),
                              OmnimeColors.surfaceCard.withValues(alpha: 0.72),
                              OmnimeColors.surfaceCard,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Top-Left Silver #2 / Bronze #3 Pill
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isSilver
                            ? const Color(0xFFE2E8F0)
                            : const Color(0xFFF59E0B),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        '#$rank',
                        style: const TextStyle(
                          color: OmnimeColors.obsidian,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          height: 13 / 10.5,
                        ),
                      ),
                    ),
                  ),
                  // Top-Right Score Pill
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.obsidian.withValues(alpha: 0.83),
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        '★ ${anime.displayRating}',
                        style: const TextStyle(
                          color: OmnimeColors.warningAmber,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          height: 13 / 10.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Body (86px)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      anime.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      metaParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      anime.views > 0
                          ? '${formatCompactCount(anime.views)} ditonton'
                          : '${anime.status} · Sub Indo',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.accentBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grouped leaderboard card for ranks `04` and below.
class _GroupedLeaderboardCard extends StatelessWidget {
  const _GroupedLeaderboardCard({
    required this.items,
    required this.startRank,
    required this.onTapAnime,
  });

  final List<AnimeItem> items;
  final int startRank;
  final ValueChanged<AnimeItem> onTapAnime;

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
        children: List<Widget>.generate(items.length, (index) {
          final anime = items[index];
          final rank = startRank + index;
          final rankLabel = rank.toString().padLeft(2, '0');
          final metaParts = <String>[
            anime.type,
            if (anime.currentEpisode != null && anime.currentEpisode! > 0)
              'EP ${anime.currentEpisode}',
            if (anime.genres.isNotEmpty)
              anime.genres.take(2).join(', ')
            else
              anime.status,
          ];
          final hasRating = anime.rating != null &&
              anime.rating!.trim().isNotEmpty &&
              anime.rating!.trim() != '0' &&
              anime.rating!.trim() != '0.0';

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => onTapAnime(anime),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          rankLabel,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: OmnimeColors.textMuted,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 40,
                        height: 56,
                        decoration: BoxDecoration(
                          color: OmnimeColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: OmnimeArtwork(
                          imageUrl: anime.posterUrl ?? anime.bannerUrl,
                          assetPath: anime.assetPoster,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              anime.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OmnimeColors.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              metaParts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OmnimeColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                if (hasRating) ...[
                                  Text(
                                    '★ ${anime.displayRating}',
                                    style: const TextStyle(
                                      color: OmnimeColors.warningAmber,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    anime.views > 0
                                        ? '${formatCompactCount(anime.views)} ditonton'
                                        : '${anime.status} · Sub Indo',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OmnimeColors.accentBlue,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        '›',
                        style: TextStyle(
                          color: OmnimeColors.textMuted,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (index < items.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 90, right: 14),
                  child: Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _TrendingStateCard extends StatelessWidget {
  const _TrendingStateCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: OmnimeColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Icon(icon, size: 22, color: OmnimeColors.accentBlue),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OmnimeColors.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OmnimeColors.textMuted,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: OmnimeColors.primaryBlue,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 11,
                ),
              ),
              child: Text(
                buttonLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
