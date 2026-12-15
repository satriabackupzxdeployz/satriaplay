import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/omnify_repository.dart';
import '../../core/models/anime_models.dart';
import '../../core/models/user_profile_models.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_refresh_pill.dart';
import '../../core/widgets/omnime_shimmer.dart';
import '../catalog/catalog_filter_screen.dart';
import '../detail/anime_detail_screen.dart';
import '../home/providers/home_providers.dart';
import '../player/stream_player_screen.dart';
import '../profile/providers/profile_providers.dart';
import 'providers/search_providers.dart';

part 'widgets/search_cards.dart';

/// Search screen handling discovery, instant suggestions, and filtered results.
class SearchAnimeScreen extends ConsumerStatefulWidget {
  const SearchAnimeScreen({
    super.key,
    this.initialQuery,
    this.initialGenre,
  });

  final String? initialQuery;
  final String? initialGenre;

  @override
  ConsumerState<SearchAnimeScreen> createState() => _SearchAnimeScreenState();
}

class _SearchAnimeScreenState extends ConsumerState<SearchAnimeScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late final AnimationController _cancelController;
  late final CurvedAnimation _cancelCurve;

  Timer? _debounce;
  String _rawQuery = '';
  String _debouncedQuery = '';
  String? _activeGenre;
  bool _isSubmitted = false;
  bool _isFocused = false;
  SearchResultFilter _selectedFilter = SearchResultFilter.all;

  static const double _refreshTriggerOffset = 68.0;
  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;

  static const List<_GenreTileSpec> _genreTiles = <_GenreTileSpec>[
    _GenreTileSpec(
      label: 'Action',
      subtitle: 'Pertarungan',
      fallbackAsset: 'assets/images/home/trending_2.jpg',
    ),
    _GenreTileSpec(
      label: 'Movie',
      subtitle: 'Layar lebar',
      fallbackAsset: 'assets/images/collage/c_1.jpg',
    ),
    _GenreTileSpec(
      label: 'Fantasy',
      subtitle: 'Sihir & dunia',
      fallbackAsset: 'assets/images/home/trending_1.jpg',
    ),
    _GenreTileSpec(
      label: 'Romance',
      subtitle: 'Kisah cinta',
      fallbackAsset: 'assets/images/collage/c_9.jpg',
    ),
    _GenreTileSpec(
      label: 'Mystery',
      subtitle: 'Teka-teki',
      fallbackAsset: 'assets/images/collage/c_5.jpg',
    ),
    _GenreTileSpec(
      label: 'Thriller',
      subtitle: 'Tegang',
      fallbackAsset: 'assets/images/collage/c_4.jpg',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _cancelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _cancelCurve = CurvedAnimation(
      parent: _cancelController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeOutCubic,
    );
    _focusNode.addListener(_handleFocusChange);

    final initGenre = widget.initialGenre?.trim();
    final initQuery = widget.initialQuery?.trim();
    if (initGenre != null && initGenre.isNotEmpty) {
      _activeGenre = initGenre;
      _rawQuery = initGenre;
      _debouncedQuery = initGenre;
      _controller.text = initGenre;
      _isSubmitted = true;
      if (initGenre.toLowerCase() == 'movie') {
        _selectedFilter = SearchResultFilter.movie;
      }
    } else if (initQuery != null && initQuery.isNotEmpty) {
      _rawQuery = initQuery;
      _debouncedQuery = initQuery;
      _controller.text = initQuery;
      _isSubmitted = true;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    _cancelCurve.dispose();
    _cancelController.dispose();
    _pullOffset.dispose();
    _controller.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final pixels = notification.metrics.pixels;
    final pull = pixels < 0 ? -pixels : 0.0;
    if (_pullOffset.value != pull) {
      _pullOffset.value = pull;
    }
    if (_manualRefreshing) return false;
    if (_isPointerDown) {
      if (!_armedToRefresh && pull >= _refreshTriggerOffset) {
        _armedToRefresh = true;
        unawaited(HapticFeedback.mediumImpact());
      } else if (_armedToRefresh && pull < _refreshTriggerOffset * 0.72) {
        _armedToRefresh = false;
      }
    }
    if (notification is ScrollEndNotification &&
        !_isPointerDown &&
        pull <= 1.0) {
      _armedToRefresh = false;
    }
    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    if (_armedToRefresh && !_manualRefreshing) {
      _armedToRefresh = false;
      unawaited(_refreshSearch());
    }
  }

  Future<void> _refreshSearch() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    unawaited(HapticFeedback.lightImpact());
    try {
      final trimmedRaw = _rawQuery.trim();
      final isTypingMode = !_isSubmitted && trimmedRaw.isNotEmpty;
      final isDebouncePending = isTypingMode && _debouncedQuery != trimmedRaw;
      final isResultsMode =
          _isSubmitted && (trimmedRaw.isNotEmpty || _activeGenre != null);
      final resultsRequest = SearchQueryRequest(
        query: _debouncedQuery.isNotEmpty ? _debouncedQuery : trimmedRaw,
        genre: _activeGenre,
      );
      final minHold = Future<void>.delayed(const Duration(milliseconds: 650));

      if (isTypingMode && !isDebouncePending && _debouncedQuery.isNotEmpty) {
        ref.invalidate(searchSuggestionsProvider(_debouncedQuery));
        await Future.wait<void>([
          minHold,
          ref
              .read(searchSuggestionsProvider(_debouncedQuery).future)
              .then<void>((_) {}, onError: (Object _) {}),
        ]);
      } else if (isResultsMode) {
        final currentResults =
            ref.read(searchResultsProvider(resultsRequest)).valueOrNull ??
                const <AnimeItem>[];
        final filtered = _applyResultFilter(currentResults, _selectedFilter);
        ref.invalidate(searchResultsProvider(resultsRequest));
        if (filtered.isNotEmpty && filtered.first.id.isNotEmpty) {
          OmnifyRepository.invalidateSimilarCache(filtered.first.id);
          ref.invalidate(searchSimilarProvider(filtered.first.id));
        }
        await Future.wait<void>([
          minHold,
          ref
              .read(searchResultsProvider(resultsRequest).future)
              .then<void>((_) {}, onError: (Object _) {}),
        ]);
      } else {
        await Future.wait<void>([
          minHold,
          ref
              .read(homeFeedProvider.notifier)
              .forceRefresh()
              .then<void>((_) {}, onError: (Object _) {}),
        ]);
      }
    } finally {
      if (mounted) {
        setState(() => _manualRefreshing = false);
      }
      _pullOffset.value = 0.0;
    }
  }

  void _syncCancelAnimation() {
    final shouldShow = _isFocused && !_isSubmitted;
    if (shouldShow) {
      _cancelController.forward();
    } else {
      _cancelController.reverse();
    }
  }

  void _handleFocusChange() {
    if (!mounted) return;
    setState(() => _isFocused = _focusNode.hasFocus);
    _syncCancelAnimation();
  }

  void _onQueryChanged(String value) {
    setState(() {
      _rawQuery = value;
      _activeGenre = null;
      _isSubmitted = false;
      _selectedFilter = SearchResultFilter.all;
    });
    _syncCancelAnimation();
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() => _debouncedQuery = '');
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 240), () {
      if (!mounted) return;
      setState(() => _debouncedQuery = trimmed);
    });
  }

  void _submitSearch(String raw, {String? genre}) {
    final cleaned = raw.trim();
    final cleanedGenre = genre?.trim();
    if (cleaned.isEmpty && (cleanedGenre == null || cleanedGenre.isEmpty)) {
      return;
    }

    _debounce?.cancel();
    HapticFeedback.lightImpact();
    _focusNode.unfocus();

    final displayText = cleaned.isNotEmpty ? cleaned : cleanedGenre!;
    _controller.value = TextEditingValue(
      text: displayText,
      selection: TextSelection.collapsed(offset: displayText.length),
    );

    if (cleanedGenre == null || cleanedGenre.isEmpty) {
      ref.read(recentSearchesProvider.notifier).addQuery(displayText);
    }

    final targetReq = SearchQueryRequest(
      query: displayText,
      genre: cleanedGenre,
    );
    ref.invalidate(searchResultsProvider(targetReq));

    setState(() {
      _rawQuery = displayText;
      _debouncedQuery = displayText;
      _activeGenre = cleanedGenre;
      _isSubmitted = true;
      _selectedFilter = (cleanedGenre?.toLowerCase() == 'movie')
          ? SearchResultFilter.movie
          : SearchResultFilter.all;
    });
    _syncCancelAnimation();
  }

  void _clearSearch({bool unfocus = false}) {
    _debounce?.cancel();
    HapticFeedback.selectionClick();
    _controller.clear();
    if (unfocus) _focusNode.unfocus();
    setState(() {
      _rawQuery = '';
      _debouncedQuery = '';
      _activeGenre = null;
      _isSubmitted = false;
      _selectedFilter = SearchResultFilter.all;
    });
    _syncCancelAnimation();
  }

  void _openAnimeDetail(AnimeItem item, {bool recordHistory = false}) {
    if (item.id.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    if (recordHistory) {
      ref.read(recentSearchesProvider.notifier).addQuery(item.title);
    }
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

  void _openPlayer(AnimeItem item) {
    if (item.id.trim().isEmpty) return;
    final continueItems = ref.read(continueWatchingProvider).valueOrNull ??
        const <WatchProgressEntry>[];
    openAnimePlayback(context, item, continueList: continueItems);
  }

  List<AnimeItem> _applyResultFilter(
    List<AnimeItem> source,
    SearchResultFilter filter,
  ) {
    final copy = [...source];
    switch (filter) {
      case SearchResultFilter.all:
        return copy;
      case SearchResultFilter.movie:
        return copy
            .where((e) => e.type.toLowerCase().contains('movie'))
            .toList(growable: false);
      case SearchResultFilter.ona:
        return copy
            .where((e) => e.type.toLowerCase().contains('ona'))
            .toList(growable: false);
      case SearchResultFilter.tv:
        return copy
            .where((e) => e.type.toLowerCase() == 'tv')
            .toList(growable: false);
      case SearchResultFilter.topRated:
        copy.sort((a, b) {
          final scoreB = double.tryParse(b.rating?.trim() ?? '') ?? 0.0;
          final scoreA = double.tryParse(a.rating?.trim() ?? '') ?? 0.0;
          return scoreB.compareTo(scoreA);
        });
        return copy;
    }
  }

  List<AnimeItem> _buildSimilarItems({
    required List<AnimeItem> results,
    required List<AnimeItem> pool,
  }) {
    if (results.isEmpty) return const <AnimeItem>[];
    final resultIds = results
        .map((e) => e.id.isNotEmpty ? e.id : e.title.toLowerCase())
        .toSet();
    final targetGenres = <String>{};
    for (final item in results.take(3)) {
      for (final g in item.genres) {
        final norm = g.trim().toLowerCase();
        if (norm.isNotEmpty) targetGenres.add(norm);
      }
    }

    final scored = <({AnimeItem item, int overlap})>[];
    for (final candidate in pool) {
      final key =
          candidate.id.isNotEmpty ? candidate.id : candidate.title.toLowerCase();
      if (resultIds.contains(key)) continue;
      final overlap = candidate.genres
          .where((g) => targetGenres.contains(g.trim().toLowerCase()))
          .length;
      if (overlap > 0) {
        scored.add((item: candidate, overlap: overlap));
      }
    }

    scored.sort((a, b) {
      final byOverlap = b.overlap.compareTo(a.overlap);
      if (byOverlap != 0) return byOverlap;
      return b.item.views.compareTo(a.item.views);
    });

    final minOverlap = targetGenres.length >= 2 ? 2 : 1;
    final strictMatches = scored
        .where((e) => e.overlap >= minOverlap)
        .toList(growable: false);
    final chosen = strictMatches.isNotEmpty ? strictMatches : scored;

    return chosen.take(4).map((e) => e.item).toList(growable: false);
  }

  AnimeItem? _findArtworkItemForGenre(String genre, List<AnimeItem> pool) {
    final g = genre.toLowerCase();
    for (final item in pool) {
      if (g == 'movie' && item.type.toLowerCase().contains('movie')) {
        return item;
      }
      if (item.genres.any((x) => x.toLowerCase().contains(g))) {
        return item;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final recentSearches = ref.watch(recentSearchesProvider);
    final localPool = ref.watch(searchLocalCatalogPoolProvider);
    final homeFeed = ref.watch(homeFeedProvider).valueOrNull;
    ref.watch(continueWatchingProvider);

    final popularList = (homeFeed != null && homeFeed.trendingWeekly.isNotEmpty)
        ? homeFeed.trendingWeekly.take(4).toList(growable: false)
        : localPool.take(4).toList(growable: false);

    final trimmedRaw = _rawQuery.trim();
    final isTypingMode = !_isSubmitted && trimmedRaw.isNotEmpty;
    final isResultsMode =
        _isSubmitted && (trimmedRaw.isNotEmpty || _activeGenre != null);

    final isDebouncePending =
        isTypingMode && _debouncedQuery != trimmedRaw;
    final suggestAsync = (isTypingMode && !isDebouncePending && _debouncedQuery.isNotEmpty)
        ? ref.watch(searchSuggestionsProvider(_debouncedQuery))
        : null;
    final isLoadingSuggestions = isTypingMode &&
        (isDebouncePending ||
            suggestAsync == null ||
            suggestAsync.isLoading ||
            !suggestAsync.hasValue);
    final suggestData =
        suggestAsync?.valueOrNull ?? const SearchSuggestionsData();

    final resultsRequest = SearchQueryRequest(
      query: _debouncedQuery.isNotEmpty ? _debouncedQuery : trimmedRaw,
      genre: _activeGenre,
    );
    final AsyncValue<List<AnimeItem>>? remoteAsync =
        isResultsMode ? ref.watch(searchResultsProvider(resultsRequest)) : null;
    final isFetchingResults = isResultsMode &&
        (remoteAsync == null ||
            remoteAsync.isLoading ||
            !remoteAsync.hasValue);

    final effectiveResults =
        remoteAsync?.valueOrNull ?? const <AnimeItem>[];

    final filteredResults = isResultsMode
        ? _applyResultFilter(effectiveResults, _selectedFilter)
        : const <AnimeItem>[];

    final firstResultId =
        filteredResults.isNotEmpty ? filteredResults.first.id : '';
    final syncCachedSimilar = (isResultsMode && firstResultId.isNotEmpty)
        ? OmnifyRepository.cachedSimilar(firstResultId)
        : null;
    final similarAsync = (isResultsMode && firstResultId.isNotEmpty)
        ? ref.watch(searchSimilarProvider(firstResultId))
        : null;
    final isLoadingSimilar = isResultsMode &&
        firstResultId.isNotEmpty &&
        syncCachedSimilar == null &&
        similarAsync != null &&
        (similarAsync.isLoading || !similarAsync.hasValue);

    final remoteSimilar =
        similarAsync?.valueOrNull ?? syncCachedSimilar ?? const <AnimeItem>[];
    final resultIds = filteredResults.map((e) => e.id).toSet();
    final similarIds = <String>{};
    final similarItems = <AnimeItem>[];

    // Wait for remote recommendations before falling back to local genre matches.
    if (!isLoadingSimilar) {
      final candidateSource = remoteSimilar.isNotEmpty
          ? remoteSimilar
          : (isResultsMode
              ? _buildSimilarItems(results: filteredResults, pool: localPool)
              : const <AnimeItem>[]);
      for (final item in candidateSource) {
        final key = item.id.isNotEmpty ? item.id : item.title.toLowerCase();
        if (!resultIds.contains(item.id) && similarIds.add(key)) {
          similarItems.add(item);
        }
        if (similarItems.length >= 4) break;
      }
    }

    final primarySimilarGenres = filteredResults.isNotEmpty &&
            filteredResults.first.genres.isNotEmpty
        ? filteredResults.first.genres.take(2).join(' & ')
        : 'Populer';

    return Scaffold(
      backgroundColor: OmnimeColors.obsidian,
      resizeToAvoidBottomInset: false,
      body: Listener(
        onPointerDown: (_) => _isPointerDown = true,
        onPointerUp: (_) => _handlePointerUpOrCancel(),
        onPointerCancel: (_) => _handlePointerUpOrCancel(),
        child: NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: Stack(
            children: [
              CustomScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: SizedBox(height: topInset + 70),
                  ),
                  if (isTypingMode) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Saran Pencarian',
                                  style: TextStyle(
                                    color: OmnimeColors.textMuted,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (isLoadingSuggestions)
                                  const Text(
                                    'Memuat saran...',
                                    style: TextStyle(
                                      color: OmnimeColors.accentBlue,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (isLoadingSuggestions)
                              const OmnimeSearchSuggestSkeleton()
                            else ...[
                              if (suggestData.animeItems.isNotEmpty) ...[
                                for (final item
                                    in suggestData.animeItems.take(4)) ...[
                                  _InstantSuggestionRow(
                                    anime: item,
                                    onTap: () => _openAnimeDetail(
                                      item,
                                      recordHistory: true,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                              ] else if (suggestData.keywordChips.isNotEmpty) ...[
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: suggestData.keywordChips
                                      .take(5)
                                      .map((kw) {
                                    return GestureDetector(
                                      onTap: () => _submitSearch(kw),
                                      child: Container(
                                        height: 32,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: OmnimeColors.surfaceCard,
                                          borderRadius:
                                              BorderRadius.circular(9999),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.09),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              LucideIcons.search,
                                              size: 12,
                                              color: OmnimeColors.accentBlue,
                                            ),
                                            const SizedBox(width: 6),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                maxWidth: 190,
                                              ),
                                              child: Text(
                                                kw,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color:
                                                      OmnimeColors.textSecondary,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(growable: false),
                                ),
                                const SizedBox(height: 12),
                              ],
                              const SizedBox(height: 2),
                              _SeeAllSearchResultsButton(
                                query: trimmedRaw,
                                onTap: () => _submitSearch(trimmedRaw),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ] else if (isResultsMode) ...[
                    if (isFetchingResults)
                      const SliverToBoxAdapter(
                        child: OmnimeSearchResultsSkeleton(),
                      )
                    else ...[
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            itemCount: SearchResultFilter.values.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final filter = SearchResultFilter.values[index];
                              final active = filter == _selectedFilter;
                              final countForChip = filter ==
                                      SearchResultFilter.all
                                  ? effectiveResults.length
                                  : (filter == _selectedFilter
                                      ? filteredResults.length
                                      : null);
                              final chipText = (active &&
                                      countForChip != null &&
                                      countForChip > 0)
                                  ? '${filter.label} ($countForChip)'
                                  : filter.label;

                              return GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedFilter = filter);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? OmnimeColors.primaryBlue
                                        : OmnimeColors.surfaceCard,
                                    borderRadius: BorderRadius.circular(9999),
                                    border: Border.all(
                                      color: active
                                          ? OmnimeColors.primaryBlue
                                          : Colors.white
                                              .withValues(alpha: 0.10),
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      chipText,
                                      style: TextStyle(
                                        color: active
                                            ? OmnimeColors.textPrimary
                                            : OmnimeColors.textSecondary,
                                        fontSize: 12.5,
                                        fontWeight: active
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  _activeGenre != null
                                      ? '${filteredResults.length} hasil $_activeGenre'
                                      : '${filteredResults.length} hasil untuk "$trimmedRaw"',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OmnimeColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _selectedFilter == SearchResultFilter.topRated
                                    ? 'Skor tertinggi'
                                    : 'Paling relevan',
                                style: const TextStyle(
                                  color: OmnimeColors.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (filteredResults.isEmpty)
                        SliverToBoxAdapter(
                          child: _SearchEmptyStateCard(
                            query: _activeGenre ?? trimmedRaw,
                            hasTypeFilter:
                                _selectedFilter != SearchResultFilter.all,
                            onReset: () {
                              if (_selectedFilter != SearchResultFilter.all) {
                                setState(
                                  () =>
                                      _selectedFilter = SearchResultFilter.all,
                                );
                              } else {
                                _clearSearch();
                                _focusNode.requestFocus();
                              }
                            },
                          ),
                        )
                      else ...[
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final item = filteredResults[index];
                                return Padding(
                                  padding: EdgeInsets.only(
                                    bottom: index == filteredResults.length - 1
                                        ? 0
                                        : 10,
                                  ),
                                  child: _SearchResultCard(
                                    anime: item,
                                    onTap: () => _openAnimeDetail(item),
                                    onWatch: () => _openPlayer(item),
                                  ),
                                );
                              },
                              childCount: filteredResults.length,
                            ),
                          ),
                        ),
                        if (isLoadingSimilar || similarItems.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Serupa dengan pencarianmu',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Rekomendasi genre $primarySimilarGenres',
                                    style: const TextStyle(
                                      color: OmnimeColors.textMuted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  if (isLoadingSimilar)
                                    const _SimilarCardsSkeleton()
                                  else
                                    for (int i = 0;
                                        i < similarItems.length;
                                        i++) ...[
                                      _SearchResultCard(
                                        anime: similarItems[i],
                                        onTap: () =>
                                            _openAnimeDetail(similarItems[i]),
                                        onWatch: () =>
                                            _openPlayer(similarItems[i]),
                                      ),
                                      if (i < similarItems.length - 1)
                                        const SizedBox(height: 10),
                                    ],
                                ],
                              ),
                            ),
                          ),
                      ],
                    ],
                  ] else ...[
                    if (recentSearches.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Pencarian Terakhir',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      ref
                                          .read(recentSearchesProvider.notifier)
                                          .clearAll();
                                    },
                                    child: const Text(
                                      'Hapus',
                                      style: TextStyle(
                                        color: OmnimeColors.textMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: recentSearches.map((term) {
                                  return GestureDetector(
                                    onTap: () => _submitSearch(term),
                                    child: Container(
                                      height: 34,
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        0,
                                        13,
                                        0,
                                      ),
                                      decoration: BoxDecoration(
                                        color: OmnimeColors.surfaceCard,
                                        borderRadius:
                                            BorderRadius.circular(9999),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.09),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            LucideIcons.clock,
                                            size: 12,
                                            color: OmnimeColors.textMuted,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            term,
                                            style: const TextStyle(
                                              color: Color(0xFFB8C0D0),
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(growable: false),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (popularList.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Paling Banyak Dicari',
                                style: TextStyle(
                                  color: OmnimeColors.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Populer di SatriaPlay minggu ini',
                                style: TextStyle(
                                  color: OmnimeColors.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                              const SizedBox(height: 12),
                              for (int i = 0; i < popularList.length; i++) ...[
                                _PopularSearchCard(
                                  anime: popularList[i],
                                  onTap: () =>
                                      _openAnimeDetail(popularList[i]),
                                ),
                                if (i < popularList.length - 1)
                                  const SizedBox(height: 10),
                              ],
                            ],
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Jelajahi Genre',
                                  style: TextStyle(
                                    color: OmnimeColors.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    final router = GoRouter.maybeOf(context);
                                    if (router != null) {
                                      router.push('/catalog');
                                    } else {
                                      Navigator.of(context).push<void>(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              const CatalogFilterScreen(),
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text(
                                    'Katalog & Filter ›',
                                    style: TextStyle(
                                      color: OmnimeColors.accentBlue,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Pilih genre favoritmu',
                              style: TextStyle(
                                color: OmnimeColors.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 12),
                            for (int row = 0;
                                row < _genreTiles.length;
                                row += 2) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: _GenreExploreCard(
                                      spec: _genreTiles[row],
                                      matchedAnime: _findArtworkItemForGenre(
                                        _genreTiles[row].label,
                                        localPool,
                                      ),
                                      onTap: () => _submitSearch(
                                        _genreTiles[row].label,
                                        genre: _genreTiles[row].label,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: (row + 1 < _genreTiles.length)
                                        ? _GenreExploreCard(
                                            spec: _genreTiles[row + 1],
                                            matchedAnime:
                                                _findArtworkItemForGenre(
                                              _genreTiles[row + 1].label,
                                              localPool,
                                            ),
                                            onTap: () => _submitSearch(
                                              _genreTiles[row + 1].label,
                                              genre: _genreTiles[row + 1].label,
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                              if (row + 2 < _genreTiles.length)
                                const SizedBox(height: 10),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  SliverToBoxAdapter(
                    child: SizedBox(height: bottomInset + 36),
                  ),
                ],
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topInset + 66,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.82, 1.0],
                        colors: [
                          OmnimeColors.obsidian,
                          OmnimeColors.obsidian.withValues(alpha: 0.96),
                          OmnimeColors.obsidian.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              OmnimeRefreshGlassPill(
                pullOffsetListenable: _pullOffset,
                triggerOffset: _refreshTriggerOffset,
                isRefreshing: _manualRefreshing,
                topOffsetExtra: 52.0,
              ),
              Positioned(
                top: topInset + 10,
                left: 20,
                right: 20,
                height: 44,
                child: Row(
                  children: [
                    RepaintBoundary(
                      child: GestureDetector(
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
                          width: 44,
                          height: 44,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            showShadow: false,
                            blurSigma: 4.5,
                            tintAlpha: 0.26,
                            borderWidth: 1.25,
                            enableRefractionShader: false,
                            child: const Center(
                              child: Icon(
                                LucideIcons.chevron_left,
                                size: 20,
                                color: OmnimeColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: LiquidGlassSurface(
                          borderRadius: BorderRadius.circular(9999),
                          showShadow: false,
                          blurSigma: 4.5,
                          tintAlpha: 0.26,
                          borderWidth: _isFocused ? 1.4 : 1.25,
                          enableRefractionShader: false,
                          padding: const EdgeInsets.only(left: 15, right: 8),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.search,
                                size: 17,
                                color: _isFocused
                                    ? OmnimeColors.accentBlue
                                    : OmnimeColors.textSecondary,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: TextField(
                                  controller: _controller,
                                  focusNode: _focusNode,
                                  textInputAction: TextInputAction.search,
                                  onChanged: _onQueryChanged,
                                  onSubmitted: _submitSearch,
                                  style: const TextStyle(
                                    color: OmnimeColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  cursorColor: OmnimeColors.accentBlue,
                                  decoration: const InputDecoration(
                                    hintText: 'Cari judul anime, genre...',
                                    hintStyle: TextStyle(
                                      color: OmnimeColors.textMuted,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w400,
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 160),
                                transitionBuilder: (child, anim) =>
                                    ScaleTransition(
                                  scale: anim,
                                  child:
                                      FadeTransition(opacity: anim, child: child),
                                ),
                                child: _rawQuery.isNotEmpty
                                    ? GestureDetector(
                                        key: const ValueKey<String>(
                                          'clear_btn',
                                        ),
                                        onTap: _clearSearch,
                                        child: Container(
                                          width: 26,
                                          height: 26,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.14),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Center(
                                            child: Icon(
                                              LucideIcons.x,
                                              size: 13,
                                              color: OmnimeColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(
                                        key: ValueKey<String>('no_clear'),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizeTransition(
                      sizeFactor: _cancelCurve,
                      axis: Axis.horizontal,
                      alignment: Alignment.centerLeft,
                      child: FadeTransition(
                        opacity: _cancelCurve,
                        child: RepaintBoundary(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: GestureDetector(
                              onTap: () => _clearSearch(unfocus: true),
                              child: Container(
                                height: 44,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(9999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.24),
                                    width: 1.15,
                                  ),
                                  gradient: LinearGradient(
                                    begin: const Alignment(-0.25, -1.0),
                                    end: const Alignment(0.25, 1.0),
                                    colors: [
                                      Colors.white.withValues(alpha: 0.14),
                                      const Color(0xFF161B2A)
                                          .withValues(alpha: 0.84),
                                      const Color(0xFF7CB2FF)
                                          .withValues(alpha: 0.12),
                                    ],
                                  ),
                                ),
                                child: const Center(
                                  child: Text(
                                    'Batal',
                                    softWrap: false,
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
