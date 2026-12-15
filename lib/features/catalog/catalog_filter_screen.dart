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
import '../search/search_anime_screen.dart';
import 'providers/catalog_providers.dart';

/// Catalog browser screen with dual filter rails, sort controls, 2-column
/// poster grid, infinite pagination, and pull-to-refresh.
class CatalogFilterScreen extends ConsumerStatefulWidget {
  const CatalogFilterScreen({
    super.key,
    this.initialGenre,
    this.initialCategory,
  });

  final String? initialGenre;
  final String? initialCategory;

  @override
  ConsumerState<CatalogFilterScreen> createState() =>
      _CatalogFilterScreenState();
}

class _CatalogFilterScreenState extends ConsumerState<CatalogFilterScreen> {
  static const double _refreshTriggerOffset = 68.0;
  static const List<String> _allGenres = <String>[
    'Action',
    'Adventure',
    'Fantasy',
    'Drama',
    'Sci-Fi',
    'Romance',
    'Thriller',
    'Comedy',
    'Mystery',
    'Supernatural',
    'Horror',
    'Slice of Life',
  ];

  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;

  late CatalogFilterQuery _query;

  @override
  void initState() {
    super.initState();
    final initGenre = widget.initialGenre?.trim();
    final initCat = _parseCategory(widget.initialCategory);
    _query = CatalogFilterQuery(
      genre: (initGenre != null && initGenre.isNotEmpty) ? initGenre : null,
      category: initCat,
    );
  }

  @override
  void dispose() {
    _pullOffset.dispose();
    super.dispose();
  }

  static CatalogCategoryChip? _parseCategory(String? raw) {
    final norm = raw?.trim().toLowerCase();
    if (norm == null || norm.isEmpty) return null;
    for (final chip in CatalogCategoryChip.values) {
      if (chip.label.toLowerCase() == norm) return chip;
    }
    return null;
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

    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    final shouldRefresh = _armedToRefresh && !_manualRefreshing;
    _armedToRefresh = false;
    if (shouldRefresh) {
      _refreshCatalog();
    }
  }

  Future<void> _refreshCatalog() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;

