part of '../stream_player_screen.dart';

extension _StreamPlayerStage on _StreamPlayerScreenState {
  Widget _buildVideoStage({
    required AnimeDetail detail,
    required AsyncValue<EpisodeStreamData> streamAsync,
    required AnimeEpisode? prevEp,
    required AnimeEpisode? nextEp,
    required bool isLandscape,
    required double topInset,
    bool inSystemPip = false,
  }) {
    final hasError = _streamErrorMessage != null;
    final introSkip = _activeStreamData?.introSkip;
    final endingSkip = _activeStreamData?.endingSkip;
    final inIntroWindow =
        introSkip != null && introSkip.contains(_position.inSeconds);
    final inEndingWindow = !inIntroWindow &&
        endingSkip != null &&
        endingSkip.contains(_position.inSeconds);
    final availableQualities =
        _activeStreamData?.qualities ?? const <StreamQualityOption>[];
    final activeQualityLabel = _selectedQuality.isNotEmpty
        ? _selectedQuality
        : (availableQualities.isNotEmpty ? availableQualities.first.label : 'Auto');
    final showAutoNext = _autoNextTimer != null &&
        nextEp != null &&
        !_autoNextDismissed &&
        !hasError &&
        !_isSwitchingResolution;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stageWidth = constraints.maxWidth;
        final stageHeight = constraints.maxHeight;
        final videoAspect = (_videoController != null &&
                _videoController!.value.isInitialized &&
                _videoController!.value.aspectRatio > 0)
            ? _videoController!.value.aspectRatio
            : (16 / 9);
        // Compute the exact visible video frame bounds inside the stage so
        // overlays like the double-tap seek ripple never spill onto letterbox
        // or status-bar black bars.
        final double videoFrameTop;
        final double videoFrameBottom;
        final double videoFrameLeft;
        final double videoFrameRight;
        if (stageWidth > 0 && stageHeight > 0) {
          final stageAspect = stageWidth / stageHeight;
          if (stageAspect < videoAspect) {
            final frameH = stageWidth / videoAspect;
            final padY = ((stageHeight - frameH) / 2).clamp(0.0, stageHeight);
            videoFrameTop = padY;
            videoFrameBottom = padY;
            videoFrameLeft = 0.0;
            videoFrameRight = 0.0;
          } else {
            final frameW = stageHeight * videoAspect;
            final padX = ((stageWidth - frameW) / 2).clamp(0.0, stageWidth);
            videoFrameTop = 0.0;
            videoFrameBottom = 0.0;
            videoFrameLeft = padX;
            videoFrameRight = padX;
          }
        } else {
          videoFrameTop = 0.0;
          videoFrameBottom = 0.0;
          videoFrameLeft = 0.0;
          videoFrameRight = 0.0;
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            Container(
              color: Colors.black,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _videoController != null &&
                        _videoController!.value.isInitialized
                    ? KeyedSubtree(
                        key: ValueKey<int>(_videoSurfaceVersion),
                        child: isLandscape
                            ? Center(
                                child: AspectRatio(
                                  aspectRatio:
                                      _videoController!.value.aspectRatio > 0
                                          ? _videoController!.value.aspectRatio
                                          : 16 / 9,
                                  child: VideoPlayer(_videoController!),
                                ),
                              )
                            : ClipRect(
                                child: FittedBox(
                                  fit: BoxFit.cover,
                                  alignment: Alignment.center,
                                  child: SizedBox(
                                    width: _videoController!.value.size.width > 0
                                        ? _videoController!.value.size.width
                                        : 1280,
                                    height:
                                        _videoController!.value.size.height > 0
                                            ? _videoController!.value.size.height
                                            : 720,
                                    child: VideoPlayer(_videoController!),
                                  ),
                                ),
                              ),
                      )
                    : (_usingWebEmbed && _webViewController != null)
                        ? KeyedSubtree(
                            key: const ValueKey<String>('web_embed_surface'),
                            child: WebViewWidget(controller: _webViewController!),
                          )
                        : KeyedSubtree(
                            key: const ValueKey<String>('poster_backdrop'),
                            child: OmnimeBlurredVideoBackdrop(
                              bannerUrl: _episodeThumbForCurrent(detail) ??
                                  detail.bannerUrl,
                              posterUrl: detail.posterUrl,
                              assetBanner: detail.assetBanner,
                              assetPoster: detail.assetPoster,
                            ),
                          ),
              ),
            ),
            if (!isLandscape && !inSystemPip && topInset > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topInset + 20,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.52),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (!DeviceControlsService.isAndroid &&
                !inSystemPip &&
                _brightness < 0.99)
              IgnorePointer(
                child: Container(
                  color: Colors.black.withValues(
                    alpha: ((1.0 - _brightness) * 0.65).clamp(0.0, 0.58),
                  ),
                ),
              ),
            if (!_usingWebEmbed && !inSystemPip)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _onTapStage,
                  onDoubleTapDown: (details) {
                    final forward = details.localPosition.dx >= stageWidth * 0.5;
                    _handleDoubleTapSeek(forward: forward);
                  },
                  onVerticalDragStart: (details) =>
                      _handleVerticalDragStart(details, stageWidth),
                  onVerticalDragUpdate: (details) =>
                      _handleVerticalDragUpdate(details, stageWidth),
                  onVerticalDragEnd: _handleVerticalDragEnd,
                  onVerticalDragCancel: _handleVerticalDragCancel,
                ),
              ),
            if (!inSystemPip && _controlsVisible && !_isLocked) ...[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: isLandscape ? 86 : (topInset + 64),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.78),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: isLandscape ? 98 : 74,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.84),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
            // Dim stage only on fatal stream errors so hot-swaps stay visually uninterrupted.
            if (hasError)
              IgnorePointer(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.48),
                ),
              ),
            if (!inSystemPip && _controlsVisible && !_isLocked)
              Positioned(
                top: isLandscape ? 14 : (topInset + 8),
                left: isLandscape ? 20 : 12,
                right: isLandscape ? 20 : 12,
                child: SafeArea(
                  top: isLandscape,
                  bottom: false,
                  child: Row(
                    children: [
                      StageCircleButton(
                        icon: LucideIcons.chevron_left,
                        size: isLandscape ? 36 : 32,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          if (_isLandscape) {
                            _toggleFullscreen();
                          } else {
                            Navigator.of(context).maybePop();
                          }
                        },
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: isLandscape
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Episode $_currentEpisodeNumber · ${detail.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${detail.typeSeasonLine} · Sub Indo',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.72),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              )
                            : Text(
                                'EP $_currentEpisodeNumber · ${detail.title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                      const SizedBox(width: 8),
                      StageCircleButton(
                        icon: LucideIcons.picture_in_picture_2,
                        size: 30,
                        iconSize: 14,
                        onTap: _enterFloatingPip,
                      ),
                      if (isLandscape) ...[
                        const SizedBox(width: 6),
                        StagePillButton(
                          onTap: _toggleEdgeGestureLock,
                          fillColor: _lockEdgeGestures
                              ? OmnimeColors.primaryBlue
                              : null,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _lockEdgeGestures
                                    ? LucideIcons.lock
                                    : LucideIcons.sliders_vertical,
                                size: 12,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _lockEdgeGestures ? 'Geser Kunci' : 'Geser',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        StageCircleButton(
                          icon: LucideIcons.lock,
                          size: 30,
                          iconSize: 14,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            _mutate(() {
                              _isLocked = true;
                              _showLockPrompt = true;
                              _showLandscapeDrawer = false;
                            });
                            _lockPromptTimer?.cancel();
                            _lockPromptTimer = Timer(
                              const Duration(seconds: 3),
                              () {
                                if (mounted && _isLocked) {
                                  _mutate(() => _showLockPrompt = false);
                                }
                              },
                            );
                          },
                        ),
                      ],
                      const SizedBox(width: 6),
                      if (!isLandscape &&
                          (_activeStreamData?.servers.isNotEmpty ?? false)) ...[
                        StagePillButton(
                          onTap: _openServerSheet,
                          child: Text(
                            _currentServer().shortLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      StagePillButton(
                        onTap: _openSpeedSheet,
                        child: Text(
                          _formatSpeedLabel(_playbackSpeed),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!isLandscape) ...[
                        const SizedBox(width: 6),
                        StageCircleButton(
                          icon: LucideIcons.settings,
                          size: 30,
                          iconSize: 14,
                          onTap: _openPlayerSettings,
                        ),
                      ],
                      if (_usingWebEmbed) ...[
                        const SizedBox(width: 6),
                        StageCircleButton(
                          icon: isLandscape
                              ? LucideIcons.minimize_2
                              : LucideIcons.maximize_2,
                          size: 30,
                          iconSize: 14,
                          onTap: _toggleFullscreen,
                        ),
                      ],
                      if (isLandscape) ...[
                        if (availableQualities.isNotEmpty &&
                            (!ref.watch(isOfflineProvider) ||
                                !_playingOfflineFile)) ...[
                          const SizedBox(width: 6),
                          StagePillButton(
                            onTap: _openQualitySheet,
                            fillColor: _isSwitchingResolution
                                ? OmnimeColors.primaryBlue
                                : null,
                            child: Text(
                              _isSwitchingResolution
                                  ? '$activeQualityLabel...'
                                  : activeQualityLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        StagePillButton(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            _mutate(
                              () => _showLandscapeDrawer = !_showLandscapeDrawer,
                            );
                          },
                          child: const Text(
                            'Daftar Episode',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (!inSystemPip &&
                (_isBuffering ||
                    (!_playingOfflineFile && streamAsync.isLoading)) &&
                !_isSwitchingResolution &&
                !hasError &&
                !_showDoubleTapRipple &&
                !_usingWebEmbed)
              Center(
                child: PlayerBufferingHud(
                  isInitialLoad:
                      !_playingOfflineFile &&
                      (streamAsync.isLoading || _activeStreamData == null),
                  qualityLabel: activeQualityLabel,
                  bufferedLabel: _duration.inSeconds > 0
                      ? 'Buffer ${formatPlayerClock(_buffered)}'
                      : 'Menyiapkan pemutar',
                  isLandscape: isLandscape,
                ),
              ),
            if (!inSystemPip &&
                _controlsVisible &&
                !_isLocked &&
                !_isSwitchingResolution &&
                !(_isBuffering ||
                    (!_playingOfflineFile && streamAsync.isLoading)) &&
                !hasError &&
                !_showDoubleTapRipple &&
                !_showBrightnessHud &&
                !_showVolumeHud &&
                !_usingWebEmbed)
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SeekCircleButton(
                      label: '-10s',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _seekRelative(-10);
                      },
                    ),
                    const SizedBox(width: 24),
                    GestureDetector(
                      onTap: _togglePlayPause,
                      child: SizedBox(
                        width: isLandscape ? 60 : 52,
                        height: isLandscape ? 60 : 52,
                        child: LiquidGlassSurface(
                          borderRadius: BorderRadius.circular(9999),
                          blurSigma: 5.5,
                          refraction: 0.85,
                          dispersion: 0.55,
                          tintAlpha: 0.36,
                          tintColor: const Color(0x660B0F1A),
                          borderWidth: 1.3,
                          showShadow: false,
                          child: Center(
                            child: (_isBuffering ||
                                    (!_playingOfflineFile &&
                                        streamAsync.isLoading))
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    _isPlaying
                                        ? LucideIcons.pause
                                        : LucideIcons.play,
                                    size: isLandscape ? 24 : 21,
                                    color: Colors.white,
                                  ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    SeekCircleButton(
                      label: '+10s',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _seekRelative(10);
                      },
                    ),
                  ],
                ),
              ),
            if (!inSystemPip &&
                _isSwitchingResolution &&
                _switchTargetQuality != null)
              Center(
                child: PlayerResolutionSwitchHud(
                  fromQuality: _switchFromQuality,
                  toQualityBadge: _switchTargetQuality!.displayWithBadge,
                  tagLabel: _switchTargetQuality!.tagLabel,
                  positionLabel: formatPlayerClock(_position),
                  bitrateLabel: _switchTargetQuality!.bitrateLabel,
                  isLandscape: isLandscape,
                ),
              ),
            if (!inSystemPip && _resolutionToastMessage != null && !_isLocked)
              Positioned(
                top: isLandscape ? 58 : 46,
                left: 16,
                right: 16,
                child: Center(
                  child: PlayerResolutionToast(
                    message: _resolutionToastMessage!,
                  ),
                ),
              ),
            if (hasError && !_isSwitchingResolution)
              Center(
                child: PlayerStreamErrorHud(
                  detailMessage: _streamErrorMessage!,
                  isLandscape: isLandscape,
                  onRetry: () {
                    HapticFeedback.lightImpact();
                    _failedMirrorIds.clear();
                    EpisodeStreamCacheStore.invalidate(_currentEpisodeId);
                    _mutate(() {
                      _streamErrorMessage = null;
                      _loadedStreamKey = null;
                      _selectedServerId = '';
                    });
                    ref.invalidate(
                      episodeStreamProvider(
                        EpisodeStreamArgs(
                          episodeId: _currentEpisodeId,
                          animeTitle: detail.title,
                          episodeNumber: _currentEpisodeNumber,
                        ),
                      ),
                    );
                  },
                  onSwitchServer:
                      availableQualities.length > 1 ? _openQualitySheet : null,
                  secondaryLabel: 'Ganti Kualitas',
                ),
              ),
            if (!inSystemPip &&
                (inIntroWindow || inEndingWindow) &&
                !_isLocked &&
                !hasError &&
                !_isSwitchingResolution &&
                !showAutoNext)
              Positioned(
                right: isLandscape ? 22 : 12,
                bottom: isLandscape ? 72 : 48,
                child: PlayerSkipIntroPill(
                  label: inIntroWindow ? 'Lewati Intro' : 'Lewati Ending',
                  skipSeconds: inIntroWindow
                      ? (introSkip.endSeconds - _position.inSeconds)
                          .clamp(1, introSkip.durationSeconds)
                      : (endingSkip!.endSeconds - _position.inSeconds)
                          .clamp(1, endingSkip.durationSeconds),
                  isLandscape: isLandscape,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (inIntroWindow) {
                      _seekTo(Duration(seconds: introSkip.endSeconds));
                    } else if (endingSkip != null) {
                      if (nextEp != null &&
                          endingSkip.endSeconds >= _duration.inSeconds - 4) {
                        _switchEpisode(nextEp);
                      } else {
                        _seekTo(Duration(seconds: endingSkip.endSeconds));
                      }
                    }
                  },
                ),
              ),
            if (!inSystemPip && showAutoNext)
              Positioned(
                right: isLandscape ? 22 : 12,
                bottom: isLandscape ? 64 : 44,
                child: PlayerAutoNextCard(
                  animeTitle: detail.title,
                  nextEpisodeNumber: nextEp.episodeNumber,
                  secondsRemaining: _autoNextCountdown,
                  totalCountdownSeconds: 5,
                  thumbnailUrl:
                      nextEp.thumbnailUrl ?? detail.bannerUrl ?? detail.posterUrl,
                  assetThumb: detail.assetBanner ?? detail.assetPoster,
                  onCancel: () {
                    _autoNextTimer?.cancel();
                    _autoNextTimer = null;
                    _mutate(() => _autoNextDismissed = true);
                  },
                  onPlayNow: () {
                    _autoNextTimer?.cancel();
                    _autoNextTimer = null;
                    _switchEpisode(nextEp);
                  },
                ),
              ),
            if (!inSystemPip) ...[
              Positioned(
                top: videoFrameTop,
                bottom: videoFrameBottom,
                left: videoFrameLeft,
                right: videoFrameRight,
                child: PlayerDoubleTapSeekOverlay(
                  isForward: _doubleTapForward,
                  accumulatedSeconds: _doubleTapAccumulatedSec,
                  visible: _showDoubleTapRipple,
                  tapNonce: _doubleTapNonce,
                  isLandscape: isLandscape,
                ),
              ),
              PlayerGestureHudOverlay(
                brightness: _brightness,
                volume: _volume,
                showBrightness: _showBrightnessHud,
                showVolume: _showVolumeHud,
              ),
            ],
            if (!inSystemPip && _controlsVisible && !_isLocked && !_usingWebEmbed)
              Positioned(
                left: isLandscape ? 22 : 12,
                right: isLandscape ? 22 : 12,
                bottom: isLandscape ? 16 : 8,
                child: SafeArea(
                  top: false,
                  bottom: isLandscape,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            formatPlayerClock(_position),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            ' / ${formatPlayerClock(_duration)}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.68),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          if (isLandscape && prevEp != null) ...[
                            StagePillButton(
                              onTap: () => _switchEpisode(prevEp),
                              child: Text(
                                '‹ Episode ${prevEp.episodeNumber}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          StageCircleButton(
                            icon: isLandscape
                                ? LucideIcons.minimize_2
                                : LucideIcons.maximize_2,
                            size: 30,
                            iconSize: 14,
                            onTap: _toggleFullscreen,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      PlayerScrubberBar(
                        position: _position,
                        buffered: _buffered,
                        duration: _duration,
                        introSkip: introSkip,
                        endingSkip: endingSkip,
                        onSeek: _seekTo,
                      ),
                    ],
                  ),
                ),
              ),
            if (!inSystemPip && _isLocked)
              Positioned.fill(
                child: PlayerScreenLockOverlay(
                  showPrompt: _showLockPrompt,
                  onTapStage: _onTapStage,
                  onUnlock: () {
                    HapticFeedback.lightImpact();
                    _mutate(() {
                      _isLocked = false;
                      _showLockPrompt = false;
                      _controlsVisible = true;
                    });
                    _scheduleControlsAutoHide();
                  },
                ),
              ),
            if (isLandscape && !inSystemPip) ...[
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !_showLandscapeDrawer,
                  child: GestureDetector(
                    onTap: () => _mutate(() => _showLandscapeDrawer = false),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      opacity: _showLandscapeDrawer ? 1.0 : 0.0,
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                child: IgnorePointer(
                  ignoring: !_showLandscapeDrawer,
                  child: AnimatedSlide(
                    offset: _showLandscapeDrawer
                        ? Offset.zero
                        : const Offset(1.06, 0.0),
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    child: LandscapeEpisodeDrawer(
                      episodes: detail.episodes,
                      activeEpisodeNumber: _currentEpisodeNumber,
                      fallbackBannerUrl: detail.bannerUrl ?? detail.posterUrl,
                      fallbackAssetBanner:
                          detail.assetBanner ?? detail.assetPoster,
                      durationBadge: detail.episodeDurationBadge,
                      initialNewestFirst: _sortNewestFirst,
                      onSelectEpisode: _switchEpisode,
                      onClose: () => _mutate(() => _showLandscapeDrawer = false),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
