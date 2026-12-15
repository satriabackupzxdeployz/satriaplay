import 'package:cloud_firestore/cloud_firestore.dart';

import 'anime_models.dart';

/// Aggregate profile metadata & watch counters stored at `users/{uid}`.
class UserProfileStats {
  const UserProfileStats({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.totalWatchMinutes = 0,
    this.watchedCount = 0,
    this.updatedAt,
  });

  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
  final int totalWatchMinutes;
  final int watchedCount;
  final DateTime? updatedAt;

  /// Formats watch minutes into concise Indonesian copy (`0 mnt`, `45 mnt`, `1,5 jam`, `48 jam`).
  static String formatWatchMinutes(int totalWatchMinutes) {
    if (totalWatchMinutes <= 0) return '0 mnt';
    if (totalWatchMinutes < 60) return '$totalWatchMinutes mnt';
    final hours = totalWatchMinutes / 60.0;
    if (hours >= 10 || totalWatchMinutes % 60 == 0) {
      return '${hours.round()} jam';
    }
    return '${hours.toStringAsFixed(1).replaceAll('.', ',')} jam';
  }

  String get formattedTotalWatch => formatWatchMinutes(totalWatchMinutes);

  factory UserProfileStats.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return UserProfileStats(
      uid: (data['uid'] as String?)?.trim().isNotEmpty == true
          ? (data['uid'] as String).trim()
          : doc.id,
      displayName: (data['displayName'] as String?)?.trim() ?? '',
      email: (data['email'] as String?)?.trim() ?? '',
      photoUrl: (data['photoUrl'] as String?)?.trim(),
      totalWatchMinutes: (data['totalWatchMinutes'] as num?)?.toInt() ?? 0,
      watchedCount: (data['watchedCount'] as num?)?.toInt() ?? 0,
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
    );
  }
}

/// Bookmarked anime document stored at `users/{uid}/saved/{animeId}`.
class SavedAnimeEntry {
  const SavedAnimeEntry({
    required this.id,
    required this.title,
    this.posterUrl,
    this.type = 'TV',
    this.status = 'Ongoing',
    this.rating,
    this.genres = const <String>[],
    this.views = 0,
    this.currentEpisode,
    required this.savedAt,
  });

  final String id;
  final String title;
  final String? posterUrl;
  final String type;
  final String status;
  final String? rating;
  final List<String> genres;
  final int views;
  final int? currentEpisode;
  final DateTime savedAt;

  String get displayRating {
    final cleaned = rating?.trim();
    if (cleaned == null || cleaned.isEmpty || cleaned == '0' || cleaned == '0.0') {
      return '8.5';
    }
    return cleaned;
  }

  String get metaLine {
    final parts = <String>[
      type,
      if (status.isNotEmpty) status,
      if (currentEpisode != null && currentEpisode! > 0)
        'EP $currentEpisode'
      else if (genres.isNotEmpty)
        genres.take(2).join(', '),
    ];
    return parts.join(' · ');
  }

  String get viewsLine =>
      views > 0 ? '${formatCompactCount(views)} ditonton' : 'Sub Indo';

  factory SavedAnimeEntry.fromAnimeItem(AnimeItem item, {DateTime? now}) {
    return SavedAnimeEntry(
      id: item.id,
      title: item.title,
      posterUrl: item.posterUrl,
      type: item.type,
      status: item.status,
      rating: item.rating,
      genres: item.genres,
      views: item.views,
      currentEpisode: item.currentEpisode,
      savedAt: now ?? DateTime.now(),
    );
  }

  factory SavedAnimeEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawGenres = data['genres'];
    final genres = <String>[];
    if (rawGenres is List) {
      for (final g in rawGenres) {
        final s = g?.toString().trim() ?? '';
        if (s.isNotEmpty) genres.add(s);
      }
    }
    return SavedAnimeEntry(
      id: (data['id'] as String?)?.trim().isNotEmpty == true
          ? (data['id'] as String).trim()
          : doc.id,
      title: (data['title'] as String?)?.trim() ?? 'Tanpa Judul',
      posterUrl: (data['posterUrl'] as String?)?.trim(),
      type: (data['type'] as String?)?.trim() ?? 'TV',
      status: (data['status'] as String?)?.trim() ?? 'Ongoing',
      rating: (data['rating'] as String?)?.trim(),
      genres: genres,
      views: (data['views'] as num?)?.toInt() ?? 0,
      currentEpisode: (data['currentEpisode'] as num?)?.toInt(),
      savedAt: data['savedAt'] is Timestamp
          ? (data['savedAt'] as Timestamp).toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static String _clampRequired(String? raw, int maxLen, String fallback) {
    final trimmed = raw?.trim() ?? '';
    final effective = trimmed.isEmpty ? fallback : trimmed;
    return effective.length > maxLen ? effective.substring(0, maxLen) : effective;
  }

  static String? _clampNullable(String? raw, int maxLen) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.length > maxLen ? trimmed.substring(0, maxLen) : trimmed;
  }

  static List<String> _sanitizeGenres(Iterable<String> raw) {
    final result = <String>[];
    for (final entry in raw) {
      final clean = entry.trim();
      if (clean.isEmpty) continue;
      result.add(clean.length > 64 ? clean.substring(0, 64) : clean);
      if (result.length >= 20) break;
    }
    return result;
  }

  Map<String, dynamic> toFirestore() {
    return <String, dynamic>{
      'id': _clampRequired(id, 200, 'item'),
      'title': _clampRequired(title, 300, 'Tanpa Judul'),
      'posterUrl': posterUrl,
      'type': _clampRequired(type, 50, 'TV'),
      'status': _clampRequired(status, 50, 'Ongoing'),
      'rating': _clampNullable(rating, 20),
      'genres': _sanitizeGenres(genres),
      'views': views.clamp(0, 2000000000),
      'currentEpisode': currentEpisode?.clamp(0, 100000),
      'savedAt': FieldValue.serverTimestamp(),
    };
  }
}

