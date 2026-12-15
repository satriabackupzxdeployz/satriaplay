import 'dart:collection';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/anime_detail_models.dart';
import '../models/anime_models.dart';

/// Lightweight Stale-While-Revalidate (SWR) app cache backed by SharedPreferences.
/// Stores only transient JSON metadata (never user downloads) so cold start renders
/// cached Home & Schedule screens instantly (`0ms`) while silently revalidating live.
class CachedPayload<T> {
  const CachedPayload({
    required this.data,
    required this.savedAt,
  });

  final T data;
  final DateTime savedAt;

  Duration get age => DateTime.now().difference(savedAt);

  bool isFresh(Duration maxAge) => age < maxAge;
}

abstract final class HomeCacheStore {
  static const String _homeFeedKey = 'omnime_swr_home_feed_v3';
  static const String _schedulePrefix = 'omnime_swr_schedule_v1_';
  static const String _moviesCatalogKey = 'omnime_swr_movies_v1';
  static const String _trendingPrefix = 'omnime_swr_trending_v1_';
  static const String _latestCatalogKey = 'omnime_swr_latest_v1';
  static const String _donghuaCatalogKey = 'omnime_swr_donghua_v1';
  static const String _upcomingCatalogKey = 'omnime_swr_upcoming_v1';
  static const String _animeDetailsKey = 'omnime_swr_anime_details_v1';
  static const int _maxCachedDetails = 30;

  static SharedPreferences? _prefs;
  static CachedPayload<HomeFeedData>? _memoryHome;
  static final Map<String, CachedPayload<ScheduleDayGroup>> _memorySchedules =
      <String, CachedPayload<ScheduleDayGroup>>{};
  static CachedPayload<MoviesCatalogData>? _memoryMovies;
  static final Map<String, CachedPayload<MoviesCatalogData>> _memoryTrending =
      <String, CachedPayload<MoviesCatalogData>>{};
  static CachedPayload<MoviesCatalogData>? _memoryLatest;
  static CachedPayload<MoviesCatalogData>? _memoryDonghua;
  static CachedPayload<MoviesCatalogData>? _memoryUpcoming;
  static final LinkedHashMap<String, CachedPayload<AnimeDetail>> _memoryDetails =
      LinkedHashMap<String, CachedPayload<AnimeDetail>>();
  static bool _detailsPreloaded = false;

  /// Synchronously exposes preloaded Home feed so frame #1 renders immediately
  /// without flashing a full-screen skeleton loader on app reopen.
  static CachedPayload<HomeFeedData>? get memoryHome => _memoryHome;

  static CachedPayload<ScheduleDayGroup>? memorySchedule(String daySlug) =>
      _memorySchedules[daySlug.toLowerCase().trim()];

  static CachedPayload<MoviesCatalogData>? get memoryMovies => _memoryMovies;

  static CachedPayload<MoviesCatalogData>? memoryTrending(String period) =>
      _memoryTrending[period.toLowerCase().trim()];

  static CachedPayload<MoviesCatalogData>? get memoryLatest => _memoryLatest;

  static CachedPayload<MoviesCatalogData>? get memoryDonghua => _memoryDonghua;

  static CachedPayload<MoviesCatalogData>? get memoryUpcoming => _memoryUpcoming;

  static CachedPayload<AnimeDetail>? memoryAnimeDetail(String id) =>
      _memoryDetails[id.trim()];

  /// Preloads persisted SWR cache into RAM during `main()` before `runApp()`.
  static Future<void> preload() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _prefs = prefs;

