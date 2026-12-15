import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../core/models/anime_detail_models.dart';
import '../../../core/theme/omnime_colors.dart';
import '../../../core/widgets/liquid_glass.dart';
import '../../../core/widgets/omnime_artwork.dart';
import '../models/stream_models.dart';

/// Liquid glass playback speed picker modal (`0.5x` through `2x`).
Future<double?> showPlaybackSpeedSheet(
  BuildContext context, {
  required double currentSpeed,
}) {
  const speeds = <double>[0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  String formatSpeed(double s) {
    if (s == s.roundToDouble()) return '${s.toInt()}x';
    return '${s}x';
  }

  return showOmnimeGlassSheet<double>(
    context: context,
    maxWidth: 440,
    builder: (sheetContext) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const OmnimeGlassSheetGrabber(),
            const SizedBox(height: 12),
            OmnimeGlassSheetHeader(
              title: 'Kecepatan Putar',
              subtitle: 'Atur tempo pemutaran video',
              onClose: () => Navigator.of(sheetContext).pop(),
            ),
              const SizedBox(height: 14),
              for (int row = 0; row < 2; row++) ...[
                Row(
                  children: [
                    for (int col = 0; col < 3; col++) ...[
                      Expanded(
                        child: _SpeedTile(
                          label: formatSpeed(speeds[row * 3 + col]),
                          tag: speeds[row * 3 + col] == 1.0 ? 'Normal' : null,
                          selected:
                              (speeds[row * 3 + col] - currentSpeed).abs() <
                                  0.01,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(sheetContext).pop(
                              speeds[row * 3 + col],
                            );
                          },
                        ),
                      ),
                      if (col < 2) const SizedBox(width: 9),
                    ],
                  ],
                ),
                if (row == 0) const SizedBox(height: 9),
              ],
            ],
          ),
        );
    },
  );
}

