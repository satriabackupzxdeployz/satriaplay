import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_service.dart';
import '../../core/models/anime_detail_models.dart';
import '../../core/models/anime_models.dart';
import '../../core/models/user_profile_models.dart';
import '../../core/network/network_status_provider.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_icons.dart';
import '../../core/widgets/omnime_refresh_pill.dart';
import '../../core/widgets/omnime_shimmer.dart';
import '../../core/widgets/omnime_toast.dart';
import '../catalog/catalog_filter_screen.dart';
import '../downloads/widgets/download_episode_sheet.dart';
import '../home/providers/home_providers.dart';
import '../player/models/stream_models.dart';
import '../player/stream_player_screen.dart';
import '../profile/providers/profile_providers.dart';
import 'providers/anime_detail_provider.dart';

part 'widgets/detail_cards.dart';

/// Anime detail screen backed by live detail data, bookmarks, and episode ranges.
class AnimeDetailScreen extends ConsumerStatefulWidget {
  const AnimeDetailScreen({
    super.key,
    required this.animeId,
    this.seedItem,
  });

  final String animeId;
  final AnimeItem? seedItem;

  @override
  ConsumerState<AnimeDetailScreen> createState() => _AnimeDetailScreenState();
}

class _AnimeDetailScreenState extends ConsumerState<AnimeDetailScreen> {
  static const double _refreshTriggerOffset = 68.0;

  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);
  bool _sortNewestFirst = true;
  bool _synopsisExpanded = false;
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;

  AnimeDetailArgs get _args => AnimeDetailArgs(
        animeId: widget.animeId,
        seedItem: widget.seedItem,
      );

  @override
  void dispose() {
    _pullOffset.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_manualRefreshing || notification.depth != 0) return false;
    final pixels = notification.metrics.pixels;

    if (notification is ScrollUpdateNotification) {
      final overscroll = pixels < 0 ? (-pixels).clamp(0.0, 140.0) : 0.0;
      if (overscroll != _pullOffset.value) {
        _pullOffset.value = overscroll;
      }
      if (_isPointerDown) {
        if (overscroll >= _refreshTriggerOffset && !_armedToRefresh) {
          _armedToRefresh = true;
          HapticFeedback.mediumImpact();
        } else if (overscroll < _refreshTriggerOffset * 0.72) {
          _armedToRefresh = false;
        }
      }
    } else if (notification is ScrollEndNotification) {
      if (!_isPointerDown && !_manualRefreshing) {
        _pullOffset.value = 0.0;
      }
    }
    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    final shouldRefresh = _armedToRefresh && !_manualRefreshing;
    _armedToRefresh = false;
    if (shouldRefresh) {
      _refreshDetail();
    }
  }

  Future<void> _refreshDetail() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;
    try {
      await Future.wait<void>([
        ref
            .read(animeDetailProvider(_args).notifier)
            .forceRefresh()
            .timeout(const Duration(seconds: 15)),
        Future<void>.delayed(const Duration(milliseconds: 650)),
      ]);
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _manualRefreshing = false);
      }
    }
  }

  void _showToast(
    String message, {
    String? subtitle,
    OmnimeToastTone tone = OmnimeToastTone.info,
    IconData? icon,
  }) {
    showOmnimeToast(
      context,
      message: message,
      subtitle: subtitle,
      tone: tone,
      icon: icon,
    );
  }

  Future<void> _handleToggleSave(AnimeDetail detail) async {
    HapticFeedback.selectionClick();
    final user = ref.read(authStateProvider).value ??
        ref.read(authServiceProvider).currentUser;
    if (user == null) {
      _showToast(
        'Masuk dengan Google dulu',
        subtitle: 'Supaya daftar tersimpan sinkron ke akunmu.',
        tone: OmnimeToastTone.warning,
        icon: LucideIcons.bookmark,
      );
      return;
    }

    try {
      final saved = await ref
          .read(userProfileRepositoryProvider)
          .toggleSavedAnime(user.uid, detail.toAnimeItem());
      if (mounted) {
        _showToast(
          saved
              ? 'Disimpan ke Daftar Tersimpan'
              : 'Dihapus dari Daftar Tersimpan',
          subtitle: detail.title,
          tone: saved ? OmnimeToastTone.success : OmnimeToastTone.info,
          icon: saved ? LucideIcons.bookmark_check : LucideIcons.bookmark,
        );
      }
    } catch (_) {
      if (mounted) {
        _showToast(
          'Gagal menyimpan anime',
          subtitle: 'Pastikan Cloud Firestore & rules sudah aktif di Firebase.',
          tone: OmnimeToastTone.error,
          icon: LucideIcons.circle_alert,
        );
      }
    }
  }

  void _openPlayer({
    required AnimeDetail detail,
    required int episodeNumber,
    String? episodeId,
    int initialPositionSeconds = 0,
  }) {
    HapticFeedback.lightImpact();
    final args = StreamPlayerArgs(
      animeId: detail.id,
      animeTitle: detail.title,
      episodeNumber: episodeNumber > 0 ? episodeNumber : 1,
      episodeId: episodeId,
      seedItem: widget.seedItem ?? detail.toAnimeItem(),
      detail: detail,
      initialPositionSeconds: initialPositionSeconds,
    );
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(
        '/watch/${Uri.encodeComponent(detail.id)}?ep=${args.episodeNumber}',
        extra: args,
      );
    } else {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => StreamPlayerScreen(args: args),
        ),
      );
    }
  }

  void _openAllEpisodesSheet(
    AnimeDetail detail,
    List<AnimeEpisode> allEpisodes,
    int highlightedEpisode,
  ) {
    HapticFeedback.lightImpact();
    showOmnimeGlassSheet<void>(
      context: context,
      maxWidth: 480,
      builder: (sheetContext) {
        return _AllEpisodesSheet(
          animeTitle: detail.title,
          episodes: allEpisodes,
          highlightedEpisode: highlightedEpisode,
          onSelectEpisode: (ep) {
            Navigator.of(sheetContext).pop();
            _openPlayer(
              detail: detail,
              episodeNumber: ep.episodeNumber,
              episodeId: ep.episodeId,
            );
          },
        );
      },
    );
  }

  void _openDownloadSheet(AnimeDetail detail) {
    HapticFeedback.lightImpact();
    final episodesList = detail.episodes.isNotEmpty
        ? (List<AnimeEpisode>.from(detail.episodes)
          ..sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber)))
        : <AnimeEpisode>[
            AnimeEpisode(
              episodeNumber: detail.latestEpisodeNumber,
              episodeId: '${detail.id}-ep-${detail.latestEpisodeNumber}',
              title: 'Episode ${detail.latestEpisodeNumber}',
            ),
          ];
    showDownloadEpisodeSheet(
      context: context,
      ref: ref,
      detail: detail,
      episodes: episodesList,
      initialEpisode: episodesList.first,
      allowEpisodeSwitch: true,
    );
  }

  List<_RelatedCardData> _buildRelatedCards(AnimeDetail detail) {
    final cards = <_RelatedCardData>[];
    final seenTitles = <String>{detail.title.toLowerCase().trim()};

    for (final rel in detail.relations) {
      final key = rel.title.toLowerCase().trim();
      if (key.isEmpty || !seenTitles.add(key)) continue;
      cards.add(
        _RelatedCardData(
          id: rel.id,
          title: rel.title,
          posterUrl: rel.posterUrl,
          rating: rel.displayRating,
          relationBadge: rel.relationType,
        ),
      );
    }

    if (cards.length < 6) {
      final homeFeed = ref.watch(homeFeedProvider).valueOrNull;
      if (homeFeed != null) {
        final targetGenres = detail.genres.map((g) => g.toLowerCase()).toSet();
        final pool = <AnimeItem>[
          ...homeFeed.trendingWeekly,
          ...homeFeed.latestEpisodes,
          ...homeFeed.movies,
          ...homeFeed.donghua,
        ];
        pool.sort((a, b) {
          final overlapB = b.genres
              .where((g) => targetGenres.contains(g.toLowerCase()))
              .length;
          final overlapA = a.genres
              .where((g) => targetGenres.contains(g.toLowerCase()))
              .length;
          return overlapB.compareTo(overlapA);
        });
        for (final item in pool) {
          if (cards.length >= 6) break;
          if (item.id == detail.id) continue;
          final key = item.title.toLowerCase().trim();
          if (!seenTitles.add(key)) continue;
          cards.add(
            _RelatedCardData(
              id: item.id,
              title: item.title,
              posterUrl: item.posterUrl,
              assetPoster: item.assetPoster,
              rating: item.displayRating,
              seedItem: item,
            ),
          );
        }
      }
    }

    return cards;
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(animeDetailProvider(_args));
    final isOffline = ref.watch(isOfflineProvider);
    final isSaved = ref.watch(isAnimeSavedProvider(widget.animeId));
    final continueList =
        ref.watch(continueWatchingProvider).value ??
        const <WatchProgressEntry>[];
    final activeProgress = continueList
        .where((e) => e.animeId == widget.animeId)
        .cast<WatchProgressEntry?>()
        .firstOrNull;

    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom + 32;

    // Show seed hero immediately while full detail fetches.
    final AnimeDetail? displayDetail = detailAsync.valueOrNull ??
        (widget.seedItem != null
            ? AnimeDetail.fromSeedItem(widget.seedItem!)
            : null);

    Widget body;
    if (displayDetail == null && (_manualRefreshing || detailAsync.isLoading)) {
      body = OmnimeDetailSkeleton(
        key: ValueKey<String>(
          _manualRefreshing
              ? 'detail_skeleton_refresh'
              : 'detail_skeleton_initial',
        ),
      );
    } else if (displayDetail == null && detailAsync.hasError) {
      body = _DetailErrorView(
        key: const ValueKey<String>('detail_error'),
        isOffline: isOffline,
        onRetry: _refreshDetail,
        onBack: () => context.pop(),
      );
    } else {
      final detail = displayDetail!;
      final statusLower = detail.status.trim().toLowerCase();
      final isUpcoming = detail.episodes.isEmpty &&
          (statusLower.contains('upcoming') ||
              statusLower.contains('segera') ||
              statusLower.contains('not yet') ||
              statusLower.contains('belum tayang') ||
              statusLower.contains('announced'));
      final isEpisodeFetchError =
          !isUpcoming &&
          !detail.isFullDetailLoaded &&
          detailAsync.hasError &&
          !detailAsync.isLoading &&
          !_manualRefreshing;
      final sortedEpisodes = List<AnimeEpisode>.from(detail.episodes);
      sortedEpisodes.sort(
        (a, b) => _sortNewestFirst
            ? b.episodeNumber.compareTo(a.episodeNumber)
            : a.episodeNumber.compareTo(b.episodeNumber),
      );
      final firstEpNum = detail.firstEpisodeNumber;
      final latestEpNum = detail.latestEpisodeNumber;
      final highlightedEp = activeProgress?.episodeNumber ?? firstEpNum;
      final inlineEpisodes = sortedEpisodes.take(6).toList(growable: false);
      final relatedCards = _buildRelatedCards(detail);
      final primaryCtaText = activeProgress != null
          ? 'Lanjut Episode ${activeProgress.episodeNumber}'
          : (detail.type.toLowerCase() == 'movie'
              ? 'Tonton Movie'
              : 'Tonton Episode $firstEpNum');

      body = Stack(
        key: const ValueKey<String>('detail_content_loaded'),
        children: [
          Listener(
            onPointerDown: (_) => _isPointerDown = true,
            onPointerUp: (_) => _handlePointerUpOrCancel(),
            onPointerCancel: (_) => _handlePointerUpOrCancel(),
            child: NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverAppBar(
                    automaticallyImplyLeading: false,
                    backgroundColor: OmnimeColors.obsidian,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    toolbarHeight: 0,
                    collapsedHeight: 0,
                    expandedHeight: 338,
                    stretch: true,
                    flexibleSpace: FlexibleSpaceBar(
                      collapseMode: CollapseMode.pin,
                      stretchModes: const <StretchMode>[
                        StretchMode.zoomBackground,
                      ],
                      background: _CinemaDetailHero(detail: detail),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: isUpcoming
                          ? Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: FilledButton.icon(
                                      onPressed: () =>
                                          _handleToggleSave(detail),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: isSaved
                                            ? OmnimeColors.surfaceElevated
                                            : OmnimeColors.primaryBlue,
                                        foregroundColor: Colors.white,
                                        shape: const StadiumBorder(),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                      ),
                                      icon: Icon(
                                        isSaved
                                            ? LucideIcons.bookmark_check
                                            : LucideIcons.bell_plus,
                                        size: 16,
                                      ),
                                      label: Text(
                                        isSaved
                                            ? 'Sudah Disimpan'
                                            : 'Simpan & Pantau Rilis',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  height: 48,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OmnimeColors.surfaceCard,
                                    borderRadius: BorderRadius.circular(9999),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.10,
                                      ),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        LucideIcons.clock_3,
                                        size: 15,
                                        color: OmnimeColors.successEmerald,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Segera Tayang',
                                        style: TextStyle(
                                          color: OmnimeColors.textPrimary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: FilledButton.icon(
                                      onPressed: () {
                                        final targetEpNum =
                                            activeProgress?.episodeNumber ??
                                            firstEpNum;
                                        final matchingEp = detail.episodes
                                            .where(
                                              (e) =>
                                                  e.episodeNumber ==
                                                  targetEpNum,
                                            )
                                            .cast<AnimeEpisode?>()
                                            .firstOrNull;
                                        _openPlayer(
                                          detail: detail,
                                          episodeNumber: targetEpNum,
                                          episodeId: matchingEp?.episodeId,
                                          initialPositionSeconds:
                                              activeProgress?.positionSeconds ??
                                              0,
                                        );
                                      },
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            OmnimeColors.primaryBlue,
                                        foregroundColor: Colors.white,
                                        shape: const StadiumBorder(),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                      ),
                                      icon: const OmnimePlayIcon(size: 13),
                                      label: Text(
                                        primaryCtaText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                GestureDetector(
                                  onTap: () => _handleToggleSave(detail),
                                  child: SizedBox(
                                    height: 48,
                                    child: LiquidGlassSurface(
                                      borderRadius: BorderRadius.circular(9999),
                                      showShadow: false,
                                      blurSigma: 5.5,
                                      refraction: 0.85,
                                      dispersion: 0.55,
                                      tintAlpha: isSaved ? 0.36 : 0.26,
                                      tintColor: isSaved
                                          ? const Color(0x660057FF)
                                          : const Color(0x42121521),
                                      borderWidth: 1.25,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isSaved
                                                ? LucideIcons.bookmark_check
                                                : LucideIcons.bookmark,
                                            size: 16,
                                            color: isSaved
                                                ? OmnimeColors.accentBlue
                                                : OmnimeColors.textPrimary,
                                          ),
                                          const SizedBox(width: 7),
                                          Text(
                                            isSaved ? 'Tersimpan' : 'Simpan',
                                            style: const TextStyle(
                                              color: OmnimeColors.textPrimary,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                GestureDetector(
                                  onTap: () => _openDownloadSheet(detail),
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: LiquidGlassSurface(
                                      borderRadius: BorderRadius.circular(9999),
                                      showShadow: false,
                                      blurSigma: 5.5,
                                      refraction: 0.85,
                                      dispersion: 0.55,
                                      tintAlpha: 0.26,
                                      borderWidth: 1.25,
                                      child: const Center(
                                        child: Icon(
                                          LucideIcons.download,
                                          size: 18,
                                          color: OmnimeColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  if (detail.genres.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: detail.genres.take(6).map((genre) {
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                final router = GoRouter.maybeOf(context);
                                if (router != null) {
                                  router.push(
                                    '/catalog?genre=${Uri.encodeQueryComponent(genre)}',
                                  );
                                } else {
                                  Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (_) => CatalogFilterScreen(
                                        initialGenre: genre,
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: OmnimeColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(9999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.09),
                                  ),
                                ),
                                child: Text(
                                  genre,
                                  style: const TextStyle(
                                    color: Color(0xFFC8D1E3),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    height: 1.15,
                                  ),
                                ),
                              ),
                            );
                          }).toList(growable: false),
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sinopsis',
                            style: TextStyle(
                              color: OmnimeColors.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.25,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            detail.cleanSynopsis,
                            maxLines: _synopsisExpanded ? null : 5,
                            overflow: _synopsisExpanded
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFB8C0D0),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                              height: 1.54,
                            ),
                          ),
                          if (detail.cleanSynopsis.length > 220) ...[
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: () => setState(
                                () => _synopsisExpanded = !_synopsisExpanded,
                              ),
                              child: Text(
                                _synopsisExpanded
                                    ? 'Tampilkan ringkas'
                                    : 'Baca selengkapnya',
                                style: const TextStyle(
                                  color: OmnimeColors.accentBlue,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (isUpcoming)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Informasi Rilis',
                              style: TextStyle(
                                color: OmnimeColors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              (detail.season?.trim().isNotEmpty == true)
                                  ? 'Dijadwalkan ${detail.season!.trim()}'
                                  : 'Belum tayang · Menunggu jadwal episode perdana',
                              style: const TextStyle(
                                color: OmnimeColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: OmnimeColors.surfaceCard,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 16,
                                    runSpacing: 10,
                                    children: [
                                      const _UpcomingMetaItem(
                                        label: 'Status',
                                        value: 'Segera Tayang',
                                        valueColor: OmnimeColors.successEmerald,
                                      ),
                                      _UpcomingMetaItem(
                                        label: 'Format',
                                        value: detail.type,
                                      ),
                                      if (detail.season?.trim().isNotEmpty ==
                                          true)
                                        _UpcomingMetaItem(
                                          label: 'Musim',
                                          value: detail.season!.trim(),
                                        ),
                                      if (detail.studio?.trim().isNotEmpty ==
                                          true)
                                        _UpcomingMetaItem(
                                          label: 'Studio',
                                          value: detail.studio!.trim(),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Divider(
                                    height: 1,
                                    color: Colors.white.withValues(alpha: 0.07),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Episode pertama belum tersedia karena judul ini belum tayang. Simpan ke daftar untuk memantau saat episode mulai dirilis.',
                                    style: TextStyle(
                                      color: Color(0xFFB8C0D0),
                                      fontSize: 12.5,
                                      height: 1.48,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Daftar Episode',
                                        style: TextStyle(
                                          color: OmnimeColors.textPrimary,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        detail.isFullDetailLoaded
                                            ? '${detail.episodes.length} Episode · Sub Indo'
                                            : isEpisodeFetchError
                                                ? (isOffline
                                                    ? 'Tidak ada koneksi internet'
                                                    : 'Gagal memuat daftar episode')
                                                : 'Memuat daftar episode · Sub Indo',
                                        style: TextStyle(
                                          color: isEpisodeFetchError
                                              ? OmnimeColors.dangerText
                                              : OmnimeColors.textMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (detail.episodes.length > 1)
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(
                                        () =>
                                            _sortNewestFirst = !_sortNewestFirst,
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: OmnimeColors.surfaceCard,
                                        borderRadius: BorderRadius.circular(9999),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.10,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        _sortNewestFirst
                                            ? 'Terbaru ↕'
                                            : 'Terlama ↕',
                                        style: const TextStyle(
                                          color: OmnimeColors.textPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (isEpisodeFetchError)
                              _InlineEpisodeErrorCard(
                                isOffline: isOffline,
                                onRetry: () {
                                  HapticFeedback.lightImpact();
                                  ref
                                      .read(animeDetailProvider(_args).notifier)
                                      .forceRefresh();
                                },
                              )
                            else if (!detail.isFullDetailLoaded)
                              const OmnimeShimmerScope(
                                child: Column(
                                  children: [
                                    OmnimeScheduleRowSkeleton(
                                      height: 86,
                                      thumbWidth: 112,
                                    ),
                                    SizedBox(height: 10),
                                    OmnimeScheduleRowSkeleton(
                                      height: 86,
                                      thumbWidth: 112,
                                    ),
                                    SizedBox(height: 10),
                                    OmnimeScheduleRowSkeleton(
                                      height: 86,
                                      thumbWidth: 112,
                                    ),
                                  ],
                                ),
                              )
                            else if (inlineEpisodes.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: OmnimeColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.07),
                                  ),
                                ),
                                child: const Text(
                                  'Belum ada episode yang dirilis untuk judul ini.',
                                  style: TextStyle(
                                    color: OmnimeColors.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            else ...[
                              ...List<Widget>.generate(inlineEpisodes.length, (i) {
                                final ep = inlineEpisodes[i];
                                final isHighlighted =
                                    ep.episodeNumber == highlightedEp;
                                final isLatest =
                                    ep.episodeNumber == latestEpNum;
                                final double? progress =
                                    (activeProgress != null &&
                                            activeProgress.episodeNumber ==
                                                ep.episodeNumber)
                                        ? activeProgress.progressFactor
                                        : null;
                                return Padding(
                                  padding: EdgeInsets.only(
                                    bottom:
                                        i < inlineEpisodes.length - 1 ? 10 : 0,
                                  ),
                                  child: _EpisodeRowCard(
                                    animeTitle: detail.title,
                                    episode: ep,
                                    thumbnailUrl: ep.thumbnailUrl ??
                                        detail.bannerUrl ??
                                        detail.posterUrl,
                                    assetThumb:
                                        detail.assetBanner ?? detail.assetPoster,
                                    durationBadge: ep.durationLabel ??
                                        detail.episodeDurationBadge,
                                    subtitleText: ep.displaySubtitle(
                                      fallbackUploadedAgo:
                                          isLatest ? detail.uploadedAgo : null,
                                    ),
                                    isHighlighted: isHighlighted,
                                    isLatest: isLatest,
                                    progressFactor: progress,
                                    onTap: () => _openPlayer(
                                      detail: detail,
                                      episodeNumber: ep.episodeNumber,
                                      episodeId: ep.episodeId,
                                      initialPositionSeconds:
                                          (activeProgress != null &&
                                                  activeProgress.episodeNumber ==
                                                      ep.episodeNumber)
                                              ? activeProgress.positionSeconds
                                              : 0,
                                    ),
                                  ),
                                );
                              }),
                              if (detail.episodes.length > 6) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  height: 44,
                                  child: OutlinedButton(
                                    onPressed: () => _openAllEpisodesSheet(
                                      detail,
                                      detail.episodes,
                                      highlightedEp,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: OmnimeColors.surfaceCard,
                                      foregroundColor: OmnimeColors.accentBlue,
                                      side: BorderSide(
                                        color: Colors.white.withValues(
                                          alpha: 0.09,
                                        ),
                                      ),
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Text(
                                      'Lihat Semua Episode (${detail.episodes.length})',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                  if (relatedCards.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 26),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Serupa dengan Ini',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    detail.genres.isNotEmpty
                                        ? 'Rekomendasi ${detail.genres.take(2).join(' & ')}'
                                        : 'Rekomendasi pilihan di SatriaPlay',
                                    style: const TextStyle(
                                      color: OmnimeColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 174,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                itemCount: relatedCards.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (context, index) {
                                  final card = relatedCards[index];
                                  return _RelatedAnimeCard(
                                    card: card,
                                    onTap: () {
                                      if (card.id != null &&
                                          card.id!.isNotEmpty) {
                                        context.push(
                                          '/anime/${Uri.encodeComponent(card.id!)}',
                                          extra: card.seedItem,
                                        );
                                      } else {
                                        _showToast(card.title);
                                      }
                                    },
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topPadding + 24,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      OmnimeColors.obsidian.withValues(alpha: 0.78),
                      OmnimeColors.obsidian.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: topPadding + 10,
            left: 20,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                context.pop();
              },
              child: SizedBox(
                width: 44,
                height: 44,
                child: LiquidGlassSurface(
                  borderRadius: BorderRadius.circular(9999),
                  blurSigma: 5.5,
                  refraction: 0.85,
                  dispersion: 0.55,
                  tintAlpha: 0.26,
                  borderWidth: 1.25,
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

    return Scaffold(
      backgroundColor: OmnimeColors.obsidian,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: body,
          ),
          OmnimeRefreshGlassPill(
            pullOffsetListenable: _pullOffset,
            triggerOffset: _refreshTriggerOffset,
            isRefreshing: _manualRefreshing,
          ),
        ],
      ),
    );
  }
}
