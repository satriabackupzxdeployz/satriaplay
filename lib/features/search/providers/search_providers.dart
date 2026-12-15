import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/data/home_cache_store.dart';
import '../../../core/data/omnify_repository.dart';
import '../../../core/models/anime_models.dart';
import '../../home/providers/home_providers.dart';

enum SearchResultFilter {
  all('Semua'),
  movie('Movie'),
  ona('ONA'),
  tv('TV'),
  topRated('Skor Tertinggi');

  const SearchResultFilter(this.label);

  final String label;
}

class SearchQueryRequest {
  const SearchQueryRequest({
    required this.query,
    this.genre,
  });

  final String query;
  final String? genre;

  @override
  bool operator ==(Object other) {
    return other is SearchQueryRequest &&
        other.query == query &&
        other.genre == genre;
  }

  @override
  int get hashCode => Object.hash(query, genre);
}

/// Persistent recent searches controller backed by SharedPreferences.
class RecentSearchesNotifier extends StateNotifier<List<String>> {
  RecentSearchesNotifier() : super(_defaultSeeds) {
    unawaited(_load());
  }

  static const String _storageKey = 'omnime_recent_searches_v1';
  static const int _maxItems = 8;
  static const List<String> _defaultSeeds = <String>[
    'Steel Ball Run',
    'Chainsaw Man',
    'Black Clover',
    'One Piece',
  ];

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_storageKey);
      if (saved != null) {
        state = saved;
      }
    } catch (_) {}
  }

  Future<void> addQuery(String raw) async {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return;

    final next = <String>[
      cleaned,
      ...state.where((e) => e.toLowerCase() != cleaned.toLowerCase()),
    ].take(_maxItems).toList(growable: false);
    state = next;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, next);
    } catch (_) {}
  }

  Future<void> removeQuery(String query) async {
    final next = state
        .where((e) => e.toLowerCase() != query.trim().toLowerCase())
        .toList(growable: false);
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, next);
    } catch (_) {}
  }

  Future<void> clearAll() async {
    state = const <String>[];
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, const <String>[]);
    } catch (_) {}
  }
}

final recentSearchesProvider =
    StateNotifierProvider<RecentSearchesNotifier, List<String>>(
  (ref) => RecentSearchesNotifier(),
);

/// Collects a deduplicated local pool from already-loaded Home / SWR caches
/// (and seed fallback when signed out) for instant 0ms suggestions, offline
/// matching, and "Serupa dengan pencarianmu" recommendations.
final searchLocalCatalogPoolProvider = Provider<List<AnimeItem>>((ref) {
  final homeData = ref.watch(homeFeedProvider).valueOrNull;
  final fallback = HomeFeedData.seedFallback();

  final candidates = <AnimeItem>[
    if (homeData != null) ...[
      ...homeData.trendingWeekly,
      ...homeData.latestEpisodes,
      ...homeData.movies,
      ...homeData.donghua,
      ...homeData.upcoming,
      ...homeData.heroItems,
    ] else ...[
      ...fallback.trendingWeekly,
      ...fallback.latestEpisodes,
      ...fallback.movies,
      ...fallback.donghua,
      ...fallback.upcoming,
    ],
    ...?HomeCacheStore.memoryMovies?.data.items,
    ...?HomeCacheStore.memoryLatest?.data.items,
    ...?HomeCacheStore.memoryDonghua?.data.items,
    ...?HomeCacheStore.memoryUpcoming?.data.items,
  ];

  final seen = <String>{};
  final unique = <AnimeItem>[];
  for (final item in candidates) {
    final key = item.id.isNotEmpty ? item.id : item.title.toLowerCase();
    if (seen.add(key)) unique.add(item);
  }
  return unique;
});

