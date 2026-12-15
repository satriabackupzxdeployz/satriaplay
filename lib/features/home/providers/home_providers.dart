import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/data/home_cache_store.dart';
import '../../../core/data/omnify_repository.dart';
import '../../../core/models/anime_models.dart';
import '../../../core/network/omnify_api_client.dart';

final omnifyRepositoryProvider = Provider<OmnifyRepository>((ref) {
  final dio = ref.watch(omnifyDioProvider);
  return OmnifyRepository(dio);
});

final selectedScheduleDayProvider = StateProvider<String>((ref) {
  return ScheduleDaySpec.forDate(DateTime.now()).slug;
});

/// Watches only the stable Firebase UID so cold-start auth stream transitions
/// (`loading -> User`) never cause duplicate Home API fetches.
final _authUidProvider = Provider<String?>((ref) {
  final streamUid = ref.watch(authStateProvider.select((s) => s.value?.uid));
  return streamUid ?? ref.read(authServiceProvider).currentUser?.uid;
});

/// Stale-While-Revalidate (SWR) Home feed controller:
/// - Warm cache: renders immediately without skeleton flicker and skips API
///   revalidation when age < 5 min on the same day.
/// - Stale cache: serves cached items immediately while refreshing in the background.
/// - Cold start / pull-to-refresh: displays skeleton shimmer or forces live fetch.
class HomeFeedNotifier extends AsyncNotifier<HomeFeedData> {
  static const Duration _freshTtl = Duration(minutes: 5);

  bool _revalidating = false;

  @override
  FutureOr<HomeFeedData> build() {
    final uid = ref.watch(_authUidProvider);
    final todaySlug = ScheduleDaySpec.forDate(DateTime.now()).slug;

    // Dev Mode / unauthenticated widget tests return synchronously -> zero loading flash.
    if (uid == null) {
      return HomeFeedData.seedFallback();
    }

    // 1. Synchronous preloaded RAM cache hit -> instant Frame #0 render, ZERO skeleton flash!
    final memCached = HomeCacheStore.memoryHome;
    if (memCached != null) {
      final isSameDay = memCached.data.todaySchedule.daySlug == todaySlug;
      if (!memCached.isFresh(_freshTtl) || !isSameDay) {
        unawaited(_revalidateInBackground(todaySlug));
      }
      return memCached.data;
    }

    // 2. Fallback async disk lookup or first-launch live fetch.
    return _loadFromDiskOrNetwork(todaySlug);
  }

  Future<HomeFeedData> _loadFromDiskOrNetwork(String todaySlug) async {
    final diskCached = await HomeCacheStore.readHomeFeed();
    if (diskCached != null) {
      final isSameDay = diskCached.data.todaySchedule.daySlug == todaySlug;
      if (!diskCached.isFresh(_freshTtl) || !isSameDay) {
        unawaited(_revalidateInBackground(todaySlug));
      }
      return diskCached.data;
    }

    final repo = ref.read(omnifyRepositoryProvider);
    final fresh = await repo.fetchHomeFeed(
      todaySlug: todaySlug,
      previousFeed: state.valueOrNull,
    );
    unawaited(HomeCacheStore.writeHomeFeed(fresh));
    return fresh;
  }

  Future<void> _revalidateInBackground(String todaySlug) async {
    if (_revalidating) return;
    _revalidating = true;
    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final fresh = await repo.fetchHomeFeed(
        todaySlug: todaySlug,
        previousFeed: state.valueOrNull ?? HomeCacheStore.memoryHome?.data,
      );
      await HomeCacheStore.writeHomeFeed(fresh);
      state = AsyncData<HomeFeedData>(fresh);
    } catch (_) {
      // Keep stale cached feed visible smoothly if background refresh fails.
    } finally {
      _revalidating = false;
    }
  }

  /// Explicit user Pull-to-Refresh: bypasses fresh TTL and fetches live from API.
  Future<void> forceRefresh() async {
    final uid = ref.read(_authUidProvider);
    final todaySlug = ScheduleDaySpec.forDate(DateTime.now()).slug;
    if (uid == null) {
      state = AsyncData<HomeFeedData>(HomeFeedData.seedFallback());
      return;
    }

    final repo = ref.read(omnifyRepositoryProvider);
    try {
      final fresh = await repo.fetchHomeFeed(
        todaySlug: todaySlug,
        previousFeed: state.valueOrNull ?? HomeCacheStore.memoryHome?.data,
      );
      await HomeCacheStore.writeHomeFeed(fresh);
      state = AsyncData<HomeFeedData>(fresh);
    } catch (error, stackTrace) {
      // If we already have cached data, keep it instead of wiping the screen;
      // only show error state when there is nothing cached yet.
      if (!state.hasValue) {
        state = AsyncError<HomeFeedData>(error, stackTrace);
      }
    }
  }
}

final homeFeedProvider = AsyncNotifierProvider<HomeFeedNotifier, HomeFeedData>(
  HomeFeedNotifier.new,
);

/// SWR Schedule provider per day slug: instant cache hit after first visit,
/// silently revalidating in background after 10 minutes.
class ScheduleByDayNotifier
    extends FamilyAsyncNotifier<ScheduleDayGroup, String> {
  static const Duration _freshTtl = Duration(minutes: 10);

  @override
  FutureOr<ScheduleDayGroup> build(String arg) {
    final daySlug = arg;
    final uid = ref.watch(_authUidProvider);
    if (uid == null) {
      final fallback = HomeFeedData.seedFallback();
      final spec = ScheduleDaySpec.bySlug(daySlug);
      return ScheduleDayGroup(
        daySlug: spec.slug,
        dayLabel: spec.label,
        items: fallback.todaySchedule.items,
      );
    }

    final memCached = HomeCacheStore.memorySchedule(daySlug);
    if (memCached != null) {
      if (!memCached.isFresh(_freshTtl)) {
        unawaited(_revalidateDay(daySlug));
      }
      return memCached.data;
    }

    return _loadDayFromDiskOrNetwork(daySlug);
  }

  Future<ScheduleDayGroup> _loadDayFromDiskOrNetwork(String daySlug) async {
    final diskCached = await HomeCacheStore.readSchedule(daySlug);
    if (diskCached != null) {
      if (!diskCached.isFresh(_freshTtl)) {
        unawaited(_revalidateDay(daySlug));
      }
      return diskCached.data;
    }

    final repo = ref.read(omnifyRepositoryProvider);
    final fresh = await repo.fetchSchedule(daySlug);
    unawaited(HomeCacheStore.writeSchedule(fresh));
    return fresh;
  }

  Future<void> _revalidateDay(String daySlug) async {
    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final fresh = await repo.fetchSchedule(daySlug);
      await HomeCacheStore.writeSchedule(fresh);
      state = AsyncData<ScheduleDayGroup>(fresh);
    } catch (_) {}
  }

  Future<void> forceRefresh() async {
    final uid = ref.read(_authUidProvider);
    if (uid == null) return;
    try {
      final repo = ref.read(omnifyRepositoryProvider);
      final fresh = await repo.fetchSchedule(arg);
      await HomeCacheStore.writeSchedule(fresh);
      state = AsyncData<ScheduleDayGroup>(fresh);
    } catch (_) {}
  }
}

final scheduleByDayProvider = AsyncNotifierProvider.family<
    ScheduleByDayNotifier, ScheduleDayGroup, String>(
  ScheduleByDayNotifier.new,
);
