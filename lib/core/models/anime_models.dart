import '../data/seed_catalog.dart';

/// Unified anime / donghua / movie item returned by the HaidarPlay API.
class AnimeItem {
  const AnimeItem({
    required this.id,
    required this.title,
    this.posterUrl,
    this.bannerUrl,
    this.assetPoster,
    this.assetBanner,
    this.rating,
    this.type = 'TV',
    this.origin,
    this.category,
    this.status = 'Ongoing',
    this.genres = const <String>[],
    this.views = 0,
    this.favorites = 0,
    this.currentEpisode,
    this.uploadedAgo,
    this.synopsis,
    this.heroBadgeLabel,
  });

  final String id;
  final String title;
  final String? posterUrl;
  final String? bannerUrl;
  final String? assetPoster;
  final String? assetBanner;
  final String? rating;
  final String type;
  final String? origin;
  /// 'film' = non-anime live-action from a provider's film catalog; 'anime' (or null) otherwise.
  final String? category;
  final String status;
  final List<String> genres;
  final int views;
  final int favorites;
  final int? currentEpisode;
  final String? uploadedAgo;
  final String? synopsis;
  final String? heroBadgeLabel;

  AnimeItem copyWith({
    String? synopsis,
    String? heroBadgeLabel,
  }) {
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
      category: category,
      status: status,
      genres: genres,
      views: views,
      favorites: favorites,
      currentEpisode: currentEpisode,
      uploadedAgo: uploadedAgo,
      synopsis: synopsis ?? this.synopsis,
      heroBadgeLabel: heroBadgeLabel ?? this.heroBadgeLabel,
    );
  }

  String get displayRating {
    final cleaned = rating?.trim();
    if (cleaned == null || cleaned.isEmpty || cleaned == '0' || cleaned == '0.0') {
      return '8.5';
    }
    return cleaned;
  }

  String get genreLine {
    if (genres.isEmpty) return type;
    return genres.take(4).join(' · ');
  }

  String get shortGenreLine {
    if (genres.isEmpty) return type;
    return genres.take(2).join(' · ');
  }

  String get statusGenreLine {
    final parts = <String>[
      if (status.isNotEmpty) status,
      ...genres.take(2),
    ];
    return parts.join(' · ');
  }

  String get episodeBadge =>
      currentEpisode != null && currentEpisode! > 0 ? 'EP $currentEpisode' : type;

  String get episodeCountLabel {
    if (currentEpisode != null && currentEpisode! > 0) {
      return '$currentEpisode Episode';
    }
    if (type.toLowerCase() == 'movie') return 'Movie HD';
    return status;
  }

  String get primaryCtaLabel {
    if (currentEpisode != null && currentEpisode! > 0) {
      return 'Tonton Ep $currentEpisode';
    }
    return 'Tonton Sekarang';
  }

  /// Strips translator notes, `(Source: ...)` tags, and redundant whitespace
  /// from an anime synopsis so cards & hero previews show clean real copy.
  static String? cleanSynopsisText(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final cleaned = trimmed
        .replaceAll(
          RegExp(r'Catatan:\s*Sinopsis diterjemahkan.*$', dotAll: true),
          '',
        )
        .replaceAll(RegExp(r'\(Source:\s*[^)]+\)', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  String get synopsisPreview {
    final cleaned = cleanSynopsisText(synopsis);
    if (cleaned != null) return cleaned;
    final genrePart = genres.isNotEmpty
        ? genres.take(3).join(', ')
        : 'Pilihan Unggulan';
    return 'Anime $type bergenre $genrePart yang sedang ramai ditonton minggu ini di Omnime.';
  }

  factory AnimeItem.fromJson(Map<String, dynamic> json) {
    final rawGenres = json['genres'] ?? json['genre'];
    final genres = <String>[];
    if (rawGenres is List) {
      for (final g in rawGenres) {
        final value = g is Map ? (g['name'] ?? g['title']) : g;
        final s = value?.toString().trim() ?? '';
        if (s.isNotEmpty) genres.add(s);
      }
    } else if (rawGenres is String) {
      genres.addAll(
        rawGenres
            .split(RegExp(r'[,/|·]'))
            .map((v) => v.trim())
            .where((v) => v.isNotEmpty),
      );
    }

    int parseInt(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value.trim()) ?? 0;
      return 0;
    }

    int? parseNullableInt(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) {
        final match = RegExp(r'\d+').firstMatch(value);
        if (match != null) return int.tryParse(match.group(0)!);
      }
      return null;
    }

    String? parseStr(dynamic value) {
      final s = value?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    String? nestedUrl(dynamic value) {
      if (value is String) return parseStr(value);
      if (value is Map) return parseStr(value['url'] ?? value['src']);
      return null;
    }

    return AnimeItem(
      id: parseStr(json['id'] ?? json['subjectId'] ?? json['channelId']) ?? '',
      title: parseStr(json['title'] ?? json['name'] ?? json['title_alt']) ?? 'Tanpa Judul',
      posterUrl: parseStr(json['poster'] ?? json['image_poster'] ?? json['thumbnail']) ?? nestedUrl(json['cover']),
      bannerUrl: parseStr(json['banner'] ?? json['image_cover']) ?? nestedUrl(json['bannerImage']) ?? nestedUrl(json['cover']),
      rating: parseStr(json['rating'] ?? json['score'] ?? json['imdbRatingValue']),
      type: parseStr(json['type']) ??
          (json['subjectType'] == 1 ? 'Movie' :
              json['subjectType'] == 2 ? 'TV' : 'TV'),
      origin: parseStr(json['origin'] ?? json['countryName']),
      category: parseStr(json['category']) ?? (json['subjectType'] == 1 ? 'film' : null),
      status: parseStr(json['status']) ?? 'Ongoing',
      genres: genres,
      views: parseInt(json['views'] ?? json['total_views'] ?? json['views_raw']),
      favorites: parseInt(json['favorites'] ?? json['favorites_raw']),
      currentEpisode: parseNullableInt(
        json['current_episode'] ?? json['currentEpisode'] ?? json['latest_episode'] ?? json['latest_chapter'] ?? json['episode'],
      ),
      uploadedAgo: parseStr(json['uploaded_ago']),
      synopsis: parseStr(
        json['synopsis'] ??
            json['description'] ??
            json['sinopsis'] ??
            json['summary'] ??
            json['desc'] ??
            json['plot'],
      ),
      heroBadgeLabel: parseStr(json['hero_badge_label']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      if (posterUrl != null) 'poster': posterUrl,
      if (bannerUrl != null) 'banner': bannerUrl,
      if (rating != null) 'rating': rating,
      'type': type,
      if (origin != null) 'origin': origin,
      if (category != null) 'category': category,
      'status': status,
      'genres': genres,
      'views': views,
      'favorites': favorites,
      if (currentEpisode != null) 'current_episode': currentEpisode,
      if (uploadedAgo != null) 'uploaded_ago': uploadedAgo,
      if (synopsis != null) 'synopsis': synopsis,
      if (heroBadgeLabel != null) 'hero_badge_label': heroBadgeLabel,
    };
  }
}

class ScheduleItem {
  const ScheduleItem({
    required this.id,
    required this.title,
    this.posterUrl,
    this.assetPoster,
    required this.airTime,
    this.episode,
    this.genres = const <String>[],
    this.views = 0,
    this.favorites = 0,
    this.uploadedAgo,
    this.type = 'TV',
  });

  final String id;
  final String title;
  final String? posterUrl;
  final String? assetPoster;
  final String airTime;
  final int? episode;
  final List<String> genres;
  final int views;
  final int favorites;
  final String? uploadedAgo;
  final String type;

  String get cleanTime {
    return airTime
        .replaceFirst(RegExp(r'^Jam\s+', caseSensitive: false), '')
        .trim();
  }

  /// Extracts crisp `HH:mm` clock string (e.g. `15:43`), or falls back to `cleanTime`.
  String get displayClock {
    final match = RegExp(r'(\d{1,2})[:.](\d{2})').firstMatch(cleanTime);
    if (match != null) {
      final hh = match.group(1)!.padLeft(2, '0');
      final mm = match.group(2)!;
      return '$hh:$mm';
    }
    return cleanTime.isNotEmpty ? cleanTime : 'TBA';
  }

  /// Minutes since midnight (`0..1439`) for chronological sorting & time-of-day grouping.
  int? get airMinutesOfDay {
    final match = RegExp(r'(\d{1,2})[:.](\d{2})').firstMatch(cleanTime);
    if (match == null) return null;
    final h = int.tryParse(match.group(1)!);
    final m = int.tryParse(match.group(2)!);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  /// Minutes since midnight (`0..1439`) shifted by [hourOffsetFromWib] hours.
  int? airMinutesInOffset(int hourOffsetFromWib) {
    final base = airMinutesOfDay;
    if (base == null) return null;
    return (base + hourOffsetFromWib * 60) % 1440;
  }

  /// Crisp `HH:mm` clock string shifted by [hourOffsetFromWib] hours from WIB.
  String clockInOffset(int hourOffsetFromWib) {
    final shifted = airMinutesInOffset(hourOffsetFromWib);
    if (shifted == null) {
      return cleanTime.isNotEmpty ? cleanTime : 'TBA';
    }
    final hh = (shifted ~/ 60).toString().padLeft(2, '0');
    final mm = (shifted % 60).toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Formatted air time with timezone suffix (e.g. `19:00 WITA`), falling back cleanly when unscheduled.
  String formatTimeWithTimezone(
    String timezoneShortCode,
    int hourOffsetFromWib,
  ) {
    if (airMinutesOfDay == null) {
      return cleanTime.isNotEmpty ? cleanTime : 'Segera';
    }
    return '${clockInOffset(hourOffsetFromWib)} $timezoneShortCode';
  }

  String get shortGenreLine =>
      genres.isEmpty ? 'Anime Ongoing' : genres.take(2).join(' · ');

  String get flagshipMetaLine {
    final primaryGenre = genres.isNotEmpty ? genres.first : type;
    if (views > 0) {
      return '$primaryGenre · ${formatCompactCount(views)} ditonton';
    }
    return shortGenreLine;
  }

  String get rowMetaLine {
    final parts = <String>[
      ...genres.take(2),
      if (views > 0)
        '${formatCompactCount(views)} views'
      else if (uploadedAgo != null && uploadedAgo!.trim().isNotEmpty)
        uploadedAgo!.trim()
      else
        type,
    ];
    return parts.join(' · ');
  }

  String get episodeBadge =>
      episode != null && episode! > 0 ? 'EP $episode' : type;

  AnimeItem toAnimeItem() {
    return AnimeItem(
      id: id,
      title: title,
      posterUrl: posterUrl,
      assetPoster: assetPoster,
      type: type,
      genres: genres,
      views: views,
      favorites: favorites,
      currentEpisode: episode,
      uploadedAgo: uploadedAgo,
    );
  }

  factory ScheduleItem.fromJson(Map<String, dynamic> json) {
    final rawGenres = json['genres'] ?? json['genre'];
    final genres = <String>[];
    if (rawGenres is List) {
      for (final g in rawGenres) {
        final s = g?.toString().trim() ?? '';
        if (s.isNotEmpty) genres.add(s);
      }
    }

    int parseInt(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value.trim()) ?? 0;
      return 0;
    }

    int? parseNullableInt(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value.trim());
      return null;
    }

    String? parseStr(dynamic value) {
      final s = value?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return ScheduleItem(
      id: (json['id'] ?? '').toString().trim(),
      title: (json['title'] ?? 'Tanpa Judul').toString().trim(),
      posterUrl: parseStr(json['poster'] ?? json['image_poster']),
      airTime: (json['air_time'] ?? json['time'] ?? 'Segera').toString().trim(),
      episode: parseNullableInt(json['episode'] ?? json['current_episode'] ?? json['latest_episode']),
      genres: genres,
      views: parseInt(json['views'] ?? json['views_raw']),
      favorites: parseInt(json['favorites'] ?? json['favorites_raw']),
      uploadedAgo: parseStr(json['uploaded_ago']),
      type: parseStr(json['type']) ?? 'TV',
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      if (posterUrl != null) 'poster': posterUrl,
      'air_time': airTime,
      if (episode != null) 'episode': episode,
      'genres': genres,
      'views': views,
      'favorites': favorites,
      if (uploadedAgo != null) 'uploaded_ago': uploadedAgo,
      'type': type,
    };
  }
}

class ScheduleDayGroup {
  const ScheduleDayGroup({
    required this.daySlug,
    required this.dayLabel,
    required this.items,
  });

  final String daySlug;
  final String dayLabel;
  final List<ScheduleItem> items;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'day_slug': daySlug,
      'day_label': dayLabel,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }

  factory ScheduleDayGroup.fromCacheJson(Map<String, dynamic> json) {
    final slug = (json['day_slug'] ?? 'jumat').toString();
    final spec = ScheduleDaySpec.bySlug(slug);
    final rawItems = json['items'];
    final items = <ScheduleItem>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map) {
          items.add(ScheduleItem.fromJson(Map<String, dynamic>.from(entry)));
        }
      }
    }
    return ScheduleDayGroup(
      daySlug: spec.slug,
      dayLabel: (json['day_label'] ?? spec.label).toString(),
      items: items,
    );
  }
}

