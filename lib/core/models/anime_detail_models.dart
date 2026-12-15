import 'dart:math' as math;

import 'anime_models.dart';

/// Single episode entry returned by `GET /anime/detail?id=<id>`.
class AnimeEpisode {
  const AnimeEpisode({
    required this.episodeNumber,
    required this.title,
    required this.episodeId,
    this.releasedAt,
    this.uploadedAgo,
    this.durationLabel,
    this.thumbnailUrl,
  });

  final int episodeNumber;
  final String title;
  final String episodeId;
  final String? releasedAt;
  final String? uploadedAgo;
  final String? durationLabel;
  final String? thumbnailUrl;

  String get formattedNumber =>
      episodeNumber < 10 ? '0$episodeNumber' : '$episodeNumber';

  /// Returns whether `title` is a real descriptive episode title (not just `Ep 12`).
  bool get hasDescriptiveTitle {
    final t = title.trim();
    if (t.isEmpty) return false;
    return !RegExp(
      r'^(ep|eps|episode)\s*\.?\s*\d+$',
      caseSensitive: false,
    ).hasMatch(t);
  }

  /// Resolves relative release time from `uploadedAgo` or `releasedAt` ISO timestamp.
  String? resolveRelativeRelease({String? fallbackUploadedAgo}) {
    final ago = uploadedAgo?.trim();
    if (ago != null && ago.isNotEmpty) return ago;

    final rawDate = releasedAt?.trim();
    if (rawDate != null && rawDate.isNotEmpty) {
      final parsed = DateTime.tryParse(rawDate);
      if (parsed != null) {
        final diff = DateTime.now().difference(parsed.toLocal());
        if (diff.isNegative || diff.inMinutes < 2) return 'Baru dirilis';
        if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
        if (diff.inHours < 24) return '${diff.inHours} jam lalu';
        if (diff.inDays < 7) return '${diff.inDays} hari lalu';
        if (diff.inDays < 28) return '${diff.inDays ~/ 7} minggu lalu';
        if (diff.inDays < 365) {
          return '${math.max(1, diff.inDays ~/ 30)} bulan lalu';
        }
        return '${diff.inDays ~/ 365} tahun lalu';
      }
      // Non-ISO human date string (e.g. "12 Okt 2026")
      return rawDate;
    }

    final fallback = fallbackUploadedAgo?.trim();
    if (fallback != null && fallback.isNotEmpty) return fallback;
    return null;
  }

  String displaySubtitle({String? fallbackUploadedAgo}) {
    final rel = resolveRelativeRelease(
      fallbackUploadedAgo: fallbackUploadedAgo,
    );
    if (rel != null && rel.isNotEmpty) return '$rel · Sub Indo';
    return 'Sub Indo · 1080p HD';
  }

