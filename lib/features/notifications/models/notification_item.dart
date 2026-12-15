import '../../../core/models/anime_models.dart';

enum NotificationCategory {
  episodeRelease,
  scheduleReminder,
  movieAdded,
}

enum NotificationFilterTab {
  all('Semua'),
  newEpisodes('Episode Baru'),
  schedule('Jadwal Tayang');

  const NotificationFilterTab(this.label);

  final String label;
}

/// Real-data notification entry synthesized from live `/anime/latest`,
/// `/anime/donghua`, `/anime/schedule`, `/anime/movies`, and Firestore bookmarks.
class OmnimeNotificationItem {
  const OmnimeNotificationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.timeLabel,
    required this.isToday,
    required this.isUnread,
    required this.isPrimaryAction,
    required this.isSavedAnime,
    this.animeItem,
    this.scheduleItem,
    this.posterUrl,
    this.assetPoster,
  });

  final String id;
  final NotificationCategory category;
  final String title;
  final String body;
  final String timeLabel;
  final bool isToday;
  final bool isUnread;
  final bool isPrimaryAction;
  final bool isSavedAnime;
  final AnimeItem? animeItem;
  final ScheduleItem? scheduleItem;
  final String? posterUrl;
  final String? assetPoster;

  bool matchesFilter(NotificationFilterTab filter) {
    switch (filter) {
      case NotificationFilterTab.all:
        return true;
      case NotificationFilterTab.newEpisodes:
        return category == NotificationCategory.episodeRelease ||
            category == NotificationCategory.movieAdded;
      case NotificationFilterTab.schedule:
        return category == NotificationCategory.scheduleReminder;
    }
  }
}
