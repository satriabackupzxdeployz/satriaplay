part of '../anime_detail_screen.dart';

class _CinemaDetailHero extends StatelessWidget {
  const _CinemaDetailHero({required this.detail});

  final AnimeDetail detail;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final isOngoing = detail.status.toLowerCase().contains('ongoing');
    final viewsLabel = detail.views > 0
        ? '${formatCompactCount(detail.views)} ditonton'
        : null;
    final favLabel = detail.favorites > 0
        ? '${formatCompactCount(detail.favorites)} fav'
        : null;
    final statsTail = <String>[
      ?viewsLabel,
      ?favLabel,
    ].join(' · ');

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (currentChild, previousChildren) => Stack(
            fit: StackFit.expand,
            children: [
              ...previousChildren,
              ?currentChild,
            ],
          ),
          child: OmnimeArtwork(
            key: ValueKey<String>(
              detail.bannerUrl ?? detail.posterUrl ?? detail.assetBanner ?? '',
            ),
            imageUrl: detail.bannerUrl ?? detail.posterUrl,
            assetPath: detail.assetBanner ?? detail.assetPoster,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: topPadding + 78,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    OmnimeColors.obsidian.withValues(alpha: 0.65),
                    OmnimeColors.obsidian.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 248,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.36, 0.72, 1.0],
                  colors: [
                    OmnimeColors.obsidian.withValues(alpha: 0.0),
                    OmnimeColors.obsidian.withValues(alpha: 0.72),
                    OmnimeColors.obsidian.withValues(alpha: 0.96),
                    OmnimeColors.obsidian,
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 4,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                width: 106,
                height: 152,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    fit: StackFit.expand,
                    children: [
                      ...previousChildren,
                      ?currentChild,
                    ],
                  ),
                  child: OmnimeArtwork(
                    key: ValueKey<String>(
                      detail.posterUrl ?? detail.bannerUrl ?? detail.assetPoster ?? '',
                    ),
                    imageUrl: detail.posterUrl ?? detail.bannerUrl,
                    assetPath: detail.assetPoster ?? detail.assetBanner,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isOngoing
                                  ? OmnimeColors.primaryBlue
                                  : OmnimeColors.successEmerald,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                            child: Text(
                              detail.status,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              detail.typeSeasonLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFB8C0D0),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        detail.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OmnimeColors.textPrimary,
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.35,
                          height: 1.18,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        detail.studioDurationLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OmnimeColors.textMuted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Text(
                            '★ ${detail.displayRating}',
                            style: const TextStyle(
                              color: OmnimeColors.warningAmber,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (statsTail.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '· $statsTail',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFB8C0D0),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EpisodeRowCard extends StatelessWidget {
  const _EpisodeRowCard({
    required this.animeTitle,
    required this.episode,
    required this.thumbnailUrl,
    required this.assetThumb,
    required this.durationBadge,
    required this.subtitleText,
    required this.isHighlighted,
    required this.isLatest,
    required this.progressFactor,
    required this.onTap,
  });

  final String animeTitle;
  final AnimeEpisode episode;
  final String? thumbnailUrl;
  final String? assetThumb;
  final String durationBadge;
  final String subtitleText;
  final bool isHighlighted;
  final bool isLatest;
  final double? progressFactor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final overline = isLatest
        ? 'Episode ${episode.formattedNumber} · Terbaru'
        : 'Episode ${episode.formattedNumber}';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isHighlighted
              ? const Color(0xFF0E172E)
              : OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isHighlighted
                ? OmnimeColors.primaryBlue.withValues(alpha: 0.48)
                : Colors.white.withValues(alpha: 0.07),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 114,
                height: 66,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    OmnimeArtwork(
                      imageUrl: thumbnailUrl,
                      assetPath: assetThumb,
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: OmnimeColors.obsidian.withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          durationBadge,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (progressFactor != null)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 3,
                        child: Stack(
                          children: [
                            Container(
                              color: Colors.white.withValues(alpha: 0.22),
                            ),
                            FractionallySizedBox(
                              widthFactor: progressFactor!.clamp(0.08, 1.0),
                              child: Container(color: OmnimeColors.primaryBlue),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    overline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isHighlighted
                          ? OmnimeColors.accentBlue
                          : OmnimeColors.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (episode.hasDescriptiveTitle)
                    Text(
                      episode.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    )
                  else
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            animeTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: OmnimeColors.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ),
                        Text(
                          ' - Ep ${episode.formattedNumber}',
                          style: const TextStyle(
                            color: OmnimeColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 3),
                  Text(
                    subtitleText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isHighlighted
                    ? OmnimeColors.primaryBlue
                    : const Color(0xFF1E2436),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: OmnimePlayIcon(
                size: 11,
                color: isHighlighted
                    ? Colors.white
                    : OmnimeColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AllEpisodesSheet extends StatefulWidget {
  const _AllEpisodesSheet({
    required this.animeTitle,
    required this.episodes,
    required this.highlightedEpisode,
    required this.onSelectEpisode,
  });

  final String animeTitle;
  final List<AnimeEpisode> episodes;
  final int highlightedEpisode;
  final ValueChanged<AnimeEpisode> onSelectEpisode;

  @override
  State<_AllEpisodesSheet> createState() => _AllEpisodesSheetState();
}

class _AllEpisodesSheetState extends State<_AllEpisodesSheet> {
  static const int _chunkSize = 50;
  late final List<List<AnimeEpisode>> _ranges;
  int _selectedRange = 0;

  @override
  void initState() {
    super.initState();
    final desc = List<AnimeEpisode>.from(widget.episodes)
      ..sort((a, b) => b.episodeNumber.compareTo(a.episodeNumber));
    _ranges = <List<AnimeEpisode>>[];
    for (int i = 0; i < desc.length; i += _chunkSize) {
      final end = math.min(i + _chunkSize, desc.length);
      _ranges.add(desc.sublist(i, end));
    }
    if (_ranges.isEmpty) _ranges.add(const <AnimeEpisode>[]);
  }

  String _rangeLabel(List<AnimeEpisode> chunk) {
    if (chunk.isEmpty) return '-';
    final hi = chunk.first.episodeNumber;
    final lo = chunk.last.episodeNumber;
    return lo == hi ? '$hi' : '$lo - $hi';
  }

  @override
  Widget build(BuildContext context) {
    final currentChunk = _ranges[_selectedRange];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.68,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const OmnimeGlassSheetGrabber(),
            const SizedBox(height: 12),
            OmnimeGlassSheetHeader(
              title: 'Semua Episode',
              subtitle:
                  '${widget.animeTitle} · ${widget.episodes.length} Episode · Sub Indo',
              onClose: () => Navigator.of(context).pop(),
            ),
            if (_ranges.length > 1) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _ranges.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final active = index == _selectedRange;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedRange = index);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: active
                              ? OmnimeColors.primaryBlue
                              : OmnimeColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(9999),
                          border: active
                              ? null
                              : Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _rangeLabel(_ranges[index]),
                          style: TextStyle(
                            color: active
                                ? Colors.white
                                : OmnimeColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 16),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.55,
                ),
                itemCount: currentChunk.length,
                itemBuilder: (context, index) {
                  final ep = currentChunk[index];
                  final active = ep.episodeNumber == widget.highlightedEpisode;
                  return GestureDetector(
                    onTap: () => widget.onSelectEpisode(ep),
                    child: Container(
                      decoration: BoxDecoration(
                        color: active
                            ? OmnimeColors.primaryBlue
                            : OmnimeColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: active
                            ? null
                            : Border.all(
                                color: Colors.white.withValues(alpha: 0.07),
                              ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${ep.episodeNumber}',
                        style: TextStyle(
                          color:
                              active ? Colors.white : OmnimeColors.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RelatedCardData {
  const _RelatedCardData({
    this.id,
    required this.title,
    this.posterUrl,
    this.assetPoster,
    required this.rating,
    this.relationBadge,
    this.seedItem,
  });

  final String? id;
  final String title;
  final String? posterUrl;
  final String? assetPoster;
  final String rating;
  final String? relationBadge;
  final AnimeItem? seedItem;
}

class _RelatedAnimeCard extends StatelessWidget {
  const _RelatedAnimeCard({
    required this.card,
    required this.onTap,
  });

  final _RelatedCardData card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 118,
        height: 174,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            OmnimeArtwork(
              imageUrl: card.posterUrl,
              assetPath: card.assetPoster,
              fit: BoxFit.cover,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 82,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      OmnimeColors.obsidian.withValues(alpha: 0.94),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: OmnimeColors.obsidian.withValues(alpha: 0.80),
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  '★ ${card.rating}',
                  style: const TextStyle(
                    color: OmnimeColors.warningAmber,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 9,
              right: 9,
              bottom: 9,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (card.relationBadge != null) ...[
                    Text(
                      card.relationBadge!.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.accentBlue,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 1),
                  ],
                  Text(
                    card.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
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

class _InlineEpisodeErrorCard extends StatelessWidget {
  const _InlineEpisodeErrorCard({
    required this.onRetry,
    this.isOffline = false,
  });

  final VoidCallback onRetry;
  final bool isOffline;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: OmnimeColors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: OmnimeColors.errorCrimson.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isOffline ? LucideIcons.wifi_off : LucideIcons.circle_alert,
                size: 18,
                color: OmnimeColors.dangerText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isOffline
                      ? 'Anda tidak terhubung ke internet'
                      : 'Daftar episode belum berhasil dimuat',
                  style: const TextStyle(
                    color: OmnimeColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isOffline
                ? 'Periksa Wi-Fi atau data seluler, lalu ketuk Coba Lagi atau tarik ke bawah untuk memuat daftar episode.'
                : 'Server lambat merespons atau koneksi terputus. Ketuk Coba Lagi atau tarik ke bawah.',
            style: const TextStyle(
              color: OmnimeColors.textMuted,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: OmnimeColors.primaryBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size(124, 38),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(LucideIcons.refresh_cw, size: 14),
            label: const Text(
              'Coba Lagi',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailErrorView extends StatelessWidget {
  const _DetailErrorView({
    super.key,
    required this.onRetry,
    required this.onBack,
    this.isOffline = false,
  });

  final VoidCallback onRetry;
  final VoidCallback onBack;
  final bool isOffline;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return Stack(
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.wifi_off,
                  size: 36,
                  color: OmnimeColors.textMuted,
                ),
                const SizedBox(height: 14),
                Text(
                  isOffline
                      ? 'Anda tidak terhubung ke internet'
                      : 'Gagal memuat detail anime',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: OmnimeColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isOffline
                      ? 'Periksa Wi-Fi atau data seluler lalu ketuk Coba Lagi.'
                      : 'Periksa koneksi internetmu lalu coba muat ulang.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: OmnimeColors.textMuted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: OmnimeColors.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: topPadding + 10,
          left: 20,
          child: GestureDetector(
            onTap: onBack,
            child: SizedBox(
              width: 44,
              height: 44,
              child: LiquidGlassSurface(
                borderRadius: BorderRadius.circular(9999),
                blurSigma: 5.5,
                tintAlpha: 0.26,
                child: const Center(
                  child: Icon(
                    LucideIcons.chevron_left,
                    size: 21,
                    color: OmnimeColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _UpcomingMetaItem extends StatelessWidget {
  const _UpcomingMetaItem({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: OmnimeColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? OmnimeColors.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