class _SpeedTile extends StatelessWidget {
  const _SpeedTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.tag,
  });

  final String label;
  final String? tag;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        height: 54,
        decoration: BoxDecoration(
          color: selected
              ? OmnimeColors.primaryBlue
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? Colors.white.withValues(alpha: 0.28)
                : Colors.white.withValues(alpha: 0.10),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : OmnimeColors.textPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (tag != null) ...[
              const SizedBox(height: 1),
              Text(
                tag!,
                style: TextStyle(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.86)
                      : OmnimeColors.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Video quality selector modal displaying only active stream resolutions
/// returned by `/anime/episode`.
Future<StreamQualityOption?> showVideoQualitySheet(
  BuildContext context, {
  required List<StreamQualityOption> qualities,
  required String currentQualityLabel,
}) {
  final options = qualities;

  return showModalBottomSheet<StreamQualityOption>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    isScrollControlled: true,
    builder: (sheetContext) {
      return OmnimeGlassSheetFrame(
        maxWidth: 440,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const OmnimeGlassSheetGrabber(),
              const SizedBox(height: 12),
              OmnimeGlassSheetHeader(
                title: 'Kualitas Video',
                subtitle: options.isEmpty
                    ? 'Resolusi belum tersedia untuk episode ini'
                    : 'Sumber otomatis beralih jika jalur lambat',
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: 14),
              if (options.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.09),
                    ),
                  ),
                  child: const Text(
                    'Episode ini hanya menyediakan pemutaran otomatis atau server belum merespons.',
                    style: TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.09),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: List<Widget>.generate(options.length, (i) {
                      final opt = options[i];
                      final selected = opt.label == currentQualityLabel;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.of(sheetContext).pop(opt);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 12,
                              ),
                              color: selected
                                  ? OmnimeColors.primaryBlue
                                      .withValues(alpha: 0.18)
                                  : Colors.transparent,
                              child: Row(
                                children: [
                                  Container(
                                    constraints:
                                        const BoxConstraints(minWidth: 54),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? OmnimeColors.primaryBlue
                                          : Colors.white
                                              .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: selected
                                            ? Colors.white
                                                .withValues(alpha: 0.25)
                                            : Colors.white
                                                .withValues(alpha: 0.08),
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        opt.label,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          opt.badge,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: OmnimeColors.textPrimary,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          opt.estimatedSizeLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: OmnimeColors.textMuted,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  if (selected)
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: const BoxDecoration(
                                        color: OmnimeColors.primaryBlue,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Center(
                                        child: Icon(
                                          LucideIcons.check,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.18),
                                          width: 1.4,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          if (i < options.length - 1)
                            Divider(
                              height: 1,
                              indent: 15,
                              endIndent: 15,
                              color: Colors.white.withValues(alpha: 0.07),
                            ),
                        ],
                      );
                    }),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Stream server selector modal with status pills for available mirrors.
Future<StreamServerOption?> showStreamServerSheet(
  BuildContext context, {
  required List<StreamServerOption> servers,
  required String currentServerId,
}) {
  return showModalBottomSheet<StreamServerOption>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    isScrollControlled: true,
    builder: (sheetContext) {
      return OmnimeGlassSheetFrame(
        maxWidth: 480,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const OmnimeGlassSheetGrabber(),
              const SizedBox(height: 12),
              OmnimeGlassSheetHeader(
                title: 'Pilih Server Stream',
                subtitle: 'Ganti sumber stream jika video lambat atau gagal',
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.09),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List<Widget>.generate(servers.length, (i) {
                    final srv = servers[i];
                    final isActive = srv.id == currentServerId;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(sheetContext).pop(srv);
                          },
                          child: Container(
                            color: isActive
                                ? OmnimeColors.primaryBlue
                                    .withValues(alpha: 0.16)
                                : Colors.transparent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        srv.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: OmnimeColors.textPrimary,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        srv.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: isActive
                                              ? OmnimeColors.accentBlue
                                              : OmnimeColors.textMuted,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? OmnimeColors.primaryBlue
                                        : Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(9999),
                                    border: Border.all(
                                      color: isActive
                                          ? Colors.white.withValues(alpha: 0.25)
                                          : Colors.white
                                              .withValues(alpha: 0.12),
                                    ),
                                  ),
                                  child: Text(
                                    isActive ? 'Aktif' : 'Pakai',
                                    style: TextStyle(
                                      color: isActive
                                          ? Colors.white
                                          : OmnimeColors.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (i < servers.length - 1)
                          Divider(
                            height: 1,
                            indent: 15,
                            endIndent: 15,
                            color: Colors.white.withValues(alpha: 0.07),
                          ),
                      ],
                    );
                  }),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Slide-in landscape episode drawer with ascending/descending sort toggle,
/// auto-scroll to the active episode, and swipe-right dismissal.
class LandscapeEpisodeDrawer extends StatefulWidget {
  const LandscapeEpisodeDrawer({
    super.key,
    required this.episodes,
    required this.activeEpisodeNumber,
    required this.fallbackBannerUrl,
    required this.fallbackAssetBanner,
    required this.durationBadge,
    required this.onSelectEpisode,
    required this.onClose,
    this.initialNewestFirst = false,
  });

  final List<AnimeEpisode> episodes;
  final int activeEpisodeNumber;
  final String? fallbackBannerUrl;
  final String? fallbackAssetBanner;
  final String durationBadge;
  final ValueChanged<AnimeEpisode> onSelectEpisode;
  final VoidCallback onClose;
  final bool initialNewestFirst;

  @override
  State<LandscapeEpisodeDrawer> createState() => _LandscapeEpisodeDrawerState();
}

class _LandscapeEpisodeDrawerState extends State<LandscapeEpisodeDrawer> {
  final ScrollController _scrollController = ScrollController();
  late bool _newestFirst;

  @override
  void initState() {
    super.initState();
    _newestFirst = widget.initialNewestFirst;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
  }

  @override
  void didUpdateWidget(covariant LandscapeEpisodeDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeEpisodeNumber != widget.activeEpisodeNumber) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<AnimeEpisode> _sortedEpisodes() {
    return List<AnimeEpisode>.from(widget.episodes)
      ..sort(
        (a, b) => _newestFirst
            ? b.episodeNumber.compareTo(a.episodeNumber)
            : a.episodeNumber.compareTo(b.episodeNumber),
      );
  }

  void _scrollToActive() {
    if (!mounted || !_scrollController.hasClients) return;
    final list = _sortedEpisodes();
    final idx = list.indexWhere(
      (e) => e.episodeNumber == widget.activeEpisodeNumber,
    );
    if (idx < 0) return;
    final target = (idx * 78.0 - 40.0).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    unawaited(
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sorted = _sortedEpisodes();

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 220) {
          widget.onClose();
        }
      },
      child: SizedBox(
        width: 326,
        height: double.infinity,
        child: ClipRRect(
          borderRadius: const BorderRadius.horizontal(
            left: Radius.circular(24),
          ),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF101420).withValues(alpha: 0.92),
                border: Border(
                  left: BorderSide(
                    color: Colors.white.withValues(alpha: 0.14),
                    width: 1.0,
                  ),
                ),
              ),
              child: SafeArea(
            left: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Daftar Episode',
                              style: TextStyle(
                                color: OmnimeColors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${sorted.length} episode · Sub Indo',
                              style: const TextStyle(
                                color: OmnimeColors.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (sorted.length > 1) ...[
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _newestFirst = !_newestFirst);
                            WidgetsBinding.instance.addPostFrameCallback(
                              (_) => _scrollToActive(),
                            );
                          },
                          child: Container(
                            height: 30,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                _newestFirst ? 'Terbaru ↕' : 'Terlama ↕',
                                style: const TextStyle(
                                  color: OmnimeColors.textPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      GestureDetector(
                        onTap: widget.onClose,
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            blurSigma: 5.0,
                            refraction: 0.85,
                            dispersion: 0.55,
                            tintAlpha: 0.28,
                            borderWidth: 1.15,
                            showShadow: false,
                            child: const Center(
                              child: Icon(
                                LucideIcons.x,
                                size: 15,
                                color: OmnimeColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                Expanded(
                  child: ListView.separated(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    itemCount: sorted.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final ep = sorted[index];
                      final isActive =
                          ep.episodeNumber == widget.activeEpisodeNumber;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          widget.onSelectEpisode(ep);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isActive
                                ? OmnimeColors.primaryBlue
                                    .withValues(alpha: 0.26)
                                : Colors.white.withValues(alpha: 0.055),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: isActive
                                  ? OmnimeColors.accentBlue
                                      .withValues(alpha: 0.72)
                                  : Colors.white.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 92,
                                  height: 54,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      OmnimeArtwork(
                                        imageUrl: ep.thumbnailUrl ??
                                            widget.fallbackBannerUrl,
                                        assetPath: widget.fallbackAssetBanner,
                                        fit: BoxFit.cover,
                                      ),
                                      Positioned(
                                        right: 4,
                                        bottom: 4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black
                                                .withValues(alpha: 0.72),
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            ep.durationLabel ??
                                                widget.durationBadge,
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
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (isActive) ...[
                                      const Text(
                                        'DIPUTAR',
                                        style: TextStyle(
                                          color: OmnimeColors.accentBlue,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                    ],
                                    Text(
                                      'Episode ${ep.formattedNumber}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OmnimeColors.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      ep.resolveRelativeRelease() ?? 'Sub Indo',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OmnimeColors.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clean floating iOS 26 Liquid Glass modal episode picker opened from the
/// Portrait Player "Semua (N)" pill for long-running anime.
Future<AnimeEpisode?> showPlayerEpisodesSheet(
  BuildContext context, {
  required String animeTitle,
  required List<AnimeEpisode> episodes,
  required int activeEpisodeNumber,
  String? fallbackBannerUrl,
  String? fallbackAssetBanner,
  required String durationBadge,
}) {
  return showModalBottomSheet<AnimeEpisode>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    isScrollControlled: true,
    builder: (sheetContext) {
      return OmnimeGlassSheetFrame(
        maxWidth: 480,
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.64,
          child: Column(
            children: [
              const SizedBox(height: 10),
              const OmnimeGlassSheetGrabber(),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
                child: OmnimeGlassSheetHeader(
                  title: 'Semua Episode (${episodes.length})',
                  subtitle: '$animeTitle · Sub Indo',
                  onClose: () => Navigator.of(sheetContext).pop(),
                ),
              ),
              Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
              Expanded(
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                  itemCount: episodes.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final ep = episodes[index];
                    final isActive = ep.episodeNumber == activeEpisodeNumber;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(sheetContext).pop(ep);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: isActive
                              ? OmnimeColors.primaryBlue.withValues(alpha: 0.24)
                              : Colors.white.withValues(alpha: 0.055),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: isActive
                                ? OmnimeColors.accentBlue
                                    .withValues(alpha: 0.70)
                                : Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 96,
                                height: 56,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    OmnimeArtwork(
                                      imageUrl:
                                          ep.thumbnailUrl ?? fallbackBannerUrl,
                                      assetPath: fallbackAssetBanner,
                                      fit: BoxFit.cover,
                                    ),
                                    Positioned(
                                      right: 4,
                                      bottom: 4,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.72),
                                          borderRadius:
                                              BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          ep.durationLabel ?? durationBadge,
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
                                    const Text(
                                      'DIPUTAR',
                                      style: TextStyle(
                                        color: OmnimeColors.accentBlue,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                  ],
                                  Text(
                                    'Episode ${ep.formattedNumber}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    ep.resolveRelativeRelease() ?? 'Sub Indo',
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
                            Icon(
                              isActive
                                  ? LucideIcons.volume_2
                                  : LucideIcons.play,
                              size: 15,
                              color: isActive
                                  ? OmnimeColors.accentBlue
                                  : OmnimeColors.textMuted,
                            ),
                          ],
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
    },
  );
}

enum PlayerSettingsAction {
  quality,
  speed,
  server,
  toggleGestureLock,
  pip,
  systemPip,
  fullscreen,
}

/// Bottom-anchored iOS 26 dark frosted glass hub opened from the Portrait Player
/// Gear button, giving quick access to Quality, Speed, Gesture Lock, Floating
/// PiP, OS PiP, and Fullscreen.
Future<PlayerSettingsAction?> showPlayerSettingsSheet(
  BuildContext context, {
  required String qualityLabel,
  required String speedLabel,
  String serverLabel = '',
  required bool hasQualities,
  bool gestureLocked = false,
}) {
  return showOmnimeGlassSheet<PlayerSettingsAction>(
    context: context,
    maxWidth: 440,
    builder: (sheetContext) {
      final rows = <({
        PlayerSettingsAction action,
        IconData icon,
        String title,
        String value,
      })>[
        if (hasQualities)
          (
            action: PlayerSettingsAction.quality,
            icon: LucideIcons.sliders_horizontal,
            title: 'Kualitas Video',
            value: qualityLabel.isNotEmpty ? qualityLabel : 'Auto',
          ),
        (
          action: PlayerSettingsAction.speed,
          icon: LucideIcons.gauge,
          title: 'Kecepatan Putar',
          value: speedLabel,
        ),
        (
          action: PlayerSettingsAction.toggleGestureLock,
          icon: gestureLocked ? LucideIcons.lock : LucideIcons.lock_open,
          title: 'Kunci Geser Cahaya & Volume',
          value: gestureLocked ? 'Dikunci' : 'Aktif',
        ),
        (
          action: PlayerSettingsAction.pip,
          icon: LucideIcons.picture_in_picture_2,
          title: 'Mode Popup (PiP)',
          value: 'Jendela mini',
        ),
        (
          action: PlayerSettingsAction.systemPip,
          icon: LucideIcons.external_link,
          title: 'Pop-up Keluar App',
          value: 'PiP Android',
        ),
        (
          action: PlayerSettingsAction.fullscreen,
          icon: LucideIcons.maximize_2,
          title: 'Layar Penuh',
          value: 'Landscape',
        ),
      ];

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const OmnimeGlassSheetGrabber(),
            const SizedBox(height: 12),
            OmnimeGlassSheetHeader(
              title: 'Pengaturan Pemutar',
              subtitle: 'Kualitas, kecepatan & tampilan video',
              onClose: () => Navigator.of(sheetContext).pop(),
            ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.09),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List<Widget>.generate(rows.length, (i) {
                    final row = rows[i];
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(sheetContext).pop(row.action);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 13,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      row.icon,
                                      size: 16,
                                      color: OmnimeColors.accentBlue,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    row.title,
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  row.value,
                                  style: const TextStyle(
                                    color: OmnimeColors.textMuted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  LucideIcons.chevron_right,
                                  size: 15,
                                  color: OmnimeColors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (i < rows.length - 1)
                          Divider(
                            height: 1,
                            indent: 59,
                            endIndent: 15,
                            color: Colors.white.withValues(alpha: 0.07),
                          ),
                      ],
                    );
                  }),
                ),
              ),
            ],
          ),
        );
    },
  );
}