    try {
      await Future.wait<void>([
        ref.read(catalogGridProvider(_query).notifier).forceRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 650)),
      ]);
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _manualRefreshing = false);
      }
    }
  }

  void _toggleGenre(String genre) {
    HapticFeedback.selectionClick();
    setState(() {
      final same = _query.genre?.toLowerCase() == genre.toLowerCase();
      _query = _query.copyWith(genre: () => same ? null : genre);
    });
  }

  void _toggleCategory(CatalogCategoryChip chip) {
    HapticFeedback.selectionClick();
    setState(() {
      final same = _query.category == chip;
      _query = _query.copyWith(category: () => same ? null : chip);
    });
  }

  void _clearAllFilters() {
    HapticFeedback.selectionClick();
    setState(() {
      _query = CatalogFilterQuery(sort: _query.sort);
    });
  }

  void _openSortSheet() {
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
                title: 'Urutkan Katalog',
                subtitle: 'Pilih urutan tampilan daftar anime',
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: 14),
              for (final option in CatalogSortOption.values) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(sheetContext).pop();
                    setState(() => _query = _query.copyWith(sort: option));
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: option == _query.sort
                          ? OmnimeColors.primaryBlue.withValues(alpha: 0.16)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: option == _query.sort
                          ? Border.all(
                              color: OmnimeColors.primaryBlue
                                  .withValues(alpha: 0.45),
                            )
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          option.label,
                          style: TextStyle(
                            color: option == _query.sort
                                ? OmnimeColors.accentBlue
                                : OmnimeColors.textPrimary,
                            fontSize: 14,
                            fontWeight: option == _query.sort
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        if (option == _query.sort)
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

  void _openSearchScreen() {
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

  String _summaryText() {
    final g = _query.genre;
    final c = _query.category;
    if (g != null && c != null) {
      return 'Menampilkan ${c.label} · $g';
    }
    if (g != null) {
      return 'Menampilkan genre $g';
    }
    if (c != null) {
      return 'Menampilkan katalog ${c.label}';
    }
    return 'Menampilkan semua katalog anime';
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final catalogAsync = ref.watch(catalogGridProvider(_query));
    final isLoadingMore = ref.watch(catalogLoadingMoreProvider(_query));

    final catalog = catalogAsync.valueOrNull;
    final rawItems = catalog?.items ?? const <AnimeItem>[];
    final items = filterAndSortCatalogItems(rawItems, _query);
    final hasAnyFilter = _query.genre != null || _query.category != null;

    final secondaryGenres = _allGenres
        .where(
          (g) => _query.genre == null ||
              g.toLowerCase() != _query.genre!.toLowerCase(),
        )
        .toList(growable: false);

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

                  // 1. Primary Filter Rail (Active Genre × + Ongoing, Completed, Donghua, Movie)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 32,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        children: [
                          if (_query.genre != null) ...[
                            _PrimaryFilterChip(
                              label: '${_query.genre} ×',
                              active: true,
                              onTap: () => _toggleGenre(_query.genre!),
                            ),
                            const SizedBox(width: 8),
                          ],
                          for (int i = 0;
                              i < CatalogCategoryChip.values.length;
                              i++) ...[
                            _PrimaryFilterChip(
                              label: _query.category ==
                                      CatalogCategoryChip.values[i]
                                  ? '${CatalogCategoryChip.values[i].label} ×'
                                  : CatalogCategoryChip.values[i].label,
                              active: _query.category ==
                                  CatalogCategoryChip.values[i],
                              onTap: () => _toggleCategory(
                                CatalogCategoryChip.values[i],
                              ),
                            ),
                            if (i < CatalogCategoryChip.values.length - 1)
                              const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SliverToBoxAdapter(child: SizedBox(height: 10)),

                  // 2. Secondary Genre Rail (Adventure, Fantasy, Drama, Sci-Fi, Romance, Thriller...)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 28,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: secondaryGenres.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 7),
                        itemBuilder: (context, index) {
                          final genre = secondaryGenres[index];
                          return GestureDetector(
                            onTap: () => _toggleGenre(genre),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0E1119),
                                borderRadius: BorderRadius.circular(9999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.07),
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  genre,
                                  style: const TextStyle(
                                    color: OmnimeColors.textMuted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // 3. Summary & Sort Row
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              _summaryText(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OmnimeColors.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _openSortSheet,
                            child: Text(
                              '${_query.sort.label} ↕',
                              style: const TextStyle(
                                color: OmnimeColors.accentBlue,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 4. Loading / Error / Empty / 2-Column Catalog Grid
                  if (catalog == null && catalogAsync.isLoading)
                    const SliverToBoxAdapter(
                      child: OmnimeCatalogGridSkeleton(),
                    )
                  else if (catalog == null && catalogAsync.hasError)
                    SliverToBoxAdapter(
                      child: _CatalogStateCard(
                        icon: LucideIcons.wifi_off,
                        title: 'Gagal Memuat Katalog',
                        subtitle:
                            'Periksa koneksi internetmu lalu muat ulang katalog anime.',
                        buttonLabel: 'Muat Ulang',
                        onPressed: _refreshCatalog,
                      ),
                    )
                  else if (items.isEmpty)
                    SliverToBoxAdapter(
                      child: _CatalogStateCard(
                        icon: LucideIcons.sliders_horizontal,
                        title: 'Tidak Ada Judul yang Cocok',
                        subtitle:
                            'Coba kombinasi genre atau kategori lain untuk menemukan tontonan baru.',
                        buttonLabel:
                            hasAnyFilter ? 'Reset Filter' : 'Segarkan',
                        onPressed:
                            hasAnyFilter ? _clearAllFilters : _refreshCatalog,
                      ),
                    )
                  else ...[
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 14,
                          childAspectRatio: 194 / 256,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final anime = items[index];
                            return _CatalogPosterCard(
                              anime: anime,
                              onTap: () => _openAnimeDetail(anime),
                            );
                          },
                          childCount: items.length,
                        ),
                      ),
                    ),

                    // Load More pill
                    if (catalog?.hasNextPage == true || isLoadingMore)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                          child: GestureDetector(
                            onTap: isLoadingMore
                                ? null
                                : () {
                                    HapticFeedback.lightImpact();
                                    ref
                                        .read(
                                          catalogGridProvider(_query).notifier,
                                        )
                                        .loadMore();
                                  },
                            child: Container(
                              height: 44,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: OmnimeColors.surfaceCard,
                                borderRadius: BorderRadius.circular(9999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.094),
                                ),
                              ),
                              child: Center(
                                child: isLoadingMore
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: OmnimeColors.accentBlue,
                                        ),
                                      )
                                    : const Text(
                                        'Muat lebih banyak',
                                        style: TextStyle(
                                          color: OmnimeColors.textPrimary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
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
                            'Katalog & Filter',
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
                        onTap: _openSearchScreen,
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

class _PrimaryFilterChip extends StatelessWidget {
  const _PrimaryFilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: active ? OmnimeColors.primaryBlue : OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(9999),
          border: active
              ? null
              : Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: active
                  ? OmnimeColors.textPrimary
                  : OmnimeColors.textSecondary,
              fontSize: 12,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

/// Poster card inside the catalog grid.
class _CatalogPosterCard extends StatelessWidget {
  const _CatalogPosterCard({
    required this.anime,
    required this.onTap,
  });

  final AnimeItem anime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasRealRating = anime.rating != null &&
        anime.rating!.trim().isNotEmpty &&
        anime.rating!.trim() != '0' &&
        anime.rating!.trim() != '0.0';
    final showCompletedLeft = !hasRealRating && isCatalogCompleted(anime.status);

    final epLabel = (anime.currentEpisode != null && anime.currentEpisode! > 0)
        ? '${anime.currentEpisode} EP'
        : anime.type.toUpperCase();

    final metaParts = <String>[
      anime.type,
      if (anime.genres.isNotEmpty)
        anime.genres.take(2).join(', ')
      else
        anime.status,
    ];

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
            // Full-bleed poster
            ColoredBox(
              color: OmnimeColors.surfaceElevated,
              child: OmnimeArtwork(
                imageUrl: anime.posterUrl ?? anime.bannerUrl,
                assetPath: anime.assetPoster,
                fit: BoxFit.cover,
              ),
            ),

            // Bottom scrim
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.45, 0.74, 1.0],
                    colors: [
                      OmnimeColors.obsidian.withValues(alpha: 0.0),
                      OmnimeColors.obsidian.withValues(alpha: 0.86),
                      OmnimeColors.obsidian.withValues(alpha: 0.98),
                    ],
                  ),
                ),
              ),
            ),

            // Top-Left Score / Status Pill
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
                  showCompletedLeft
                      ? 'Completed'
                      : '★ ${anime.displayRating}',
                  style: TextStyle(
                    color: showCompletedLeft
                        ? const Color(0xFFE4EAF6)
                        : OmnimeColors.warningAmber,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    height: 13 / 10.5,
                  ),
                ),
              ),
            ),

            // Top-Right EP Pill
            Positioned(
              top: 10,
              right: 10,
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
                  epLabel,
                  style: const TextStyle(
                    color: OmnimeColors.textPrimary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    height: 13 / 10,
                  ),
                ),
              ),
            ),

            // Bottom Title & Meta
            Positioned(
              left: 12,
              right: 12,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    anime.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 18 / 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    metaParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFB8C0D0),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      height: 14 / 11,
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

class _CatalogStateCard extends StatelessWidget {
  const _CatalogStateCard({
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
