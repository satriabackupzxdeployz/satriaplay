import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import '../models/anime_detail_models.dart';
import '../models/anime_models.dart';
import '../../features/player/models/stream_models.dart';
import 'home_cache_store.dart';

class SearchSuggestionsData {
  const SearchSuggestionsData({
    this.animeItems = const <AnimeItem>[],
    this.keywordChips = const <String>[],
  });

  final List<AnimeItem> animeItems;
  final List<String> keywordChips;
}

class OmnifyRepository {
  const OmnifyRepository(this._dio);

  final Dio _dio;

  static const int _maxSynopsisCacheEntries = 160;
  static const int _maxSimilarCacheEntries = 30;

  static final LinkedHashMap<String, String> _synopsisCache =
      LinkedHashMap<String, String>();
  static final Map<String, Future<String?>> _inFlightSynopses =
      <String, Future<String?>>{};
  static final LinkedHashMap<String, CachedPayload<List<AnimeItem>>>
      _similarCache = LinkedHashMap<String, CachedPayload<List<AnimeItem>>>();
  static final Map<String, Future<List<AnimeItem>>> _inFlightSimilar =
      <String, Future<List<AnimeItem>>>{};
  static const Duration _similarCacheTtl = Duration(minutes: 5);
  static final Map<String, Future<AnimeDetail>> _inFlightDetails =
      <String, Future<AnimeDetail>>{};
  static final Map<String, Future<EpisodeStreamData>> _inFlightStreams =
      <String, Future<EpisodeStreamData>>{};

  static void _putBounded<K, V>(
    LinkedHashMap<K, V> cache,
    K key,
    V value,
    int maxEntries,
  ) {
    cache.remove(key);
    cache[key] = value;
    while (cache.length > maxEntries) {
      cache.remove(cache.keys.first);
    }
  }

  /// Synchronous lookup for an already-cached real synopsis (RAM or detail cache).
  static String? cachedSynopsis(String animeId) {
    final id = animeId.trim();
    if (id.isEmpty) return null;
    final mem = AnimeItem.cleanSynopsisText(_synopsisCache[id]);
    if (mem != null) return mem;
    final detailSyn = AnimeItem.cleanSynopsisText(
      HomeCacheStore.memoryAnimeDetail(id)?.data.synopsis,
    );
    if (detailSyn != null) {
      _putBounded(_synopsisCache, id, detailSyn, _maxSynopsisCacheEntries);
      return detailSyn;
    }
    return null;
  }

  /// Synchronous lookup for fresh cached `/anime/similar` results (5-min TTL).
  static List<AnimeItem>? cachedSimilar(String animeId) {
    final id = animeId.trim();
    if (id.isEmpty) return null;
    final hit = _similarCache[id];
    if (hit == null) return null;
    if (!hit.isFresh(_similarCacheTtl)) {
      _similarCache.remove(id);
      return null;
    }
    return hit.data;
  }

  static void invalidateSimilarCache(String animeId) {
    _similarCache.remove(animeId.trim());
  }

  List<AnimeItem> _attachCachedSynopses(List<AnimeItem> items) {
    return items.map((item) {
      final existing = AnimeItem.cleanSynopsisText(item.synopsis);
      if (existing != null) {
        if (item.id.isNotEmpty) {
          _putBounded(
            _synopsisCache,
            item.id,
            existing,
            _maxSynopsisCacheEntries,
          );
        }
        return item;
      }
      final cached = cachedSynopsis(item.id);
      if (cached != null) return item.copyWith(synopsis: cached);
      return item;
    }).toList(growable: false);
  }

  /// Fetches live streaming servers & qualities (`GET /anime/episode?id=<episodeId>`).
  Future<EpisodeStreamData> fetchEpisodeStream(
    String episodeId, {
    String? fallbackTitle,
    int? fallbackEpisodeNumber,
  }) {
    final id = episodeId.trim();
    if (id.isEmpty) {
      return Future<EpisodeStreamData>.error(
        StateError('ID episode kosong saat memuat stream'),
      );
    }

    final existing = _inFlightStreams[id];
    if (existing != null) return existing;

    // IMPORTANT: Block body `{ ... }` is mandatory here; an arrow function
    // `() => _inFlightStreams.remove(id)` returns the removed `future` itself,
    // causing `Future.whenComplete` to await itself forever (permanent deadlock).
    final future = _fetchEpisodeStreamLive(
      id,
      fallbackTitle: fallbackTitle,
      fallbackEpisodeNumber: fallbackEpisodeNumber,
    ).whenComplete(() {
      _inFlightStreams.remove(id);
    });
    _inFlightStreams[id] = future;
    return future;
  }

