part of '../stream_player_screen.dart';

extension _StreamPlayerPortraitBody on _StreamPlayerScreenState {
  Widget _buildPortraitScrollBody({
    required AnimeDetail detail,
    required AsyncValue<EpisodeStreamData> streamAsync,
    required bool isSaved,
    required List<AnimeEpisode> sortedEpisodes,
    required List<StreamQualityOption> qualities,
    required String activeQualityForDock,
    required double bottomInset,
  }) {
    final detailAsync = ref.watch(animeDetailProvider(_detailArgs));
    final isDetailError = detailAsync.hasError && !detail.isFullDetailLoaded;
    final isOffline = ref.watch(isOfflineProvider);
    final animeOfflineDownloads = ref
        .watch(downloadsProvider)
        .where(
          (d) =>
              d.animeId == detail.id && d.status == DownloadStatus.completed,
        )
        .toList(growable: false);
    final currentOfflineDownload = animeOfflineDownloads
        .where((d) => d.episodeNumber == _currentEpisodeNumber)
        .firstOrNull;
    final hideOnlineEpisodes = _playingOfflineFile && isOffline;
    final effectiveEpisodes = hideOnlineEpisodes
        ? animeOfflineDownloads
            .map(
              (d) => AnimeEpisode(
                episodeNumber: d.episodeNumber,
                episodeId: d.episodeId ?? '${d.animeId}-ep-${d.episodeNumber}',
                title: 'Episode ${d.episodeNumber}',
                durationLabel: '${d.qualityLabel} · ${formatDownloadSizeMb(d.totalMb)}',
              ),
            )
            .toList(growable: false)
        : sortedEpisodes;

    return Listener(
      onPointerDown: (_) => _isPointerDown = true,
      onPointerUp: (_) => _handlePointerUpOrCancel(),
      onPointerCancel: (_) => _handlePointerUpOrCancel(),
      child: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: Stack(
          children: [
            CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Episode $_currentEpisodeNumber · ${detail.title}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.3,
                                      height: 1.25,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '${detail.typeSeasonLine} · Sub Indo',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: OmnimeColors.textMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 13,
                                        color: OmnimeColors.warningAmber,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        detail.displayRating,
                                        style: const TextStyle(
                                          color: OmnimeColors.warningAmber,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: () => _handleToggleSave(detail),
                                  child: SizedBox(
                                    width: 38,
                                    height: 38,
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
                                      child: Center(
                                        child: Icon(
                                          isSaved
                                              ? LucideIcons.bookmark_check
                                              : LucideIcons.bookmark,
                                          size: 16,
                                          color: isSaved
                                              ? OmnimeColors.accentBlue
                                              : OmnimeColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _buildStreamDownloadButton(detail),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    final router = GoRouter.maybeOf(context);
                                    if (router != null) {
                                      router.push(
                                        '/anime/${Uri.encodeComponent(detail.id)}',
                                        extra: detail.toAnimeItem(),
                                      );
                                    } else {
                                      Navigator.of(context).push<void>(
                                        MaterialPageRoute<void>(
                                          builder: (_) => AnimeDetailScreen(
                                            animeId: detail.id,
                                            seedItem: detail.toAnimeItem(),
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  child: SizedBox(
                                    height: 38,
                                    child: LiquidGlassSurface(
                                      borderRadius: BorderRadius.circular(9999),
                                      showShadow: false,
                                      blurSigma: 5.5,
                                      refraction: 0.85,
                                      dispersion: 0.55,
                                      tintAlpha: 0.28,
                                      borderWidth: 1.25,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 13,
                                      ),
                                      child: const Center(
                                        child: Text(
                                          'Detail ›',
                                          style: TextStyle(
                                            color: OmnimeColors.accentBlue,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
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
                        const SizedBox(height: 14),
                        if (_playingOfflineFile &&
                            (isOffline || qualities.isEmpty))
                          SizedBox(
                            height: 44,
                            width: double.infinity,
                            child: LiquidGlassSurface(
                              borderRadius: BorderRadius.circular(9999),
                              showShadow: false,
                              blurSigma: 5.5,
                              refraction: 0.85,
                              dispersion: 0.55,
                              tintAlpha: 0.28,
                              tintColor: const Color(0x440D1E18),
                              borderWidth: 1.25,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    LucideIcons.hard_drive,
                                    size: 14,
                                    color: OmnimeColors.successEmerald,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      currentOfflineDownload != null
                                          ? 'Mode Offline · ${currentOfflineDownload.qualityLabel} · ${formatDownloadSizeMb(currentOfflineDownload.totalMb)}'
                                          : 'Mode Offline · Memutar dari penyimpanan HP',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: OmnimeColors.textPrimary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (streamAsync.isLoading && qualities.isEmpty)
                          SizedBox(
                            height: 44,
                            width: double.infinity,
                            child: LiquidGlassSurface(
                              borderRadius: BorderRadius.circular(9999),
                              showShadow: false,
                              blurSigma: 5.5,
                              refraction: 0.85,
                              dispersion: 0.55,
                              tintAlpha: 0.26,
                              borderWidth: 1.25,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: OmnimeColors.accentBlue,
                                    ),
                                  ),
                                  SizedBox(width: 9),
                                  Text(
                                    'Memuat resolusi tersedia dari server...',
                                    style: TextStyle(
                                      color: OmnimeColors.textMuted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (qualities.isNotEmpty)
                          LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            showShadow: false,
                            blurSigma: 6.0,
                            refraction: 0.85,
                            dispersion: 0.55,
                            tintAlpha: 0.26,
                            borderWidth: 1.25,
                            padding: const EdgeInsets.all(4),
                            child: Row(
                              children: qualities.map((q) {
                                final active = q.label == activeQualityForDock;
                                return Expanded(
                                  child: GestureDetector(
                                    onTap: () => _switchQuality(q),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: active
                                            ? OmnimeColors.primaryBlue
                                            : Colors.transparent,
                                        borderRadius:
                                            BorderRadius.circular(9999),
                                        border: active
                                            ? Border.all(
                                                color: Colors.white.withValues(
                                                  alpha: 0.24,
                                                ),
                                                width: 1,
                                              )
                                            : null,
                                      ),
                                      child: Center(
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (currentOfflineDownload != null &&
                                                (EpisodeStreamData.normalizeQualityLabel(
                                                          currentOfflineDownload
                                                              .qualityLabel,
                                                        ) ??
                                                        currentOfflineDownload
                                                            .qualityLabel)
                                                    .toLowerCase() ==
                                                    q.label.toLowerCase()) ...[
                                              Container(
                                                width: 6,
                                                height: 6,
                                                decoration: const BoxDecoration(
                                                  color: OmnimeColors
                                                      .successEmerald,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                            ],
                                            Text(
                                              q.label,
                                              style: TextStyle(
                                                color: active
                                                    ? Colors.white
                                                    : OmnimeColors
                                                        .textSecondary,
                                                fontSize: 12.5,
                                                fontWeight: active
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(growable: false),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      hideOnlineEpisodes
                                          ? 'Episode Tersimpan Offline'
                                          : 'Daftar Episode',
                                      style: const TextStyle(
                                        color: OmnimeColors.textPrimary,
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.25,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      hideOnlineEpisodes
                                          ? '${effectiveEpisodes.length} episode offline · Hubungkan internet untuk episode lain'
                                          : detail.isFullDetailLoaded
                                              ? '${effectiveEpisodes.length} episode · Sub Indo'
                                              : isDetailError
                                                  ? 'Gagal memuat daftar episode'
                                                  : 'Memuat daftar episode · Sub Indo',
                                      style: TextStyle(
                                        color: isDetailError && !hideOnlineEpisodes
                                            ? OmnimeColors.dangerText
                                            : OmnimeColors.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isDetailError && !hideOnlineEpisodes)
                                MiniHeaderPill(
                                  label: 'Muat Ulang',
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    ref
                                        .read(
                                          animeDetailProvider(_detailArgs)
                                              .notifier,
                                        )
                                        .forceRefresh();
                                  },
                                ),
                              if (!hideOnlineEpisodes &&
                                  effectiveEpisodes.length > 6) ...[
                                MiniHeaderPill(
                                  label: 'Semua (${effectiveEpisodes.length})',
                                  onTap: () async {
                                    HapticFeedback.lightImpact();
                                    final picked =
                                        await showPlayerEpisodesSheet(
                                      context,
                                      animeTitle: detail.title,
                                      episodes: effectiveEpisodes,
                                      activeEpisodeNumber:
                                          _currentEpisodeNumber,
                                      fallbackBannerUrl: detail.bannerUrl ??
                                          detail.posterUrl,
                                      fallbackAssetBanner: detail.assetBanner ??
                                          detail.assetPoster,
                                      durationBadge:
                                          detail.episodeDurationBadge,
                                    );
                                    if (picked != null && mounted) {
                                      _switchEpisode(picked);
                                    }
                                  },
                                ),
                                const SizedBox(width: 6),
                              ],
                              if (!hideOnlineEpisodes &&
                                  effectiveEpisodes.length > 1)
                                MiniHeaderPill(
                                  label: _sortNewestFirst
                                      ? 'Terbaru ↕'
                                      : 'Terlama ↕',
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    _mutate(() {
                                      _sortNewestFirst = !_sortNewestFirst;
                                      _selectedEpisodeRangeIndex = null;
                                      _lastCenteredEpisodeNumber = null;
                                    });
                                  },
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (effectiveEpisodes.length > 12)
                          _buildEpisodeRangeChips(effectiveEpisodes)
                        else if (effectiveEpisodes.isNotEmpty &&
                            !hideOnlineEpisodes &&
                            detail.relations.length > 1)
                          SizedBox(
                            height: 112,
                            child: ListView.separated(
                              controller: _episodeStripController,
                              scrollDirection: Axis.horizontal,
                              scrollCacheExtent:
                                  const ScrollCacheExtent.pixels(720),
                              clipBehavior: Clip.none,
                              physics: const BouncingScrollPhysics(
                                decelerationRate:
                                    ScrollDecelerationRate.normal,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              itemCount: effectiveEpisodes.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                final ep = effectiveEpisodes[index];
                                final isActive = ep.episodeNumber ==
                                    _currentEpisodeNumber;
                                return PlayerVisualEpisodeCard(
                                  episode: ep,
                                  isActive: isActive,
                                  imageUrl: ep.thumbnailUrl ??
                                      detail.bannerUrl ??
                                      detail.posterUrl,
                                  assetPath: detail.assetBanner ??
                                      detail.assetPoster,
                                  durationBadge: ep.durationLabel ??
                                      detail.episodeDurationBadge,
                                  onTap: () => _switchEpisode(ep),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (effectiveEpisodes.length > 12)
                  _buildCompactEpisodeGridSliver(effectiveEpisodes)
                else if (effectiveEpisodes.isNotEmpty &&
                    (hideOnlineEpisodes || detail.relations.length <= 1))
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final ep = effectiveEpisodes[index];
                          final isActive =
                              ep.episodeNumber == _currentEpisodeNumber;
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom:
                                  index < effectiveEpisodes.length - 1 ? 10 : 0,
                            ),
                            child: PlayerVerticalEpisodeRow(
                              episode: ep,
                              isActive: isActive,
                              imageUrl: ep.thumbnailUrl ??
                                  detail.bannerUrl ??
                                  detail.posterUrl,
                              assetPath:
                                  detail.assetBanner ?? detail.assetPoster,
                              durationBadge: ep.durationLabel ??
                                  detail.episodeDurationBadge,
                              onTap: () => _switchEpisode(ep),
                            ),
                          );
                        },
                        childCount: effectiveEpisodes.length,
                      ),
                    ),
                  ),
                if (!hideOnlineEpisodes && detail.relations.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Urutan Cerita',
                            style: TextStyle(
                              color: OmnimeColors.textPrimary,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.25,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Alur musim dari awal ke lanjutan',
                            style: TextStyle(
                              color: OmnimeColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...detail.relations.take(4).map((rel) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: PlayerStoryRelationCard(
                                relation: rel,
                                onTap: () {
                                  final targetId = rel.id?.trim();
                                  if (targetId == null || targetId.isEmpty) {
                                    return;
                                  }
                                  HapticFeedback.lightImpact();
                                  final router = GoRouter.maybeOf(context);
                                  if (router != null) {
                                    router.push(
                                      '/anime/${Uri.encodeComponent(targetId)}',
                                    );
                                  } else {
                                    Navigator.of(context).push<void>(
                                      MaterialPageRoute<void>(
                                        builder: (_) => AnimeDetailScreen(
                                          animeId: targetId,
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(height: bottomInset + 28),
                ),
              ],
            ),
            OmnimeRefreshGlassPill(
              pullOffsetListenable: _pullOffset,
              triggerOffset: _StreamPlayerScreenState._refreshTriggerOffset,
              isRefreshing: _manualRefreshing,
              topOffsetExtra: 0,
            ),
          ],
        ),
      ),
    );
  }

  int _episodeRangeChunkSize(int total) => total > 100 ? 50 : 25;

  int _resolveEpisodeRangeIndex(List<AnimeEpisode> sortedEpisodes) {
    final chunkSize = _episodeRangeChunkSize(sortedEpisodes.length);
    final chunkCount = (sortedEpisodes.length + chunkSize - 1) ~/ chunkSize;
    if (chunkCount <= 1) return 0;

    final saved = _selectedEpisodeRangeIndex;
    if (saved != null && saved >= 0 && saved < chunkCount) {
      return saved;
    }
    final activeIdx = sortedEpisodes.indexWhere(
      (e) => e.episodeNumber == _currentEpisodeNumber,
    );
    if (activeIdx >= 0) {
      return activeIdx ~/ chunkSize;
    }
    return 0;
  }

  Widget _buildEpisodeRangeChips(List<AnimeEpisode> sortedEpisodes) {
    final chunkSize = _episodeRangeChunkSize(sortedEpisodes.length);
    final chunkCount = (sortedEpisodes.length + chunkSize - 1) ~/ chunkSize;
    final activeRange = _resolveEpisodeRangeIndex(sortedEpisodes);

    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: chunkCount,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, idx) {
          final start = idx * chunkSize;
          final end = (start + chunkSize < sortedEpisodes.length)
              ? start + chunkSize - 1
              : sortedEpisodes.length - 1;
          final firstEp = sortedEpisodes[start].episodeNumber;
          final lastEp = sortedEpisodes[end].episodeNumber;
          final label = firstEp == lastEp ? 'EP $firstEp' : '$firstEp–$lastEp';
          final selected = idx == activeRange;

          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              _mutate(() => _selectedEpisodeRangeIndex = idx);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? OmnimeColors.primaryBlue
                    : OmnimeColors.surfaceCard,
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.24)
                      : Colors.white.withValues(alpha: 0.10),
                  width: 1,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : OmnimeColors.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCompactEpisodeGridSliver(List<AnimeEpisode> sortedEpisodes) {
    final chunkSize = _episodeRangeChunkSize(sortedEpisodes.length);
    final activeRange = _resolveEpisodeRangeIndex(sortedEpisodes);
    final start = activeRange * chunkSize;
    final end = (start + chunkSize < sortedEpisodes.length)
        ? start + chunkSize
        : sortedEpisodes.length;
    final visibleEpisodes = sortedEpisodes.sublist(start, end);

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 5,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.55,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final ep = visibleEpisodes[index];
            final isActive = ep.episodeNumber == _currentEpisodeNumber;
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                _switchEpisode(ep);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: isActive
                      ? OmnimeColors.primaryBlue
                      : OmnimeColors.surfaceCard,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: isActive
                        ? Colors.white.withValues(alpha: 0.28)
                        : Colors.white.withValues(alpha: 0.08),
                    width: 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${ep.episodeNumber}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isActive ? Colors.white : OmnimeColors.textPrimary,
                    fontSize: 13,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            );
          },
          childCount: visibleEpisodes.length,
        ),
      ),
    );
  }

  Widget _buildStreamDownloadButton(AnimeDetail detail) {
    final downloads = ref.watch(downloadsProvider);
    final existing = downloads
        .where(
          (d) =>
              d.animeId == detail.id &&
              d.episodeNumber == _currentEpisodeNumber,
        )
        .firstOrNull;
    final isDone = existing?.status == DownloadStatus.completed;
    final isDownloading = existing?.status == DownloadStatus.downloading;

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        _openStreamDownloadSheet(detail);
      },
      child: SizedBox(
        width: 38,
        height: 38,
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(9999),
          showShadow: false,
          blurSigma: 5.5,
          refraction: 0.85,
          dispersion: 0.55,
          tintAlpha: isDone ? 0.42 : 0.28,
          tintColor: isDone
              ? const Color(0x5510B981)
              : isDownloading
                  ? const Color(0x660057FF)
                  : const Color(0x42121521),
          borderWidth: 1.25,
          child: Center(
            child: isDownloading
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: OmnimeColors.accentBlue,
                    ),
                  )
                : Icon(
                    isDone ? LucideIcons.circle_check : LucideIcons.download,
                    size: 16,
                    color: isDone
                        ? OmnimeColors.successEmerald
                        : OmnimeColors.textPrimary,
                  ),
          ),
        ),
      ),
    );
  }

  void _openStreamDownloadSheet(AnimeDetail detail) {
    final currentEp = AnimeEpisode(
      episodeNumber: _currentEpisodeNumber,
      episodeId: _currentEpisodeId,
      title: 'Episode $_currentEpisodeNumber',
    );
    showDownloadEpisodeSheet(
      context: context,
      ref: ref,
      detail: detail,
      episodes: <AnimeEpisode>[currentEp],
      initialEpisode: currentEp,
      allowEpisodeSwitch: false,
      initialStreamData: _activeStreamData,
    );
  }
}
