import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/data/omnify_repository.dart';
import '../../../core/models/anime_models.dart';
import '../../../core/services/fcm_notification_service.dart';
import '../../../core/services/system_notification_service.dart';
import '../../home/providers/home_providers.dart';
import '../../profile/providers/profile_providers.dart';
import '../models/notification_item.dart';

/// Active filter capsule tab on `09 / Notifikasi - Omnime`.
final selectedNotificationFilterProvider =
    StateProvider<NotificationFilterTab>((ref) => NotificationFilterTab.all);

/// Persists read notification IDs in `SharedPreferences` so read state survives
/// app restarts and updates the dock badge immediately.
class NotificationReadIdsNotifier extends Notifier<Set<String>> {
  static const String _storageKey = 'omnime_notif_read_ids_v1';
  static const int _maxStoredIds = 180;

  @override
  Set<String> build() {
    unawaited(_hydrate());
    return const <String>{};
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_storageKey);
      if (list != null && list.isNotEmpty) {
        state = {...state, ...list};
      }
    } catch (_) {
      // Safe no-op in widget tests.
    }
  }

  Future<void> markRead(String id) async {
    if (id.isEmpty || state.contains(id)) return;
    final next = <String>{...state, id};
    state = next;
    await _persist(next);
  }

  Future<void> markAllRead(Iterable<String> ids) async {
    final next = <String>{...state, ...ids.where((e) => e.isNotEmpty)};
    if (next.length == state.length) return;
    state = next;
    await _persist(next);
  }

  Future<void> _persist(Set<String> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trimmed = ids.length > _maxStoredIds
          ? ids.toList(growable: false).sublist(ids.length - _maxStoredIds)
          : ids.toList(growable: false);
      await prefs.setStringList(_storageKey, trimmed);
    } catch (_) {}
  }
}

final notificationReadIdsProvider =
    NotifierProvider<NotificationReadIdsNotifier, Set<String>>(
  NotificationReadIdsNotifier.new,
);

/// Persists the `Pengingat Rilis Episode` iOS 26 toggle state.
class ReleaseReminderToggleNotifier extends Notifier<bool> {
  static const String _storageKey = 'omnime_notif_release_reminders_v1';

  @override
  bool build() {
    unawaited(_hydrate());
    return true;
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_storageKey);
      if (saved != null && saved != state) {
        state = saved;
      }
    } catch (_) {}
  }

  Future<void> setEnabled(bool enabled) async {
    if (state == enabled) return;
    state = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_storageKey, enabled);
    } catch (_) {}
  }
}

final releaseReminderEnabledProvider =
    NotifierProvider<ReleaseReminderToggleNotifier, bool>(
  ReleaseReminderToggleNotifier.new,
);