      final rawHome = prefs.getString(_homeFeedKey);
      if (rawHome != null && rawHome.isNotEmpty) {
        final decoded = jsonDecode(rawHome);
        if (decoded is Map<String, dynamic>) {
          final savedAtMs = (decoded['saved_at_ms'] as num?)?.toInt() ?? 0;
          final payload = decoded['feed'];
          if (payload is Map) {
            final feed = HomeFeedData.fromCacheJson(
              Map<String, dynamic>.from(payload),
            );
            if (feed.heroItems.isNotEmpty || feed.trendingWeekly.isNotEmpty) {
              _memoryHome = CachedPayload<HomeFeedData>(
                data: feed,
                savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtMs),
              );
            }
          }
        }
      }

      for (final day in ScheduleDaySpec.allDays) {
        final rawSched = prefs.getString('$_schedulePrefix${day.slug}');
        if (rawSched != null && rawSched.isNotEmpty) {
          final decoded = jsonDecode(rawSched);
          if (decoded is Map<String, dynamic>) {
            final savedAtMs = (decoded['saved_at_ms'] as num?)?.toInt() ?? 0;
            final payload = decoded['group'];
            if (payload is Map) {
              _memorySchedules[day.slug] = CachedPayload<ScheduleDayGroup>(
                data: ScheduleDayGroup.fromCacheJson(
                  Map<String, dynamic>.from(payload),
                ),
                savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtMs),
              );
            }
          }
        }
      }

      final rawMovies = prefs.getString(_moviesCatalogKey);
      if (rawMovies != null && rawMovies.isNotEmpty) {
        final decoded = jsonDecode(rawMovies);
        if (decoded is Map<String, dynamic>) {
          final savedAtMs = (decoded['saved_at_ms'] as num?)?.toInt() ?? 0;
          final payload = decoded['movies'];
          if (payload is Map) {
            final catalog = MoviesCatalogData.fromCacheJson(
              Map<String, dynamic>.from(payload),
            );
            if (catalog.items.isNotEmpty) {
              _memoryMovies = CachedPayload<MoviesCatalogData>(
                data: catalog,
                savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtMs),
              );
            }
          }
        }
      }

      _loadDetailsFromPrefs(prefs);
    } catch (_) {
      // Safe no-op in headless widget tests or corrupted cache states.
    }
  }

  static Future<SharedPreferences?> _ensurePrefs() async {
    if (_prefs != null) return _prefs;
    try {
      _prefs = await SharedPreferences.getInstance();
      return _prefs;
    } catch (_) {
      return null;
    }
  }

  static Future<CachedPayload<HomeFeedData>?> readHomeFeed() async {
    if (_memoryHome != null) return _memoryHome;
    await preload();
    return _memoryHome;
  }

  static Future<void> writeHomeFeed(HomeFeedData feed) async {
    final now = DateTime.now();
    _memoryHome = CachedPayload<HomeFeedData>(data: feed, savedAt: now);
    // Also seed today's schedule cache immediately
    _memorySchedules[feed.todaySchedule.daySlug] =
        CachedPayload<ScheduleDayGroup>(
      data: feed.todaySchedule,
      savedAt: now,
    );

    final prefs = await _ensurePrefs();
    if (prefs == null) return;
    try {
      final encoded = jsonEncode(<String, dynamic>{
        'saved_at_ms': now.millisecondsSinceEpoch,
        'feed': feed.toJson(),
      });
      await prefs.setString(_homeFeedKey, encoded);
      await writeSchedule(feed.todaySchedule);
    } catch (_) {}
  }

  static Future<CachedPayload<ScheduleDayGroup>?> readSchedule(
    String daySlug,
  ) async {
    final normalized = daySlug.toLowerCase().trim();
    if (_memorySchedules.containsKey(normalized)) {
      return _memorySchedules[normalized];
    }
    final prefs = await _ensurePrefs();
    if (prefs == null) return null;
    try {
      final raw = prefs.getString('$_schedulePrefix$normalized');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final savedAtMs = (decoded['saved_at_ms'] as num?)?.toInt() ?? 0;
          final payload = decoded['group'];
          if (savedAtMs > 0 && payload is Map) {
            final parsed = CachedPayload<ScheduleDayGroup>(
              data: ScheduleDayGroup.fromCacheJson(
                Map<String, dynamic>.from(payload),
              ),
              savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtMs),
            );
            _memorySchedules[normalized] = parsed;
            return parsed;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> writeSchedule(ScheduleDayGroup group) async {
    final normalized = group.daySlug.toLowerCase().trim();
    final now = DateTime.now();
    _memorySchedules[normalized] = CachedPayload<ScheduleDayGroup>(
      data: group,
      savedAt: now,
    );

    final prefs = await _ensurePrefs();
    if (prefs == null) return;
    try {
      final encoded = jsonEncode(<String, dynamic>{
        'saved_at_ms': now.millisecondsSinceEpoch,
        'group': group.toJson(),
      });
      await prefs.setString('$_schedulePrefix$normalized', encoded);
    } catch (_) {}
  }

  static Future<CachedPayload<MoviesCatalogData>?> readMovies() async {
    if (_memoryMovies != null) return _memoryMovies;
    await preload();
    return _memoryMovies;
  }

  static Future<void> writeMovies(MoviesCatalogData catalog) async {
    final now = DateTime.now();
    _memoryMovies = CachedPayload<MoviesCatalogData>(
      data: catalog,
      savedAt: now,
    );

    final prefs = await _ensurePrefs();
    if (prefs == null) return;
    try {
      final encoded = jsonEncode(<String, dynamic>{
        'saved_at_ms': now.millisecondsSinceEpoch,
        'movies': catalog.toJson(),
      });
      await prefs.setString(_moviesCatalogKey, encoded);
    } catch (_) {}
  }

  static Future<CachedPayload<MoviesCatalogData>?> readTrending(
    String period,
  ) async {
    final norm = period.toLowerCase().trim();
    if (_memoryTrending.containsKey(norm)) return _memoryTrending[norm];
    final prefs = await _ensurePrefs();
    if (prefs == null) return null;
    try {
      final raw = prefs.getString('$_trendingPrefix$norm');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final savedAtMs = (decoded['saved_at_ms'] as num?)?.toInt() ?? 0;
        final payload = decoded['catalog'];
        if (payload is Map) {
          final catalog = MoviesCatalogData.fromCacheJson(
            Map<String, dynamic>.from(payload),
          );
          if (catalog.items.isNotEmpty) {
            final wrapped = CachedPayload<MoviesCatalogData>(
              data: catalog,
              savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtMs),
            );
            _memoryTrending[norm] = wrapped;
            return wrapped;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> writeTrending(
    String period,
    MoviesCatalogData catalog,
  ) async {
    final norm = period.toLowerCase().trim();
    final now = DateTime.now();
    _memoryTrending[norm] = CachedPayload<MoviesCatalogData>(
      data: catalog,
      savedAt: now,
    );
    final prefs = await _ensurePrefs();
    if (prefs == null) return;
    try {
      final encoded = jsonEncode(<String, dynamic>{
        'saved_at_ms': now.millisecondsSinceEpoch,
        'catalog': catalog.toJson(),
      });
      await prefs.setString('$_trendingPrefix$norm', encoded);
    } catch (_) {}
  }

  static Future<CachedPayload<MoviesCatalogData>?> readLatest() async {
    if (_memoryLatest != null) return _memoryLatest;
    final prefs = await _ensurePrefs();
    if (prefs == null) return null;
    try {
      final raw = prefs.getString(_latestCatalogKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final savedAtMs = (decoded['saved_at_ms'] as num?)?.toInt() ?? 0;
        final payload = decoded['catalog'];
        if (payload is Map) {
          final catalog = MoviesCatalogData.fromCacheJson(
            Map<String, dynamic>.from(payload),
          );
          if (catalog.items.isNotEmpty) {
            _memoryLatest = CachedPayload<MoviesCatalogData>(
              data: catalog,
              savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtMs),
            );
            return _memoryLatest;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> writeLatest(MoviesCatalogData catalog) async {
    final now = DateTime.now();
    _memoryLatest = CachedPayload<MoviesCatalogData>(
      data: catalog,
      savedAt: now,
    );
    final prefs = await _ensurePrefs();
    if (prefs == null) return;
    try {
      final encoded = jsonEncode(<String, dynamic>{
        'saved_at_ms': now.millisecondsSinceEpoch,
        'catalog': catalog.toJson(),
      });
      await prefs.setString(_latestCatalogKey, encoded);
    } catch (_) {}
  }

  static Future<CachedPayload<MoviesCatalogData>?> readDonghua() async {
    if (_memoryDonghua != null) return _memoryDonghua;
    final prefs = await _ensurePrefs();
    if (prefs == null) return null;
    try {
      final raw = prefs.getString(_donghuaCatalogKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final savedAtMs = (decoded['saved_at_ms'] as num?)?.toInt() ?? 0;
        final payload = decoded['catalog'];
        if (payload is Map) {
          final catalog = MoviesCatalogData.fromCacheJson(
            Map<String, dynamic>.from(payload),
          );
          if (catalog.items.isNotEmpty) {
            _memoryDonghua = CachedPayload<MoviesCatalogData>(
              data: catalog,
              savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtMs),
            );
            return _memoryDonghua;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> writeDonghua(MoviesCatalogData catalog) async {
    final now = DateTime.now();
    _memoryDonghua = CachedPayload<MoviesCatalogData>(
      data: catalog,
      savedAt: now,
    );
    final prefs = await _ensurePrefs();
    if (prefs == null) return;
    try {
      final encoded = jsonEncode(<String, dynamic>{
        'saved_at_ms': now.millisecondsSinceEpoch,
        'catalog': catalog.toJson(),
      });
      await prefs.setString(_donghuaCatalogKey, encoded);
    } catch (_) {}
  }

  static Future<CachedPayload<MoviesCatalogData>?> readUpcoming() async {
    if (_memoryUpcoming != null) return _memoryUpcoming;
    final prefs = await _ensurePrefs();
    if (prefs == null) return null;
    try {
      final raw = prefs.getString(_upcomingCatalogKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final savedAtMs = (decoded['saved_at_ms'] as num?)?.toInt() ?? 0;
        final payload = decoded['catalog'];
        if (payload is Map) {
          final catalog = MoviesCatalogData.fromCacheJson(
            Map<String, dynamic>.from(payload),
          );
          if (catalog.items.isNotEmpty) {
            _memoryUpcoming = CachedPayload<MoviesCatalogData>(
              data: catalog,
              savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtMs),
            );
            return _memoryUpcoming;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> writeUpcoming(MoviesCatalogData catalog) async {
    final now = DateTime.now();
    _memoryUpcoming = CachedPayload<MoviesCatalogData>(
      data: catalog,
      savedAt: now,
    );
    final prefs = await _ensurePrefs();
    if (prefs == null) return;
    try {
      final encoded = jsonEncode(<String, dynamic>{
        'saved_at_ms': now.millisecondsSinceEpoch,
        'catalog': catalog.toJson(),
      });
      await prefs.setString(_upcomingCatalogKey, encoded);
    } catch (_) {}
  }

  static Future<void> clearAll() async {
    _memoryHome = null;
    _memorySchedules.clear();
    _memoryMovies = null;
    _memoryTrending.clear();
    _memoryLatest = null;
    _memoryDonghua = null;
    _memoryUpcoming = null;
    final prefs = await _ensurePrefs();
    if (prefs == null) return;
    try {
      await prefs.remove(_homeFeedKey);
      await prefs.remove(_moviesCatalogKey);
      await prefs.remove(_latestCatalogKey);
      await prefs.remove(_donghuaCatalogKey);
      await prefs.remove(_upcomingCatalogKey);
      await prefs.remove(_animeDetailsKey);
      _memoryDetails.clear();
      _detailsPreloaded = false;
      for (final day in ScheduleDaySpec.allDays) {
        await prefs.remove('$_schedulePrefix${day.slug}');
      }
      for (final p in const ['daily', 'weekly', 'monthly', 'all']) {
        await prefs.remove('$_trendingPrefix$p');
      }
    } catch (_) {}
  }

  static void _loadDetailsFromPrefs(SharedPreferences prefs) {
    if (_detailsPreloaded) return;
    _detailsPreloaded = true;
    try {
      final raw = prefs.getString(_animeDetailsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      decoded.forEach((id, entry) {
        if (entry is Map) {
          final map = Map<String, dynamic>.from(entry);
          final savedAtMs = (map['saved_at_ms'] as num?)?.toInt() ?? 0;
          final payload = map['detail'];
          if (payload is Map) {
            final detail = AnimeDetail.fromJson(
              Map<String, dynamic>.from(payload),
            );
            if (detail.id.isNotEmpty) {
              _memoryDetails[detail.id] = CachedPayload<AnimeDetail>(
                data: detail,
                savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtMs),
              );
            }
          }
        }
      });
    } catch (_) {}
  }

  static Future<CachedPayload<AnimeDetail>?> readAnimeDetail(String id) async {
    final key = id.trim();
    if (key.isEmpty) return null;
    final memHit = _memoryDetails[key];
    if (memHit != null) return memHit;
    final prefs = await _ensurePrefs();
    if (prefs == null) return null;
    _loadDetailsFromPrefs(prefs);
    return _memoryDetails[key];
  }

  static Future<void> writeAnimeDetail(AnimeDetail detail) async {
    final key = detail.id.trim();
    if (key.isEmpty || !detail.isFullDetailLoaded) return;
    final now = DateTime.now();

    final prefs = await _ensurePrefs();
    if (prefs != null) {
      try {
        _loadDetailsFromPrefs(prefs);
      } catch (_) {}
    }

    // Move to most-recently-used position and enforce LRU cap.
    _memoryDetails.remove(key);
    _memoryDetails[key] = CachedPayload<AnimeDetail>(
      data: detail,
      savedAt: now,
    );
    while (_memoryDetails.length > _maxCachedDetails) {
      _memoryDetails.remove(_memoryDetails.keys.first);
    }

    if (prefs == null) return;
    try {
      final serialized = <String, dynamic>{};
      for (final entry in _memoryDetails.entries) {
        serialized[entry.key] = <String, dynamic>{
          'saved_at_ms': entry.value.savedAt.millisecondsSinceEpoch,
          'detail': entry.value.data.toJson(),
        };
      }
      await prefs.setString(_animeDetailsKey, jsonEncode(serialized));
    } catch (_) {}
  }
}
