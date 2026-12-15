import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/omnime_colors.dart';
import 'omnime_shimmer.dart';

/// Displays anime artwork from a live network URL with instant disk-cache hits
/// (zero placeholder flash when cached) and local asset fallback for Dev Mode.
class OmnimeArtwork extends StatelessWidget {
  const OmnimeArtwork({
    super.key,
    this.imageUrl,
    this.assetPath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
  });

  final String? imageUrl;
  final String? assetPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        fadeInDuration: const Duration(milliseconds: 120),
        fadeOutDuration: Duration.zero,
        placeholderFadeInDuration: Duration.zero,
        useOldImageOnUrlChange: true,
        placeholder: (_, _) => OmnimeShimmerSurface(
          borderRadius: BorderRadius.zero,
          child: _placeholder(),
        ),
        errorWidget: (_, _, _) => _assetOrPlaceholder(),
      );
    }
    return _assetOrPlaceholder();
  }

  Widget _assetOrPlaceholder() {
    final asset = assetPath?.trim();
    if (asset != null && asset.isNotEmpty) {
      return Image.asset(
        asset,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      color: OmnimeColors.surfaceElevated,
    );
  }
}

/// Renders a 16:9 video backdrop: uses [bannerUrl]/[assetBanner] edge-to-edge
/// when a distinct landscape banner exists, or renders a blurred 16:9 poster
/// ambient fill beneath a crisp uncropped poster when only vertical poster art is available.
class OmnimeBlurredVideoBackdrop extends StatelessWidget {
  const OmnimeBlurredVideoBackdrop({
    super.key,
    this.bannerUrl,
    this.posterUrl,
    this.assetBanner,
    this.assetPoster,
  });

  final String? bannerUrl;
  final String? posterUrl;
  final String? assetBanner;
  final String? assetPoster;

  @override
  Widget build(BuildContext context) {
    final cleanBanner = bannerUrl?.trim();
    final cleanPoster = posterUrl?.trim();
    final cleanAssetBanner = assetBanner?.trim();
    final cleanAssetPoster = assetPoster?.trim();

    final hasDistinctBanner = (cleanBanner != null &&
            cleanBanner.isNotEmpty &&
            cleanBanner != cleanPoster) ||
        (cleanAssetBanner != null &&
            cleanAssetBanner.isNotEmpty &&
            cleanAssetBanner != cleanAssetPoster);

    if (hasDistinctBanner) {
      return SizedBox.expand(
        child: OmnimeArtwork(
          imageUrl: cleanBanner,
          assetPath: cleanAssetBanner,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
        ),
      );
    }

    final targetUrl = (cleanPoster != null && cleanPoster.isNotEmpty)
        ? cleanPoster
        : cleanBanner;
    final targetAsset =
        (cleanAssetPoster != null && cleanAssetPoster.isNotEmpty)
            ? cleanAssetPoster
            : cleanAssetBanner;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Blurred 16:9 edge-to-edge fill so poster backdrops never leave blank black bars.
        ClipRect(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Transform.scale(
              scale: 1.12,
              child: OmnimeArtwork(
                imageUrl: targetUrl,
                assetPath: targetAsset,
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.36),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 20),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.52),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: OmnimeArtwork(
                  imageUrl: targetUrl,
                  assetPath: targetAsset,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