/// Matches items locally by title, type, or genre tokens for instant typing
/// feedback and fallback enrichment.
List<AnimeItem> matchLocalAnimePool(
  List<AnimeItem> pool, {
  required String query,
  String? genre,
}) {
  final q = query.trim().toLowerCase();
  final g = genre?.trim().toLowerCase();

  if (g != null && g.isNotEmpty) {
    if (g == 'movie') {
      return pool
          .where((item) => item.type.toLowerCase().contains('movie'))
          .toList(growable: false);
    }
    return pool.where((item) {
      final genreHit = item.genres.any((x) => x.toLowerCase().contains(g));
      final titleHit = item.title.toLowerCase().contains(g);
      return genreHit || titleHit;
    }).toList(growable: false);
  }

  if (q.isEmpty) return const <AnimeItem>[];

  final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  final scored = <({AnimeItem item, int score})>[];

  for (final item in pool) {
    final title = item.title.toLowerCase();
    final type = item.type.toLowerCase();
    final genresJoined = item.genres.join(' ').toLowerCase();
    final idLower = item.id.toLowerCase();

    var score = 0;
    if (title == q) {
      score += 100;
    } else if (title.startsWith(q)) {
      score += 70;
    } else if (title.contains(q)) {
      score += 50;
    } else if (idLower.contains(q)) {
      score += 35;
    }

    if (type == q || (q == 'movie' && type.contains('movie'))) {
      score += 40;
    }
    if (genresJoined.contains(q)) {
      score += 30;
    }

    if (score == 0 && tokens.length > 1) {
      final allTokensMatch = tokens.every(
        (t) => title.contains(t) || genresJoined.contains(t) || type.contains(t),
      );
      if (allTokensMatch) score += 25;
    }

    if (score > 0) {
      scored.add((item: item, score: score));
    }
  }

  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return b.item.views.compareTo(a.item.views);
  });

  return scored.map((e) => e.item).toList(growable: false);
}

/// Live-first API search suggestions (`GET /anime/suggest` + quick `/anime/search`)
/// so `Saran Pencarian` waits for fresh backend results (displaying skeleton
/// while loading) instead of flashing stale partial Home-only items first.
final searchSuggestionsProvider =
    FutureProvider.autoDispose.family<SearchSuggestionsData, String>(
  (ref, rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return const SearchSuggestionsData();

    final pool = ref.read(searchLocalCatalogPoolProvider);
    final localMatches = matchLocalAnimePool(pool, query: query);
    final recent = ref.read(recentSearchesProvider);

    SearchSuggestionsData buildLocalFallback() {
      final seenKw = <String>{};
      final kws = <String>[];
      for (final r in recent) {
        if (r.toLowerCase().contains(query.toLowerCase()) &&
            seenKw.add(r.toLowerCase())) {
          kws.add(r);
        }
      }
      for (final item in localMatches) {
        if (kws.length >= 6) break;
        if (seenKw.add(item.title.toLowerCase())) {
          kws.add(item.title);
        }
      }
      return SearchSuggestionsData(
        animeItems: localMatches.take(5).toList(growable: false),
        keywordChips: kws.take(5).toList(growable: false),
      );
    }

    final uid = ref.read(authStateProvider).value?.uid ??
        ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) {
      return buildLocalFallback();
    }

    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final remote = await repo.fetchSearchSuggestions(query: query, limit: 6);
      if (remote.animeItems.isEmpty && remote.keywordChips.isEmpty) {
        return buildLocalFallback();
      }

      // Merge remote suggestions first, supplemented cleanly at the tail by local matches
      final seenIds = <String>{};
      final mergedItems = <AnimeItem>[];
      for (final item in [...remote.animeItems, ...localMatches]) {
        final key = item.id.isNotEmpty ? item.id : item.title.toLowerCase();
        if (seenIds.add(key)) mergedItems.add(item);
      }

      final seenKw = <String>{};
      final mergedKw = <String>[];
      for (final kw in remote.keywordChips) {
        if (seenKw.add(kw.toLowerCase())) mergedKw.add(kw);
      }
      if (mergedKw.length < 4) {
        for (final item in localMatches) {
          if (mergedKw.length >= 6) break;
          if (seenKw.add(item.title.toLowerCase())) mergedKw.add(item.title);
        }
      }

      return SearchSuggestionsData(
        animeItems: mergedItems.take(6).toList(growable: false),
        keywordChips: mergedKw.take(6).toList(growable: false),
      );
    } catch (_) {
      return buildLocalFallback();
    }
  },
);

