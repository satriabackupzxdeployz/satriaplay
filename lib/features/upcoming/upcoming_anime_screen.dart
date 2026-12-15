import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_service.dart';
import '../../core/models/anime_models.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_icons.dart';
import '../../core/widgets/omnime_refresh_pill.dart';
import '../../core/widgets/omnime_shimmer.dart';
import '../../core/widgets/omnime_toast.dart';
import '../detail/anime_detail_screen.dart';
import '../detail/providers/anime_detail_provider.dart';
import '../profile/providers/profile_providers.dart';
import '../search/search_anime_screen.dart';
import 'providers/upcoming_providers.dart';

/// Upcoming anime showcase screen featuring spotlight hero card, 2x2 grid,
/// upcoming catalog list with reminder/save actions, and pull-to-refresh.
class UpcomingAnimeScreen extends ConsumerStatefulWidget {
  const UpcomingAnimeScreen({
    super.key,
    this.onOpenSchedule,
  });

  final VoidCallback? onOpenSchedule;

  @override
  ConsumerState<UpcomingAnimeScreen> createState() =>
      _UpcomingAnimeScreenState();
}

class _UpcomingAnimeScreenState extends ConsumerState<UpcomingAnimeScreen> {
  static const double _refreshTriggerOffset = 68.0;

  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;

  @override
  void dispose() {
    _pullOffset.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final metrics = notification.metrics;
    final pixels = metrics.pixels;

    if (!_manualRefreshing) {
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
    }

    if (notification is ScrollUpdateNotification &&
        metrics.maxScrollExtent > 0 &&
        pixels >= metrics.maxScrollExtent - 360) {
      ref.read(upcomingCatalogProvider.notifier).loadMore();
    }

    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    final shouldRefresh = _armedToRefresh && !_manualRefreshing;
    _armedToRefresh = false;
    if (shouldRefresh) {
      _refreshUpcoming();
    }
  }

  Future<void> _refreshUpcoming() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;

