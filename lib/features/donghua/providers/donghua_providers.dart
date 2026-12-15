import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/data/home_cache_store.dart';
import '../../../core/models/anime_models.dart';
import '../../home/providers/home_providers.dart';

enum DonghuaStatusFilter {
  all(
    tabLabel: 'Semua',
    subtitle: 'Semua katalog donghua · Ongoing & Tamat',
    tagLabel: 'Semua',
  ),
  ongoing(
    tabLabel: 'Ongoing',
    subtitle: 'Donghua sedang tayang · Sub Indo',
    tagLabel: 'Ongoing',
  ),
  completed(
    tabLabel: 'Tamat',
    subtitle: 'Donghua sudah tamat · Sub Indo',
    tagLabel: 'Tamat',
  );

  const DonghuaStatusFilter({
    required this.tabLabel,
    required this.subtitle,
    required this.tagLabel,
  });

  final String tabLabel;
  final String subtitle;
  final String tagLabel;
}

enum DonghuaSortOption {
  featured('Rekomendasi'),
  rating('Rating Tertinggi'),
  views('Paling Banyak Ditonton');

  const DonghuaSortOption(this.label);

  final String label;
}

final selectedDonghuaStatusProvider =
    StateProvider<DonghuaStatusFilter>((ref) => DonghuaStatusFilter.all);

final selectedDonghuaSortProvider =
    StateProvider<DonghuaSortOption>((ref) => DonghuaSortOption.featured);

final selectedDonghuaGenreProvider = StateProvider<String>((ref) => 'Semua');

final donghuaLoadingMoreProvider = StateProvider<bool>((ref) => false);

final _donghuaAuthUidProvider = Provider<String?>((ref) {
  final streamUid = ref.watch(authStateProvider.select((s) => s.value?.uid));
  return streamUid ?? ref.read(authServiceProvider).currentUser?.uid;
});

/// SWR + paginated controller for `17 / Katalog Donghua - Omnime` (`GET /anime/donghua`).
class DonghuaCatalogNotifier extends AsyncNotifier<MoviesCatalogData> {
  static const Duration _freshTtl = Duration(minutes: 10);
  static const int _perPage = 24;

  bool _revalidating = false;
  bool _loadingMore = false;

  @override
  FutureOr<MoviesCatalogData> build() {
    final uid = ref.watch(_donghuaAuthUidProvider);
    if (uid == null) {
      return _seedDonghua();
    }

    final memCached = HomeCacheStore.memoryDonghua;
    if (memCached != null && memCached.data.items.isNotEmpty) {
      if (!memCached.isFresh(_freshTtl)) {
        unawaited(_revalidateInBackground());
      }
      return memCached.data;
    }

    return _loadFromDiskOrNetwork();
  }

  Future<MoviesCatalogData> _loadFromDiskOrNetwork() async {
    final diskCached = await HomeCacheStore.readDonghua();
    if (diskCached != null && diskCached.data.items.isNotEmpty) {
      if (!diskCached.isFresh(_freshTtl)) {
        unawaited(_revalidateInBackground());
      }
      return diskCached.data;
    }

    final repo = ref.read(omnifyRepositoryProvider);
    final fresh = await repo.fetchDonghuaCatalogPage(
      page: 1,
      perPage: _perPage,
    );
    if (fresh.items.isNotEmpty) {
      unawaited(HomeCacheStore.writeDonghua(fresh));
    }
    return fresh;
  }

  Future<void> _revalidateInBackground() async {
    if (_revalidating) return;
    _revalidating = true;
    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final fresh = await repo.fetchDonghuaCatalogPage(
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
        await HomeCacheStore.writeDonghua(fresh);
        state = AsyncData<MoviesCatalogData>(updated);
      } else {
        await HomeCacheStore.writeDonghua(fresh);
        state = AsyncData<MoviesCatalogData>(fresh);
      }
    } catch (_) {
    } finally {
      _revalidating = false;
    }
  }

  Future<void> forceRefresh() async {
    final uid = ref.read(_donghuaAuthUidProvider);
    if (uid == null) {
      state = AsyncData<MoviesCatalogData>(_seedDonghua());
      return;
    }

    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final fresh = await repo.fetchDonghuaCatalogPage(
        page: 1,
        perPage: _perPage,
      );
      if (fresh.items.isNotEmpty) {
        await HomeCacheStore.writeDonghua(fresh);
        state = AsyncData<MoviesCatalogData>(fresh);
      }
    } catch (error, stackTrace) {
      if (!state.hasValue) {
        state = AsyncError<MoviesCatalogData>(error, stackTrace);
      }
    }
  }

  Future<void> loadMore() async {
    final uid = ref.read(_donghuaAuthUidProvider);
    final current = state.valueOrNull;
    if (uid == null ||
        current == null ||
        !current.hasNextPage ||
        _loadingMore) {
      return;
    }

    _loadingMore = true;
    ref.read(donghuaLoadingMoreProvider.notifier).state = true;
    try {
      final nextPage = current.currentPage + 1;
      final repo = ref.read(omnifyRepositoryProvider);
      final pageData = await repo.fetchDonghuaCatalogPage(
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
      ref.read(donghuaLoadingMoreProvider.notifier).state = false;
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

  static MoviesCatalogData _seedDonghua() {
    final seed = HomeFeedData.seedFallback();
    return MoviesCatalogData(
      items: seed.donghua,
      currentPage: 1,
      totalItems: seed.donghua.length,
      hasNextPage: false,
      isLiveData: false,
    );
  }
}

final donghuaCatalogProvider =
    AsyncNotifierProvider<DonghuaCatalogNotifier, MoviesCatalogData>(
  DonghuaCatalogNotifier.new,
);
