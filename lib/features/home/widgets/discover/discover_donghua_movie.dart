import 'package:flutter/material.dart';

import '../../../../core/models/anime_models.dart';
import '../../../../core/theme/omnime_colors.dart';
import '../../../../core/widgets/omnime_artwork.dart';
import '../../../../core/widgets/omnime_icons.dart';

class DiscoverDonghuaSection extends StatelessWidget {
  const DiscoverDonghuaSection({
    super.key,
    required this.items,
    required this.onTapItem,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final flagship = items.first;
    final stackTop = items.length > 1 ? items[1] : null;
    final stackBottom = items.length > 2 ? items[2] : null;
    final miniRail = items.length > 3 ? items.sublist(3) : const <AnimeItem>[];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SizedBox(
            height: 228,
            child: Row(
              children: [
                Expanded(
                  flex: 92,
                  child: GestureDetector(
                    onTap: () => onTapItem(flagship),
                    child: Container(
                      decoration: BoxDecoration(
                        color: OmnimeColors.surfaceCard,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.09),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(17),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            OmnimeArtwork(
                              imageUrl: flagship.posterUrl,
                              assetPath: flagship.assetPoster,
                              fit: BoxFit.cover,
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              height: 136,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    stops: const [0.0, 0.58, 1.0],
                                    colors: [
                                      OmnimeColors.obsidian.withValues(
                                        alpha: 0.0,
                                      ),
                                      OmnimeColors.obsidian.withValues(
                                        alpha: 0.85,
                                      ),
                                      OmnimeColors.obsidian.withValues(
                                        alpha: 0.98,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 10,
                              left: 10,
                              right: 10,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: OmnimeColors.primaryBlue,
                                      borderRadius: BorderRadius.circular(9999),
                                    ),
                                    child: Text(
                                      flagship.episodeBadge,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: OmnimeColors.obsidian.withValues(
                                        alpha: 0.80,
                                      ),
                                      borderRadius: BorderRadius.circular(9999),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.14,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      '★ ${flagship.displayRating}',
                                      style: const TextStyle(
                                        color: OmnimeColors.warningAmber,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 12,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    flagship.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    flagship.shortGenreLine,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFB8C0D0),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${formatCompactCount(flagship.views > 0 ? flagship.views : 6900)} ditonton',
                                    style: const TextStyle(
                                      color: Color(0xFFB8C0D0),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (stackTop != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 103,
                    child: Column(
                      children: [
                        Expanded(
                          child: _DonghuaStackCard(
                            item: stackTop,
                            onTap: () => onTapItem(stackTop),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: stackBottom != null
                              ? _DonghuaStackCard(
                                  item: stackBottom,
                                  onTap: () => onTapItem(stackBottom),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (miniRail.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 68,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: miniRail.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = miniRail[index];
                return GestureDetector(
                  onTap: () => onTapItem(item),
                  child: Container(
                    width: 196,
                    decoration: BoxDecoration(
                      color: OmnimeColors.surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Stack(
                        children: [
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: 72,
                            child: OmnimeArtwork(
                              imageUrl: item.posterUrl,
                              assetPath: item.assetPoster,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: 74,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  stops: const [0.0, 0.45, 0.80, 1.0],
                                  colors: [
                                    OmnimeColors.surfaceCard.withValues(
                                      alpha: 0.0,
                                    ),
                                    OmnimeColors.surfaceCard.withValues(
                                      alpha: 0.50,
                                    ),
                                    OmnimeColors.surfaceCard.withValues(
                                      alpha: 0.92,
                                    ),
                                    OmnimeColors.surfaceCard,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 68,
                            right: 10,
                            top: 8,
                            bottom: 8,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OmnimeColors.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.episodeBadge} · ★ ${item.displayRating}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFB8C0D0),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  item.shortGenreLine,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OmnimeColors.textMuted,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _DonghuaStackCard extends StatelessWidget {
  const _DonghuaStackCard({required this.item, required this.onTap});

  final AnimeItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            children: [
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 96,
                child: OmnimeArtwork(
                  imageUrl: item.posterUrl,
                  assetPath: item.assetPoster,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 102,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: const [0.0, 0.22, 0.56, 1.0],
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
              Positioned(
                left: 12,
                right: 68,
                top: 10,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      item.episodeBadge,
                      style: const TextStyle(
                        color: OmnimeColors.accentBlue,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.shortGenreLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textMuted,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '★ ${item.displayRating}',
                      style: const TextStyle(
                        color: OmnimeColors.warningAmber,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DiscoverSpotlightMovieSection extends StatelessWidget {
  const DiscoverSpotlightMovieSection({
    super.key,
    required this.items,
    required this.onTapItem,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final featured = items.first;
    final trio = items.length > 1
        ? items.sublist(1).take(3).toList()
        : const <AnimeItem>[];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => onTapItem(featured),
            child: Container(
              height: 204,
              width: double.infinity,
              decoration: BoxDecoration(
                color: OmnimeColors.surfaceCard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    OmnimeArtwork(
                      imageUrl: featured.bannerUrl ?? featured.posterUrl,
                      assetPath: featured.assetBanner ?? featured.assetPoster,
                      fit: BoxFit.cover,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.48, 1.0],
                          colors: [
                            OmnimeColors.obsidian.withValues(alpha: 0.14),
                            OmnimeColors.obsidian.withValues(alpha: 0.62),
                            OmnimeColors.obsidian.withValues(alpha: 0.96),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 14,
                      left: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: OmnimeColors.warningAmber,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Text(
                          'Movie Pilihan · ★ ${featured.displayRating}',
                          style: const TextStyle(
                            color: Color(0xFF090B11),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 14,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  featured.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Movie · ${featured.shortGenreLine}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFB8C0D0),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            height: 36,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: OmnimeColors.primaryBlue,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                OmnimePlayIcon(size: 12),
                                SizedBox(width: 6),
                                Text(
                                  'Tonton',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (trio.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: List<Widget>.generate(trio.length, (i) {
                final movie = trio[i];
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: i == 0 ? 0 : 5.5,
                      right: i == trio.length - 1 ? 0 : 5.5,
                    ),
                    child: GestureDetector(
                      onTap: () => onTapItem(movie),
                      child: Container(
                        height: 170,
                        decoration: BoxDecoration(
                          color: OmnimeColors.surfaceCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.09),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              OmnimeArtwork(
                                imageUrl: movie.posterUrl,
                                assetPath: movie.assetPoster,
                                fit: BoxFit.cover,
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                height: 94,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      stops: const [0.0, 0.55, 1.0],
                                      colors: [
                                        OmnimeColors.obsidian.withValues(
                                          alpha: 0.0,
                                        ),
                                        OmnimeColors.obsidian.withValues(
                                          alpha: 0.80,
                                        ),
                                        OmnimeColors.obsidian.withValues(
                                          alpha: 0.96,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OmnimeColors.obsidian.withValues(
                                      alpha: 0.85,
                                    ),
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                  child: Text(
                                    '★ ${movie.displayRating}',
                                    style: const TextStyle(
                                      color: OmnimeColors.warningAmber,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 9,
                                right: 9,
                                bottom: 10,
                                child: Text(
                                  movie.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }
}
