import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/anime_models.dart';
import '../../core/models/user_profile_models.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_icons.dart';
import '../../core/widgets/omnime_refresh_pill.dart';
import '../../core/widgets/omnime_shimmer.dart';
import '../detail/anime_detail_screen.dart';
import '../detail/providers/anime_detail_provider.dart';
import '../player/stream_player_screen.dart';
import '../profile/providers/profile_providers.dart';
import '../search/search_anime_screen.dart';
import 'providers/latest_providers.dart';

/// Latest episode drops screen with premiere spotlight card, 2-column recent
/// drops grid, chronological feed, infinite scroll pagination, and pull-to-refresh.
class LatestEpisodesScreen extends ConsumerStatefulWidget {
  const LatestEpisodesScreen({
    super.key,
    this.onOpenSchedule,
  });

  final VoidCallback? onOpenSchedule;

  @override
  ConsumerState<LatestEpisodesScreen> createState() =>
      _LatestEpisodesScreenState();
}

class _LatestEpisodesScreenState extends ConsumerState<LatestEpisodesScreen> {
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
        pixels >= metrics.maxScrollExtent - 360) {
      ref.read(latestEpisodesCatalogProvider.notifier).loadMore();
    }

    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    final shouldRefresh = _armedToRefresh && !_manualRefreshing;
    _armedToRefresh = false;
    if (shouldRefresh) {
      _refreshLatest();
    }
  }

  Future<void> _refreshLatest() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;

    try {
      await Future.wait<void>([
        ref.read(latestEpisodesCatalogProvider.notifier).forceRefresh(),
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

  void _openEpisodePlayer(AnimeItem item, {int? episodeNumber}) {
    if (item.id.trim().isEmpty) return;
    final targetEp = episodeNumber ?? item.currentEpisode ?? 1;
    final ep = targetEp > 0 ? targetEp : 1;
    final continueItems = ref.read(continueWatchingProvider).valueOrNull ??
        const <WatchProgressEntry>[];
    openAnimePlayback(
      context,
      item,
      continueList: continueItems,
      explicitEpisodeNumber: ep,
    );
  }

  void _handleOpenSchedule() {
    HapticFeedback.lightImpact();
    if (widget.onOpenSchedule != null) {
      widget.onOpenSchedule!();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop('open_schedule');
    } else {
      Navigator.of(context).maybePop('open_schedule');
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

    final catalogAsync = ref.watch(latestEpisodesCatalogProvider);
    final isLoadingMore = ref.watch(latestLoadingMoreProvider);
    ref.watch(continueWatchingProvider);

    final catalog = catalogAsync.valueOrNull;
    final items = catalog?.items ?? const <AnimeItem>[];
    final premiere = items.isNotEmpty ? items.first : null;
    final drops = items.length > 1
        ? items.skip(1).take(2).toList(growable: false)
        : const <AnimeItem>[];
    final earlier = items.length > 3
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

                  // 1. Meta Info Bar
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 2, 20, 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Urutan rilis terbaru · Sub Indo',
                            style: TextStyle(
                              color: OmnimeColors.textMuted,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            'Terbaru',
                            style: TextStyle(
                              color: OmnimeColors.accentBlue,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Loading / Error / Empty / Full Content
                  if (catalog == null && catalogAsync.isLoading)
                    const SliverToBoxAdapter(
                      child: OmnimeLatestBodySkeleton(),
                    )
                  else if (catalog == null && catalogAsync.hasError)
                    SliverToBoxAdapter(
                      child: _LatestStateCard(
                        icon: LucideIcons.wifi_off,
                        title: 'Gagal Memuat Episode Terbaru',
                        subtitle:
                            'Periksa koneksi internetmu lalu muat ulang daftar episode terbaru.',
                        buttonLabel: 'Muat Ulang',
                        onPressed: _refreshLatest,
                      ),
                    )
                  else if (items.isEmpty)
                    SliverToBoxAdapter(
                      child: _LatestStateCard(
                        icon: LucideIcons.tv,
                        title: 'Belum Ada Episode Terbaru',
                        subtitle:
                            'Tarik ke bawah untuk memeriksa rilis episode terbaru.',
                        buttonLabel: 'Segarkan',
                        onPressed: _refreshLatest,
                      ),
                    )
                  else ...[
                    // Section 1: Card / Premiere EP #1
                    if (premiere != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _PremiereSpotlightCard(
                            anime: premiere,
                            onWatch: (ep) => _openEpisodePlayer(
                              premiere,
                              episodeNumber: ep,
                            ),
                            onDetail: () => _openAnimeDetail(premiere),
                          ),
                        ),
                      ),

                    // Section 2: Update Terbaru (2 side-by-side Video Drop Cards)
                    if (drops.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Update Terbaru',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  Text(
                                    'Hari ini',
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _LatestDropCard(
                                      anime: drops[0],
                                      preferTimeTopRight: false,
                                      onTap: () => _openAnimeDetail(drops[0]),
                                      onWatch: () =>
                                          _openEpisodePlayer(drops[0]),
                                    ),
                                  ),
                                  if (drops.length > 1) ...[
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _LatestDropCard(
                                        anime: drops[1],
                                        preferTimeTopRight: true,
                                        onTap: () => _openAnimeDetail(drops[1]),
                                        onWatch: () =>
                                            _openEpisodePlayer(drops[1]),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Section 3: Episode Sebelumnya (Grouped Card)
                    if (earlier.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Episode Sebelumnya',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: _handleOpenSchedule,
                                    child: const Text(
                                      'Lihat jadwal ›',
                                      style: TextStyle(
                                        color: OmnimeColors.accentBlue,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _GroupedLatestEpisodesCard(
                                items: earlier,
                                onTapAnime: _openAnimeDetail,
                                onWatchAnime: (item) =>
                                    _openEpisodePlayer(item),
                              ),
                            ],
                          ),
                        ),
                      ),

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
                            'Episode Terbaru',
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

/// Spotlight hero card for the newest episode release.
class _PremiereSpotlightCard extends ConsumerWidget {
  const _PremiereSpotlightCard({
    required this.anime,
    required this.onWatch,
    required this.onDetail,
  });

  final AnimeItem anime;
  final ValueChanged<int?> onWatch;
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
    final epNum = anime.currentEpisode ?? detail?.latestEpisodeNumber;
    final epBadgeText =
        (epNum != null && epNum > 0) ? 'BARU · EP $epNum' : 'BARU · ${anime.type}';
    final playLabel =
        (epNum != null && epNum > 0) ? 'Putar EP $epNum' : 'Putar';
    final freshLabel = anime.uploadedAgo?.trim().isNotEmpty == true
        ? anime.uploadedAgo!.trim()
        : 'Baru rilis';
    final metaParts = <String>[
      detail?.type ?? anime.type,
      if (genres.isNotEmpty) genres.take(2).join(', ') else anime.status,
    ];

    return GestureDetector(
      onTap: onDetail,
      child: Container(
        height: 198,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF0E1422),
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
            // Right-aligned artwork spanning 64% width
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.64,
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

            // Horizontal scrim spanning 68% width
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.68,
                heightFactor: 1.0,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0.0, 0.25, 0.62, 1.0],
                        colors: [
                          const Color(0xFF0E1422),
                          const Color(0xFF0E1422).withValues(alpha: 0.95),
                          const Color(0xFF0E1422).withValues(alpha: 0.53),
                          const Color(0xFF0E1422).withValues(alpha: 0.10),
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
              height: 88,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        OmnimeColors.obsidian.withValues(alpha: 0.0),
                        OmnimeColors.obsidian.withValues(alpha: 0.90),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Top Badges Row
            Positioned(
              top: 14,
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
                          color: OmnimeColors.primaryBlue,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Text(
                          epBadgeText,
                          style: const TextStyle(
                            color: OmnimeColors.textPrimary,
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
                        freshLabel,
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

            // Hero Info Stack
            Positioned(
              left: 16,
              right: 110,
              bottom: 14,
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
                  const SizedBox(height: 4),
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
                    viewsCount > 0
                        ? '${formatCompactCount(viewsCount)} ditonton · Sub Indo'
                        : 'Sub Indo HD',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.accentBlue,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 32,
                        child: FilledButton.icon(
                          onPressed: () => onWatch(epNum),
                          style: FilledButton.styleFrom(
                            backgroundColor: OmnimeColors.primaryBlue,
                            foregroundColor: OmnimeColors.textPrimary,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const OmnimePlayIcon(size: 9),
                          label: Text(
                            playLabel,
                            style: const TextStyle(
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
                          height: 32,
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

/// Compact video drop card inside `Update Terbaru`.
class _LatestDropCard extends StatelessWidget {
  const _LatestDropCard({
    required this.anime,
    required this.preferTimeTopRight,
    required this.onTap,
    required this.onWatch,
  });

  final AnimeItem anime;
  final bool preferTimeTopRight;
  final VoidCallback onTap;
  final VoidCallback onWatch;

  @override
  Widget build(BuildContext context) {
    final hasUploadedAgo = anime.uploadedAgo?.trim().isNotEmpty == true;
    final showTimePill = preferTimeTopRight && hasUploadedAgo;
    final metaParts = <String>[
      anime.type,
      if (anime.genres.isNotEmpty)
        anime.genres.take(2).join(', ')
      else
        anime.status,
    ];
    final subText = anime.views > 0
        ? '★ ${anime.displayRating} · ${formatCompactCount(anime.views)} ditonton'
        : 'Sub Indo';

    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 108,
            width: double.infinity,
            decoration: BoxDecoration(
              color: OmnimeColors.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                OmnimeArtwork(
                  imageUrl: anime.bannerUrl ?? anime.posterUrl,
                  assetPath: anime.assetBanner ?? anime.assetPoster,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
                // Bottom Scrim
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 54,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            OmnimeColors.obsidian.withValues(alpha: 0.0),
                            OmnimeColors.obsidian.withValues(alpha: 0.85),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Top-Left EP Pill
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: OmnimeColors.primaryBlue,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                    child: Text(
                      anime.episodeBadge,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        height: 13 / 10,
                      ),
                    ),
                  ),
                ),
                // Top-Right Time or Rating Pill
                Positioned(
                  top: 8,
                  right: 8,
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
                      showTimePill
                          ? anime.uploadedAgo!.trim()
                          : '★ ${anime.displayRating}',
                      style: TextStyle(
                        color: showTimePill
                            ? const Color(0xFFE4EAF6)
                            : OmnimeColors.warningAmber,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        height: 13 / 10.5,
                      ),
                    ),
                  ),
                ),
                // Bottom-Right Quick Play Orb (28x28)
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onWatch,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: OmnimeColors.primaryBlue,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: OmnimePlayIcon(size: 8.5),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  anime.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OmnimeColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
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
                const SizedBox(height: 2),
                Text(
                  subText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OmnimeColors.accentBlue,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Grouped episode rows inside `Episode Sebelumnya`.
class _GroupedLatestEpisodesCard extends StatelessWidget {
  const _GroupedLatestEpisodesCard({
    required this.items,
    required this.onTapAnime,
    required this.onWatchAnime,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onTapAnime;
  final ValueChanged<AnimeItem> onWatchAnime;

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
          final metaParts = <String>[
            anime.type,
            if (anime.uploadedAgo?.trim().isNotEmpty == true)
              anime.uploadedAgo!.trim()
            else
              anime.status,
            if (anime.genres.isNotEmpty) anime.genres.take(2).join(', '),
          ];

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => onTapAnime(anime),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 60,
                        decoration: BoxDecoration(
                          color: OmnimeColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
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
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OmnimeColors.primaryBlue,
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                  child: Text(
                                    anime.episodeBadge,
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      height: 12 / 9.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '★ ${anime.displayRating}',
                                  style: const TextStyle(
                                    color: OmnimeColors.warningAmber,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (anime.views > 0) ...[
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '· ${formatCompactCount(anime.views)} ditonton',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OmnimeColors.textMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onWatchAnime(anime),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22293D),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: const Center(
                            child: OmnimePlayIcon(size: 9),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (index < items.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 70, right: 14),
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

class _LatestStateCard extends StatelessWidget {
  const _LatestStateCard({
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
