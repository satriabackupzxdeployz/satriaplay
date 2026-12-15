import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/anime_models.dart';
import '../../../core/models/user_profile_models.dart';
import '../../../core/network/network_status_provider.dart';
import '../../../core/theme/omnime_colors.dart';
import '../../../core/widgets/omnime_refresh_pill.dart';
import '../../../core/widgets/omnime_shimmer.dart';
import '../../catalog/haidar_catalog_screen.dart';
import '../../detail/anime_detail_screen.dart';
import '../../donghua/donghua_catalog_screen.dart';
import '../../latest/latest_episodes_screen.dart';
import '../../player/stream_player_screen.dart';
import '../../profile/providers/profile_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../../trending/trending_popular_screen.dart';
import '../../upcoming/upcoming_anime_screen.dart';
import '../providers/home_providers.dart';
import 'discover/discover_donghua_movie.dart';
import 'discover/discover_hero_summary.dart';
import 'discover/discover_schedule_error.dart';
import 'discover/discover_trending_rails.dart';

/// Home discover feed wired to `homeFeedProvider`, continue watching, and schedule state.
class HomeDiscoverView extends ConsumerStatefulWidget {
  const HomeDiscoverView({
    super.key,
    required this.onOpenScheduleTab,
    required this.onOpenMoviesTab,
  });

  final VoidCallback onOpenScheduleTab;
  final VoidCallback onOpenMoviesTab;

  @override
  ConsumerState<HomeDiscoverView> createState() => _HomeDiscoverViewState();
}

class _HomeDiscoverViewState extends ConsumerState<HomeDiscoverView> {
  static const double _refreshTriggerOffset = 78.0;

