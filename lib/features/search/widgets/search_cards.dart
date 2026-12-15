part of '../search_anime_screen.dart';

class _GenreTileSpec {
  const _GenreTileSpec({
    required this.label,
    required this.subtitle,
    required this.fallbackAsset,
  });

  final String label;
  final String subtitle;
  final String fallbackAsset;
}

class _PopularSearchCard extends StatelessWidget {
  const _PopularSearchCard({
    required this.anime,
    required this.onTap,
  });

  final AnimeItem anime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final metaParts = <String>[
      if (anime.type.toLowerCase().contains('movie'))
        'Movie'
      else ...[
        if (anime.currentEpisode != null && anime.currentEpisode! > 0)
          'EP ${anime.currentEpisode}',
        anime.type,
      ],
      if (anime.genres.isNotEmpty) anime.genres.take(2).join(', '),
    ];

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 74,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            SizedBox(
              width: 54,
              height: 74,
              child: ColoredBox(
                color: OmnimeColors.surfaceElevated,
                child: OmnimeArtwork(
                  imageUrl: anime.posterUrl ?? anime.bannerUrl,
                  assetPath: anime.assetPoster,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      anime.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      metaParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '★ ${anime.displayRating}',
                    style: const TextStyle(
                      color: OmnimeColors.warningAmber,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '›',
                    style: TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GenreExploreCard extends StatelessWidget {
  const _GenreExploreCard({
    required this.spec,
    required this.matchedAnime,
    required this.onTap,
  });

  final _GenreTileSpec spec;
  final AnimeItem? matchedAnime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 68,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(14),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.52,
                heightFactor: 1.0,
                child: OmnimeArtwork(
                  imageUrl: matchedAnime?.bannerUrl ?? matchedAnime?.posterUrl,
                  assetPath:
                      matchedAnime?.assetPoster ?? spec.fallbackAsset,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.54,
                heightFactor: 1.0,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0.0, 0.20, 0.55, 1.0],
                        colors: [
                          OmnimeColors.surfaceCard,
                          OmnimeColors.surfaceCard.withValues(alpha: 0.92),
                          OmnimeColors.surfaceCard.withValues(alpha: 0.50),
                          OmnimeColors.surfaceCard.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 54,
              top: 0,
              bottom: 0,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    spec.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      height: 19 / 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    spec.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      height: 14 / 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InstantSuggestionRow extends StatelessWidget {
  const _InstantSuggestionRow({
    required this.anime,
    required this.onTap,
  });

  final AnimeItem anime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final epText = (anime.currentEpisode != null && anime.currentEpisode! > 0)
        ? '${anime.currentEpisode} Episode'
        : anime.status;
    final meta = '${anime.type} · $epText · ★ ${anime.displayRating}';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 68,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(14),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            SizedBox(
              width: 48,
              height: 68,
              child: ColoredBox(
                color: OmnimeColors.surfaceElevated,
                child: OmnimeArtwork(
                  imageUrl: anime.posterUrl ?? anime.bannerUrl,
                  assetPath: anime.assetPoster,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 10, 0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      anime.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(right: 14),
              child: Text(
                '›',
                style: TextStyle(
                  color: OmnimeColors.textMuted,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Search result row that hydrates cached synopses from `/anime/detail`.
class _SearchResultCard extends ConsumerWidget {
  const _SearchResultCard({
    required this.anime,
    required this.onTap,
    required this.onWatch,
  });

  final AnimeItem anime;
  final VoidCallback onTap;
  final VoidCallback onWatch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMovie = anime.type.toLowerCase().contains('movie');
    final metaParts = <String>[
      if (!isMovie) anime.status,
      anime.type,
      if (anime.genres.isNotEmpty) anime.genres.take(3).join(', '),
    ];

    final immediateSynopsis = AnimeItem.cleanSynopsisText(anime.synopsis) ??
        OmnifyRepository.cachedSynopsis(anime.id);
    final synopsisAsync =
        (immediateSynopsis == null && anime.id.trim().isNotEmpty)
            ? ref.watch(animeSynopsisProvider(anime.id))
            : null;
    final realSynopsis = immediateSynopsis ??
        AnimeItem.cleanSynopsisText(synopsisAsync?.valueOrNull);
    final isSynopsisLoading = realSynopsis == null &&
        synopsisAsync != null &&
        synopsisAsync.isLoading;

    final fallbackDesc = anime.views > 0
        ? '${formatCompactCount(anime.views)} ditonton · ${anime.shortGenreLine}'
        : (anime.genres.isNotEmpty
            ? 'Anime ${anime.type} · ${anime.genres.take(3).join(', ')}'
            : '${anime.status} · ${anime.type} · Sub Indo');
    final descLine = realSynopsis ?? fallbackDesc;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 112,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            SizedBox(
              width: 78,
              height: 112,
              child: ColoredBox(
                color: OmnimeColors.surfaceElevated,
                child: OmnimeArtwork(
                  imageUrl: anime.posterUrl ?? anime.bannerUrl,
                  assetPath: anime.assetPoster,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      anime.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (isSynopsisLoading)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: OmnimeShimmerScope(
                          child: OmnimeShimmerSurface(
                            borderRadius: BorderRadius.circular(5),
                            peakAlpha: 0.14,
                            child: Container(
                              height: 11,
                              width: 190,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1F2433),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Text(
                        descLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFB8C0D0),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1C2131),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                anime.episodeBadge,
                                style: const TextStyle(
                                  color: Color(0xFFC8D0E0),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '★ ${anime.displayRating}',
                              style: const TextStyle(
                                color: OmnimeColors.warningAmber,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: 28,
                          child: FilledButton(
                            onPressed: onWatch,
                            style: FilledButton.styleFrom(
                              backgroundColor: OmnimeColors.primaryBlue,
                              foregroundColor: OmnimeColors.textPrimary,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Tonton',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SimilarCardsSkeleton extends StatelessWidget {
  const _SimilarCardsSkeleton();

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: Column(
        children: [
          for (int i = 0; i < 2; i++) ...[
            OmnimeShimmerSurface(
              borderRadius: BorderRadius.circular(16),
              peakAlpha: 0.11,
              child: Container(
                height: 112,
                decoration: BoxDecoration(
                  color: OmnimeColors.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    Container(
                      width: 78,
                      height: 112,
                      color: const Color(0xFF1A1F2E),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 14,
                              width: 158,
                              decoration: BoxDecoration(
                                color: const Color(0xFF212738),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              height: 11,
                              width: 120,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A1F2E),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Container(
                              height: 11,
                              width: 210,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1D2333),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const Spacer(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  height: 18,
                                  width: 82,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1C2131),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                Container(
                                  height: 26,
                                  width: 68,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E263B),
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (i == 0) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _SeeAllSearchResultsButton extends StatelessWidget {
  const _SeeAllSearchResultsButton({
    required this.query,
    required this.onTap,
  });

  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 46,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: OmnimeColors.primaryBlue,
          borderRadius: BorderRadius.circular(9999),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              LucideIcons.search,
              size: 15,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Lihat semua hasil untuk "$query"',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              LucideIcons.chevron_right,
              size: 16,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchEmptyStateCard extends StatelessWidget {
  const _SearchEmptyStateCard({
    required this.query,
    required this.hasTypeFilter,
    required this.onReset,
  });

  final String query;
  final bool hasTypeFilter;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: OmnimeColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: const Icon(
                LucideIcons.search_x,
                size: 22,
                color: OmnimeColors.accentBlue,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Tidak ada hasil untuk "$query"',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OmnimeColors.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasTypeFilter
                  ? 'Coba pilih filter Semua untuk melihat seluruh hasil yang cocok.'
                  : 'Periksa ejaan judul atau coba kata kunci genre yang lebih umum.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OmnimeColors.textMuted,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onReset,
              style: FilledButton.styleFrom(
                backgroundColor: OmnimeColors.primaryBlue,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 11,
                ),
              ),
              child: Text(
                hasTypeFilter ? 'Tampilkan Semua' : 'Cari Kata Kunci Lain',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
