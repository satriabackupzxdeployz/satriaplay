import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/data/home_cache_store.dart';
import '../../../core/models/anime_models.dart';
import '../../home/providers/home_providers.dart';

enum CatalogCategoryChip {
  ongoing('Ongoing'),
  completed('Completed'),
  donghua('Donghua'),
  movie('Movie');

  const CatalogCategoryChip(this.label);

  final String label;
}

enum CatalogSortOption {
  popular('Terpopuler', 'popular'),
  rating('Rating Tertinggi', 'rating'),
  latest('Terbaru', 'latest'),
  titleAsc('Judul A-Z', 'title');

  const CatalogSortOption(this.label, this.apiKey);

  final String label;
  final String apiKey;
}

class CatalogFilterQuery {
  const CatalogFilterQuery({
    this.genre,
    this.category,
    this.sort = CatalogSortOption.popular,
  });

  final String? genre;
  final CatalogCategoryChip? category;
  final CatalogSortOption sort;

  CatalogFilterQuery copyWith({
    String? Function()? genre,
    CatalogCategoryChip? Function()? category,
    CatalogSortOption? sort,
  }) {
    return CatalogFilterQuery(
      genre: genre != null ? genre() : this.genre,
      category: category != null ? category() : this.category,
      sort: sort ?? this.sort,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CatalogFilterQuery &&
        other.genre == genre &&
        other.category == category &&
        other.sort == sort;
  }

  @override
  int get hashCode => Object.hash(genre, category, sort);
}

final catalogLoadingMoreProvider =
    StateProvider.autoDispose.family<bool, CatalogFilterQuery>((ref, _) => false);

final _catalogAuthUidProvider = Provider<String?>((ref) {
  final streamUid = ref.watch(authStateProvider.select((s) => s.value?.uid));
  return streamUid ?? ref.read(authServiceProvider).currentUser?.uid;
});

bool isCatalogCompleted(String status) {
  final s = status.trim().toLowerCase();
  return s.contains('complet') || s.contains('finish') || s.contains('tamat');
}

List<AnimeItem> filterAndSortCatalogItems(
  List<AnimeItem> source,
  CatalogFilterQuery query,
) {
  final normGenre = query.genre?.trim().toLowerCase();

  final filtered = source.where((item) {
    if (query.category != null) {
      switch (query.category!) {
        case CatalogCategoryChip.ongoing:
          if (isCatalogCompleted(item.status) ||
              item.status.toLowerCase().contains('upcoming')) {
            return false;
          }
          break;
        case CatalogCategoryChip.completed:
          if (!isCatalogCompleted(item.status)) return false;
          break;
        case CatalogCategoryChip.donghua:
          final isDonghua = item.origin?.toLowerCase().contains('china') ==
                  true ||
              item.origin?.toLowerCase().contains('donghua') == true ||
              item.type.toLowerCase() == 'ona';
          if (!isDonghua) return false;
          break;
        case CatalogCategoryChip.movie:
          if (!item.type.toLowerCase().contains('movie')) return false;
          break;
      }
    }

    if (normGenre != null && normGenre.isNotEmpty) {
      final target = normGenre.replaceAll('-', '').replaceAll(' ', '');
      final hit = item.genres.any((g) {
        final norm = g.toLowerCase().replaceAll('-', '').replaceAll(' ', '');
        return norm == target ||
            norm.contains(target) ||
            (target == 'scifi' && norm.contains('sciencefiction'));
      });
      if (!hit) return false;
    }

    return true;
  }).toList();

  switch (query.sort) {
    case CatalogSortOption.popular:
      filtered.sort((a, b) => b.views.compareTo(a.views));
      break;
    case CatalogSortOption.rating:
      filtered.sort((a, b) {
        final sb = double.tryParse(b.rating?.trim() ?? '') ?? 0.0;
        final sa = double.tryParse(a.rating?.trim() ?? '') ?? 0.0;
        final byScore = sb.compareTo(sa);
        if (byScore != 0) return byScore;
        return b.views.compareTo(a.views);
      });
      break;
    case CatalogSortOption.latest:
      // Preserve API latest ordering when fetched from /anime/latest
      break;
    case CatalogSortOption.titleAsc:
      filtered.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
      break;
  }

  return filtered;
}

/// Paginated catalog controller for `12 / Katalog & Filter - Omnime`.
class CatalogGridNotifier
    extends AutoDisposeFamilyAsyncNotifier<MoviesCatalogData, CatalogFilterQuery> {
  static const int _perPage = 24;

  bool _loadingMore = false;

  @override
  FutureOr<MoviesCatalogData> build(CatalogFilterQuery arg) async {
    final uid = ref.watch(_catalogAuthUidProvider);
    if (uid == null) {
      return _seedCatalog(arg);
    }

    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final fresh = await repo.fetchFilteredCatalogPage(
        genre: arg.genre,
        category: arg.category?.label,
        sort: arg.sort.apiKey,
        page: 1,
        perPage: _perPage,
      );
      if (fresh.items.isNotEmpty) {
        return fresh;
      }
      return _localCachedCatalog(arg);
    } catch (_) {
      return _localCachedCatalog(arg);
    }
  }