/// Builds the real-time notification feed from live Home feed (latest releases,
/// donghua updates, today's schedule, newly added movies) prioritized by the
/// user's Firestore saved anime list.
final notificationItemsProvider = Provider<List<OmnimeNotificationItem>>((ref) {
  final feed = ref.watch(homeFeedProvider).valueOrNull;
  if (feed == null) return const <OmnimeNotificationItem>[];

  final savedEntries = ref.watch(savedAnimeProvider).valueOrNull ?? const [];
  final savedIds = savedEntries.map((e) => e.id).toSet();
  final readIds = ref.watch(notificationReadIdsProvider);

  final todayItems = <OmnimeNotificationItem>[];
  final earlierItems = <OmnimeNotificationItem>[];
  final seenAnimeToday = <String>{};
  final seenAnimeEarlier = <String>{};

  bool isTodayTimestamp(String? uploadedAgo) {
    final text = uploadedAgo?.toLowerCase().trim() ?? '';
    if (text.isEmpty) return true;
    if (text.contains('kemarin') ||
        text.contains('hari') ||
        text.contains('minggu') ||
        text.contains('bulan') ||
        text.contains('tahun')) {
      return text.contains('hari ini');
    }
    return true;
  }

  String scheduleHeadline(ScheduleItem item) {
    final mins = item.airMinutesOfDay;
    if (mins == null) {
      return 'Tayang hari ini · ${item.cleanTime}';
    }
    if (mins < 12 * 60) {
      return 'Tayang pagi ini · ${item.displayClock} WIB';
    }
    if (mins < 18 * 60) {
      return 'Tayang sore ini · ${item.displayClock} WIB';
    }
    return 'Tayang malam ini · ${item.displayClock} WIB';
  }

  // Sort latest releases & donghua with saved anime prioritized first.
  final latestSorted = [...feed.latestEpisodes]..sort((a, b) {
      final aSaved = savedIds.contains(a.id) ? 0 : 1;
      final bSaved = savedIds.contains(b.id) ? 0 : 1;
      return aSaved.compareTo(bSaved);
    });

  final donghuaSorted = [...feed.donghua]..sort((a, b) {
      final aSaved = savedIds.contains(a.id) ? 0 : 1;
      final bSaved = savedIds.contains(b.id) ? 0 : 1;
      return aSaved.compareTo(bSaved);
    });

  // 1. Primary Episode Release today (top latest anime)
  final todayLatestPool = <AnimeItem>[];
  final earlierLatestPool = <AnimeItem>[];
  for (final item in latestSorted) {
    if (isTodayTimestamp(item.uploadedAgo)) {
      todayLatestPool.add(item);
    } else {
      earlierLatestPool.add(item);
    }
  }

  // Pick top latest episode release for Today
  if (todayLatestPool.isNotEmpty) {
    final top = todayLatestPool.first;
    seenAnimeToday.add(top.id);
    final notifId = 'ep:${top.id}:${top.currentEpisode ?? 0}';
    final epTitle = (top.currentEpisode != null && top.currentEpisode! > 0)
        ? 'Episode ${top.currentEpisode} sudah tayang'
        : 'Episode baru sudah tayang';
    todayItems.add(
      OmnimeNotificationItem(
        id: notifId,
        category: NotificationCategory.episodeRelease,
        title: epTitle,
        body: '${top.title} · Sub Indo',
        timeLabel: top.uploadedAgo?.trim().isNotEmpty == true
            ? top.uploadedAgo!.trim()
            : 'Baru saja',
        isToday: true,
        isUnread: !readIds.contains(notifId),
        isPrimaryAction: true,
        isSavedAnime: savedIds.contains(top.id),
        animeItem: top,
        posterUrl: top.posterUrl,
        assetPoster: top.assetPoster,
      ),
    );
  }

  // 2. Schedule Reminder(s) for today (saved anime first, then highest views)
  final scheduleSorted = [...feed.todaySchedule.items]..sort((a, b) {
      final aSaved = savedIds.contains(a.id) ? 0 : 1;
      final bSaved = savedIds.contains(b.id) ? 0 : 1;
      if (aSaved != bSaved) return aSaved.compareTo(bSaved);
      return b.views.compareTo(a.views);
    });

  final todayDayLabel = feed.todaySchedule.dayLabel;
  int scheduleAdded = 0;
  for (final sched in scheduleSorted) {
    if (scheduleAdded >= 2) break;
    if (seenAnimeToday.contains(sched.id) && scheduleSorted.length > 1) {
      continue;
    }
    seenAnimeToday.add(sched.id);
    final notifId =
        'sched:${feed.todaySchedule.daySlug}:${sched.id}:${sched.episode ?? 0}';
    todayItems.add(
      OmnimeNotificationItem(
        id: notifId,
        category: NotificationCategory.scheduleReminder,
        title: scheduleHeadline(sched),
        body: '${sched.title} · ${sched.episodeBadge}',
        timeLabel: 'Pengingat jadwal · $todayDayLabel',
        isToday: true,
        isUnread: !readIds.contains(notifId),
        isPrimaryAction: false,
        isSavedAnime: savedIds.contains(sched.id),
        animeItem: sched.toAnimeItem(),
        scheduleItem: sched,
        posterUrl: sched.posterUrl,
        assetPoster: sched.assetPoster,
      ),
    );
    scheduleAdded++;
  }

  // 3. Donghua & additional latest releases in Today (allow up to 5 items total)
  final secondTodayCandidates = <AnimeItem>[
    ...todayLatestPool.skip(1).take(3),
    ...donghuaSorted.take(2),
  ];
  for (final item in secondTodayCandidates) {
    if (todayItems.length >= 6) break;
    if (!seenAnimeToday.add(item.id)) continue;
    final notifId = 'ep:${item.id}:${item.currentEpisode ?? 0}';
    final epTitle = (item.currentEpisode != null && item.currentEpisode! > 0)
        ? 'Episode ${item.currentEpisode} sudah tayang'
        : 'Episode baru sudah tayang';
    final isDonghua = item.type.toLowerCase() == 'donghua';
    todayItems.add(
      OmnimeNotificationItem(
        id: notifId,
        category: NotificationCategory.episodeRelease,
        title: epTitle,
        body: isDonghua
            ? '${item.title} · Donghua · Sub Indo'
            : '${item.title} · ${item.type} · Sub Indo',
        timeLabel: item.uploadedAgo?.trim().isNotEmpty == true
            ? item.uploadedAgo!.trim()
            : 'Hari ini',
        isToday: true,
        isUnread: !readIds.contains(notifId),
        isPrimaryAction: false,
        isSavedAnime: savedIds.contains(item.id),
        animeItem: item,
        posterUrl: item.posterUrl,
        assetPoster: item.assetPoster,
      ),
    );
  }

  // 4. Kemarin & Sebelumnya: older latest releases (or remaining latest items)
  final earlierCandidates = <AnimeItem>[
    ...earlierLatestPool,
    ...todayLatestPool.where((e) => !seenAnimeToday.contains(e.id)),
  ];
  for (final item in earlierCandidates) {
    if (earlierItems.length >= 3) break;
    if (seenAnimeToday.contains(item.id) || !seenAnimeEarlier.add(item.id)) {
      continue;
    }
    final notifId = 'ep_prev:${item.id}:${item.currentEpisode ?? 0}';
    final epTitle = (item.currentEpisode != null && item.currentEpisode! > 0)
        ? 'Episode ${item.currentEpisode} sudah tayang'
        : 'Episode terbaru tersedia';
    earlierItems.add(
      OmnimeNotificationItem(
        id: notifId,
        category: NotificationCategory.episodeRelease,
        title: epTitle,
        body: '${item.title} · ${item.type}',
        timeLabel: item.uploadedAgo?.trim().isNotEmpty == true
            ? item.uploadedAgo!.trim()
            : 'Sebelumnya · Sub Indo',
        isToday: false,
        isUnread: false,
        isPrimaryAction: false,
        isSavedAnime: savedIds.contains(item.id),
        animeItem: item,
        posterUrl: item.posterUrl,
        assetPoster: item.assetPoster,
      ),
    );
  }

  // 5. Movie baru ditambahkan in Kemarin & Sebelumnya
  if (feed.movies.isNotEmpty) {
    final movie = feed.movies.first;
    final notifId = 'movie:${movie.id}';
    earlierItems.add(
      OmnimeNotificationItem(
        id: notifId,
        category: NotificationCategory.movieAdded,
        title: 'Movie baru ditambahkan',
        body: '${movie.title} · ★ ${movie.displayRating}',
        timeLabel: movie.uploadedAgo?.trim().isNotEmpty == true
            ? movie.uploadedAgo!.trim()
            : 'Katalog Movie · Sub Indo',
        isToday: false,
        isUnread: false,
        isPrimaryAction: false,
        isSavedAnime: savedIds.contains(movie.id),
        animeItem: movie,
        posterUrl: movie.posterUrl ?? movie.bannerUrl,
        assetPoster: movie.assetPoster,
      ),
    );
  }

  // Also add extra schedule items into Kemarin/Lainnya when user switches to
  // Jadwal Tayang filter so the Schedule filter always feels rich & useful.
  if (scheduleSorted.length > 2) {
    for (final sched in scheduleSorted.skip(2).take(3)) {
      if (seenAnimeToday.contains(sched.id) ||
          !seenAnimeEarlier.add(sched.id)) {
        continue;
      }
      final notifId =
          'sched_extra:${feed.todaySchedule.daySlug}:${sched.id}:${sched.episode ?? 0}';
      earlierItems.add(
        OmnimeNotificationItem(
          id: notifId,
          category: NotificationCategory.scheduleReminder,
          title: scheduleHeadline(sched),
          body: '${sched.title} · ${sched.episodeBadge}',
          timeLabel: 'Jadwal $todayDayLabel · WIB',
          isToday: false,
          isUnread: false,
          isPrimaryAction: false,
          isSavedAnime: savedIds.contains(sched.id),
          animeItem: sched.toAnimeItem(),
          scheduleItem: sched,
          posterUrl: sched.posterUrl,
          assetPoster: sched.assetPoster,
        ),
      );
    }
  }

  return <OmnimeNotificationItem>[...todayItems, ...earlierItems];
});

