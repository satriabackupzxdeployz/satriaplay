import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/data/home_cache_store.dart';
import '../../../core/models/anime_models.dart';
import '../../home/providers/home_providers.dart';

/// Filter windows supported by the Trending & Popular ranking tabs.
enum TrendingPeriod {
  daily(
    apiParam: 'daily',
    tabLabel: 'Hari Ini',
    tagLabel: 'Harian',
    rangeLabel: 'Peringkat 24 jam terakhir',
    championBadge: '#1 HARI INI',
    championSub: 'Peringkat #1 Hari Ini · Sub Indo',
  ),
  weekly(
    apiParam: 'weekly',
    tabLabel: 'Mingguan',
    tagLabel: 'Mingguan',
    rangeLabel: 'Peringkat 7 hari terakhir',
    championBadge: '#1 MINGGU INI',
    championSub: 'Peringkat #1 Minggu Ini · Sub Indo',
  ),
  monthly(
    apiParam: 'monthly',
    tabLabel: 'Bulanan',
    tagLabel: 'Bulanan',
    rangeLabel: 'Peringkat 30 hari terakhir',
    championBadge: '#1 BULAN INI',
    championSub: 'Peringkat #1 Bulan Ini · Sub Indo',
  ),
  all(
    apiParam: 'all',
    tabLabel: 'Semua',
    tagLabel: 'Semua',
    rangeLabel: 'Peringkat sepanjang masa',
    championBadge: '#1 TERATAS',
    championSub: 'Peringkat #1 Sepanjang Masa · Sub Indo',
  );

  const TrendingPeriod({
    required this.apiParam,
    required this.tabLabel,
    required this.tagLabel,
    required this.rangeLabel,
    required this.championBadge,
    required this.championSub,
  });

  final String apiParam;
  final String tabLabel;
  final String tagLabel;
  final String rangeLabel;
  final String championBadge;
  final String championSub;
}

/// Active period tab on `16 / Trending & Populer - Omnime` (defaults to `Mingguan`).
final selectedTrendingPeriodProvider =
    StateProvider<TrendingPeriod>((ref) => TrendingPeriod.weekly);

/// Indicates whether a period is currently fetching its next pagination page.
final trendingLoadingMoreProvider =
    StateProvider.family<bool, TrendingPeriod>((ref, _) => false);

final _trendingAuthUidProvider = Provider<String?>((ref) {
  final streamUid = ref.watch(authStateProvider.select((s) => s.value?.uid));
  return streamUid ?? ref.read(authServiceProvider).currentUser?.uid;
});