  Future<void> forceRefresh() async {
    final uid = ref.read(_catalogAuthUidProvider);
    if (uid == null) {
      state = AsyncData<MoviesCatalogData>(_seedCatalog(arg));
      return;
    }

    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final fresh = await repo.fetchFilteredCatalogPage(
        genre: arg.genre,
        category: arg.category?.label,
        sort: arg.sort.apiKey,
        page: 1,
        perPage: _perPage,
      );
      if (fresh.items.isNotEmpty) {
        state = AsyncData<MoviesCatalogData>(fresh);
      }
    } catch (error, stackTrace) {
      if (!state.hasValue) {
        state = AsyncError<MoviesCatalogData>(error, stackTrace);
      }
    }
  }

  Future<void> loadMore() async {
    final uid = ref.read(_catalogAuthUidProvider);
    final current = state.valueOrNull;
    if (uid == null ||
        current == null ||
        !current.hasNextPage ||
        _loadingMore) {
      return;
    }

    _loadingMore = true;
    ref.read(catalogLoadingMoreProvider(arg).notifier).state = true;
    try {
      final nextPage = current.currentPage + 1;
      final repo = ref.read(omnifyRepositoryProvider);
      final pageData = await repo.fetchFilteredCatalogPage(
        genre: arg.genre,
        category: arg.category?.label,
        sort: arg.sort.apiKey,
        page: nextPage,
        perPage: _perPage,
      );
      final merged = _mergeUnique(current.items, pageData.items);
      final addedAny = merged.length > current.items.length;
      state = AsyncData<MoviesCatalogData>(
        MoviesCatalogData(
          items: merged,
          currentPage: nextPage,
          totalItems: pageData.totalItems > merged.length
              ? pageData.totalItems
              : merged.length,
          hasNextPage: addedAny && pageData.hasNextPage,
          isLiveData: true,
        ),
      );
    } catch (_) {
    } finally {
      _loadingMore = false;
      ref.read(catalogLoadingMoreProvider(arg).notifier).state = false;
    }
  }

  MoviesCatalogData _localCachedCatalog(CatalogFilterQuery query) {
    final home = HomeCacheStore.memoryHome?.data;
    final seed = HomeFeedData.seedFallback();
    final combined = _mergeUnique(
      <AnimeItem>[
        if (home != null) ...[
          ...home.trendingWeekly,
          ...home.latestEpisodes,
          ...home.donghua,
          ...home.movies,
          ...home.upcoming,
        ],
        ...?HomeCacheStore.memoryMovies?.data.items,
        ...?HomeCacheStore.memoryDonghua?.data.items,
        ...?HomeCacheStore.memoryLatest?.data.items,
      ],
      <AnimeItem>[
        ...seed.trendingWeekly,
        ...seed.latestEpisodes,
        ...seed.donghua,
        ...seed.movies,
        ...seed.upcoming,
      ],
    );
    return MoviesCatalogData(
      items: combined,
      currentPage: 1,
      totalItems: combined.length,
      hasNextPage: false,
      isLiveData: home != null,
    );
  }

  MoviesCatalogData _seedCatalog(CatalogFilterQuery query) {
    final seed = HomeFeedData.seedFallback();
    final combined = _mergeUnique(
      <AnimeItem>[
        ...seed.trendingWeekly,
        ...seed.latestEpisodes,
        ...seed.donghua,
        ...seed.movies,
        ...seed.upcoming,
      ],
      const <AnimeItem>[],
    );
    return MoviesCatalogData(
      items: combined,
      currentPage: 1,
      totalItems: combined.length,
      hasNextPage: false,
      isLiveData: false,
    );
  }

  static List<AnimeItem> _mergeUnique(
    List<AnimeItem> primary,
    List<AnimeItem> secondary,
  ) {
    final seen = <String>{};
    final out = <AnimeItem>[];
    for (final item in [...primary, ...secondary]) {
      final key = item.id.isNotEmpty ? item.id : item.title.toLowerCase();
      if (seen.add(key)) out.add(item);
    }
    return out;
  }
}

final catalogGridProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogGridNotifier, MoviesCatalogData, CatalogFilterQuery>(
  CatalogGridNotifier.new,
);