class ScheduleDaySpec {
  const ScheduleDaySpec({
    required this.weekday,
    required this.slug,
    required this.label,
    required this.shortLabel,
  });

  final int weekday; // DateTime.monday (1) .. DateTime.sunday (7)
  final String slug;
  final String label;
  final String shortLabel;

  static const List<ScheduleDaySpec> allDays = [
    ScheduleDaySpec(weekday: DateTime.monday, slug: 'senin', label: 'Senin', shortLabel: 'Sen'),
    ScheduleDaySpec(weekday: DateTime.tuesday, slug: 'selasa', label: 'Selasa', shortLabel: 'Sel'),
    ScheduleDaySpec(weekday: DateTime.wednesday, slug: 'rabu', label: 'Rabu', shortLabel: 'Rab'),
    ScheduleDaySpec(weekday: DateTime.thursday, slug: 'kamis', label: 'Kamis', shortLabel: 'Kam'),
    ScheduleDaySpec(weekday: DateTime.friday, slug: 'jumat', label: "Jum'at", shortLabel: "Jum'at"),
    ScheduleDaySpec(weekday: DateTime.saturday, slug: 'sabtu', label: 'Sabtu', shortLabel: 'Sab'),
    ScheduleDaySpec(weekday: DateTime.sunday, slug: 'minggu', label: 'Minggu', shortLabel: 'Min'),
  ];

