import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_service.dart';
import '../../core/models/anime_models.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_icons.dart';
import '../../core/widgets/omnime_refresh_pill.dart';
import '../../core/widgets/omnime_shimmer.dart';
import '../../core/widgets/omnime_toast.dart';
import '../detail/anime_detail_screen.dart';
import '../detail/providers/anime_detail_provider.dart';
import '../profile/providers/profile_providers.dart';
import 'providers/movies_providers.dart';

/// Anime movies catalog screen backed by `GET /anime/movies` pagination,
/// genre segmented control, spotlight hero card, top-ranked list, and 2-column grid.
class MoviesView extends ConsumerStatefulWidget {
  const MoviesView({super.key});

  @override
  ConsumerState<MoviesView> createState() => _MoviesViewState();
}

class _MoviesViewState extends ConsumerState<MoviesView> {
  static const List<String> _genres = <String>[
    'Semua',
    'Action',
    'Drama',
    'Thriller',
    'Sci-Fi',
  ];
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

    // Smooth infinite-scroll pagination near bottom
    if (notification is ScrollUpdateNotification &&
        metrics.maxScrollExtent > 0 &&
        pixels >= metrics.maxScrollExtent - 380) {
      ref.read(moviesCatalogProvider.notifier).loadMore();
    }

    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    final shouldRefresh = _armedToRefresh && !_manualRefreshing;
    _armedToRefresh = false;
    if (shouldRefresh) {
      _refreshMovies();
    }
  }

  Future<void> _refreshMovies() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;

    try {
      await Future.wait<void>([
        ref.read(moviesCatalogProvider.notifier).forceRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 650)),
      ]);
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _manualRefreshing = false);
      }
    }
  }

  void _selectGenre(String genre) {
    final current = ref.read(selectedMovieGenreProvider);
    if (current == genre) return;
    HapticFeedback.selectionClick();
    ref.read(selectedMovieGenreProvider.notifier).state = genre;

    // If the chosen genre has few or no items on page 1 and more pages exist,
    // eagerly load the next page in background.
    if (genre != 'Semua') {
      final catalog = ref.read(moviesCatalogProvider).valueOrNull;
      if (catalog != null && catalog.hasNextPage) {
        final matches = _filterByGenre(catalog.items, genre);
        if (matches.length < 4) {
          ref.read(moviesCatalogProvider.notifier).loadMore();
        }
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

  static bool _matchesGenre(AnimeItem item, String genre) {
    if (genre == 'Semua') return true;
    final target = genre.toLowerCase().replaceAll('-', '').replaceAll(' ', '');
    for (final g in item.genres) {
      final norm = g.toLowerCase().replaceAll('-', '').replaceAll(' ', '');
      if (norm == target || norm.contains(target)) {
        return true;
      }
      if (target == 'scifi' && norm.contains('sciencefiction')) {
        return true;
      }
    }
    return false;
  }

  static List<AnimeItem> _filterByGenre(List<AnimeItem> items, String genre) {
    if (genre == 'Semua') return items;
    return items.where((item) => _matchesGenre(item, genre)).toList();
  }

  /// Splits movies into Spotlight (1), Top Viewed (#1 & #2 by views), and
  /// remaining Catalog Grid without duplicating items across sections.
  static _MoviesLayoutBuckets _partitionMovies(List<AnimeItem> source) {
    if (source.isEmpty) {
      return const _MoviesLayoutBuckets(
        spotlight: null,
        topRanked: <AnimeItem>[],
        catalog: <AnimeItem>[],
      );
    }

    // 1. Spotlight: pick the first high-priority movie (featured from API order)
    final spotlight = source.first;
    final remainingAfterSpotlight = source.skip(1).toList();

    // 2. Paling Banyak Ditonton (#1 & #2): highest views from remaining when we
    // have enough movies to populate both Top Ranked and Catalog cleanly.
    List<AnimeItem> topRanked = const <AnimeItem>[];
    List<AnimeItem> catalog = remainingAfterSpotlight;

    if (remainingAfterSpotlight.length >= 3) {
      final byViews = [...remainingAfterSpotlight]
        ..sort((a, b) => b.views.compareTo(a.views));
      topRanked = byViews.take(2).toList(growable: false);
      final topIds = topRanked
          .map((e) => e.id.isNotEmpty ? e.id : e.title.toLowerCase())
          .toSet();
      catalog = remainingAfterSpotlight
          .where(
            (e) => !topIds.contains(
              e.id.isNotEmpty ? e.id : e.title.toLowerCase(),
            ),
          )
          .toList(growable: false);
    } else if (remainingAfterSpotlight.isNotEmpty) {
      topRanked = remainingAfterSpotlight.take(2).toList(growable: false);
      catalog = remainingAfterSpotlight.skip(2).toList(growable: false);
    }

    return _MoviesLayoutBuckets(
      spotlight: spotlight,
      topRanked: topRanked,
      catalog: catalog,
    );
  }

  String _subtitleFor({
    required AsyncValue<MoviesCatalogData> catalogAsync,
    required String selectedGenre,
    required List<AnimeItem> filteredItems,
  }) {
    final catalog = catalogAsync.valueOrNull;
    const noun = 'anime movie';
    if (catalogAsync.isLoading && !_manualRefreshing) {
      return 'Memuat katalog $noun...';
    }
    if (selectedGenre != 'Semua') {
      return '${filteredItems.length} $noun $selectedGenre · Sub Indo';
    }
    final total = catalog?.totalItems ?? filteredItems.length;
    if (total >= 50) {
      return '50+ $noun · Sub Indo';
    }
    if (total > 0) {
      final suffix = (catalog?.hasNextPage == true) ? '+' : '';
      return '$total$suffix $noun · Sub Indo';
    }
    return 'Katalog $noun pilihan · Sub Indo';
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final selectedGenre = ref.watch(selectedMovieGenreProvider);
    final catalogAsync = ref.watch(moviesCatalogProvider);
    final isLoadingMore = ref.watch(moviesLoadingMoreProvider);

    final catalog = catalogAsync.valueOrNull;
    final allItems = catalog?.items ?? const <AnimeItem>[];
    final filteredItems = _filterByGenre(allItems, selectedGenre);
    final buckets = _partitionMovies(filteredItems);
    final subtitle = _subtitleFor(
      catalogAsync: catalogAsync,
      selectedGenre: selectedGenre,
      filteredItems: filteredItems,
    );

    return Listener(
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
                // 1. Header & Genre Segmented Control
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, topInset + 18, 20, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Anime Movie',
                          style: TextStyle(
                            color: OmnimeColors.textPrimary,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            height: 31 / 26,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: OmnimeColors.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            height: 18 / 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _GenreSegmentedControl(
                          genres: _genres,
                          selectedGenre: selectedGenre,
                          onSelect: _selectGenre,
                        ),
                      ],
                    ),
                  ),
                ),

                // 2. Loading / Error / Empty / Full Content
                if (catalogAsync.isLoading && !_manualRefreshing)
                  const SliverToBoxAdapter(
                    child: OmnimeMoviesBodySkeleton(),
                  )
                else if (catalog == null && catalogAsync.hasError)
                  SliverToBoxAdapter(
                    child: _MoviesStateCard(
                      icon: LucideIcons.wifi_off,
                      title: 'Gagal Memuat Anime Movie',
                      subtitle:
                          'Periksa koneksi internetmu lalu coba muat ulang katalog film.',
                      buttonLabel: 'Muat Ulang',
                      onPressed: _refreshMovies,
                    ),
                  )
                else if (filteredItems.isEmpty)
                  SliverToBoxAdapter(
                    child: _MoviesStateCard(
                      icon: LucideIcons.film,
                      title: selectedGenre == 'Semua'
                          ? 'Belum Ada Katalog Movie'
                          : 'Belum Ada Film $selectedGenre',
                      subtitle: selectedGenre == 'Semua'
                          ? 'Tarik ke bawah untuk menyegarkan daftar film terbaru.'
                          : 'Belum ada film bergenre $selectedGenre pada halaman yang dimuat.',
                      buttonLabel: selectedGenre == 'Semua'
                          ? 'Segarkan'
                          : 'Tampilkan Semua',
                      onPressed: selectedGenre == 'Semua'
                          ? _refreshMovies
                          : () => _selectGenre('Semua'),
                    ),
                  )
                else ...[
                  // Section 2: Cinema Spotlight Card
                  if (buckets.spotlight != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _CinemaSpotlightCard(
                          movie: buckets.spotlight!,
                          onOpenDetail: () =>
                              _openAnimeDetail(buckets.spotlight!),
                        ),
                      ),
                    ),

                  // Section 3: Paling Banyak Ditonton (#1 & #2 Grouped Ranked Card)
                  if (buckets.topRanked.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _MoviesSectionHeader(
                              title: 'Paling Banyak Ditonton',
                              subtitle: 'Urutan tayangan tertinggi di SatriaPlay',
                            ),
                            const SizedBox(height: 12),
                            _GroupedRankedMoviesCard(
                              movies: buckets.topRanked,
                              onTapMovie: _openAnimeDetail,
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Section 4: Katalog Movie Pilihan (2-Column Grid)
                  if (buckets.catalog.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
                        child: _MoviesSectionHeader(
                          title: 'Katalog Movie Pilihan',
                          subtitle: selectedGenre == 'Semua'
                              ? 'Film populer & klasik terbaik'
                              : 'Film $selectedGenre pilihan untukmu',
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 194 / 262,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final movie = buckets.catalog[index];
                            return _MoviePosterCard(
                              movie: movie,
                              onTap: () => _openAnimeDetail(movie),
                            );
                          },
                          childCount: buckets.catalog.length,
                        ),
                      ),
                    ),
                  ],

                  // Infinite-scroll loading footer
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

                // Bottom breathing room above floating Liquid Glass dock
                SliverToBoxAdapter(
                  child: SizedBox(height: bottomInset + 114),
                ),
              ],
            ),

            // Top status bar scroll fade
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topInset + 22,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        OmnimeColors.obsidian,
                        OmnimeColors.obsidian.withValues(alpha: 0.72),
                        OmnimeColors.obsidian.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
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
    );
  }
}

