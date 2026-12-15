import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/data/home_cache_store.dart';
import '../../../core/models/anime_detail_models.dart';
import '../../../core/models/anime_models.dart';
import '../../home/providers/home_providers.dart';

/// Dual-layer (RAM + persisted SharedPreferences LRU) Stale-While-Revalidate cache
/// for Anime Detail pages so revisiting an anime opens in `0ms` even after cold app
/// restart while silently refreshing stale entries after 5 minutes.
abstract final class AnimeDetailCacheStore {
  static CachedPayload<AnimeDetail>? read(String id) =>
      HomeCacheStore.memoryAnimeDetail(id);

  static Future<CachedPayload<AnimeDetail>?> readAsync(String id) =>
      HomeCacheStore.readAnimeDetail(id);

  static Future<void> write(AnimeDetail detail) =>
      HomeCacheStore.writeAnimeDetail(detail);
}

class AnimeDetailArgs {
  const AnimeDetailArgs({
    required this.animeId,
    this.seedItem,
  });

  final String animeId;
  final AnimeItem? seedItem;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnimeDetailArgs && other.animeId == animeId;

  @override
  int get hashCode => animeId.hashCode;
}

class AnimeDetailNotifier
    extends FamilyAsyncNotifier<AnimeDetail, AnimeDetailArgs> {
  static const Duration _freshTtl = Duration(minutes: 5);

  @override
  FutureOr<AnimeDetail> build(AnimeDetailArgs arg) {
    final uid = ref.watch(authStateProvider.select((s) => s.value?.uid)) ??
        ref.read(authServiceProvider).currentUser?.uid;

    // Dev Mode / headless widget tests: return deterministic local detail immediately.
    if (uid == null) {
      return AnimeDetail.seedFallback(arg.animeId, seedItem: arg.seedItem);
    }

    final memCached = AnimeDetailCacheStore.read(arg.animeId);
    if (memCached != null && memCached.data.episodes.isNotEmpty) {
      if (!memCached.isFresh(_freshTtl) || !memCached.data.isFullDetailLoaded) {
        unawaited(_revalidate(arg));
      }
      return memCached.data;
    }

    return _loadFromDiskOrNetwork(arg);
  }

  Future<AnimeDetail> _loadFromDiskOrNetwork(AnimeDetailArgs arg) async {
    final diskCached = await AnimeDetailCacheStore.readAsync(arg.animeId);
    if (diskCached != null && diskCached.data.episodes.isNotEmpty) {
      if (!diskCached.isFresh(_freshTtl) || !diskCached.data.isFullDetailLoaded) {
        unawaited(_revalidate(arg));
      }
      return diskCached.data;
    }
    return _fetchLive(arg);
  }

  Future<AnimeDetail> _fetchLive(AnimeDetailArgs arg) async {
    final repo = ref.read(omnifyRepositoryProvider);
    final detail = await repo.fetchAnimeDetail(
      arg.animeId,
      fallbackSeed: arg.seedItem,
    );
    if (detail.isFullDetailLoaded || detail.episodes.isNotEmpty) {
      unawaited(AnimeDetailCacheStore.write(detail));
    }
    return detail;
  }

  Future<void> _revalidate(AnimeDetailArgs arg) async {
    try {
      final fresh = await _fetchLive(arg);
      state = AsyncData<AnimeDetail>(fresh);
    } catch (_) {
      // Keep cached detail visible if background revalidation fails.
    }
  }

  Future<void> forceRefresh() async {
    final user = ref.read(authStateProvider).value ??
        ref.read(authServiceProvider).currentUser;
    if (user == null) {
      state = AsyncData<AnimeDetail>(
        AnimeDetail.seedFallback(arg.animeId, seedItem: arg.seedItem),
      );
      return;
    }

    if (!state.hasValue) {
      state = const AsyncLoading<AnimeDetail>();
    }

    try {
      final fresh = await _fetchLive(arg);
      state = AsyncData<AnimeDetail>(fresh);
    } catch (error, stackTrace) {
      if (!state.hasValue) {
        state = AsyncError<AnimeDetail>(error, stackTrace);
      }
    }
  }
}

final animeDetailProvider = AsyncNotifierProvider.family<
    AnimeDetailNotifier, AnimeDetail, AnimeDetailArgs>(
  AnimeDetailNotifier.new,
);