  static ScheduleDaySpec forDate(DateTime date) {
    return allDays.firstWhere(
      (d) => d.weekday == date.weekday,
      orElse: () => allDays[4],
    );
  }

  static ScheduleDaySpec bySlug(String slug) {
    final normalized = slug.toLowerCase().trim();
    return allDays.firstWhere(
      (d) => d.slug == normalized,
      orElse: () => allDays[4],
    );
  }

  /// 5-day rolling window centered on [date]: `[yesterday, today, +1, +2, +3]`.
  static List<ScheduleDaySpec> windowAround(DateTime date) {
    final todayIndex = allDays.indexWhere((d) => d.weekday == date.weekday);
    final base = todayIndex >= 0 ? todayIndex : 4;
    return List<ScheduleDaySpec>.generate(
      5,
      (offset) => allDays[(base - 1 + offset + 7) % 7],
    );
  }
}

class HomeFeedData {
  const HomeFeedData({
    required this.heroItems,
    required this.trendingWeekly,
    required this.latestEpisodes,
    required this.donghua,
    required this.movies,
    required this.upcoming,
    required this.todaySchedule,
    required this.isLiveData,
  });

  final List<AnimeItem> heroItems;
  final List<AnimeItem> trendingWeekly;
  final List<AnimeItem> latestEpisodes;
  final List<AnimeItem> donghua;
  final List<AnimeItem> movies;
  final List<AnimeItem> upcoming;
  final ScheduleDayGroup todaySchedule;
  final bool isLiveData;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'hero_items': heroItems.map((e) => e.toJson()).toList(),
      'trending_weekly': trendingWeekly.map((e) => e.toJson()).toList(),
      'latest_episodes': latestEpisodes.map((e) => e.toJson()).toList(),
      'donghua': donghua.map((e) => e.toJson()).toList(),
      'movies': movies.map((e) => e.toJson()).toList(),
      'upcoming': upcoming.map((e) => e.toJson()).toList(),
      'today_schedule': todaySchedule.toJson(),
    };
  }

  factory HomeFeedData.fromCacheJson(Map<String, dynamic> json) {
    List<AnimeItem> readList(String key) {
      final raw = json[key];
      if (raw is! List) return const <AnimeItem>[];
      return raw
          .whereType<Map>()
          .map((e) => AnimeItem.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.title.isNotEmpty)
          .toList();
    }

    final rawSched = json['today_schedule'];
    final schedule = rawSched is Map
        ? ScheduleDayGroup.fromCacheJson(Map<String, dynamic>.from(rawSched))
        : ScheduleDayGroup(
            daySlug: ScheduleDaySpec.forDate(DateTime.now()).slug,
            dayLabel: ScheduleDaySpec.forDate(DateTime.now()).label,
            items: const <ScheduleItem>[],
          );

    return HomeFeedData(
      heroItems: readList('hero_items'),
      trendingWeekly: readList('trending_weekly'),
      latestEpisodes: readList('latest_episodes'),
      donghua: readList('donghua'),
      movies: readList('movies'),
      upcoming: readList('upcoming'),
      todaySchedule: schedule,
      isLiveData: true,
    );
  }

  static HomeFeedData seedFallback({DateTime? now}) {
    final today = ScheduleDaySpec.forDate(now ?? DateTime.now());
    final trending = <AnimeItem>[
      const AnimeItem(
        id: 'steel-ball-run-jojo-no-kimyou-na-bouken',
        title: 'JoJo: Steel Ball Run',
        assetPoster: SeedCatalog.heroPosterAsset,
        assetBanner: SeedCatalog.heroBannerAsset,
        rating: '9.6',
        type: 'ONA',
        status: 'Ongoing',
        genres: ['Action', 'Adventure', 'Drama', 'Mystery'],
        views: 116500,
        favorites: 4100,
        currentEpisode: 12,
        uploadedAgo: '2 jam lalu',
        synopsis:
            'Perlombaan berkuda terbesar melintasi Amerika Serikat berhadiah 50 juta dolar mempertemukan Johnny Joestar dan Gyro Zeppeli.',
      ),
      const AnimeItem(
        id: 'black-clover-2nd-season',
        title: 'Black Clover S2',
        assetPoster: 'assets/images/home/trending_1.jpg',
        assetBanner: 'assets/images/home/trending_1.jpg',
        rating: '8.8',
        type: 'TV',
        status: 'Ongoing',
        genres: ['Action', 'Fantasy'],
        views: 89200,
        favorites: 3400,
        currentEpisode: 9,
        uploadedAgo: '4 jam lalu',
        synopsis:
            'Asta dan Yuno melanjutkan perjuangan di Kerajaan Semanggi menghadapi ancaman baru demi gelar Raja Sihir.',
      ),
      const AnimeItem(
        id: 'op-indonesia',
        title: 'One Piece',
        assetPoster: 'assets/images/home/trending_2.jpg',
        assetBanner: 'assets/images/home/trending_2.jpg',
        rating: '8.7',
        type: 'TV',
        status: 'Ongoing',
        genres: ['Action', 'Adventure'],
        views: 142000,
        favorites: 6200,
        currentEpisode: 1126,
        uploadedAgo: '6 jam lalu',
        synopsis:
            'Petualangan Monkey D. Luffy dan kru Bajak Laut Topi Jerami melintasi Grand Line mencari harta legendaris One Piece.',
      ),
      const AnimeItem(
        id: 'the-apothecary-diaries-3',
        title: 'Kusuriya no Hitorigoto S3',
        assetPoster: 'assets/images/home/trending_3.jpg',
        assetBanner: 'assets/images/home/trending_3.jpg',
        rating: '8.9',
        type: 'TV',
        status: 'Ongoing',
        genres: ['Mystery', 'Drama'],
        views: 74300,
        favorites: 2900,
        currentEpisode: 10,
        uploadedAgo: '7 jam lalu',
        synopsis:
            'Maomao kembali menyelidiki misteri baru yang mengancam kerajaan bersama Jinshi dari dalam istana hingga perbatasan.',
      ),
    ];

    final latest = <AnimeItem>[
      ...trending,
      const AnimeItem(
        id: 'chainsaw-man-sub-indo',
        title: 'Chainsaw Man',
        assetPoster: 'assets/images/collage/c_1.png',
        rating: '9.1',
        type: 'TV',
        status: 'Ongoing',
        genres: ['Action', 'Fantasy'],
        views: 64100,
        favorites: 2400,
        currentEpisode: 12,
        uploadedAgo: '5 jam lalu',
      ),
      const AnimeItem(
        id: 'jujutsu-kaisen',
        title: 'Jujutsu Kaisen S3',
        assetPoster: 'assets/images/collage/c_8.jpg',
        rating: '9.0',
        type: 'TV',
        status: 'Ongoing',
        genres: ['Action', 'Supernatural'],
        views: 81400,
        favorites: 3100,
        currentEpisode: 8,
        uploadedAgo: '8 jam lalu',
      ),
    ];

    final donghua = <AnimeItem>[
      const AnimeItem(
        id: 'xian-ni',
        title: 'Xian Ni',
        assetPoster: 'assets/images/collage/c_10.jpg',
        rating: '8.4',
        type: 'Donghua',
        origin: 'CN',
        status: 'Ongoing',
        genres: ['Action', 'Adventure', 'Drama'],
        views: 6900,
        favorites: 420,
        currentEpisode: 169,
      ),
      const AnimeItem(
        id: 'tunshi-xingkong',
        title: 'Tunshi Xingkong',
        assetPoster: 'assets/images/collage/c_11.jpg',
        rating: '8.1',
        type: 'Donghua',
        origin: 'CN',
        status: 'Ongoing',
        genres: ['Sci-Fi', 'Action'],
        views: 5400,
        favorites: 310,
        currentEpisode: 252,
      ),
      const AnimeItem(
        id: 'mu-shen-ji',
        title: 'Mu Shen Ji',
        assetPoster: 'assets/images/collage/c_12.jpg',
        rating: '8.2',
        type: 'Donghua',
        origin: 'CN',
        status: 'Ongoing',
        genres: ['Action', 'Fantasy'],
        views: 4800,
        favorites: 280,
        currentEpisode: 111,
      ),
      const AnimeItem(
        id: 'mortals-journey',
        title: "Mortal's Journey",
        assetPoster: 'assets/images/collage/c_13.jpg',
        rating: '8.5',
        type: 'Donghua',
        origin: 'CN',
        status: 'Ongoing',
        genres: ['Action', 'Fantasy'],
        views: 7200,
        favorites: 510,
        currentEpisode: 202,
      ),
      const AnimeItem(
        id: 'cang-yuan-tu',
        title: 'Cang Yuan Tu',
        assetPoster: 'assets/images/collage/c_7.jpg',
        rating: '8.2',
        type: 'Donghua',
        origin: 'CN',
        status: 'Ongoing',
        genres: ['Action', 'Fantasy'],
        views: 4100,
        favorites: 240,
        currentEpisode: 106,
      ),
      const AnimeItem(
        id: 'wu-dong-qiankun-6',
        title: 'Wu Dong Qiankun 6',
        assetPoster: 'assets/images/collage/c_4.jpg',
        rating: '9.6',
        type: 'ONA',
        origin: 'CN',
        status: 'Completed',
        genres: ['Action', 'Fantasy'],
        views: 9800,
        favorites: 680,
      ),
      const AnimeItem(
        id: 'zhu-xian',
        title: 'Zhu Xian',
        assetPoster: 'assets/images/collage/c_5.jpg',
        rating: '9.2',
        type: 'ONA',
        origin: 'CN',
        status: 'Completed',
        genres: ['Fantasy', 'Adventure'],
        views: 8400,
        favorites: 590,
      ),
    ];

    final movies = <AnimeItem>[
      const AnimeItem(
        id: 'chainsaw-man-reze-hen',
        title: 'Chainsaw Man: Reze-hen',
        assetPoster: 'assets/images/collage/c_1.png',
        assetBanner: 'assets/images/collage/c_1.png',
        rating: '10.0',
        type: 'Movie',
        status: 'Completed',
        genres: ['Action', 'Drama', 'Horror'],
        views: 257900,
        favorites: 5200,
      ),
      const AnimeItem(
        id: 'kimetsu-mugen-ressha',
        title: 'Kimetsu: Mugen Ressha-hen',
        assetPoster: 'assets/images/collage/c_6.jpg',
        rating: '10.0',
        type: 'Movie',
        status: 'Completed',
        genres: ['Action', 'Adventure', 'Fantasy'],
        views: 521200,
        favorites: 6100,
      ),
      const AnimeItem(
        id: 'kimi-no-suizou-wo-tabetai',
        title: 'Kimi no Suizou wo Tabetai',
        assetPoster: 'assets/images/collage/c_9.jpg',
        rating: '10.0',
        type: 'Movie',
        status: 'Completed',
        genres: ['Drama', 'Romance'],
        views: 386500,
        favorites: 4900,
      ),
      const AnimeItem(
        id: 'tenki-no-ko',
        title: 'Tenki no Ko',
        assetPoster: 'assets/images/collage/c_3.jpg',
        rating: '10.0',
        type: 'Movie',
        status: 'Completed',
        genres: ['Romance', 'Drama', 'Fantasy'],
        views: 365200,
        favorites: 4300,
      ),
      const AnimeItem(
        id: 'perfect-blue',
        title: 'PERFECT BLUE',
        assetPoster: 'assets/images/collage/c_4.jpg',
        rating: '10.0',
        type: 'Movie',
        status: 'Completed',
        genres: ['Thriller', 'Drama', 'Mystery'],
        views: 252200,
        favorites: 3400,
      ),
      const AnimeItem(
        id: 'akira',
        title: 'AKIRA',
        assetPoster: 'assets/images/collage/c_2.jpg',
        rating: '10.0',
        type: 'Movie',
        status: 'Completed',
        genres: ['Sci-Fi', 'Action'],
        views: 237600,
        favorites: 3800,
      ),
      const AnimeItem(
        id: 'no-game-no-life-zero',
        title: 'No Game No Life Zero',
        assetPoster: 'assets/images/collage/c_7.jpg',
        rating: '10.0',
        type: 'Movie',
        status: 'Completed',
        genres: ['Fantasy', 'Drama', 'Romance'],
        views: 234600,
        favorites: 3100,
      ),
    ];

    final upcoming = <AnimeItem>[
      const AnimeItem(
        id: 'dandadan-3rd-season',
        title: 'Dandadan 3rd Season',
        assetPoster: 'assets/images/collage/c_0.jpg',
        type: 'TV',
        status: 'Upcoming',
        genres: ['Action', 'Comedy'],
        views: 57500,
        favorites: 723,
      ),
      const AnimeItem(
        id: 'alya-san-s2',
        title: 'Alya-san Season 2',
        assetPoster: 'assets/images/collage/c_9.jpg',
        type: 'TV',
        status: 'Upcoming',
        genres: ['Comedy', 'Romance'],
        views: 53500,
        favorites: 835,
      ),
      const AnimeItem(
        id: 'kage-no-jitsuryokusha',
        title: 'Kage no Jitsuryokusha: Zankyou',
        assetPoster: 'assets/images/collage/c_4.jpg',
        type: 'Movie',
        status: 'Upcoming',
        genres: ['Action', 'Comedy'],
        views: 52900,
        favorites: 860,
      ),
      const AnimeItem(
        id: 'frieren-s3',
        title: 'Sousou no Frieren S3',
        assetPoster: 'assets/images/collage/c_5.jpg',
        type: 'TV',
        status: 'Upcoming',
        genres: ['Adventure', 'Drama'],
        views: 50800,
        favorites: 575,
      ),
      const AnimeItem(
        id: 'dungeon-meshi-s2',
        title: 'Dungeon Meshi S2',
        assetPoster: 'assets/images/collage/c_6.jpg',
        type: 'ONA',
        status: 'Upcoming',
        genres: ['Adventure', 'Comedy'],
        views: 48700,
        favorites: 424,
      ),
      const AnimeItem(
        id: 'mashle-sanma-taisou-hen',
        title: 'MASHLE: Sanma Taisou-hen',
        assetPoster: 'assets/images/collage/c_7.jpg',
        type: 'TV',
        status: 'Upcoming',
        genres: ['Action', 'Comedy'],
        views: 46700,
        favorites: 607,
      ),
      const AnimeItem(
        id: 'bocchi-the-rock-2nd-season',
        title: 'Bocchi the Rock! 2nd Season',
        assetPoster: 'assets/images/collage/c_8.jpg',
        type: 'TV',
        status: 'Upcoming',
        genres: ['Comedy', 'Music'],
        views: 43900,
        favorites: 529,
      ),
      const AnimeItem(
        id: 'shangri-la-frontier-3rd-season',
        title: 'Shangri-La Frontier 3rd Season',
        assetPoster: 'assets/images/collage/c_1.png',
        type: 'TV',
        status: 'Upcoming',
        genres: ['Action', 'Adventure'],
        views: 42800,
        favorites: 723,
      ),
    ];

    final scheduleItems = <ScheduleItem>[
      const ScheduleItem(
        id: 'the-apothecary-diaries-3',
        title: 'Kusuriya no Hitorigoto S3',
        assetPoster: SeedCatalog.schedulePosterAsset,
        airTime: 'Jam 22:33 WIB',
        episode: 10,
        genres: ['Mystery', 'Drama'],
        views: 74300,
        favorites: 2900,
      ),
      const ScheduleItem(
        id: 'steel-ball-run-jojo-no-kimyou-na-bouken',
        title: 'JoJo: Steel Ball Run',
        assetPoster: SeedCatalog.heroPosterAsset,
        airTime: 'Jam 15:43 WIB',
        episode: 12,
        genres: ['Action', 'Adventure'],
        views: 116500,
        favorites: 4100,
      ),
      const ScheduleItem(
        id: 'black-clover-2nd-season',
        title: 'Black Clover S2',
        assetPoster: 'assets/images/home/trending_1.jpg',
        airTime: 'Jam 21:00 WIB',
        episode: 9,
        genres: ['Action', 'Fantasy'],
        views: 89200,
        favorites: 3400,
      ),
    ];

    final heroMixed = <AnimeItem>[
      trending[0].copyWith(heroBadgeLabel: 'Populer #1 · ${trending[0].type}'),
      latest[4].copyWith(heroBadgeLabel: 'Terbaru · ${latest[4].type}'),
      trending[1].copyWith(heroBadgeLabel: 'Populer #2 · ${trending[1].type}'),
      latest[5].copyWith(heroBadgeLabel: 'Terbaru · ${latest[5].type}'),
      trending[2].copyWith(heroBadgeLabel: 'Terbaru · ${trending[2].type}'),
    ];

    return HomeFeedData(
      heroItems: heroMixed,
      trendingWeekly: trending,
      latestEpisodes: latest,
      donghua: donghua,
      movies: movies,
      upcoming: upcoming,
      todaySchedule: ScheduleDayGroup(
        daySlug: today.slug,
        dayLabel: today.label,
        items: scheduleItems,
      ),
      isLiveData: false,
    );
  }
}