/// Per-anime real synopsis provider backed by `OmnifyRepository.fetchSynopsis`
/// (with synchronous RAM + disk detail cache hit and in-flight coalescing).
final animeSynopsisProvider =
    FutureProvider.autoDispose.family<String?, String>(
  (ref, animeId) async {
    final trimmed = animeId.trim();
    if (trimmed.isEmpty) return null;

    final cached = OmnifyRepository.cachedSynopsis(trimmed);
    if (cached != null) return cached;

    final uid = ref.read(authStateProvider).value?.uid ??
        ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) return null;

    final repo = ref.read(omnifyRepositoryProvider);
    return repo.fetchSynopsis(trimmed, timeout: const Duration(seconds: 7));
  },
);

/// Similar anime recommendations (`GET /anime/similar?id=...`) for search results.
final searchSimilarProvider =
    FutureProvider.autoDispose.family<List<AnimeItem>, String>(
  (ref, animeId) async {
    final trimmed = animeId.trim();
    if (trimmed.isEmpty) return const <AnimeItem>[];

    final cached = OmnifyRepository.cachedSimilar(trimmed);
    if (cached != null) return cached;

    final uid = ref.read(authStateProvider).value?.uid ??
        ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) return const <AnimeItem>[];

    final repo = ref.read(omnifyRepositoryProvider);
    return repo.fetchSimilarAnime(trimmed, limit: 6);
  },
);

/// Live + local hybrid full search provider for `07 / Search Anime`.
/// Always awaits fresh remote results when signed in (showing skeleton while
/// loading) rather than painting stale cached local items first.
final searchResultsProvider =
    FutureProvider.autoDispose.family<List<AnimeItem>, SearchQueryRequest>(
  (ref, request) async {
    final query = request.query.trim();
    final genre = request.genre?.trim();
    if (query.isEmpty && (genre == null || genre.isEmpty)) {
      return const <AnimeItem>[];
    }

    final pool = ref.read(searchLocalCatalogPoolProvider);
    final localMatches = matchLocalAnimePool(
      pool,
      query: query,
      genre: genre,
    );

    final uid = ref.read(authStateProvider).value?.uid ??
        ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) {
      return localMatches;
    }

    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final remote = await repo.searchAnime(
        query: query,
        genre: genre,
        page: 1,
        perPage: 24,
      );
      if (remote.isEmpty) return localMatches;

      final seen = <String>{};
      final merged = <AnimeItem>[];
      for (final item in [...remote, ...localMatches]) {
        final key = item.id.isNotEmpty ? item.id : item.title.toLowerCase();
        if (seen.add(key)) merged.add(item);
      }

      // Pre-warm similar recommendations & top visible synopses immediately
      // (bounded to 900ms) so frame #0 renders real descriptions and accurate
      // "Serupa dengan pencarianmu" recommendations without flashing fallbacks.
      if (merged.isNotEmpty) {
        final firstId = merged.first.id.trim();
        final warmupTasks = <Future<void>>[];
        if (firstId.isNotEmpty &&
            OmnifyRepository.cachedSimilar(firstId) == null) {
          warmupTasks.add(
            repo
                .fetchSimilarAnime(firstId, limit: 6)
                .then<void>((_) {}, onError: (Object _) {}),
          );
        }
        for (final item in merged.take(4)) {
          if (item.id.trim().isNotEmpty &&
              AnimeItem.cleanSynopsisText(item.synopsis) == null &&
              OmnifyRepository.cachedSynopsis(item.id) == null) {
            warmupTasks.add(
              repo
                  .fetchSynopsis(item.id, timeout: const Duration(seconds: 7))
                  .then<void>((_) {}, onError: (Object _) {}),
            );
          }
        }
        if (warmupTasks.isNotEmpty) {
          await Future.wait<void>(warmupTasks).timeout(
            const Duration(milliseconds: 900),
            onTimeout: () => const <void>[],
          );
        }
      }

      return merged.map((item) {
        if (AnimeItem.cleanSynopsisText(item.synopsis) != null) return item;
        final cached = OmnifyRepository.cachedSynopsis(item.id);
        return cached != null ? item.copyWith(synopsis: cached) : item;
      }).toList(growable: false);
    } catch (_) {
      return localMatches;
    }
  },
);