class _MoviesLayoutBuckets {
  const _MoviesLayoutBuckets({
    required this.spotlight,
    required this.topRanked,
    required this.catalog,
  });

  final AnimeItem? spotlight;
  final List<AnimeItem> topRanked;
  final List<AnimeItem> catalog;
}

class _MoviesSectionHeader extends StatelessWidget {
  const _MoviesSectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: OmnimeColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            height: 23 / 18,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            color: OmnimeColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w400,
            height: 16 / 12,
          ),
        ),
      ],
    );
  }
}

/// 5-slot genre filter control (`Semua`, `Action`, `Drama`, `Thriller`, `Sci-Fi`).
class _GenreSegmentedControl extends StatelessWidget {
  const _GenreSegmentedControl({
    required this.genres,
    required this.selectedGenre,
    required this.onSelect,
  });

  final List<String> genres;
  final String selectedGenre;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final selectedIndex = genres.indexOf(selectedGenre).clamp(0, genres.length - 1);

    return Container(
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: OmnimeColors.surfaceCard,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / genres.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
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
                children: genres.map((genre) {
                  final active = genre == selectedGenre;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(genre),
                      child: Center(
                        child: Text(
                          genre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: active
                                ? OmnimeColors.textPrimary
                                : OmnimeColors.textMuted,
                            fontSize: 12,
                            fontWeight:
                                active ? FontWeight.w600 : FontWeight.w500,
                            height: 16 / 12,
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

/// Widescreen spotlight card that upgrades artwork via `animeDetailProvider`
/// and renders inner border via `foregroundDecoration` so it sits above the image.
class _CinemaSpotlightCard extends ConsumerWidget {
  const _CinemaSpotlightCard({
    required this.movie,
    required this.onOpenDetail,
  });

  final AnimeItem movie;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(
      animeDetailProvider(
        AnimeDetailArgs(animeId: movie.id, seedItem: movie),
      ),
    );
    final detail = detailAsync.valueOrNull;
    final isSaved = ref.watch(isAnimeSavedProvider(movie.id));
    final user = ref.watch(authStateProvider).value ??
        ref.read(authServiceProvider).currentUser;

    final bannerUrl =
        detail?.bannerUrl ?? movie.bannerUrl ?? detail?.posterUrl ?? movie.posterUrl;
    final rating = detail?.displayRating ?? movie.displayRating;
    final viewsCount = (detail?.views ?? 0) > 0 ? detail!.views : movie.views;
    final genres = (detail != null && detail.genres.isNotEmpty)
        ? detail.genres
        : movie.genres;
    final metaLine = genres.isNotEmpty
        ? 'Movie · ${genres.take(3).join(', ')} · Sub Indo'
        : 'Movie · Sub Indo';

    return GestureDetector(
      onTap: onOpenDetail,
      child: Container(
        height: 244,
        width: double.infinity,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(20),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.10),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Full-bleed widescreen movie artwork
            OmnimeArtwork(
              imageUrl: bannerUrl,
              assetPath: detail?.assetBanner ??
                  movie.assetBanner ??
                  movie.assetPoster,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),

            // Cinema gradient scrim
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.42, 0.68, 1.0],
                    colors: [
                      OmnimeColors.obsidian.withValues(alpha: 0.22),
                      OmnimeColors.obsidian.withValues(alpha: 0.08),
                      OmnimeColors.obsidian.withValues(alpha: 0.77),
                      OmnimeColors.obsidian.withValues(alpha: 0.98),
                    ],
                  ),
                ),
              ),
            ),

            // Top Badges Row (Featured Amber Pill + Views Pill)
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: OmnimeColors.warningAmber,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                    child: Text(
                      'Movie Pilihan · ★ $rating',
                      style: const TextStyle(
                        color: OmnimeColors.obsidian,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        height: 14 / 11,
                      ),
                    ),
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

            // Bottom Copy & CTA Row
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    detail?.title ?? movie.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      height: 25 / 20,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    metaLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFB8C0D0),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 16 / 12,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 40,
                          child: FilledButton.icon(
                            onPressed: onOpenDetail,
                            style: FilledButton.styleFrom(
                              backgroundColor: OmnimeColors.primaryBlue,
                              foregroundColor: OmnimeColors.textPrimary,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                            ),
                            icon: const OmnimePlayIcon(size: 11),
                            label: const Text(
                              'Tonton Movie',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                height: 16 / 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // iOS 26 Liquid Glass Save CTA synced live to Firestore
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
                                  detail?.toAnimeItem() ?? movie,
                                );
                            if (context.mounted) {
                              showOmnimeToast(
                                context,
                                message: saved
                                    ? 'Disimpan ke Daftar Tersimpan'
                                    : 'Dihapus dari Daftar Tersimpan',
                                subtitle: movie.title,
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
                          height: 40,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            showShadow: false,
                            blurSigma: 8,
                            tintAlpha: isSaved ? 0.36 : 0.30,
                            tintColor: const Color(0x4D12141F),
                            borderWidth: 1.25,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isSaved
                                      ? LucideIcons.bookmark_check
                                      : LucideIcons.bookmark,
                                  size: 14,
                                  color: OmnimeColors.textPrimary,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  isSaved ? 'Tersimpan' : 'Simpan',
                                  style: const TextStyle(
                                    color: OmnimeColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    height: 16 / 13,
                                  ),
                                ),
                              ],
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

/// Grouped ranked rows (#1 and #2) with right-edge poster fade for `Paling Banyak Ditonton`.
class _GroupedRankedMoviesCard extends StatelessWidget {
  const _GroupedRankedMoviesCard({
    required this.movies,
    required this.onTapMovie,
  });

  final List<AnimeItem> movies;
  final ValueChanged<AnimeItem> onTapMovie;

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
        children: List<Widget>.generate(movies.length, (index) {
          final movie = movies[index];
          final rank = index + 1;
          final isFirst = rank == 1;
          final genresText = movie.genres.isNotEmpty
              ? movie.genres.take(3).join(' · ')
              : 'Anime Movie';

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => onTapMovie(movie),
                child: SizedBox(
                  height: 92,
                  child: Row(
                    children: [
                      // Left 90x92 Poster Wrap with Poster Edge Dissolve
                      SizedBox(
                        width: 90,
                        height: 92,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(
                              color: OmnimeColors.surfaceElevated,
                              child: OmnimeArtwork(
                                imageUrl: movie.posterUrl ?? movie.bannerUrl,
                                assetPath: movie.assetPoster,
                                fit: BoxFit.cover,
                              ),
                            ),
                            // Left-to-right dissolve seamlessly into #131620 card body
                            IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    stops: const [0.0, 0.45, 0.80, 1.0],
                                    colors: [
                                      OmnimeColors.surfaceCard
                                          .withValues(alpha: 0.0),
                                      OmnimeColors.surfaceCard
                                          .withValues(alpha: 0.50),
                                      OmnimeColors.surfaceCard
                                          .withValues(alpha: 0.92),
                                      OmnimeColors.surfaceCard,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            // Rank Badge (#1 Amber / #2 Dark)
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isFirst
                                      ? OmnimeColors.warningAmber
                                      : OmnimeColors.obsidian
                                          .withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(6),
                                  border: isFirst
                                      ? null
                                      : Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.20),
                                        ),
                                ),
                                child: Text(
                                  '#$rank',
                                  style: TextStyle(
                                    color: isFirst
                                        ? OmnimeColors.obsidian
                                        : OmnimeColors.textPrimary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    height: 12 / 10,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 2),
                      // Center Info Stack
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              movie.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OmnimeColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                height: 18 / 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              genresText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OmnimeColors.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                height: 16 / 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(
                                  '★ ${movie.displayRating}',
                                  style: const TextStyle(
                                    color: OmnimeColors.warningAmber,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    height: 15 / 11,
                                  ),
                                ),
                                if (movie.views > 0) ...[
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${formatCompactCount(movie.views)} ditonton',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFFB8C0D0),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        height: 15 / 11,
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
                      // Right 34x34 Play Button
                      Container(
                        width: 34,
                        height: 34,
                        margin: const EdgeInsets.only(right: 14),
                        decoration: BoxDecoration(
                          color: isFirst
                              ? OmnimeColors.primaryBlue
                              : OmnimeColors.surfaceElevated,
                          shape: BoxShape.circle,
                          border: isFirst
                              ? null
                              : Border.all(
                                  color: Colors.white.withValues(alpha: 0.10),
                                ),
                        ),
                        child: const Center(
                          child: OmnimePlayIcon(size: 10),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (index < movies.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 92, right: 14),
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

/// Poster card inside `Katalog Movie Pilihan`.
class _MoviePosterCard extends StatelessWidget {
  const _MoviePosterCard({
    required this.movie,
    required this.onTap,
  });

  final AnimeItem movie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primaryGenre =
        movie.genres.isNotEmpty ? movie.genres.first : 'Movie';
    final metaLine = movie.views > 0
        ? '$primaryGenre · ${formatCompactCount(movie.views)}'
        : '$primaryGenre · Sub Indo';

    return GestureDetector(
      onTap: onTap,
      child: Container(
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
        child: Stack(
          fit: StackFit.expand,
          children: [
            OmnimeArtwork(
              imageUrl: movie.posterUrl ?? movie.bannerUrl,
              assetPath: movie.assetPoster,
              fit: BoxFit.cover,
            ),
            // Bottom scrim
            Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: 0.55,
                widthFactor: 1.0,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.62, 1.0],
                        colors: [
                          OmnimeColors.obsidian.withValues(alpha: 0.0),
                          OmnimeColors.obsidian.withValues(alpha: 0.85),
                          OmnimeColors.obsidian.withValues(alpha: 0.98),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Top-Left Rating Pill
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: OmnimeColors.obsidian.withValues(alpha: 0.80),
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Text(
                  '★ ${movie.displayRating}',
                  style: const TextStyle(
                    color: OmnimeColors.warningAmber,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 14 / 11,
                  ),
                ),
              ),
            ),
            // Bottom Info
            Positioned(
              left: 12,
              right: 12,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    movie.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      height: 18 / 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    metaLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFB8C0D0),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      height: 15 / 11,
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

class _MoviesStateCard extends StatelessWidget {
  const _MoviesStateCard({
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
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: OmnimeColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Icon(
                icon,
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
                fontSize: 16,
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
