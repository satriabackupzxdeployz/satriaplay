import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../core/models/anime_detail_models.dart';
import '../../../core/theme/omnime_colors.dart';
import '../../../core/widgets/liquid_glass.dart';
import '../../../core/widgets/omnime_artwork.dart';

class PlayerVisualEpisodeCard extends StatelessWidget {
  const PlayerVisualEpisodeCard({
    super.key,
    required this.episode,
    required this.isActive,
    required this.imageUrl,
    required this.assetPath,
    required this.durationBadge,
    required this.onTap,
  });

  final AnimeEpisode episode;
  final bool isActive;
  final String? imageUrl;
  final String? assetPath;
  final String durationBadge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 172,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: OmnimeColors.surfaceCard,
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive
                ? OmnimeColors.primaryBlue
                : Colors.white.withValues(alpha: 0.10),
            width: isActive ? 1.8 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            OmnimeArtwork(
              imageUrl: imageUrl,
              assetPath: assetPath,
              fit: BoxFit.cover,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.black.withValues(alpha: 0.85),
                  ],
                ),
              ),
            ),
            if (isActive)
              Positioned(
                top: 7,
                left: 7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: OmnimeColors.primaryBlue,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Diputar',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            Positioned(
              top: 7,
              right: 7,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.68),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  durationBadge,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 9,
              right: 9,
              bottom: 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Episode ${episode.formattedNumber}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    episode.resolveRelativeRelease() ?? 'Sub Indo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 10.5,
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

class PlayerStoryRelationCard extends StatelessWidget {
  const PlayerStoryRelationCard({
    super.key,
    required this.relation,
    required this.onTap,
  });

  final AnimeRelation relation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 48,
                height: 62,
                child: OmnimeArtwork(
                  imageUrl: relation.posterUrl,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    relation.relationType.toUpperCase(),
                    style: const TextStyle(
                      color: OmnimeColors.accentBlue,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    relation.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '★ ${relation.displayRating} · ${relation.type}',
                    style: const TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              LucideIcons.chevron_right,
              size: 16,
              color: OmnimeColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class PlayerVerticalEpisodeRow extends StatelessWidget {
  const PlayerVerticalEpisodeRow({
    super.key,
    required this.episode,
    required this.isActive,
    required this.imageUrl,
    required this.assetPath,
    required this.durationBadge,
    required this.onTap,
  });

  final AnimeEpisode episode;
  final bool isActive;
  final String? imageUrl;
  final String? assetPath;
  final String durationBadge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isActive
              ? OmnimeColors.primaryBlue.withValues(alpha: 0.16)
              : OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isActive
                ? OmnimeColors.accentBlue.withValues(alpha: 0.65)
                : Colors.white.withValues(alpha: 0.08),
            width: isActive ? 1.25 : 1.0,
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SizedBox(
                width: 112,
                height: 64,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    OmnimeArtwork(
                      imageUrl: imageUrl,
                      assetPath: assetPath,
                      fit: BoxFit.cover,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.55),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 5,
                      bottom: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5.5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          durationBadge,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
                children: [
                  if (isActive) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.primaryBlue,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'DIPUTAR',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    'Episode ${episode.formattedNumber}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    episode.resolveRelativeRelease() ?? 'Sub Indo',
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
            const SizedBox(width: 8),
            SizedBox(
              width: 34,
              height: 34,
              child: LiquidGlassSurface(
                borderRadius: BorderRadius.circular(9999),
                showShadow: false,
                blurSigma: 4.5,
                refraction: 0.85,
                dispersion: 0.55,
                tintAlpha: isActive ? 0.42 : 0.24,
                tintColor: isActive
                    ? const Color(0x660057FF)
                    : const Color(0x42121521),
                borderWidth: 1.1,
                child: Center(
                  child: Icon(
                    isActive ? LucideIcons.volume_2 : LucideIcons.play,
                    size: 14,
                    color: isActive
                        ? OmnimeColors.accentBlue
                        : OmnimeColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