/// Paginated Anime Movies catalog payload backed by `GET /anime/movies` and SWR cache.
class MoviesCatalogData {
  const MoviesCatalogData({
    required this.items,
    required this.currentPage,
    required this.totalItems,
    required this.hasNextPage,
    this.isLiveData = true,
  });

  final List<AnimeItem> items;
  final int currentPage;
  final int totalItems;
  final bool hasNextPage;
  final bool isLiveData;

  MoviesCatalogData copyWith({
    List<AnimeItem>? items,
    int? currentPage,
    int? totalItems,
    bool? hasNextPage,
    bool? isLiveData,
  }) {
    return MoviesCatalogData(
      items: items ?? this.items,
      currentPage: currentPage ?? this.currentPage,
      totalItems: totalItems ?? this.totalItems,
      hasNextPage: hasNextPage ?? this.hasNextPage,
      isLiveData: isLiveData ?? this.isLiveData,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'items': items.map((e) => e.toJson()).toList(growable: false),
      'current_page': currentPage,
      'total_items': totalItems,
      'has_next_page': hasNextPage,
      'is_live_data': isLiveData,
    };
  }

  factory MoviesCatalogData.fromCacheJson(Map<String, dynamic> json) {
    final raw = json['items'];
    final items = <AnimeItem>[];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map) {
          items.add(AnimeItem.fromJson(Map<String, dynamic>.from(entry)));
        }
      }
    }
    return MoviesCatalogData(
      items: items,
      currentPage: (json['current_page'] as num?)?.toInt() ?? 1,
      totalItems: (json['total_items'] as num?)?.toInt() ?? items.length,
      hasNextPage: json['has_next_page'] == true,
      isLiveData: json['is_live_data'] != false,
    );
  }

  factory MoviesCatalogData.seedFallback() {
    final seedMovies = HomeFeedData.seedFallback().movies;
    return MoviesCatalogData(
      items: seedMovies,
      currentPage: 1,
      totalItems: 50,
      hasNextPage: false,
      isLiveData: false,
    );
  }
}

/// Formats Indonesian compact counts (for example `116,5 rb`, `4,1 rb`, `850`).
String formatCompactCount(int value) {
  if (value >= 1000000) {
    final m = (value / 1000000).toStringAsFixed(1).replaceAll('.', ',');
    return '$m jt';
  }
  if (value >= 1000) {
    final k = (value / 1000).toStringAsFixed(1).replaceAll('.', ',');
    return '$k rb';
  }
  return value.toString();
}