/// SWR + paginated leaderboard controller per [TrendingPeriod].
class TrendingByPeriodNotifier
    extends FamilyAsyncNotifier<MoviesCatalogData, TrendingPeriod> {
  static const Duration _freshTtl = Duration(minutes: 8);
  static const int _perPage = 20;

  bool _revalidating = false;
  bool _loadingMore = false;

  @override
  FutureOr<MoviesCatalogData> build(TrendingPeriod arg) {
    final uid = ref.watch(_trendingAuthUidProvider);
    if (uid == null) {
      return _seedForPeriod(arg);
    }

    final memCached = HomeCacheStore.memoryTrending(arg.apiParam);
    if (memCached != null && memCached.data.items.isNotEmpty) {
      if (!memCached.isFresh(_freshTtl)) {
        unawaited(_revalidateInBackground(arg));
      }
      return memCached.data;
    }

    return _loadFromDiskOrNetwork(arg);
  }

  Future<MoviesCatalogData> _fetchPeriodPage(
    TrendingPeriod period, {
    required int page,
  }) async {
    final repo = ref.read(omnifyRepositoryProvider);
    final result = await repo.fetchPopularCatalogPage(
      period: period.apiParam,
      page: page,
      perPage: _perPage,
    );
    if (result.items.isEmpty && period == TrendingPeriod.all && page == 1) {
      // Fallback in case backend accepts `all_time` instead of `all`.
      return repo.fetchPopularCatalogPage(
        period: 'all_time',
        page: page,
        perPage: _perPage,
      );
    }
    return result;
  }

  Future<MoviesCatalogData> _loadFromDiskOrNetwork(
    TrendingPeriod period,
  ) async {
    final diskCached = await HomeCacheStore.readTrending(period.apiParam);
    if (diskCached != null && diskCached.data.items.isNotEmpty) {
      if (!diskCached.isFresh(_freshTtl)) {
        unawaited(_revalidateInBackground(period));
      }
      return diskCached.data;
    }

    final fresh = await _fetchPeriodPage(period, page: 1);
    if (fresh.items.isNotEmpty) {
      unawaited(HomeCacheStore.writeTrending(period.apiParam, fresh));
    }
    return fresh;
  }

  Future<void> _revalidateInBackground(TrendingPeriod period) async {
    if (_revalidating) return;
    _revalidating = true;
    try {
      final fresh = await _fetchPeriodPage(period, page: 1);
      if (fresh.items.isEmpty) return;

      final current = state.valueOrNull;
      if (current != null && current.currentPage > 1) {
        final merged = _mergeUnique(fresh.items, current.items);
        final updated = current.copyWith(
          items: merged,
          totalItems: fresh.totalItems > merged.length
              ? fresh.totalItems
              : merged.length,
          isLiveData: true,
        );
        await HomeCacheStore.writeTrending(period.apiParam, fresh);
        state = AsyncData<MoviesCatalogData>(updated);
      } else {
        await HomeCacheStore.writeTrending(period.apiParam, fresh);
        state = AsyncData<MoviesCatalogData>(fresh);
      }
    } catch (_) {
    } finally {
      _revalidating = false;
    }
  }

  Future<void> forceRefresh() async {
    final uid = ref.read(_trendingAuthUidProvider);
    if (uid == null) {
      state = AsyncData<MoviesCatalogData>(_seedForPeriod(arg));
      return;
    }

    try {
      final fresh = await _fetchPeriodPage(arg, page: 1);
      if (fresh.items.isNotEmpty) {
        await HomeCacheStore.writeTrending(arg.apiParam, fresh);
        state = AsyncData<MoviesCatalogData>(fresh);
      }
    } catch (error, stackTrace) {
      if (!state.hasValue) {
        state = AsyncError<MoviesCatalogData>(error, stackTrace);
      }
    }
  }

  Future<void> loadMore() async {
    final uid = ref.read(_trendingAuthUidProvider);
    final current = state.valueOrNull;
    if (uid == null ||
        current == null ||
        !current.hasNextPage ||
        _loadingMore) {
      return;
    }

    _loadingMore = true;
    ref.read(trendingLoadingMoreProvider(arg).notifier).state = true;
    try {
      final nextPage = current.currentPage + 1;
      final pageData = await _fetchPeriodPage(arg, page: nextPage);
      final merged = _mergeUnique(current.items, pageData.items);
      final addedAny = merged.length > current.items.length;
      final updated = MoviesCatalogData(
        items: merged,
        currentPage: nextPage,
        totalItems: pageData.totalItems > merged.length
            ? pageData.totalItems
            : merged.length,
        hasNextPage: addedAny && pageData.hasNextPage,
        isLiveData: true,
      );
      state = AsyncData<MoviesCatalogData>(updated);
    } catch (_) {
    } finally {
      _loadingMore = false;
      ref.read(trendingLoadingMoreProvider(arg).notifier).state = false;
    }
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

  static MoviesCatalogData _seedForPeriod(TrendingPeriod period) {
    final seed = HomeFeedData.seedFallback();
    final combined = _mergeUnique(
      [...seed.trendingWeekly, ...seed.donghua],
      seed.latestEpisodes,
    );
    final rotated = switch (period) {
      TrendingPeriod.weekly => combined,
      TrendingPeriod.daily => [
          if (combined.length > 1) combined[1],
          ...combined.where((e) => combined.length <= 1 || e.id != combined[1].id),
        ],
      TrendingPeriod.monthly => [
          if (combined.length > 2) combined[2],
          ...combined.where((e) => combined.length <= 2 || e.id != combined[2].id),
        ],
      TrendingPeriod.all => [...combined]
        ..sort((a, b) => b.views.compareTo(a.views)),
    };
    return MoviesCatalogData(
      items: rotated,
      currentPage: 1,
      totalItems: rotated.length,
      hasNextPage: false,
      isLiveData: false,
    );
  }
}

final trendingByPeriodProvider = AsyncNotifierProvider.family<
    TrendingByPeriodNotifier, MoviesCatalogData, TrendingPeriod>(
  TrendingByPeriodNotifier.new,
);