  final PageController _heroController = PageController();
  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);

  Timer? _heroAutoTimer;
  int _heroPage = 0;
  int _heroCount = 0;
  bool _heroUserDragging = false;
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;

  @override
  void initState() {
    super.initState();
    _startHeroAutoTimer();
  }

  @override
  void dispose() {
    _heroAutoTimer?.cancel();
    _pullOffset.dispose();
    _heroController.dispose();
    super.dispose();
  }

  void _startHeroAutoTimer() {
    _heroAutoTimer?.cancel();
    _heroAutoTimer = Timer.periodic(const Duration(milliseconds: 4000), (_) {
      if (!mounted ||
          _heroUserDragging ||
          _manualRefreshing ||
          _heroCount <= 1 ||
          !_heroController.hasClients) {
        return;
      }
      final next = (_heroPage + 1) % _heroCount;
      _heroController.animateToPage(
        next,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOut,
      );
    });
  }

  Future<void> _pushRouteOrScreen(
    BuildContext context,
    String routePath,
    WidgetBuilder fallbackBuilder, {
    bool openScheduleOnResult = false,
  }) async {
    HapticFeedback.lightImpact();
    final router = GoRouter.maybeOf(context);
    final Object? result = router != null
        ? await router.push<Object?>(routePath)
        : await Navigator.of(context).push<Object?>(
            MaterialPageRoute<Object?>(builder: fallbackBuilder),
          );
    if (openScheduleOnResult && result == 'open_schedule' && mounted) {
      widget.onOpenScheduleTab();
    }
  }

  void _openPlayer(
    BuildContext context,
    AnimeItem item, {
    List<WatchProgressEntry> continueList = const <WatchProgressEntry>[],
  }) {
    openAnimePlayback(context, item, continueList: continueList);
  }

  void _openAnimeDetail(BuildContext context, AnimeItem item) {
    if (item.id.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/anime/${Uri.encodeComponent(item.id)}', extra: item);
    } else {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AnimeDetailScreen(animeId: item.id, seedItem: item),
        ),
      );
    }
  }

  void _openScheduleAnimeDetail(BuildContext context, ScheduleItem item) {
    if (item.id.trim().isEmpty) return;
    _openAnimeDetail(
      context,
      AnimeItem(
        id: item.id,
        title: item.title,
        posterUrl: item.posterUrl,
        assetPoster: item.assetPoster,
        genres: item.genres,
        views: item.views,
        favorites: item.favorites,
        currentEpisode: item.episode,
      ),
    );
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
      _refreshFeed();
    }
  }

  Future<void> _refreshFeed() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;
    final selectedDay = ref.read(selectedScheduleDayProvider);
    final todaySlug = ScheduleDaySpec.forDate(DateTime.now()).slug;
    try {
      await Future.wait<void>([
        ref.read(homeFeedProvider.notifier).forceRefresh(),
        if (selectedDay != todaySlug)
          ref.read(scheduleByDayProvider(selectedDay).notifier).forceRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 650)),
      ]);
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() {
          _manualRefreshing = false;
          _heroPage = 0;
        });
        if (_heroController.hasClients) {
          _heroController.jumpToPage(0);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final feedAsync = ref.watch(homeFeedProvider);
    final isOffline = ref.watch(isOfflineProvider);
    final continueItems = ref.watch(continueWatchingProvider).valueOrNull ??
        const <WatchProgressEntry>[];
    final WatchProgressEntry? activeContinue =
        continueItems.isNotEmpty ? continueItems.first : null;
    final timezone = ref.watch(
      appSettingsProvider.select((s) => s.timezone),
    );
    final bottomInset = MediaQuery.of(context).padding.bottom + 108;

    final Widget body = _manualRefreshing
        ? OmnimeHomeSkeleton(
            key: const ValueKey('home_skeleton_refresh'),
            bottomInset: bottomInset,
          )
        : feedAsync.when(
            skipLoadingOnReload: false,
            loading: () => OmnimeHomeSkeleton(
              key: const ValueKey('home_skeleton_initial'),
              bottomInset: bottomInset,
            ),
            error: (_, _) => DiscoverErrorView(
              key: const ValueKey('home_error'),
              title: isOffline
                  ? 'Anda tidak terhubung ke internet'
                  : 'Koneksi Terputus',
              message: isOffline
                  ? 'Periksa Wi-Fi atau data seluler untuk memuat katalog, atau buka Daftar Unduhan.'
                  : 'Gagal memuat katalog dari server Omnify. Periksa koneksi internet lalu coba lagi.',
              onRetry: _refreshFeed,
            ),
            data: (feed) {
              final selectedDaySlug = ref.watch(selectedScheduleDayProvider);
              final todaySlug = ScheduleDaySpec.forDate(DateTime.now()).slug;
              final dayScheduleAsync = selectedDaySlug == todaySlug
                  ? AsyncValue<ScheduleDayGroup>.data(feed.todaySchedule)
                  : ref.watch(scheduleByDayProvider(selectedDaySlug));

              final heroItems = feed.heroItems;
              _heroCount = heroItems.length;
              final safeHeroIndex = heroItems.isEmpty
                  ? 0
                  : _heroPage.clamp(0, heroItems.length - 1);

              return Stack(
                key: const ValueKey('home_feed_loaded'),
                children: [
                  Listener(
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
                          SliverAppBar(
                            automaticallyImplyLeading: false,
                            backgroundColor: OmnimeColors.obsidian,
                            surfaceTintColor: Colors.transparent,
                            elevation: 0,
                            scrolledUnderElevation: 0,
                            toolbarHeight: 0,
                            collapsedHeight: 0,
                            expandedHeight: 474,
                            stretch: true,
                            flexibleSpace: FlexibleSpaceBar(
                              collapseMode: CollapseMode.pin,
                              stretchModes: const <StretchMode>[
                                StretchMode.zoomBackground,
                              ],
                              background: DiscoverHeroCarousel(
                                items: heroItems,
                                controller: _heroController,
                                currentIndex: safeHeroIndex,
                                onDragStateChanged: (dragging) {
                                  _heroUserDragging = dragging;
                                  if (!dragging) _startHeroAutoTimer();
                                },
                                onPageChanged: (index) =>
                                    setState(() => _heroPage = index),
                                onWatch: (item) => _openPlayer(
                                  context,
                                  item,
                                  continueList: continueItems,
                                ),
                                onDetail: (item) =>
                                    _openAnimeDetail(context, item),
                              ),
                            ),
                          ),
                          const SliverToBoxAdapter(child: SizedBox(height: 20)),
                          SliverToBoxAdapter(
                            child: DiscoverQuickSummarySection(
                              activeContinue: activeContinue,
                              fallbackItem: heroItems.isNotEmpty
                                  ? heroItems.first
                                  : null,
                              todaySchedule: feed.todaySchedule,
                              timezone: timezone,
                              onTapContinue: () {
                                if (activeContinue != null) {
                                  openWatchEntry(context, activeContinue);
                                } else if (heroItems.isNotEmpty) {
                                  _openPlayer(context, heroItems.first);
                                }
                              },
                              onTapSchedule: widget.onOpenScheduleTab,
                            ),
                          ),
                          if (feed.trendingWeekly.isNotEmpty) ...[
                            SliverToBoxAdapter(
                              child: DiscoverSectionHeader(
                                title: 'Trending Minggu Ini',
                                subtitle:
                                    'Paling banyak ditonton · 7 hari terakhir',
                                actionLabel: 'Lihat semua ›',
                                onAction: () => _pushRouteOrScreen(
                                  context,
                                  '/trending',
                                  (_) => const TrendingPopularScreen(),
                                ),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 14),
                            ),
                            SliverToBoxAdapter(
                              child: DiscoverTrendingTicketsRail(
                                items: feed.trendingWeekly,
                                onTapItem: (item) =>
                                    _openAnimeDetail(context, item),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 28),
                            ),
                          ],
                          if (feed.latestEpisodes.isNotEmpty) ...[
                            SliverToBoxAdapter(
                              child: DiscoverSectionHeader(
                                title: 'Episode Terbaru',
                                subtitle: 'Rilis terbaru hari ini · Sub Indo',
                                actionLabel: 'Lihat semua ›',
                                onAction: () => _pushRouteOrScreen(
                                  context,
                                  '/latest',
                                  (_) => const LatestEpisodesScreen(),
                                  openScheduleOnResult: true,
                                ),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 14),
                            ),
                            SliverToBoxAdapter(
                              child: DiscoverLatestEpisodesRail(
                                items: feed.latestEpisodes,
                                onTapItem: (item) =>
                                    _openAnimeDetail(context, item),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 28),
                            ),
                          ],
                          if (feed.donghua.isNotEmpty) ...[
                            SliverToBoxAdapter(
                              child: DiscoverSectionHeader(
                                title: 'Donghua Pilihan',
                                subtitle: 'Kultivasi & fantasi epik · Sub Indo',
                                actionLabel: 'Lihat semua ›',
                                onAction: () => _pushRouteOrScreen(
                                  context,
                                  '/donghua',
                                  (_) => const DonghuaCatalogScreen(),
                                ),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 14),
                            ),
                            SliverToBoxAdapter(
                              child: DiscoverDonghuaSection(
                                items: feed.donghua,
                                onTapItem: (item) =>
                                    _openAnimeDetail(context, item),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 28),
                            ),
                          ],
                          if (feed.movies.isNotEmpty) ...[
                            SliverToBoxAdapter(
                              child: DiscoverSectionHeader(
                                title: 'Spotlight Movie',
                                subtitle: 'Film layar lebar pilihan di SatriaPlay',
                                actionLabel: 'Semua movie ›',
                                onAction: widget.onOpenMoviesTab,
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 14),
                            ),
                            SliverToBoxAdapter(
                              child: DiscoverSpotlightMovieSection(
                                items: feed.movies,
                                onTapItem: (item) =>
                                    _openAnimeDetail(context, item),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 28),
                            ),
                          ],
                          if (feed.upcoming.isNotEmpty) ...[
                            SliverToBoxAdapter(
                              child: DiscoverSectionHeader(
                                title: 'Segera Tayang',
                                subtitle:
                                    'Anime mendatang yang paling dinantikan',
                                actionLabel: 'Lihat semua ›',
                                onAction: () => _pushRouteOrScreen(
                                  context,
                                  '/upcoming',
                                  (_) => const UpcomingAnimeScreen(),
                                  openScheduleOnResult: true,
                                ),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 14),
                            ),
                            SliverToBoxAdapter(
                              child: DiscoverUpcomingRail(
                                items: feed.upcoming,
                                onTapItem: (item) =>
                                    _openAnimeDetail(context, item),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 28),
                            ),
                          ],
                          SliverToBoxAdapter(
                            child: DiscoverScheduleSelectorSection(
                              selectedDaySlug: selectedDaySlug,
                              scheduleAsync: dayScheduleAsync,
                              timezone: timezone,
                              onSelectDay: (slug) {
                                ref
                                        .read(
                                          selectedScheduleDayProvider.notifier,
                                        )
                                        .state =
                                    slug;
                              },
                              onOpenFullSchedule: widget.onOpenScheduleTab,
                              onTapScheduleItem: (item) =>
                                  _openScheduleAnimeDetail(context, item),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: SizedBox(height: bottomInset),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: MediaQuery.of(context).padding.top + 26,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              OmnimeColors.obsidian.withValues(alpha: 0.82),
                              OmnimeColors.obsidian.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: body,
        ),
        OmnimeRefreshGlassPill(
          pullOffsetListenable: _pullOffset,
          triggerOffset: _refreshTriggerOffset,
          isRefreshing: _manualRefreshing,
        ),
      ],
    );
  }
}