/// Total unread notification count (drives both `N belum dibaca` and the
/// floating Liquid Glass Dock's `Notif` blue indicator dot!).
final unreadNotificationCountProvider = Provider<int>((ref) {
  final items = ref.watch(notificationItemsProvider);
  return items.where((e) => e.isUnread).length;
});

/// Shared coordinator ensuring newly arrived unread notifications post to the
/// Android notification shade whenever release reminders are enabled.
abstract final class NotificationTraySync {
  static bool _syncing = false;
  static bool _queuedAnother = false;

  static Future<String?> resolveBannerUrl(
    OmnifyRepository repo,
    SatriaPlayNotificationItem item,
  ) async {
    final existingBanner = item.animeItem?.bannerUrl?.trim();
    if (existingBanner != null && existingBanner.isNotEmpty) {
      return existingBanner;
    }
    final animeId = item.animeItem?.id.trim();
    if (animeId != null && animeId.isNotEmpty) {
      try {
        final detail = await repo
            .fetchAnimeDetail(animeId, fallbackSeed: item.animeItem)
            .timeout(const Duration(milliseconds: 2400));
        final fetched = detail.bannerUrl?.trim();
        if (fetched != null && fetched.isNotEmpty) return fetched;
      } catch (_) {}
    }
    return item.posterUrl;
  }

