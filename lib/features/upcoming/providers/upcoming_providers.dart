import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/data/home_cache_store.dart';
import '../../../core/models/anime_models.dart';
import '../../home/providers/home_providers.dart';

final upcomingLoadingMoreProvider = StateProvider<bool>((ref) => false);

final _upcomingAuthUidProvider = Provider<String?>((ref) {
  final streamUid = ref.watch(authStateProvider.select((s) => s.value?.uid));
  return streamUid ?? ref.read(authServiceProvider).currentUser?.uid;
});

/// SWR + paginated controller for `19 / Segera Tayang - Omnime` (`GET /anime/upcoming`).
class UpcomingCatalogNotifier extends AsyncNotifier<MoviesCatalogData> {
  static const Duration _freshTtl = Duration(minutes: 10);
  static const int _perPage = 20;

  bool _revalidating = false;
  bool _loadingMore = false;

  @override
  FutureOr<MoviesCatalogData> build() {
    final uid = ref.watch(_upcomingAuthUidProvider);
    if (uid == null) {
      return _seedUpcoming();
    }

    final memCached = HomeCacheStore.memoryUpcoming;
    if (memCached != null && memCached.data.items.isNotEmpty) {
      if (!memCached.isFresh(_freshTtl)) {
        unawaited(_revalidateInBackground());
      }
      return memCached.data;
    }

    return _loadFromDiskOrNetwork();
  }

  Future<MoviesCatalogData> _loadFromDiskOrNetwork() async {
    final diskCached = await HomeCacheStore.readUpcoming();
    if (diskCached != null && diskCached.data.items.isNotEmpty) {
      if (!diskCached.isFresh(_freshTtl)) {
        unawaited(_revalidateInBackground());
      }
      return diskCached.data;
    }

    final repo = ref.read(omnifyRepositoryProvider);
    final fresh = await repo.fetchUpcomingCatalogPage(
      page: 1,
      perPage: _perPage,
    );
    if (fresh.items.isNotEmpty) {
      unawaited(HomeCacheStore.writeUpcoming(fresh));
    }
    return fresh;
  }

  Future<void> _revalidateInBackground() async {
    if (_revalidating) return;
    _revalidating = true;
    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final fresh = await repo.fetchUpcomingCatalogPage(
        page: 1,
        perPage: _perPage,
      );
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
        await HomeCacheStore.writeUpcoming(fresh);
        state = AsyncData<MoviesCatalogData>(updated);
      } else {
        await HomeCacheStore.writeUpcoming(fresh);
        state = AsyncData<MoviesCatalogData>(fresh);
      }
    } catch (_) {
    } finally {
      _revalidating = false;
    }
  }

  Future<void> forceRefresh() async {
    final uid = ref.read(_upcomingAuthUidProvider);
    if (uid == null) {
      state = AsyncData<MoviesCatalogData>(_seedUpcoming());
      return;
    }

    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final fresh = await repo.fetchUpcomingCatalogPage(
        page: 1,
        perPage: _perPage,
      );
      if (fresh.items.isNotEmpty) {
        await HomeCacheStore.writeUpcoming(fresh);
        state = AsyncData<MoviesCatalogData>(fresh);
      }
    } catch (error, stackTrace) {
      if (!state.hasValue) {
        state = AsyncError<MoviesCatalogData>(error, stackTrace);
      }
    }
  }

  Future<void> loadMore() async {
    final uid = ref.read(_upcomingAuthUidProvider);
    final current = state.valueOrNull;
    if (uid == null ||
        current == null ||
        !current.hasNextPage ||
        _loadingMore) {
      return;
    }

    _loadingMore = true;
    ref.read(upcomingLoadingMoreProvider.notifier).state = true;
    try {
      final nextPage = current.currentPage + 1;
      final repo = ref.read(omnifyRepositoryProvider);
      final pageData = await repo.fetchUpcomingCatalogPage(
        page: nextPage,
        perPage: _perPage,
      );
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
      ref.read(upcomingLoadingMoreProvider.notifier).state = false;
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

  static MoviesCatalogData _seedUpcoming() {
    final seed = HomeFeedData.seedFallback();
    return MoviesCatalogData(
      items: seed.upcoming,
      currentPage: 1,
      totalItems: seed.upcoming.length,
      hasNextPage: false,
      isLiveData: false,
    );
  }
}

final upcomingCatalogProvider =
    AsyncNotifierProvider<UpcomingCatalogNotifier, MoviesCatalogData>(
  UpcomingCatalogNotifier.new,
);
