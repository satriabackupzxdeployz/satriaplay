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
import 'providers/donghua_providers.dart';

/// Donghua catalog screen with status tabs, featured spotlight card, 3-column
/// curated shelf, filterable alphabetical list, infinite scroll, and pull-to-refresh.
class DonghuaCatalogScreen extends ConsumerStatefulWidget {
  const DonghuaCatalogScreen({super.key});

  @override
  ConsumerState<DonghuaCatalogScreen> createState() =>
      _DonghuaCatalogScreenState();
}

class _DonghuaCatalogScreenState extends ConsumerState<DonghuaCatalogScreen> {
  static const double _refreshTriggerOffset = 68.0;

  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;
  int _lastAutoLoadPage = -1;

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
      ref.read(donghuaCatalogProvider.notifier).loadMore();
    }

    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    final shouldRefresh = _armedToRefresh && !_manualRefreshing;
    _armedToRefresh = false;
    if (shouldRefresh) {
      _refreshDonghua();
    }
  }

  Future<void> _refreshDonghua() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;
    _lastAutoLoadPage = -1;

    try {
      await Future.wait<void>([
        ref.read(donghuaCatalogProvider.notifier).forceRefresh(),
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

  void _openFilterSheet(List<AnimeItem> allItems) {
    HapticFeedback.lightImpact();

    final genresSet = <String>{};
    for (final item in allItems) {
      for (final g in item.genres) {
        final trimmed = g.trim();
        if (trimmed.isNotEmpty) genresSet.add(trimmed);
      }
    }
    final availableGenres = <String>[
      'Semua',
      ...genresSet.toList()..sort(),
    ];

    var draftSort = ref.read(selectedDonghuaSortProvider);
    var draftGenre = ref.read(selectedDonghuaGenreProvider);
    if (!availableGenres.contains(draftGenre)) {
      draftGenre = 'Semua';
    }

    showOmnimeGlassSheet<void>(
      context: context,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final hasChanges = draftSort != DonghuaSortOption.featured ||
                draftGenre != 'Semua';
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const OmnimeGlassSheetGrabber(),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Expanded(
                        child: Text(
                          'Filter & Urutkan',
                          style: TextStyle(
                            color: OmnimeColors.textPrimary,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      if (hasChanges) ...[
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setSheetState(() {
                              draftSort = DonghuaSortOption.featured;
                              draftGenre = 'Semua';
                            });
                          },
                          child: const Text(
                            'Reset',
                            style: TextStyle(
                              color: OmnimeColors.accentBlue,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      GestureDetector(
                        onTap: () => Navigator.of(sheetContext).pop(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: const Text(
                            'Tutup',
                            style: TextStyle(
                              color: OmnimeColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Urutkan',
                    style: TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: DonghuaSortOption.values.map((option) {
                      final active = option == draftSort;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setSheetState(() => draftSort = option);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? OmnimeColors.primaryBlue
                                : Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(
                              color: active
                                  ? OmnimeColors.primaryBlue
                                  : Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: Text(
                            option.label,
                            style: TextStyle(
                              color: active
                                  ? OmnimeColors.textPrimary
                                  : OmnimeColors.textSecondary,
                              fontSize: 12.5,
                              fontWeight:
                                  active ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }).toList(growable: false),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Genre',
                    style: TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 168),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: availableGenres.map((genre) {
                          final active = genre == draftGenre;
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setSheetState(() => draftGenre = genre);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? OmnimeColors.primaryBlue
                                    : Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(9999),
                                border: Border.all(
                                  color: active
                                      ? OmnimeColors.primaryBlue
                                      : Colors.white.withValues(alpha: 0.10),
                                ),
                              ),
                              child: Text(
                                genre,
                                style: TextStyle(
                                  color: active
                                      ? OmnimeColors.textPrimary
                                      : OmnimeColors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: active
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          );
                        }).toList(growable: false),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        ref.read(selectedDonghuaSortProvider.notifier).state =
                            draftSort;
                        ref.read(selectedDonghuaGenreProvider.notifier).state =
                            draftGenre;
                        Navigator.of(sheetContext).pop();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: OmnimeColors.primaryBlue,
                        foregroundColor: OmnimeColors.textPrimary,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Terapkan Filter',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<AnimeItem> _applyFilters({
    required List<AnimeItem> source,
    required DonghuaStatusFilter status,
    required DonghuaSortOption sort,
    required String genre,
  }) {
    final filtered = source.where((item) {
      final completed = _isCompletedStatus(item.status);
      if (status == DonghuaStatusFilter.ongoing && completed) return false;
      if (status == DonghuaStatusFilter.completed && !completed) return false;

      if (genre != 'Semua') {
        final target = genre.toLowerCase();
        final matchedGenre = item.genres.any(
          (g) => g.trim().toLowerCase() == target,
        );
        if (!matchedGenre) return false;
      }
      return true;
    }).toList();

    switch (sort) {
      case DonghuaSortOption.featured:
        break;
      case DonghuaSortOption.rating:
        filtered.sort((a, b) {
          final scoreB = double.tryParse(b.rating?.trim() ?? '') ?? 0.0;
          final scoreA = double.tryParse(a.rating?.trim() ?? '') ?? 0.0;
          return scoreB.compareTo(scoreA);
        });
        break;
      case DonghuaSortOption.views:
        filtered.sort((a, b) => b.views.compareTo(a.views));
        break;
    }

    return filtered;
  }

  void _maybeAutoLoadForFilteredTab({
    required MoviesCatalogData? catalog,
    required DonghuaStatusFilter status,
    required int filteredCount,
    required bool isLoadingMore,
  }) {
    if (catalog == null ||
        !catalog.hasNextPage ||
        isLoadingMore ||
        status == DonghuaStatusFilter.all) {
      return;
    }
    if (filteredCount < 4 && _lastAutoLoadPage != catalog.currentPage) {
      _lastAutoLoadPage = catalog.currentPage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(donghuaCatalogProvider.notifier).loadMore();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final selectedStatus = ref.watch(selectedDonghuaStatusProvider);
    final selectedSort = ref.watch(selectedDonghuaSortProvider);
    final selectedGenre = ref.watch(selectedDonghuaGenreProvider);
    final catalogAsync = ref.watch(donghuaCatalogProvider);
    final isLoadingMore = ref.watch(donghuaLoadingMoreProvider);

    final catalog = catalogAsync.valueOrNull;
    final allItems = catalog?.items ?? const <AnimeItem>[];
    final filtered = _applyFilters(
      source: allItems,
      status: selectedStatus,
      sort: selectedSort,
      genre: selectedGenre,
    );

    _maybeAutoLoadForFilteredTab(
      catalog: catalog,
      status: selectedStatus,
      filteredCount: filtered.length,
      isLoadingMore: isLoadingMore,
    );

    final hasCustomFilter =
        selectedSort != DonghuaSortOption.featured || selectedGenre != 'Semua';
    final featured = filtered.isNotEmpty ? filtered.first : null;
    final List<AnimeItem> shelf;
    final List<AnimeItem> rest;
    if (filtered.length >= 5) {
      shelf = filtered.skip(1).take(3).toList(growable: false);
      rest = filtered.skip(4).toList(growable: false);
    } else if (filtered.length > 1) {
      shelf = const <AnimeItem>[];
      rest = filtered.skip(1).toList(growable: false);
    } else {
      shelf = const <AnimeItem>[];
      rest = const <AnimeItem>[];
    }

    final metaSubtitle = hasCustomFilter
        ? <String>[
            if (selectedGenre != 'Semua') selectedGenre,
            if (selectedSort != DonghuaSortOption.featured) selectedSort.label,
            '${filtered.length} judul',
          ].join(' · ')
        : selectedStatus.subtitle;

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
                  // Top clearance below pinned Top Nav Bar
                  SliverToBoxAdapter(
                    child: SizedBox(height: topInset + 64),
                  ),

                  // 1. iOS Segmented Status Control (Semua | Ongoing | Tamat)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                      child: _DonghuaStatusControl(
                        selected: selectedStatus,
                        onSelect: (status) {
                          if (status == selectedStatus) return;
                          HapticFeedback.selectionClick();
                          _lastAutoLoadPage = -1;
                          ref
                              .read(selectedDonghuaStatusProvider.notifier)
                              .state = status;
                        },
                      ),
                    ),
                  ),

                  // 2. Loading / Error / Empty / Full Catalog
                  if (catalog == null && catalogAsync.isLoading)
                    const SliverToBoxAdapter(
                      child: OmnimeDonghuaBodySkeleton(),
                    )
                  else if (catalog == null && catalogAsync.hasError)
                    SliverToBoxAdapter(
                      child: _DonghuaStateCard(
                        icon: LucideIcons.wifi_off,
                        title: 'Gagal Memuat Katalog Donghua',
                        subtitle:
                            'Periksa koneksi internetmu lalu muat ulang daftar donghua.',
                        buttonLabel: 'Muat Ulang',
                        onPressed: _refreshDonghua,
                      ),
                    )
                  else if (filtered.isEmpty)
                    SliverToBoxAdapter(
                      child: _DonghuaStateCard(
                        icon: LucideIcons.clapperboard,
                        title: hasCustomFilter
                            ? 'Tidak Ada Donghua yang Cocok'
                            : 'Belum Ada Donghua ${selectedStatus.tabLabel}',
                        subtitle: hasCustomFilter
                            ? 'Coba ubah genre atau reset filter untuk melihat seluruh katalog donghua.'
                            : 'Belum ada judul donghua untuk kategori ${selectedStatus.tabLabel} saat ini.',
                        buttonLabel: hasCustomFilter
                            ? 'Reset Filter'
                            : 'Lihat Semua',
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          if (hasCustomFilter) {
                            ref
                                .read(selectedDonghuaSortProvider.notifier)
                                .state = DonghuaSortOption.featured;
                            ref
                                .read(selectedDonghuaGenreProvider.notifier)
                                .state = 'Semua';
                          } else {
                            ref
                                .read(selectedDonghuaStatusProvider.notifier)
                                .state = DonghuaStatusFilter.all;
                          }
                        },
                      ),
                    )
                  else ...[
                    // Meta Info Bar
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                metaSubtitle,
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
                              selectedStatus.tagLabel,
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

                    // Section 1: Card / Donghua Unggulan
                    if (featured != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _DonghuaFeaturedCard(
                            anime: featured,
                            onWatch: () => _openAnimeDetail(featured),
                            onDetail: () => _openAnimeDetail(featured),
                          ),
                        ),
                      ),

                    // Section 2: Donghua Pilihan (3-Column Poster Shelf)
                    if (shelf.isNotEmpty)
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
                                    'Donghua Pilihan',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  Text(
                                    'Populer',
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
                                children: List<Widget>.generate(3, (index) {
                                  final hasItem = index < shelf.length;
                                  return Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        left: index == 0 ? 0 : 5.5,
                                        right: index == 2 ? 0 : 5.5,
                                      ),
                                      child: hasItem
                                          ? _DonghuaPosterCard(
                                              anime: shelf[index],
                                              onTap: () => _openAnimeDetail(
                                                shelf[index],
                                              ),
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Section 3: Semua Donghua (Grouped List + Filter ›)
                    if (rest.isNotEmpty || hasCustomFilter)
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
                                    'Semua Donghua',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => _openFilterSheet(allItems),
                                    child: Text(
                                      hasCustomFilter
                                          ? 'Filter · Aktif ›'
                                          : 'Filter ›',
                                      style: const TextStyle(
                                        color: OmnimeColors.accentBlue,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (rest.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                _GroupedDonghuaListCard(
                                  items: rest,
                                  onTapAnime: _openAnimeDetail,
                                ),
                              ],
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
                            'Katalog Donghua',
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

bool _isCompletedStatus(String status) {
  final normalized = status.trim().toLowerCase();
  return normalized.contains('complet') ||
      normalized.contains('finish') ||
      normalized.contains('tamat');
}

String _displayStatusLabel(String status) {
  return _isCompletedStatus(status) ? 'Tamat' : 'Ongoing';
}

/// Three-slot status segmented control (`Semua`, `Ongoing`, `Tamat`).
class _DonghuaStatusControl extends StatelessWidget {
  const _DonghuaStatusControl({
    required this.selected,
    required this.onSelect,
  });

  final DonghuaStatusFilter selected;
  final ValueChanged<DonghuaStatusFilter> onSelect;

  @override
  Widget build(BuildContext context) {
    const statuses = DonghuaStatusFilter.values;
    final selectedIndex =
        statuses.indexOf(selected).clamp(0, statuses.length - 1);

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
          final slotWidth = constraints.maxWidth / statuses.length;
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
                children: statuses.map((status) {
                  final active = status == selected;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(status),
                      child: Center(
                        child: Text(
                          status.tabLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: active
                                ? OmnimeColors.textPrimary
                                : OmnimeColors.textMuted,
                            fontSize: 12.5,
                            fontWeight:
                                active ? FontWeight.w600 : FontWeight.w500,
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

/// Featured horizontal spotlight card for top donghua picks.
class _DonghuaFeaturedCard extends ConsumerWidget {
  const _DonghuaFeaturedCard({
    required this.anime,
    required this.onWatch,
    required this.onDetail,
  });

  final AnimeItem anime;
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

    final artworkUrl = detail?.bannerUrl ??
        anime.bannerUrl ??
        detail?.posterUrl ??
        anime.posterUrl;
    final rating = detail?.displayRating ?? anime.displayRating;
    final viewsCount = (detail?.views ?? 0) > 0 ? detail!.views : anime.views;
    final genres = (detail != null && detail.genres.isNotEmpty)
        ? detail.genres
        : anime.genres;
    final statusLabel = _displayStatusLabel(detail?.status ?? anime.status);
    final typeLabel = detail?.type ?? anime.type;
    final metaParts = <String>[
      typeLabel,
      if (genres.isNotEmpty) genres.take(2).join(', ') else statusLabel,
    ];

    return GestureDetector(
      onTap: onDetail,
      child: Container(
        height: 196,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF101522),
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

            // Horizontal Scrim (68% width)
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
                        stops: const [0.0, 0.24, 0.62, 1.0],
                        colors: [
                          const Color(0xFF101522),
                          const Color(0xFF101522).withValues(alpha: 0.95),
                          const Color(0xFF101522).withValues(alpha: 0.53),
                          const Color(0xFF101522).withValues(alpha: 0.10),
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
                        child: const Text(
                          'POPULER',
                          style: TextStyle(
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
                  Container(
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
                      statusLabel,
                      style: const TextStyle(
                        color: Color(0xFFE4EAF6),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        height: 14 / 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Left Info Stack
            Positioned(
              left: 16,
              right: 108,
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
                          onPressed: onWatch,
                          style: FilledButton.styleFrom(
                            backgroundColor: OmnimeColors.primaryBlue,
                            foregroundColor: OmnimeColors.textPrimary,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const OmnimePlayIcon(size: 9),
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

/// 3-column poster card inside `Donghua Pilihan`.
class _DonghuaPosterCard extends StatelessWidget {
  const _DonghuaPosterCard({
    required this.anime,
    required this.onTap,
  });

  final AnimeItem anime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final statusLabel = _displayStatusLabel(anime.status);
    final firstGenre =
        anime.genres.isNotEmpty ? anime.genres.first : statusLabel;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 126 / 162,
            child: Container(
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
                    imageUrl: anime.posterUrl ?? anime.bannerUrl,
                    assetPath: anime.assetPoster,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  ),
                  // Bottom Scrim (54px)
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
                              OmnimeColors.obsidian.withValues(alpha: 0.86),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Top-Left Rating Pill
                  Positioned(
                    top: 7,
                    left: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.obsidian.withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        '★ ${anime.displayRating}',
                        style: const TextStyle(
                          color: OmnimeColors.warningAmber,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          height: 12 / 10,
                        ),
                      ),
                    ),
                  ),
                  // Bottom-Left Status Tag (radius 6)
                  Positioned(
                    left: 7,
                    bottom: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.obsidian.withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        statusLabel,
                        style: const TextStyle(
                          color: Color(0xFFE4EAF6),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          height: 12 / 9.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${anime.type} · $firstGenre',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OmnimeColors.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w400,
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

/// Grouped list card inside `Semua Donghua`.
class _GroupedDonghuaListCard extends StatelessWidget {
  const _GroupedDonghuaListCard({
    required this.items,
    required this.onTapAnime,
  });

  final List<AnimeItem> items;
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
          final statusLabel = _displayStatusLabel(anime.status);
          final epCount = anime.currentEpisode;
          final metaParts = <String>[
            anime.type,
            if (epCount != null && epCount > 0) 'EP $epCount',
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
                        width: 46,
                        height: 64,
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
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1C202E),
                                    borderRadius: BorderRadius.circular(9999),
                                    border: Border.all(
                                      color: Colors.white
                                          .withValues(alpha: 0.08),
                                    ),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: const TextStyle(
                                      color: Color(0xFFD6DCEB),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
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
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    anime.views > 0
                                        ? '· ${formatCompactCount(anime.views)} ditonton'
                                        : '· Sub Indo',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: anime.views > 0
                                          ? OmnimeColors.accentBlue
                                          : OmnimeColors.textMuted,
                                      fontSize: 11,
                                      fontWeight: anime.views > 0
                                          ? FontWeight.w500
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        LucideIcons.chevron_right,
                        size: 16,
                        color: OmnimeColors.textSubtle,
                      ),
                    ],
                  ),
                ),
              ),
              if (index < items.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 72, right: 14),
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

class _DonghuaStateCard extends StatelessWidget {
  const _DonghuaStateCard({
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