  static Future<void> syncUnseenToday({
    required OmnifyRepository repo,
    required List<SatriaPlayNotificationItem> items,
    required bool reminderEnabled,
    int maxPerBurst = 2,
  }) async {
    if (!reminderEnabled) {
      unawaited(FcmNotificationService.syncTopicSubscription(enabled: false));
      return;
    }
    if (items.isEmpty) return;
    if (_syncing) {
      _queuedAnother = true;
      return;
    }
    _syncing = true;
    try {
      final permitted = await SystemNotificationService.hasPermission();
      if (!permitted) return;

      // Subscribe device to realtime FCM episode release topic so notifications
      // arrive even when the app is completely closed.
      unawaited(FcmNotificationService.syncTopicSubscription(enabled: true));

      // Schedule native background alarms for upcoming schedule reminders today
      // so they fire at airing time even when the app is closed.
      final now = DateTime.now();
      final nowMinutes = now.hour * 60 + now.minute;
      for (final item in items) {
        if (item.category != NotificationCategory.scheduleReminder ||
            !item.isToday) {
          continue;
        }
        final airMin = item.scheduleItem?.airMinutesOfDay;
        if (airMin == null || airMin <= nowMinutes) continue;
        final triggerAt = DateTime(
          now.year,
          now.month,
          now.day,
          airMin ~/ 60,
          airMin % 60,
        );
        final animeId = item.animeItem?.id.trim() ?? '';
        unawaited(
          SystemNotificationService.scheduleNotification(
            stableKey: item.id,
            triggerAt: triggerAt,
            title: item.title,
            body: item.body,
            subText: 'Jadwal Tayang',
            route: animeId.isNotEmpty
                ? '/anime/${Uri.encodeComponent(animeId)}'
                : null,
          ),
        );
      }
    } finally {
      _syncing = false;
      if (_queuedAnother) {
        _queuedAnother = false;
        unawaited(
          syncUnseenToday(
            repo: repo,
            items: items,
            reminderEnabled: reminderEnabled,
            maxPerBurst: maxPerBurst,
          ),
        );
      }
    }
  }
}