  factory AnimeEpisode.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) {
        final match = RegExp(r'\d+').firstMatch(v);
        if (match != null) return int.tryParse(match.group(0)!) ?? 0;
      }
      return 0;
    }

    String? parseStr(dynamic v) {
      final s = v?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    final epNum = parseInt(
      json['episode_number'] ?? json['number'] ?? json['episode'] ?? json['index'],
    );
    final rawTitle = parseStr(json['title'] ?? json['name']);
    return AnimeEpisode(
      episodeNumber: epNum,
      title: rawTitle ?? (epNum > 0 ? 'Ep $epNum' : 'Episode'),
      episodeId: parseStr(json['episode_id'] ?? json['id'] ?? json['slug']) ?? '',
      releasedAt: parseStr(
        json['released_at'] ??
            json['created_at'] ??
            json['updated_at'] ??
            json['release_date'] ??
            json['aired_at'] ??
            json['aired'] ??
            json['published_at'] ??
            json['uploaded_at'] ??
            json['date'],
      ),
      uploadedAgo: parseStr(
        json['uploaded_ago'] ??
            json['time_ago'] ??
            json['relative_time'] ??
            json['released_ago'] ??
            json['ago'],
      ),
      durationLabel: parseStr(
        json['duration'] ?? json['length'] ?? json['runtime'],
      ),
      thumbnailUrl: parseStr(
        json['thumbnail'] ??
            json['thumb'] ??
            json['image'] ??
            json['screenshot'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'episode_number': episodeNumber,
      'title': title,
      'episode_id': episodeId,
      if (releasedAt != null) 'released_at': releasedAt,
      if (uploadedAgo != null) 'uploaded_ago': uploadedAgo,
      if (durationLabel != null) 'duration': durationLabel,
      if (thumbnailUrl != null) 'thumbnail': thumbnailUrl,
    };
  }
}

/// Related anime entry (Prequel, Sequel, Side Story, etc.) from `/anime/detail`.
class AnimeRelation {
  const AnimeRelation({
    this.id,
    required this.relationType,
    required this.title,
    this.type = 'TV',
    this.status = 'Completed',
    this.rating,
    this.posterUrl,
  });

  final String? id;
  final String relationType;
  final String title;
  final String type;
  final String status;
  final String? rating;
  final String? posterUrl;

  String get displayRating {
    final cleaned = rating?.trim();
    if (cleaned == null || cleaned.isEmpty || cleaned == '0' || cleaned == '0.0') {
      return '8.5';
    }
    return cleaned;
  }

  factory AnimeRelation.fromJson(Map<String, dynamic> json) {
    String? parseStr(dynamic v) {
      final s = v?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return AnimeRelation(
      id: parseStr(json['id'] ?? json['anime_id'] ?? json['slug']),
      relationType: parseStr(json['relation_type']) ?? 'Terkait',
      title: parseStr(json['title']) ?? 'Tanpa Judul',
      type: parseStr(json['type']) ?? 'TV',
      status: parseStr(json['status']) ?? 'Completed',
      rating: parseStr(json['rating'] ?? json['score']),
      posterUrl: parseStr(json['poster']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (id != null) 'id': id,
      'relation_type': relationType,
      'title': title,
      'type': type,
      'status': status,
      if (rating != null) 'rating': rating,
      if (posterUrl != null) 'poster': posterUrl,
    };
  }
}

/// Complete anime detail model backing the detail screen.
class AnimeDetail {
  const AnimeDetail({
    required this.id,
    required this.title,
    this.altTitles = const <String>[],
    this.synopsis,
    this.posterUrl,
    this.bannerUrl,
    this.assetPoster,
    this.assetBanner,
    this.rating,
    this.status = 'Ongoing',
    this.type = 'TV',
    this.origin,
    this.duration,
    this.studio,
    this.season,
    this.genres = const <String>[],
    this.views = 0,
    this.favorites = 0,
    this.uploadedAgo,
    this.trailerUrl,
    this.episodes = const <AnimeEpisode>[],
    this.relations = const <AnimeRelation>[],
    this.isFullDetailLoaded = true,
  });

  final String id;
  final String title;
  final List<String> altTitles;
  final String? synopsis;
  final String? posterUrl;
  final String? bannerUrl;
  final String? assetPoster;
  final String? assetBanner;
  final String? rating;
  final String status;
  final String type;
  final String? origin;
  final String? duration;
  final String? studio;
  final String? season;
  final List<String> genres;
  final int views;
  final int favorites;
  final String? uploadedAgo;
  final String? trailerUrl;
  final List<AnimeEpisode> episodes;
  final List<AnimeRelation> relations;
  final bool isFullDetailLoaded;

  String get displayRating {
    final cleaned = rating?.trim();
    if (cleaned == null || cleaned.isEmpty || cleaned == '0' || cleaned == '0.0') {
      return '8.5';
    }
    return cleaned;
  }

  /// e.g. `ONA · Winter 2026` or `TV · JP`
  String get typeSeasonLine {
    final parts = <String>[
      type,
      if (season != null && season!.trim().isNotEmpty) season!.trim(),
    ];
    return parts.join(' · ');
  }

  /// e.g. `David Production · 27 mnt/ep`
  String get studioDurationLine {
    final cleanDur = compactDuration;
    final parts = <String>[
      if (studio != null && studio!.trim().isNotEmpty) studio!.trim(),
      if (cleanDur != null && cleanDur.isNotEmpty) cleanDur,
    ];
    if (parts.isNotEmpty) return parts.join(' · ');
    if (genres.isNotEmpty) return genres.take(2).join(' · ');
    return 'Sub Indo · 1080p HD';
  }

  /// Converts `"27 menit per episode"` -> `"27 mnt/ep"` and `"24 min per ep"` -> `"24 mnt/ep"`.
  String? get compactDuration {
    final raw = duration?.trim();
    if (raw == null || raw.isEmpty) return null;
    final mins = RegExp(r'(\d+)').firstMatch(raw)?.group(1);
    if (mins != null) {
      if (type.toLowerCase() == 'movie') return '$mins mnt';
      return '$mins mnt/ep';
    }
    return raw;
  }

  /// Short clock badge for episode thumbnails (e.g. `27:00` or `HD`).
  String get episodeDurationBadge {
    final raw = duration?.trim();
    if (raw != null && raw.isNotEmpty) {
      final mins = RegExp(r'(\d+)').firstMatch(raw)?.group(1);
      if (mins != null) return '$mins:00';
    }
    return '24:00';
  }

  String get cleanSynopsis {
    final raw = synopsis?.trim();
    if (raw != null && raw.isNotEmpty) {
      final cleaned = raw
          .replaceAll(
            RegExp(r'Catatan:\s*Sinopsis diterjemahkan.*$', dotAll: true),
            '',
          )
          .replaceAll(RegExp(r'\(Source:\s*[^)]+\)', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (cleaned.isNotEmpty) return cleaned;
    }
    final genrePart = genres.isNotEmpty
        ? genres.take(3).join(', ')
        : 'Pilihan Unggulan';
    return 'Anime $type bergenre $genrePart tersedia lengkap dengan subtitle Indonesia di SatriaPlay.';
  }

  int get firstEpisodeNumber {
    if (episodes.isEmpty) return 1;
    int? minEp;
    for (final ep in episodes) {
      if (ep.episodeNumber > 0 && (minEp == null || ep.episodeNumber < minEp)) {
        minEp = ep.episodeNumber;
      }
    }
    return minEp ?? 1;
  }

  int get latestEpisodeNumber {
    if (episodes.isEmpty) return 1;
    int maxEp = episodes.first.episodeNumber;
    for (final ep in episodes) {
      if (ep.episodeNumber > maxEp) maxEp = ep.episodeNumber;
    }
    return maxEp > 0 ? maxEp : 1;
  }

  /// Converts to `AnimeItem` for Firestore bookmarking (`toggleSavedAnime`).
  AnimeItem toAnimeItem() {
    return AnimeItem(
      id: id,
      title: title,
      posterUrl: posterUrl,
      bannerUrl: bannerUrl,
      assetPoster: assetPoster,
      assetBanner: assetBanner,
      rating: rating,
      type: type,
      origin: origin,
      status: status,
      genres: genres,
      views: views,
      favorites: favorites,
      currentEpisode: episodes.isNotEmpty ? latestEpisodeNumber : null,
      uploadedAgo: uploadedAgo,
      synopsis: synopsis,
    );
  }

  /// Instant optimistic placeholder built from a Home/Profile `AnimeItem`
  /// while `/anime/detail?id=...` loads full episode list & studio metadata.
  factory AnimeDetail.fromSeedItem(AnimeItem item) {
    return AnimeDetail(
      id: item.id,
      title: item.title,
      synopsis: item.synopsis,
      posterUrl: item.posterUrl,
      bannerUrl: item.bannerUrl,
      assetPoster: item.assetPoster,
      assetBanner: item.assetBanner,
      rating: item.rating,
      status: item.status,
      type: item.type,
      origin: item.origin,
      genres: item.genres,
      views: item.views,
      favorites: item.favorites,
      uploadedAgo: item.uploadedAgo,
      isFullDetailLoaded: false,
    );
  }

  factory AnimeDetail.fromJson(
    Map<String, dynamic> json, {
    AnimeItem? fallbackSeed,
  }) {
    String? parseStr(dynamic v) {
      final s = v?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    String? parseUrl(dynamic v) {
      if (v is Map) return parseStr(v['url'] ?? v['src']);
      return parseStr(v);
    }

    int parseInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v.trim()) ?? 0;
      return 0;
    }

    List<String> parseStrList(dynamic raw) {
      if (raw is String) {
        return raw.split(RegExp(r'[,/|·]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList(growable: false);
      }
      if (raw is! List) return const <String>[];
      return raw
          .map((e) => e is Map ? (e['name'] ?? e['title']).toString().trim() : e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }

    final rawEpisodes =
        json['episodes'] ?? json['episode_list'] ?? json['chapters'];
    final episodes = <AnimeEpisode>[];
    if (rawEpisodes is List) {
      for (final entry in rawEpisodes) {
        if (entry is Map) {
          episodes.add(
            AnimeEpisode.fromJson(Map<String, dynamic>.from(entry)),
          );
        }
      }
    }

    final rawRelations = json['relations'];
    final relations = <AnimeRelation>[];
    if (rawRelations is List) {
      for (final entry in rawRelations) {
        if (entry is Map) {
          relations.add(
            AnimeRelation.fromJson(Map<String, dynamic>.from(entry)),
          );
        }
      }
    }

    final parsedGenres = parseStrList(json['genres'] ?? json['genre']);
    final parsedViews = parseInt(json['views'] ?? json['views_raw'] ?? json['total_views']);
    final parsedFavs = parseInt(json['favorites'] ?? json['favorites_raw']);

    return AnimeDetail(
      id: parseStr(json['id'] ?? json['subjectId']) ?? fallbackSeed?.id ?? '',
      title: parseStr(json['title'] ?? json['name'] ?? json['title_alt']) ?? fallbackSeed?.title ?? 'Tanpa Judul',
      altTitles: parseStrList(json['alt_titles']),
      synopsis: parseStr(json['synopsis'] ?? json['description']) ??
          fallbackSeed?.synopsis,
      posterUrl: parseUrl(json['poster'] ?? json['image_poster'] ?? json['thumbnail'] ?? json['cover']) ?? fallbackSeed?.posterUrl,
      bannerUrl: parseUrl(json['banner'] ?? json['image_cover'] ?? json['cover']) ?? fallbackSeed?.bannerUrl,
      assetPoster: fallbackSeed?.assetPoster,
      assetBanner: fallbackSeed?.assetBanner,
      rating: parseStr(json['rating'] ?? json['score']) ?? fallbackSeed?.rating,
      status: parseStr(json['status']) ?? fallbackSeed?.status ?? 'Ongoing',
      type: parseStr(json['type']) ?? fallbackSeed?.type ?? 'TV',
      origin: parseStr(json['origin']) ?? fallbackSeed?.origin,
      duration: parseStr(json['duration']),
      studio: parseStr(json['studio']),
      season: parseStr(json['season']),
      genres: parsedGenres.isNotEmpty
          ? parsedGenres
          : (fallbackSeed?.genres ?? const <String>[]),
      views: parsedViews > 0 ? parsedViews : (fallbackSeed?.views ?? 0),
      favorites: parsedFavs > 0 ? parsedFavs : (fallbackSeed?.favorites ?? 0),
      uploadedAgo: parseStr(json['uploaded_ago']) ?? fallbackSeed?.uploadedAgo,
      trailerUrl: parseStr(json['trailer_url']),
      episodes: episodes,
      relations: relations,
      isFullDetailLoaded: true,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      if (altTitles.isNotEmpty) 'alt_titles': altTitles,
      if (synopsis != null) 'synopsis': synopsis,
      if (posterUrl != null) 'poster': posterUrl,
      if (bannerUrl != null) 'banner': bannerUrl,
      if (rating != null) 'rating': rating,
      'status': status,
      'type': type,
      if (origin != null) 'origin': origin,
      if (duration != null) 'duration': duration,
      if (studio != null) 'studio': studio,
      if (season != null) 'season': season,
      'genres': genres,
      'views': views,
      'favorites': favorites,
      if (uploadedAgo != null) 'uploaded_ago': uploadedAgo,
      if (trailerUrl != null) 'trailer_url': trailerUrl,
      'episodes': episodes.map((e) => e.toJson()).toList(growable: false),
      'relations': relations.map((r) => r.toJson()).toList(growable: false),
    };
  }

  /// Fallback demo detail used only when running unauthenticated (Dev Mode / tests).
  factory AnimeDetail.seedFallback(String id, {AnimeItem? seedItem}) {
    final base = seedItem ??
        HomeFeedData.seedFallback().heroItems.firstWhere(
              (item) => item.id == id,
              orElse: () => HomeFeedData.seedFallback().heroItems.first,
            );
    final total = base.currentEpisode ?? 12;
    final sampleCount = total > 12 ? 12 : total;
    final eps = List<AnimeEpisode>.generate(sampleCount, (i) {
      final numEp = total - i;
      return AnimeEpisode(
        episodeNumber: numEp,
        title: 'Ep $numEp',
        episodeId: '${base.id}-ep-$numEp',
        uploadedAgo: i == 0 ? '2 jam lalu' : '$i minggu lalu',
      );
    }).reversed.toList(growable: false);

    return AnimeDetail(
      id: base.id,
      title: base.title,
      synopsis: base.synopsis,
      posterUrl: base.posterUrl,
      bannerUrl: base.bannerUrl,
      assetPoster: base.assetPoster,
      assetBanner: base.assetBanner,
      rating: base.rating,
      status: base.status,
      type: base.type,
      origin: base.origin,
      duration: '27 menit per episode',
      studio: 'David Production',
      season: 'Winter 2026',
      genres: base.genres,
      views: base.views,
      favorites: base.favorites,
      uploadedAgo: base.uploadedAgo,
      episodes: eps,
      isFullDetailLoaded: true,
    );
  }
}
