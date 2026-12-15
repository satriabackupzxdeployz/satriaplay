/// Pre-seeded catalog metadata and local artwork paths synced from
/// HaidarPlay public API so the initial Home and Profile
/// screens render crisply out of the box before live API calls.
abstract final class SeedCatalog {
  static const List<List<String>> onboardingCollageRows = [
    [
      'assets/images/collage/c_0.jpg',
      'assets/images/collage/c_1.png',
      'assets/images/collage/c_2.jpg',
      'assets/images/collage/c_3.jpg',
      'assets/images/collage/c_4.jpg',
    ],
    [
      'assets/images/collage/c_5.jpg',
      'assets/images/collage/c_6.jpg',
      'assets/images/collage/c_7.jpg',
      'assets/images/collage/c_8.jpg',
      'assets/images/collage/c_9.jpg',
    ],
    [
      'assets/images/collage/c_10.jpg',
      'assets/images/collage/c_11.jpg',
      'assets/images/collage/c_12.jpg',
      'assets/images/collage/c_13.jpg',
      'assets/images/collage/c_0.jpg',
    ],
    [
      'assets/images/collage/c_3.jpg',
      'assets/images/collage/c_5.jpg',
      'assets/images/collage/c_1.png',
      'assets/images/collage/c_6.jpg',
      'assets/images/collage/c_2.jpg',
    ],
    [
      'assets/images/collage/c_7.jpg',
      'assets/images/collage/c_8.jpg',
      'assets/images/collage/c_10.jpg',
      'assets/images/collage/c_12.jpg',
      'assets/images/collage/c_13.jpg',
    ],
  ];

  static const String heroBannerAsset = 'assets/images/home/hero_main.jpg';
  static const String heroPosterAsset = 'assets/images/home/continue_thumb.jpg';
  static const String heroTitle = 'Steel Ball Run: JoJo no Kimyou na Bouken';
  static const String heroShortTitle = 'Steel Ball Run';
  static const String heroBadge = 'Populer #1 · ONA';
  static const String heroRating = '9.0';
  static const String heroEpisodeLabel = '12 Episode';
  static const String heroGenres = 'Action · Adventure · Mystery · Supernatural';
  static const String heroCtaLabel = 'Tonton Ep 12';

  static const String schedulePosterAsset = 'assets/images/home/trending_3.jpg';

  static const List<SeedAnimeEntry> trendingWeekly = [
    SeedAnimeEntry(
      rank: 1,
      title: 'Steel Ball Run: JoJo no Kimyou na Bouken',
      meta: 'Ongoing · Action · Adventure',
      rating: '9.0',
      synopsis:
          'Perlombaan berkuda terbesar melintasi Amerika Serikat berhadiah 50 juta dolar mempertemukan Johnny Joestar dan Gyro Zeppeli.',
      posterAsset: 'assets/images/home/trending_0.jpg',
    ),
    SeedAnimeEntry(
      rank: 2,
      title: 'Black Clover 2nd Season',
      meta: 'Ongoing · Action · Fantasy',
      rating: '8.8',
      synopsis:
          'Asta dan Yuno melanjutkan perjuangan di Kerajaan Semanggi menghadapi ancaman baru demi gelar Raja Sihir.',
      posterAsset: 'assets/images/home/trending_1.jpg',
    ),
    SeedAnimeEntry(
      rank: 3,
      title: 'One Piece',
      meta: 'Ongoing · Action · Adventure',
      rating: '8.7',
      synopsis:
          'Petualangan Monkey D. Luffy dan kru Bajak Laut Topi Jerami melintasi Grand Line mencari harta legendaris One Piece.',
      posterAsset: 'assets/images/home/trending_2.jpg',
    ),
    SeedAnimeEntry(
      rank: 4,
      title: 'The Apothecary Diaries 3',
      meta: 'Ongoing · Mystery · Drama',
      rating: '8.6',
      synopsis:
          'Maomao kembali menyelidiki misteri baru yang mengancam kerajaan bersama Jinshi dari dalam istana hingga perbatasan.',
      posterAsset: 'assets/images/home/trending_3.jpg',
    ),
  ];
}

class SeedAnimeEntry {
  const SeedAnimeEntry({
    required this.rank,
    required this.title,
    required this.meta,
    required this.rating,
    required this.synopsis,
    required this.posterAsset,
  });

  final int rank;
  final String title;
  final String meta;
  final String rating;
  final String synopsis;
  final String posterAsset;
}