/// Active continue-watching progress stored at `users/{uid}/watch_progress/{animeId}`.
class WatchProgressEntry {
  const WatchProgressEntry({
    required this.animeId,
    required this.title,
    this.posterUrl,
    this.bannerUrl,
    required this.episodeNumber,
    required this.episodeLabel,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.updatedAt,
  });

  final String animeId;
  final String title;
  final String? posterUrl;
  final String? bannerUrl;
  final int episodeNumber;
  final String episodeLabel;
  final int positionSeconds;
  final int durationSeconds;
  final DateTime updatedAt;

  double get progressFactor {
    if (durationSeconds <= 0) return 0.0;
    return (positionSeconds / durationSeconds).clamp(0.0, 1.0);
  }

  String get metaLabel {
    final remainingSec = (durationSeconds - positionSeconds).clamp(0, durationSeconds);
    final remainingMin = (remainingSec / 60).ceil();
    return 'Sisa $remainingMin mnt · ${_formatClock(positionSeconds)} / ${_formatClock(durationSeconds)}';
  }

  static String _formatClock(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = safe ~/ 60;
    final secs = safe % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  factory WatchProgressEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final epNum = (data['episodeNumber'] as num?)?.toInt() ?? 1;
    final rawLabel = (data['episodeLabel'] as String?)?.trim();
    return WatchProgressEntry(
      animeId: (data['animeId'] as String?)?.trim().isNotEmpty == true
          ? (data['animeId'] as String).trim()
          : doc.id,
      title: (data['title'] as String?)?.trim() ?? 'Tanpa Judul',
      posterUrl: (data['posterUrl'] as String?)?.trim(),
      bannerUrl: (data['bannerUrl'] as String?)?.trim(),
      episodeNumber: epNum,
      episodeLabel: (rawLabel != null && rawLabel.isNotEmpty)
          ? rawLabel
          : (epNum > 0 ? 'EP $epNum' : 'Movie'),
      positionSeconds: (data['positionSeconds'] as num?)?.toInt() ?? 0,
      durationSeconds: (data['durationSeconds'] as num?)?.toInt() ?? 1440,
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toFirestore() {
    return <String, dynamic>{
      'animeId': animeId,
      'title': title,
      'posterUrl': posterUrl,
      'bannerUrl': bannerUrl,
      'episodeNumber': episodeNumber,
      'episodeLabel': episodeLabel,
      'positionSeconds': positionSeconds,
      'durationSeconds': durationSeconds,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

/// Completed episode history stored at `users/{uid}/watch_history/{entryId}`.
class WatchHistoryEntry {
  const WatchHistoryEntry({
    required this.id,
    required this.animeId,
    required this.title,
    this.posterUrl,
    required this.episodeNumber,
    required this.episodeLabel,
    required this.watchedMinutes,
    required this.watchedAt,
  });

  final String id;
  final String animeId;
  final String title;
  final String? posterUrl;
  final int episodeNumber;
  final String episodeLabel;
  final int watchedMinutes;
  final DateTime watchedAt;

  String get displayTitle =>
      episodeLabel.isNotEmpty ? '$title · $episodeLabel' : title;

  String get relativeCompletedLabel {
    final diff = DateTime.now().difference(watchedAt);
    if (diff.inMinutes < 2) return 'Selesai ditonton · Baru saja';
    if (diff.inMinutes < 60) {
      return 'Selesai ditonton · ${diff.inMinutes} mnt lalu';
    }
    if (diff.inHours < 24) {
      return 'Selesai ditonton · ${diff.inHours} jam lalu';
    }
    if (diff.inDays == 1) return 'Selesai ditonton · Kemarin';
    return 'Selesai ditonton · ${diff.inDays} hari lalu';
  }

  factory WatchHistoryEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final epNum = (data['episodeNumber'] as num?)?.toInt() ?? 1;
    final rawLabel = (data['episodeLabel'] as String?)?.trim();
    return WatchHistoryEntry(
      id: doc.id,
      animeId: (data['animeId'] as String?)?.trim() ?? doc.id,
      title: (data['title'] as String?)?.trim() ?? 'Tanpa Judul',
      posterUrl: (data['posterUrl'] as String?)?.trim(),
      episodeNumber: epNum,
      episodeLabel: (rawLabel != null && rawLabel.isNotEmpty)
          ? rawLabel
          : (epNum > 0 ? 'Ep $epNum' : 'Movie'),
      watchedMinutes: (data['watchedMinutes'] as num?)?.toInt() ?? 24,
      watchedAt: data['watchedAt'] is Timestamp
          ? (data['watchedAt'] as Timestamp).toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toFirestore() {
    return <String, dynamic>{
      'animeId': animeId,
      'title': title,
      'posterUrl': posterUrl,
      'episodeNumber': episodeNumber,
      'episodeLabel': episodeLabel,
      'watchedMinutes': watchedMinutes,
      'watchedAt': FieldValue.serverTimestamp(),
    };
  }
}

/// Upgrades Google's default `=s96-c` avatar URL to crisp `=s256-c` resolution.
String? normalizeGooglePhotoUrl(String? rawUrl) {
  final trimmed = rawUrl?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  if (trimmed.contains('googleusercontent.com')) {
    return trimmed.replaceFirst(RegExp(r'=s\d+-c$'), '=s256-c');
  }
  return trimmed;
}