  Future<EpisodeStreamData> _fetchEpisodeStreamLive(
    String id, {
    String? fallbackTitle,
    int? fallbackEpisodeNumber,
  }) async {
    final sw = Stopwatch()..start();
    const maxAttempts = 2;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final response = await _dio.get<dynamic>(
          '/anime/stream/${Uri.encodeComponent(id)}',
          options: Options(
            receiveTimeout: const Duration(seconds: 20),
            sendTimeout: const Duration(seconds: 8),
          ),
        );

        final raw = response.data;
        if (raw is Map<String, dynamic>) {
          final data = raw['data'] is Map
              ? Map<String, dynamic>.from(raw['data'] as Map)
              : raw;
          final parsed = EpisodeStreamData.fromJson(
            data,
            episodeId: id,
            fallbackTitle: fallbackTitle,
            fallbackEpisodeNumber: fallbackEpisodeNumber,
          );
          if (kDebugMode) {
            final sampleSrv = parsed.servers
                .take(2)
                .map((s) => '${s.name}[${s.quality},direct=${s.isDirectVideo}]')
                .toList();
            debugPrint(
              '[Omnify] /anime/episode?id=$id ok in ${sw.elapsedMilliseconds}ms '
              '(attempt=$attempt, keys=${data.keys.toList()}, servers=${parsed.servers.length}, '
              'qualities=${parsed.qualities.map((q) => q.label).toList()}, '
              'sample=$sampleSrv, skip_times=${data['skip_times']})',
            );
          }
          return parsed;
        }
        throw StateError('Format stream episode tidak valid untuk id=$id');
      } on DioException catch (err) {
        final status = err.response?.statusCode;
        final isRetryable = attempt < maxAttempts &&
            (err.type == DioExceptionType.receiveTimeout ||
                err.type == DioExceptionType.connectionTimeout ||
                err.type == DioExceptionType.connectionError ||
                (status != null && status >= 500 && status != 501));
        if (isRetryable) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          continue;
        }
        rethrow;
      }
    }
    throw StateError('Gagal memuat stream episode untuk id=$id');
  }

  /// Fetches full anime detail (`GET /anime/detail?id=<animeId>`) including
  /// synopsis, studio, season, duration, episodes, and relations.
  /// Coalesces concurrent in-flight requests for the same ID so tapping an anime
  /// reuses any active request instead of launching duplicate backend scrapes.
  Future<AnimeDetail> fetchAnimeDetail(
    String animeId, {
    AnimeItem? fallbackSeed,
  }) {
    final id = animeId.trim();
    if (id.isEmpty) {
      return Future<AnimeDetail>.error(
        StateError('ID anime kosong saat memuat detail'),
      );
    }

    final existing = _inFlightDetails[id];
    if (existing != null) {
      return existing;
    }

    // IMPORTANT: Block body `{ ... }` is mandatory here; an arrow function
    // `() => _inFlightDetails.remove(id)` returns the removed `future` itself,
    // causing `Future.whenComplete` to await itself forever (permanent deadlock).
    final future = _fetchAnimeDetailLive(id, fallbackSeed: fallbackSeed)
        .whenComplete(() {
      _inFlightDetails.remove(id);
    });
    _inFlightDetails[id] = future;
    return future;
  }

  Future<AnimeDetail> _fetchAnimeDetailLive(
    String id, {
    AnimeItem? fallbackSeed,
  }) async {
    final sw = Stopwatch()..start();
    const maxAttempts = 2;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final response = await _dio.get<dynamic>(
          '/anime/detail/${Uri.encodeComponent(id)}',
          options: Options(
            receiveTimeout: const Duration(seconds: 20),
            sendTimeout: const Duration(seconds: 8),
          ),
        );

        final raw = response.data;
        if (raw is Map<String, dynamic>) {
          final data = raw['data'] is Map
              ? Map<String, dynamic>.from(raw['data'] as Map)
              : raw;
          final detail = AnimeDetail.fromJson(data, fallbackSeed: fallbackSeed);
          final syn = detail.synopsis?.trim();
          if (syn != null && syn.isNotEmpty) {
            _putBounded(_synopsisCache, detail.id, syn, _maxSynopsisCacheEntries);
          }
          if (kDebugMode) {
            debugPrint(
              '[Omnify] /anime/detail?id=$id ok in ${sw.elapsedMilliseconds}ms (${detail.episodes.length} eps)',
            );
          }
          return detail;
        }
        throw StateError('Format detail anime tidak valid untuk id=$id');
      } on DioException catch (err) {
        final status = err.response?.statusCode;
        final isRetryable = attempt < maxAttempts &&
            (err.type == DioExceptionType.receiveTimeout ||
                err.type == DioExceptionType.connectionTimeout ||
                err.type == DioExceptionType.connectionError ||
                err.type == DioExceptionType.unknown ||
                (status != null && status >= 500));
        if (isRetryable) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          continue;
        }
        if (kDebugMode) {
          debugPrint(
            '[Omnify] /anime/detail?id=$id failed in ${sw.elapsedMilliseconds}ms (${err.type}, status=$status)',
          );
        }
        rethrow;
      }
    }
    throw StateError('Gagal memuat detail anime untuk id=$id');
  }

  Future<String?> fetchSynopsis(
    String animeId, {
    Duration timeout = const Duration(milliseconds: 5500),
  }) {
    final id = animeId.trim();
    if (id.isEmpty) return Future<String?>.value(null);
    final cached = cachedSynopsis(id);
    if (cached != null) return Future<String?>.value(cached);

    final existing = _inFlightSynopses[id];
    if (existing != null) return existing;

    // IMPORTANT: Block body `{ ... }` prevents Future.whenComplete self-await deadlock.
    final future = _fetchSynopsisLive(id, timeout: timeout).whenComplete(() {
      _inFlightSynopses.remove(id);
    });
    _inFlightSynopses[id] = future;
    return future;
  }

  Future<String?> _fetchSynopsisLive(
    String id, {
    required Duration timeout,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '/anime/detail/${Uri.encodeComponent(id)}',
        options: Options(
          receiveTimeout: timeout,
          sendTimeout: const Duration(seconds: 4),
        ),
      );
      final raw = response.data;
      if (raw is Map<String, dynamic>) {
        final data = raw['data'] is Map
            ? Map<String, dynamic>.from(raw['data'] as Map)
            : raw;
        // Opportunistically cache full detail so tapping the card opens in 0ms!
        try {
          final parsedDetail = AnimeDetail.fromJson(data);
          if (parsedDetail.id.isNotEmpty) {
            unawaited(HomeCacheStore.writeAnimeDetail(parsedDetail));
          }
        } catch (_) {}

        final text = AnimeItem.cleanSynopsisText(
          (data['synopsis'] ??
                  data['description'] ??
                  data['sinopsis'] ??
                  data['summary'] ??
                  data['desc'] ??
                  data['plot'])
              ?.toString(),
        );
        if (text != null) {
          _putBounded(_synopsisCache, id, text, _maxSynopsisCacheEntries);
          return text;
        }
      }
    } catch (_) {
      // Never block or fail feed/search if a single detail lookup times out.
    }
    return null;
  }

  /// Pre-warms RAM synopsis cache from already-cached Home feed items so
  /// pull-to-refresh skips redundant `/anime/detail` calls for known trending titles.
  static void seedSynopsisCache(HomeFeedData? feed) {
    if (feed == null) return;
    for (final item in [...feed.trendingWeekly, ...feed.heroItems]) {
      final text = item.synopsis?.trim();
      if (item.id.isNotEmpty && text != null && text.isNotEmpty) {
        _putBounded(_synopsisCache, item.id, text, _maxSynopsisCacheEntries);
      }
    }
  }

  Future<List<AnimeItem>> _enrichWithSynopses(List<AnimeItem> items) async {
    return Future.wait<AnimeItem>(
      items.map((item) async {
        final existing = item.synopsis?.trim();
        if (existing != null && existing.isNotEmpty) {
          _putBounded(_synopsisCache, item.id, existing, _maxSynopsisCacheEntries);
          return item;
        }
        final cached = _synopsisCache[item.id];
        if (cached != null && cached.isNotEmpty) {
          return item.copyWith(synopsis: cached);
        }
        final fetched = await fetchSynopsis(item.id);
        if (fetched == null || fetched.isEmpty) return item;
        return item.copyWith(synopsis: fetched);
      }),
    );
  }

  Future<Map<String, dynamic>> _getApiDataMap(String path) async {
    final response = await _dio.get<dynamic>(path);
    final raw = response.data;
    if (raw is Map && raw['data'] is Map) {
      return Map<String, dynamic>.from(raw['data'] as Map);
    }
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  Future<List<AnimeItem>> _fetchAnimeHomeSection(String section) async {
    final data = await _getApiDataMap('/anime/home');
    return _parseAnimeList(<String, dynamic>{'data': data[section]});
  }

  Future<MoviesCatalogData> _fetchAnimeSearchPage({
    String query = '',
    String? genre,
    String sort = 'views',
    int page = 1,
    int perPage = 24,
  }) async {
    final response = await _dio.get<dynamic>(
      '/anime/search',
      queryParameters: <String, dynamic>{
        'q': query,
        if (genre != null && genre.isNotEmpty) 'genre': genre,
        'sort': sort,
        'page': page - 1,
      },
    );
    final items = _parseAnimeList(response.data);
    return MoviesCatalogData(
      items: items,
      currentPage: page,
      totalItems: items.length,
      hasNextPage: items.length >= perPage,
      isLiveData: true,
    );
  }

  Future<MoviesCatalogData> _fetchAnimeTypePage(
    String type, {
    int page = 1,
    int perPage = 24,
  }) async {
    final response = await _dio.get<dynamic>(
      '/anime/type/${Uri.encodeComponent(type)}',
      queryParameters: <String, dynamic>{'page': page - 1},
    );
    final items = _parseAnimeList(response.data);
    return MoviesCatalogData(
      items: items,
      currentPage: page,
      totalItems: items.length,
      hasNextPage: items.length >= perPage,
      isLiveData: true,
    );
  }

  Future<MoviesCatalogData> _fetchMovieTypePage(
    String type, {
    int page = 1,
    int perPage = 24,
  }) async {
    final response = await _dio.get<dynamic>('/movie/home');
    final data = response.data is Map && response.data['data'] is Map
        ? response.data['data'] as Map
        : const <String, dynamic>{};
    final wantedType = type.toUpperCase() == 'MOVIE' ? 1 : 2;
    final seen = <String>{};
    final rows = <Map<String, dynamic>>[];
    final sections = data['items'];
    if (sections is List) {
      for (final section in sections.whereType<Map>()) {
        final subjects = section['subjects'];
        if (subjects is! List) continue;
        for (final subject in subjects.whereType<Map>()) {
          final item = Map<String, dynamic>.from(subject);
          final rawType = int.tryParse('${item['subjectType']}');
          if (rawType != wantedType) continue;
          final key = '${item['subjectId'] ?? item['id']}';
          if (key.isNotEmpty && seen.add(key)) rows.add(item);
        }
      }
    }
    final items = _parseAnimeList(<String, dynamic>{'data': rows});
    return MoviesCatalogData(
      items: items,
      currentPage: page,
      totalItems: items.length,
      hasNextPage: false,
      isLiveData: true,
    );
  }

  Future<List<AnimeItem>> fetchPopular({
    String period = 'weekly',
    int page = 1,
    int perPage = 10,
  }) async {
    final response = await _dio.get<dynamic>(
      '/anime/search',
      queryParameters: <String, dynamic>{'q': '', 'sort': 'views', 'page': page - 1},
    );
    return _parseAnimeList(response.data).take(perPage).toList();
  }

  Future<MoviesCatalogData> fetchPopularCatalogPage({
    required String period,
    int page = 1,
    int perPage = 20,
  }) => _fetchAnimeSearchPage(page: page, perPage: perPage, sort: 'views');

  Future<List<AnimeItem>> fetchLatest({int page = 1, int perPage = 10}) async {
    return (await _fetchAnimeHomeSection('episode_baru')).take(perPage).toList();
  }

  Future<MoviesCatalogData> fetchLatestCatalogPage({int page = 1, int perPage = 20}) async {
    final items = await _fetchAnimeHomeSection('episode_baru');
    return MoviesCatalogData(items: items, currentPage: page, totalItems: items.length, hasNextPage: false, isLiveData: true);
  }

  Future<List<AnimeItem>> fetchDonghua({int page = 1, int perPage = 10}) async {
    return _fetchAnimeTypePage('ONA', page: page, perPage: perPage).then((p) => p.items.take(perPage).toList());
  }

  Future<MoviesCatalogData> fetchDonghuaCatalogPage({int page = 1, int perPage = 24}) =>
      _fetchAnimeTypePage('ONA', page: page, perPage: perPage);

  Future<List<AnimeItem>> fetchMovies({int page = 1, int perPage = 8}) async {
    return (await _fetchMovieTypePage('MOVIE', page: page, perPage: perPage)).items;
  }

  Future<MoviesCatalogData> fetchMoviesCatalogPage({int page = 1, int perPage = 24, String? category}) =>
      _fetchMovieTypePage(category ?? 'MOVIE', page: page, perPage: perPage);

  Future<List<AnimeItem>> fetchUpcoming({int page = 1, int perPage = 8}) async {
    return (await _fetchAnimeHomeSection('paling_dinanti')).take(perPage).toList();
  }

  Future<SearchSuggestionsData> fetchSearchSuggestions({
    required String query,
    int limit = 6,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const SearchSuggestionsData();

    final suggestFuture = _dio
        .get<dynamic>(
          '/anime/search',
          queryParameters: <String, dynamic>{
            'q': trimmed,
            'limit': limit,
          },
          options: Options(
            receiveTimeout: const Duration(seconds: 6),
            sendTimeout: const Duration(seconds: 5),
          ),
        )
        .then<dynamic>((r) => r.data)
        .catchError((Object _) => null);

    final quickSearchFuture = _dio
        .get<dynamic>(
          '/anime/search',
          queryParameters: <String, dynamic>{
            'q': trimmed,
            'page': 1,
            'per_page': 8,
          },
          options: Options(
            receiveTimeout: const Duration(seconds: 7),
            sendTimeout: const Duration(seconds: 5),
          ),
        )
        .then<List<AnimeItem>>((r) => _parseAnimeList(r.data))
        .catchError((Object _) => const <AnimeItem>[]);

    final responses = await Future.wait<dynamic>([
      suggestFuture,
      quickSearchFuture,
    ]);

    final suggestPayload = responses[0];
    final searchItems = responses[1] as List<AnimeItem>;

    final suggestItems = <AnimeItem>[];
    final keywords = <String>[];
    final seenKeywords = <String>{};

    void addKeyword(String? raw) {
      final cleaned = raw?.trim() ?? '';
      if (cleaned.isEmpty) return;
      if (seenKeywords.add(cleaned.toLowerCase())) {
        keywords.add(cleaned);
      }
    }

    if (suggestPayload != null) {
      dynamic rawData = suggestPayload is Map
          ? (suggestPayload['data'] ??
              suggestPayload['suggestions'] ??
              suggestPayload['items'] ??
              suggestPayload['results'])
          : suggestPayload;
      if (rawData is Map) {
        for (final key in const ['suggestions', 'items', 'results', 'anime', 'keywords', 'data']) {
          if (rawData[key] is List) {
            rawData = rawData[key];
            break;
          }
        }
      }

      if (rawData is List) {
        final searchById = <String, AnimeItem>{
          for (final item in searchItems)
            if (item.id.isNotEmpty) item.id: item,
        };
        final searchByTitle = <String, AnimeItem>{
          for (final item in searchItems) item.title.toLowerCase(): item,
        };

        for (final entry in rawData) {
          if (entry is String) {
            addKeyword(entry);
          } else if (entry is Map) {
            final map = Map<String, dynamic>.from(entry);
            final parsed = AnimeItem.fromJson(map);
            final title = parsed.title.isNotEmpty
                ? parsed.title
                : (map['keyword'] ?? map['query'] ?? map['name'] ?? '')
                    .toString()
                    .trim();
            addKeyword(title);
            if (parsed.title.isNotEmpty) {
              // Enrich lightweight /anime/suggest objects with poster/rating from quickSearch
              final rich = searchById[parsed.id] ??
                  searchByTitle[parsed.title.toLowerCase()];
              if (rich != null &&
                  ((parsed.posterUrl ?? '').isEmpty ||
                      parsed.genres.isEmpty)) {
                suggestItems.add(rich);
              } else if (parsed.id.isNotEmpty) {
                suggestItems.add(parsed);
              }
            }
          }
        }
      }
    }

    // Derive keyword hints from searchItems if /anime/suggest returned objects or empty
    for (final item in [...suggestItems, ...searchItems]) {
      if (keywords.length >= 6) break;
      addKeyword(item.title);
    }

    final seenIds = <String>{};
    final mergedItems = <AnimeItem>[];
    for (final item in [...suggestItems, ...searchItems]) {
      final key = item.id.isNotEmpty ? item.id : item.title.toLowerCase();
      if (seenIds.add(key)) {
        mergedItems.add(item);
      }
    }

    return SearchSuggestionsData(
      animeItems: mergedItems.take(limit).toList(growable: false),
      keywordChips: keywords.take(6).toList(growable: false),
    );
  }

  /// Fetches similar anime recommendations (`GET /anime/similar?id=<id>&limit=6`)
  /// with 5-minute RAM cache and in-flight coalescing so results render immediately
  /// without flashing fallback items first.
  Future<List<AnimeItem>> fetchSimilarAnime(
    String animeId, {
    int limit = 6,
    bool forceRefresh = false,
  }) {
    final trimmed = animeId.trim();
    if (trimmed.isEmpty) return Future<List<AnimeItem>>.value(const <AnimeItem>[]);

    if (!forceRefresh) {
      final hit = cachedSimilar(trimmed);
      if (hit != null) {
        return Future<List<AnimeItem>>.value(_attachCachedSynopses(hit));
      }
    }

    final existing = _inFlightSimilar[trimmed];
    if (existing != null) return existing;

    // IMPORTANT: Block body `{ ... }` prevents Future.whenComplete self-await deadlock.
    final future = _fetchSimilarAnimeLive(trimmed, limit: limit).whenComplete(() {
      _inFlightSimilar.remove(trimmed);
    });
    _inFlightSimilar[trimmed] = future;
    return future;
  }

  Future<List<AnimeItem>> _fetchSimilarAnimeLive(
    String trimmed, {
    required int limit,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '/anime/similar',
        queryParameters: <String, dynamic>{
          'id': trimmed,
          'limit': limit,
        },
        options: Options(
          receiveTimeout: const Duration(seconds: 7),
          sendTimeout: const Duration(seconds: 5),
        ),
      );
      final parsed = _attachCachedSynopses(_parseAnimeList(response.data));
      if (parsed.isNotEmpty) {
        _putBounded(
          _similarCache,
          trimmed,
          CachedPayload<List<AnimeItem>>(
            data: parsed,
            savedAt: DateTime.now(),
          ),
          _maxSimilarCacheEntries,
        );
      }
      return parsed;
    } catch (_) {
      return const <AnimeItem>[];
    }
  }

  /// Searches anime/donghua/movies via live API (`GET /anime/search?q=...`)
  /// with fallback to `/anime/list?search=...` or `/anime/movies` for movie mode.
  Future<List<AnimeItem>> searchAnime({
    required String query,
    String? genre,
    int page = 1,
    int perPage = 24,
  }) async {
    final trimmed = query.trim();
    final genreTrimmed = genre?.trim();

    if ((genreTrimmed != null && genreTrimmed.toLowerCase() == 'movie') ||
        trimmed.toLowerCase() == 'movie') {
      try {
        final movies = await fetchMoviesCatalogPage(
          page: page,
          perPage: perPage,
        );
        if (movies.items.isNotEmpty) return movies.items;
      } catch (_) {}
    }

    if (trimmed.isEmpty && (genreTrimmed == null || genreTrimmed.isEmpty)) {
      return const <AnimeItem>[];
    }

    try {
      final response = await _dio.get<dynamic>(
        '/anime/search',
        queryParameters: <String, dynamic>{
          'q': trimmed,
          if (genreTrimmed != null && genreTrimmed.isNotEmpty) 'genre': genreTrimmed,
          'sort': 'views',
          'page': page - 1,
        },
        options: Options(
          receiveTimeout: const Duration(seconds: 8),
          sendTimeout: const Duration(seconds: 6),
        ),
      );
      final items = _attachCachedSynopses(_parseAnimeList(response.data));
      if (items.isNotEmpty) return items;
    } catch (_) {
      // Fall through to secondary endpoint / genre endpoint
    }

    // Do not substitute the unfiltered mixed feed if a filtered search is empty;
    // an empty state is safer than showing unrelated media.
    return const <AnimeItem>[];
  }

  /// Fetches a paginated catalog page for `12 / Katalog & Filter - Omnime`,
  /// routing to `/anime/movies`, `/anime/donghua`, `/anime/genre/:slug`,
  /// `/anime/latest`, or `/anime/popular` based on active filters.
  Future<MoviesCatalogData> fetchFilteredCatalogPage({
    String? genre,
    String? category,
    String sort = 'popular',
    int page = 1,
    int perPage = 24,
  }) async {
    final normCat = category?.trim().toLowerCase();
    final normGenre = genre?.trim();

    if (normCat == 'movie') {
      return fetchMoviesCatalogPage(page: page, perPage: perPage);
    }
    if (normCat == 'donghua') {
      return fetchDonghuaCatalogPage(page: page, perPage: perPage);
    }

    if (normGenre != null && normGenre.isNotEmpty) {
      try {
        return await _fetchAnimeSearchPage(
          genre: normGenre,
          page: page,
          perPage: perPage,
          sort: sort == 'latest' ? 'updated' : 'views',
        );
      } catch (_) {}
    }

    if (sort == 'latest') {
      return fetchLatestCatalogPage(page: page, perPage: perPage);
    }

    return fetchPopularCatalogPage(
      period: 'all',
      page: page,
      perPage: perPage,
    );
  }

  /// Fetches a paginated Upcoming Anime page (`GET /anime/upcoming`) with
  /// pagination metadata for `19 / Segera Tayang - Omnime`.
  Future<MoviesCatalogData> fetchUpcomingCatalogPage({int page = 1, int perPage = 20}) async {
    final items = await _fetchAnimeHomeSection('paling_dinanti');
    return MoviesCatalogData(items: items, currentPage: page, totalItems: items.length, hasNextPage: false, isLiveData: true);
  }

  Future<ScheduleDayGroup> fetchSchedule(String daySlug) async {
    final spec = ScheduleDaySpec.bySlug(daySlug);
    final response = await _dio.get<dynamic>(
      '/anime/schedule',
      queryParameters: const <String, dynamic>{'day': 'SEMUA'},
    );
    final raw = response.data;
    final data = raw is Map && raw['data'] is Map ? raw['data'] as Map : const {};
    final rawItems = data[spec.slug.toUpperCase()];
    final items = <ScheduleItem>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map) items.add(ScheduleItem.fromJson(Map<String, dynamic>.from(entry)));
      }
    }
    return ScheduleDayGroup(daySlug: spec.slug, dayLabel: spec.label, items: items);
  }

  Future<HomeFeedData> fetchHomeFeed({
    required String todaySlug,
    HomeFeedData? previousFeed,
  }) async {
    seedSynopsisCache(previousFeed);

    const secondaryTimeout = Duration(seconds: 5);
    final popularFuture = fetchPopular(period: 'weekly', perPage: 10)
        .timeout(const Duration(seconds: 7));
    final latestFuture = fetchLatest(perPage: 10)
        .timeout(secondaryTimeout)
        .catchError((_) => previousFeed?.latestEpisodes ?? <AnimeItem>[]);
    final donghuaFuture = fetchDonghua(perPage: 8)
        .timeout(secondaryTimeout)
        .catchError((_) => previousFeed?.donghua ?? <AnimeItem>[]);
    final moviesFuture = fetchMovies(perPage: 6)
        .timeout(secondaryTimeout)
        .catchError((_) => previousFeed?.movies ?? <AnimeItem>[]);
    final upcomingFuture = fetchUpcoming(perPage: 8)
        .timeout(secondaryTimeout)
        .catchError((_) => previousFeed?.upcoming ?? <AnimeItem>[]);
    final scheduleFuture = fetchSchedule(todaySlug)
        .timeout(secondaryTimeout)
        .catchError(
          (_) =>
              (previousFeed != null &&
                  previousFeed.todaySchedule.daySlug == todaySlug)
              ? previousFeed.todaySchedule
              : ScheduleDayGroup(
                  daySlug: todaySlug,
                  dayLabel: ScheduleDaySpec.bySlug(todaySlug).label,
                  items: const <ScheduleItem>[],
                ),
        );

    final popular = await popularFuture;
    final topTrending = popular.take(8).toList();
    final trendingEnrichedFuture = _enrichWithSynopses(topTrending).timeout(
      const Duration(milliseconds: 2400),
      onTimeout: () => topTrending
          .map(
            (item) => _synopsisCache[item.id] != null
                ? item.copyWith(synopsis: _synopsisCache[item.id])
                : item,
          )
          .toList(),
    );
    final results = await Future.wait<dynamic>([
      latestFuture,
      donghuaFuture,
      moviesFuture,
      upcomingFuture,
      scheduleFuture,
      trendingEnrichedFuture,
    ]);

    final latest = results[0] as List<AnimeItem>;
    final donghua = results[1] as List<AnimeItem>;
    final movies = results[2] as List<AnimeItem>;
    final upcoming = results[3] as List<AnimeItem>;
    final todaySchedule = results[4] as ScheduleDayGroup;
    final trendingWithSynopsis = results[5] as List<AnimeItem>;

    final heroSlides = _buildMixedHeroSlides(
      latest: latest,
      popular: trendingWithSynopsis.isNotEmpty ? trendingWithSynopsis : popular,
      count: 5,
    );

    return HomeFeedData(
      heroItems: heroSlides,
      trendingWeekly: trendingWithSynopsis,
      latestEpisodes: latest.take(10).toList(),
      donghua: donghua.take(8).toList(),
      movies: movies.take(6).toList(),
      upcoming: upcoming.take(8).toList(),
      todaySchedule: todaySchedule,
      isLiveData: true,
    );
  }

  /// Builds 5 rotating hero slides blending latest releases (3-4 items) with
  /// popular hits (1-2 items), deduplicated and gently shuffled so every refresh
  /// feels fresh and dynamic.
  static List<AnimeItem> _buildMixedHeroSlides({
    required List<AnimeItem> latest,
    required List<AnimeItem> popular,
    int count = 5,
  }) {
    final rng = math.Random();
    final seen = <String>{};

    final latestPool = latest
        .where((e) => (e.posterUrl ?? e.bannerUrl ?? '').isNotEmpty)
        .take(8)
        .map((e) => e.copyWith(heroBadgeLabel: 'Terbaru · ${e.type}'))
        .toList()
      ..shuffle(rng);

    final popularPool = <AnimeItem>[];
    for (int i = 0; i < popular.length && i < 6; i++) {
      final item = popular[i];
      if ((item.posterUrl ?? item.bannerUrl ?? '').isEmpty) continue;
      popularPool.add(
        item.copyWith(heroBadgeLabel: 'Populer #${i + 1} · ${item.type}'),
      );
    }
    popularPool.shuffle(rng);

    // Pick 3 latest + 2 popular (or 4 latest + 1 popular randomly)
    final targetPopular = rng.nextBool() ? 2 : 1;
    final targetLatest = count - targetPopular;

    final pickedLatest = <AnimeItem>[];
    for (final item in latestPool) {
      if (pickedLatest.length >= targetLatest) break;
      if (seen.add(item.id)) pickedLatest.add(item);
    }

    final pickedPopular = <AnimeItem>[];
    for (final item in popularPool) {
      if (pickedPopular.length >= targetPopular) break;
      if (seen.add(item.id)) pickedPopular.add(item);
    }

    // Interleave cleanly so latest & popular alternate naturally
    final mixed = <AnimeItem>[];
    int li = 0;
    int pi = 0;
    bool nextPop = rng.nextBool();
    while (mixed.length < count &&
        (li < pickedLatest.length || pi < pickedPopular.length)) {
      if (nextPop && pi < pickedPopular.length) {
        mixed.add(pickedPopular[pi++]);
      } else if (li < pickedLatest.length) {
        mixed.add(pickedLatest[li++]);
      } else if (pi < pickedPopular.length) {
        mixed.add(pickedPopular[pi++]);
      }
      nextPop = !nextPop;
    }

    // Backfill to 5 if one pool was short
    for (final item in [...latestPool, ...popularPool]) {
      if (mixed.length >= count) break;
      if (seen.add(item.id)) mixed.add(item);
    }

    return mixed;
  }

  static List<AnimeItem> _parseAnimeList(dynamic payload) {
    dynamic data = payload;
    if (payload is Map && payload['data'] != null) data = payload['data'];
    List<dynamic>? rawList;
    if (data is List) {
      rawList = data;
    } else if (data is Map) {
      for (final key in const ['ugcItems', 'items', 'results', 'anime', 'data', 'list', 'series', 'episodes']) {
        if (data[key] is List) {
          rawList = data[key] as List<dynamic>;
          break;
        }
      }
    }
    if (rawList == null) return const <AnimeItem>[];

    final out = <AnimeItem>[];
    for (final entry in rawList) {
      if (entry is Map) {
        final item = AnimeItem.fromJson(Map<String, dynamic>.from(entry));
        if (item.title.isNotEmpty) {
          out.add(item);
        }
      }
    }
    return out;
  }
}