    try {
      await Future.wait<void>([
        ref.read(upcomingCatalogProvider.notifier).forceRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 650)),
      ]);
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _manualRefreshing = false);
      }
    }
  }

  void _openAnimeDetail(AnimeItem item) {
    if (item.id.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/anime/${Uri.encodeComponent(item.id)}', extra: item);
    } else {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AnimeDetailScreen(
            animeId: item.id,
            seedItem: item,
          ),
        ),
      );
    }
  }

  void _handleOpenSchedule() {
    HapticFeedback.lightImpact();
    if (widget.onOpenSchedule != null) {
      widget.onOpenSchedule!();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop('open_schedule');
    } else {
      Navigator.of(context).maybePop('open_schedule');
    }
  }

  Future<void> _toggleSaveAnime(
    AnimeItem item, {
    required bool isReminderCopy,
  }) async {
    HapticFeedback.selectionClick();
    final user = ref.read(authStateProvider).value ??
        ref.read(authServiceProvider).currentUser;
    if (user == null) {
      showOmnimeToast(
        context,
        message: 'Masuk dengan Google dulu',
        subtitle: isReminderCopy
            ? 'Supaya pengingat rilis tersimpan di akunmu.'
            : 'Supaya daftar tersimpan sinkron ke akunmu.',
        icon: isReminderCopy ? LucideIcons.bell : LucideIcons.bookmark,
        tone: OmnimeToastTone.warning,
      );
      return;
    }

    try {
      final saved = await ref
          .read(userProfileRepositoryProvider)
          .toggleSavedAnime(user.uid, item);
      if (!mounted) return;
      showOmnimeToast(
        context,
        message: saved
            ? (isReminderCopy
                ? 'Pengingat tayang aktif'
                : 'Disimpan ke Daftar Tersimpan')
            : (isReminderCopy
                ? 'Pengingat tayang dimatikan'
                : 'Dihapus dari Daftar Tersimpan'),
        subtitle: item.title,
        icon: saved
            ? (isReminderCopy
                ? LucideIcons.bell_ring
                : LucideIcons.bookmark_check)
            : (isReminderCopy ? LucideIcons.bell : LucideIcons.bookmark),
        tone: saved ? OmnimeToastTone.success : OmnimeToastTone.info,
      );
    } catch (_) {
      if (!mounted) return;
      showOmnimeToast(
        context,
        message: 'Gagal menyimpan anime',
        subtitle: 'Pastikan Cloud Firestore & rules sudah aktif di Firebase.',
        icon: LucideIcons.circle_alert,
        tone: OmnimeToastTone.error,
      );
    }
  }

  void _openQuickSearch() {
    HapticFeedback.lightImpact();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/search');
    } else {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const SearchAnimeScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final catalogAsync = ref.watch(upcomingCatalogProvider);
    final isLoadingMore = ref.watch(upcomingLoadingMoreProvider);

    final catalog = catalogAsync.valueOrNull;
    final items = catalog?.items ?? const <AnimeItem>[];
    final spotlight = items.isNotEmpty ? items.first : null;
    final gridItems = items.length > 1
        ? items.skip(1).take(4).toList(growable: false)
        : const <AnimeItem>[];
    final others = items.length > 5
        ? items.skip(5).toList(growable: false)
        : const <AnimeItem>[];

    return Scaffold(
      backgroundColor: OmnimeColors.obsidian,
      body: Listener(
        onPointerDown: (_) => _isPointerDown = true,
        onPointerUp: (_) => _handlePointerUpOrCancel(),
        onPointerCancel: (_) => _handlePointerUpOrCancel(),
        child: NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: Stack(
            children: [
              CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // Clearance below the pinned top navigation bar
                  SliverToBoxAdapter(
                    child: SizedBox(height: topInset + 64),
                  ),

                  // 1. Meta Info Bar
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 2, 20, 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Anime & movie yang akan tayang',
                            style: TextStyle(
                              color: OmnimeColors.textMuted,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            'Upcoming',
                            style: TextStyle(
                              color: OmnimeColors.accentBlue,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Loading / Error / Empty / Full Content
                  if (catalog == null && catalogAsync.isLoading)
                    const SliverToBoxAdapter(
                      child: OmnimeUpcomingBodySkeleton(),
                    )
                  else if (catalog == null && catalogAsync.hasError)
                    SliverToBoxAdapter(
                      child: _UpcomingStateCard(
                        icon: LucideIcons.wifi_off,
                        title: 'Gagal Memuat Segera Tayang',
                        subtitle:
                            'Periksa koneksi internetmu lalu muat ulang daftar anime mendatang.',
                        buttonLabel: 'Muat Ulang',
                        onPressed: _refreshUpcoming,
                      ),
                    )
                  else if (items.isEmpty)
                    SliverToBoxAdapter(
                      child: _UpcomingStateCard(
                        icon: LucideIcons.calendar_clock,
                        title: 'Belum Ada Daftar Segera Tayang',
                        subtitle:
                            'Tarik ke bawah untuk memeriksa daftar anime dan movie yang akan tayang.',
                        buttonLabel: 'Segarkan',
                        onPressed: _refreshUpcoming,
                      ),
                    )
                  else ...[
                    // Section 1: Card / Dinantikan #1
                    if (spotlight != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _UpcomingSpotlightCard(
                            anime: spotlight,
                            onRemind: (item) => _toggleSaveAnime(
                              item,
                              isReminderCopy: true,
                            ),
                            onDetail: () => _openAnimeDetail(spotlight),
                          ),
                        ),
                      ),

                    // Section 2: Paling Ditunggu (2x2 Grid)
                    if (gridItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Paling Ditunggu',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  Text(
                                    'Musim depan',
                                    style: TextStyle(
                                      color: OmnimeColors.textMuted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _UpcomingTwoByTwoGrid(
                                items: gridItems,
                                onTapAnime: _openAnimeDetail,
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Section 3: Judul Lainnya (Grouped Card)
                    if (others.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Judul Lainnya',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: _handleOpenSchedule,
                                    child: const Text(
                                      'Cek jadwal ›',
                                      style: TextStyle(
                                        color: OmnimeColors.accentBlue,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _GroupedUpcomingListCard(
                                items: others,
                                onTapAnime: _openAnimeDetail,
                                onToggleSave: (item) => _toggleSaveAnime(
                                  item,
                                  isReminderCopy: false,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    if (isLoadingMore)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(top: 18),
                          child: Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: OmnimeColors.accentBlue,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],

                  SliverToBoxAdapter(
                    child: SizedBox(height: bottomInset + 36),
                  ),
                ],
              ),

              // Top Header Scroll Fade
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topInset + 62,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.76, 1.0],
                        colors: [
                          OmnimeColors.obsidian.withValues(alpha: 0.98),
                          OmnimeColors.obsidian.withValues(alpha: 0.92),
                          OmnimeColors.obsidian.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Pinned top navigation bar
              Positioned(
                top: topInset + 6,
                left: 0,
                right: 0,
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              final router = GoRouter.maybeOf(context);
                              if (router != null && router.canPop()) {
                                router.pop();
                              } else {
                                Navigator.of(context).maybePop();
                              }
                            },
                            child: SizedBox(
                              width: 38,
                              height: 38,
                              child: LiquidGlassSurface(
                                borderRadius: BorderRadius.circular(9999),
                                showShadow: false,
                                blurSigma: 8,
                                tintAlpha: 0.28,
                                borderWidth: 1.1,
                                child: const Center(
                                  child: Icon(
                                    LucideIcons.chevron_left,
                                    size: 19,
                                    color: OmnimeColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Segera Tayang',
                            style: TextStyle(
                              color: OmnimeColors.textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              height: 28 / 22,
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: _openQuickSearch,
                        child: SizedBox(
                          width: 38,
                          height: 38,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            showShadow: false,
                            blurSigma: 8,
                            tintAlpha: 0.28,
                            borderWidth: 1.1,
                            child: const Center(
                              child: OmnimeSearchIcon(size: 16),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // iOS 26 Liquid Glass Pull-to-Refresh Pill
              OmnimeRefreshGlassPill(
                pullOffsetListenable: _pullOffset,
                triggerOffset: _refreshTriggerOffset,
                isRefreshing: _manualRefreshing,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Featured `#1` upcoming hero card with reminder and detail actions.
class _UpcomingSpotlightCard extends ConsumerWidget {
  const _UpcomingSpotlightCard({
    required this.anime,
    required this.onRemind,
    required this.onDetail,
  });

  final AnimeItem anime;
  final ValueChanged<AnimeItem> onRemind;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(
      animeDetailProvider(
        AnimeDetailArgs(animeId: anime.id, seedItem: anime),
      ),
    );
    final detail = detailAsync.valueOrNull;
    final isSaved = ref.watch(isAnimeSavedProvider(anime.id));

    final artworkUrl = detail?.bannerUrl ??
        anime.bannerUrl ??
        detail?.posterUrl ??
        anime.posterUrl;
    final favoritesCount =
        (detail?.favorites ?? 0) > 0 ? detail!.favorites : anime.favorites;
    final viewsCount = (detail?.views ?? 0) > 0 ? detail!.views : anime.views;
    final genres = (detail != null && detail.genres.isNotEmpty)
        ? detail.genres
        : anime.genres;
    final typeLabel = detail?.type ?? anime.type;
    final metaParts = <String>[
      typeLabel,
      if (genres.isNotEmpty) genres.take(2).join(', ') else 'Upcoming',
    ];

    final subParts = <String>[
      if (viewsCount > 0) '${formatCompactCount(viewsCount)} ditonton',
      if (favoritesCount > 0) '${formatCompactCount(favoritesCount)} favorit',
    ];
    final subLine = subParts.isNotEmpty ? subParts.join(' · ') : 'Segera tayang';

    return GestureDetector(
      onTap: onDetail,
      child: Container(
        height: 202,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF111524),
          borderRadius: BorderRadius.circular(22),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.10),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Right-aligned artwork spanning 64.5% width
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.645,
                heightFactor: 1.0,
                child: ColoredBox(
                  color: OmnimeColors.surfaceElevated,
                  child: OmnimeArtwork(
                    imageUrl: artworkUrl,
                    assetPath: detail?.assetBanner ??
                        anime.assetBanner ??
                        anime.assetPoster,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  ),
                ),
              ),
            ),

            // Horizontal scrim spanning 68.5% width
            Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.685,
                heightFactor: 1.0,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0.0, 0.25, 0.62, 1.0],
                        colors: [
                          const Color(0xFF111524),
                          const Color(0xFF111524).withValues(alpha: 0.95),
                          const Color(0xFF111524).withValues(alpha: 0.53),
                          const Color(0xFF111524).withValues(alpha: 0.10),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Bottom Scrim
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 88,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        OmnimeColors.obsidian.withValues(alpha: 0.0),
                        OmnimeColors.obsidian.withValues(alpha: 0.90),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Top Badges Row
            Positioned(
              top: 14,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: OmnimeColors.primaryBlue,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: const Text(
                          'PALING DITUNGGU',
                          style: TextStyle(
                            color: OmnimeColors.textPrimary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 13 / 10.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: OmnimeColors.obsidian.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(9999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Text(
                          favoritesCount > 0
                              ? '♥ ${formatCompactCount(favoritesCount)}'
                              : '★ ${detail?.displayRating ?? anime.displayRating}',
                          style: const TextStyle(
                            color: OmnimeColors.warningAmber,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 13 / 10.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.obsidian.withValues(alpha: 0.80),
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: const Text(
                        'Segera Tayang',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFFE4EAF6),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          height: 14 / 11,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Left Info Stack
            Positioned(
              left: 16,
              right: 108,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    detail?.title ?? anime.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 23 / 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    metaParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFB8C0D0),
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.accentBlue,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 32,
                        child: FilledButton(
                          onPressed: () =>
                              onRemind(detail?.toAnimeItem() ?? anime),
                          style: FilledButton.styleFrom(
                            backgroundColor: isSaved
                                ? OmnimeColors.surfaceElevated
                                : OmnimeColors.primaryBlue,
                            foregroundColor: OmnimeColors.textPrimary,
                            side: isSaved
                                ? BorderSide(
                                    color: Colors.white.withValues(alpha: 0.22),
                                    width: 1,
                                  )
                                : null,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 15),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            isSaved ? 'Diingatkan' : 'Ingatkan',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: onDetail,
                        child: SizedBox(
                          height: 32,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            showShadow: false,
                            blurSigma: 8,
                            tintAlpha: 0.34,
                            tintColor: const Color(0xCC22293D),
                            borderWidth: 1.15,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: const Center(
                              child: Text(
                                'Detail ›',
                                style: TextStyle(
                                  color: OmnimeColors.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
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

/// 2x2 grid inside `Paling Ditunggu`.
class _UpcomingTwoByTwoGrid extends StatelessWidget {
  const _UpcomingTwoByTwoGrid({
    required this.items,
    required this.onTapAnime,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onTapAnime;

  @override
  Widget build(BuildContext context) {
    final rowCount = (items.length / 2).ceil();
    return Column(
      children: List<Widget>.generate(rowCount, (row) {
        final leftIndex = row * 2;
        final rightIndex = leftIndex + 1;
        return Padding(
          padding: EdgeInsets.only(top: row == 0 ? 0 : 10),
          child: Row(
            children: [
              Expanded(
                child: _UpcomingGridCard(
                  anime: items[leftIndex],
                  onTap: () => onTapAnime(items[leftIndex]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: rightIndex < items.length
                    ? _UpcomingGridCard(
                        anime: items[rightIndex],
                        onTap: () => onTapAnime(items[rightIndex]),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// Grid card inside `Paling Ditunggu`.
class _UpcomingGridCard extends StatelessWidget {
  const _UpcomingGridCard({
    required this.anime,
    required this.onTap,
  });

  final AnimeItem anime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final genresLine = anime.genres.isNotEmpty
        ? anime.genres.take(2).join(', ')
        : 'Upcoming';
    final viewsLine = anime.views > 0
        ? '${formatCompactCount(anime.views)} ditonton'
        : 'Segera tayang';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 198,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(18),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top 116px Art Box with seamless #131620 bottom scrim
            SizedBox(
              height: 116,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: OmnimeColors.surfaceElevated,
                    child: OmnimeArtwork(
                      imageUrl: anime.bannerUrl ?? anime.posterUrl,
                      assetPath: anime.assetBanner ?? anime.assetPoster,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                    ),
                  ),
                  // Bottom scrim melting into #131620 body
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 58,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.65, 1.0],
                            colors: [
                              OmnimeColors.surfaceCard.withValues(alpha: 0.0),
                              OmnimeColors.surfaceCard.withValues(alpha: 0.72),
                              OmnimeColors.surfaceCard,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Top-Left Type Tag (radius 6)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.obsidian.withValues(alpha: 0.83),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        anime.type.toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xFFE4EAF6),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          height: 12 / 9.5,
                        ),
                      ),
                    ),
                  ),
                  // Top-Right Favorites Pill
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: OmnimeColors.obsidian.withValues(alpha: 0.83),
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        anime.favorites > 0
                            ? '♥ ${formatCompactCount(anime.favorites)}'
                            : '★ ${anime.displayRating}',
                        style: const TextStyle(
                          color: OmnimeColors.warningAmber,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          height: 13 / 10,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Body (82px)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      anime.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      genresLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      viewsLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OmnimeColors.accentBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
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

/// Grouped upcoming card inside `Judul Lainnya`.
class _GroupedUpcomingListCard extends ConsumerWidget {
  const _GroupedUpcomingListCard({
    required this.items,
    required this.onTapAnime,
    required this.onToggleSave,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onTapAnime;
  final ValueChanged<AnimeItem> onToggleSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(
        color: OmnimeColors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List<Widget>.generate(items.length, (index) {
          final anime = items[index];
          final isSaved = ref.watch(isAnimeSavedProvider(anime.id));
          final metaParts = <String>[
            anime.type,
            if (anime.genres.isNotEmpty)
              anime.genres.take(2).join(', ')
            else
              'Upcoming',
          ];

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => onTapAnime(anime),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 60,
                        decoration: BoxDecoration(
                          color: OmnimeColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: OmnimeArtwork(
                          imageUrl: anime.posterUrl ?? anime.bannerUrl,
                          assetPath: anime.assetPoster,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              anime.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OmnimeColors.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              metaParts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OmnimeColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(
                                  anime.favorites > 0
                                      ? '♥ ${formatCompactCount(anime.favorites)}'
                                      : '★ ${anime.displayRating}',
                                  style: const TextStyle(
                                    color: OmnimeColors.warningAmber,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (anime.views > 0) ...[
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '· ${formatCompactCount(anime.views)} ditonton',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OmnimeColors.accentBlue,
                                        fontSize: 11,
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
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => onToggleSave(anime),
                        child: Container(
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          decoration: BoxDecoration(
                            color: isSaved
                                ? OmnimeColors.surfaceElevated
                                : const Color(0xFF22293D),
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(
                              color: Colors.white.withValues(
                                alpha: isSaved ? 0.22 : 0.08,
                              ),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              isSaved ? 'Tersimpan' : 'Simpan',
                              style: const TextStyle(
                                color: OmnimeColors.textPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (index < items.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 70, right: 14),
                  child: Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _UpcomingStateCard extends StatelessWidget {
  const _UpcomingStateCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onPressed;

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
              child: Icon(icon, size: 22, color: OmnimeColors.accentBlue),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OmnimeColors.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: OmnimeColors.textMuted,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onPressed,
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
                buttonLabel,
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
