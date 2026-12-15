part of '../stream_player_screen.dart';

extension _StreamPlayerControls on _StreamPlayerScreenState {
  Future<void> _initDeviceHardwareControls() async {
    final snapshot = await DeviceControlsService.getDeviceState();
    if (!mounted) return;
    _mutate(() {
      if (!_hasAdjustedBrightness) {
        _brightness = snapshot.brightness;
      }
      _volume = snapshot.volume;
    });
    _syncNativePipState(_resolvedDetail(), force: true);
  }

  void _handleSystemPipChange() {
    _mutate(() {
      if (DeviceControlsService.inSystemPipMode.value) {
        _controlsVisible = false;
        _showLandscapeDrawer = false;
      }
    });
  }

  void _handleNativePipAction(String action) {
    if (!mounted) return;
    if (ref.read(floatingPipProvider) != null) return;
    switch (action) {
      case 'toggle_play':
        _togglePlayPause();
      case 'stop':
        final vc = _videoController;
        if (vc != null && vc.value.isPlaying) {
          unawaited(vc.pause());
        }
        _mutate(() => _isPlaying = false);
        _persistProgressToFirestore(force: true);
        _syncNativePipState(_resolvedDetail(), force: true);
        if (DeviceControlsService.inSystemPipMode.value) {
          unawaited(DeviceControlsService.exitSystemPip());
        }
    }
  }

  void _syncNativePipState(AnimeDetail detail, {bool force = false}) {
    if (_handedOffToPip || !DeviceControlsService.isAndroid) return;
    final playingNow = _videoController != null
        ? _videoController!.value.isPlaying
        : _isPlaying;
    if (_isRouteCovered) return;
    final epThumb = _episodeThumbForCurrent(detail);
    final sig =
        '${detail.id}|$_currentEpisodeNumber|$playingNow|${detail.posterUrl ?? ''}|${epThumb ?? detail.bannerUrl ?? ''}';
    if (!force && _lastNativePipSignature == sig) return;
    _lastNativePipSignature = sig;
    unawaited(
      DeviceControlsService.setPipState(
        enabled: true,
        inAppFloating: false,
        animeId: detail.id,
        animeTitle: detail.title,
        episodeNumber: _currentEpisodeNumber,
        isPlaying: playingNow,
        posterUrl: detail.posterUrl,
        bannerUrl: epThumb ?? detail.bannerUrl,
      ),
    );
  }

  String? _episodeThumbForCurrent(AnimeDetail detail) {
    for (final ep in detail.episodes) {
      if (ep.episodeNumber == _currentEpisodeNumber) {
        final t = ep.thumbnailUrl?.trim();
        if (t != null && t.isNotEmpty) return t;
      }
    }
    return null;
  }

  Future<void> _enterOutOfAppSystemPip() async {
    HapticFeedback.lightImpact();
    if (!DeviceControlsService.isAndroid) {
      showOmnimeToast(
        context,
        message: 'Pop-up keluar aplikasi tersedia di Android',
        tone: OmnimeToastTone.info,
      );
      return;
    }
    await SystemNotificationService.ensurePermission();
    final state = await DeviceControlsService.getDeviceState();
    if (!mounted) return;
    if (!state.supportsPip) {
      showOmnimeToast(
        context,
        message: 'Perangkat ini tidak mendukung Picture-in-Picture OS',
        tone: OmnimeToastTone.warning,
        icon: LucideIcons.picture_in_picture_2,
      );
      return;
    }
    if (!state.hasPipPermission) {
      showOmnimeToast(
        context,
        message: 'Izinkan Picture-in-Picture di Pengaturan HP',
        subtitle: 'Aktifkan agar pemutaran tetap tampil di atas aplikasi lain.',
        tone: OmnimeToastTone.warning,
        icon: LucideIcons.picture_in_picture_2,
      );
      await DeviceControlsService.openPipPermissionSettings();
      return;
    }
    final detail = _resolvedDetail();
    _syncNativePipState(detail, force: true);
    await DeviceControlsService.enterSystemPip();
  }

  void _applyLandscapeOrientation() {
    if (kIsWeb) return;
    unawaited(
      SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
  }

  void _restorePortraitOrientation() {
    if (kIsWeb) return;
    unawaited(() async {
      await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.portraitUp,
      ]);
      // Re-enable system bars before edgeToEdge so Android 13+ exits sticky immersive cleanly.
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setSystemUIOverlayStyle(OmnimeTheme.systemOverlayStyle);
    }());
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
        if (overscroll >= _StreamPlayerScreenState._refreshTriggerOffset &&
            !_armedToRefresh) {
          _armedToRefresh = true;
          HapticFeedback.mediumImpact();
        } else if (overscroll <
            _StreamPlayerScreenState._refreshTriggerOffset * 0.72) {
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
      unawaited(_refreshPlayer());
    }
  }

  Future<void> _refreshPlayer() async {
    if (_manualRefreshing) return;
    _mutate(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;
    unawaited(HapticFeedback.lightImpact());
    try {
      final detail = _resolvedDetail();
      EpisodeStreamCacheStore.invalidate(_currentEpisodeId);
      final streamArgs = EpisodeStreamArgs(
        episodeId: _currentEpisodeId,
        animeTitle: detail.title,
        episodeNumber: _currentEpisodeNumber,
      );
      _mutate(() {
        _loadedStreamKey = null;
        _streamErrorMessage = null;
      });
      ref.invalidate(episodeStreamProvider(streamArgs));

      await Future.wait<void>([
        Future<void>.delayed(const Duration(milliseconds: 650)),
        ref
            .read(animeDetailProvider(_detailArgs).notifier)
            .forceRefresh()
            .timeout(const Duration(seconds: 12))
            .catchError((Object _) {}),
        ref
            .read(episodeStreamProvider(streamArgs).future)
            .timeout(const Duration(seconds: 12))
            .then<void>((_) {}, onError: (Object _) {}),
      ]);
    } finally {
      _mutate(() => _manualRefreshing = false);
      _pullOffset.value = 0.0;
    }
  }

  void _scrollEpisodeStripToActive(List<AnimeEpisode> sortedEpisodes) {
    if (!mounted ||
        !_episodeStripController.hasClients ||
        sortedEpisodes.isEmpty) {
      return;
    }
    final activeIdx = sortedEpisodes.indexWhere(
      (e) => e.episodeNumber == _currentEpisodeNumber,
    );
    if (activeIdx < 0) return;
    const itemExtent = 184.0;
    final target = (activeIdx * itemExtent - 20.0).clamp(
      0.0,
      _episodeStripController.position.maxScrollExtent,
    );
    unawaited(
      _episodeStripController.animateTo(
        target,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _toggleFullscreen() {
    HapticFeedback.lightImpact();
    _mutate(() {
      _isLandscape = !_isLandscape;
      _showLandscapeDrawer = false;
      _isLocked = false;
      _showLockPrompt = false;
      _controlsVisible = true;
    });
    if (_isLandscape) {
      _applyLandscapeOrientation();
    } else {
      _restorePortraitOrientation();
    }
    _scheduleControlsAutoHide();
  }

  void _scheduleControlsAutoHide() {
    _controlsHideTimer?.cancel();
    final isLoadingLiveStream = _activeStreamData == null || _isBuffering;
    if (!_isPlaying ||
        _isLocked ||
        _streamErrorMessage != null ||
        _usingWebEmbed ||
        isLoadingLiveStream) {
      return;
    }
    _controlsHideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted &&
          _isPlaying &&
          !_showLandscapeDrawer &&
          !_usingWebEmbed &&
          !_isBuffering &&
          _activeStreamData != null) {
        _mutate(() => _controlsVisible = false);
      }
    });
  }

  void _onTapStage() {
    if (_isLocked) {
      _mutate(() => _showLockPrompt = !_showLockPrompt);
      _lockPromptTimer?.cancel();
      if (_showLockPrompt) {
        _lockPromptTimer = Timer(const Duration(seconds: 3), () {
          if (mounted && _isLocked) {
            _mutate(() => _showLockPrompt = false);
          }
        });
      }
      return;
    }
    _mutate(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) {
      _scheduleControlsAutoHide();
    }
  }

  void _togglePlayPause() {
    HapticFeedback.selectionClick();
    final vc = _videoController;
    if (vc != null) {
      if (vc.value.isPlaying) {
        unawaited(vc.pause());
        _persistProgressToFirestore(force: true);
      } else {
        unawaited(vc.play());
      }
    } else {
      _mutate(() => _isPlaying = !_isPlaying);
      if (!_isPlaying) {
        _persistProgressToFirestore(force: true);
      }
    }
    _scheduleControlsAutoHide();
    _syncNativePipState(_resolvedDetail(), force: true);
  }

  void _seekRelative(int deltaSeconds) {
    final targetSec =
        (_position.inSeconds + deltaSeconds).clamp(0, _duration.inSeconds);
    _seekTo(Duration(seconds: targetSec));
  }

  void _seekTo(Duration target) {
    final clamped = Duration(
      seconds: target.inSeconds.clamp(0, _duration.inSeconds),
    );
    final vc = _videoController;
    if (vc != null) {
      unawaited(vc.seekTo(clamped));
    }
    _mutate(() {
      _position = clamped;
      if (_duration.inSeconds - clamped.inSeconds > 15) {
        _autoNextTimer?.cancel();
        _autoNextTimer = null;
      }
    });
    _scheduleControlsAutoHide();
  }

  void _handleDoubleTapSeek({required bool forward}) {
    if (_isLocked) return;
    HapticFeedback.lightImpact();
    _seekRelative(forward ? 10 : -10);
    _mutate(() {
      if (_showDoubleTapRipple && _doubleTapForward == forward) {
        _doubleTapAccumulatedSec += 10;
      } else {
        _doubleTapForward = forward;
        _doubleTapAccumulatedSec = 10;
      }
      _doubleTapNonce += 1;
      _showDoubleTapRipple = true;
    });
    _doubleTapTimer?.cancel();
    _doubleTapTimer = Timer(const Duration(milliseconds: 950), () {
      _mutate(() {
        _showDoubleTapRipple = false;
        _doubleTapAccumulatedSec = 0;
      });
    });
  }

  void _toggleEdgeGestureLock() {
    HapticFeedback.selectionClick();
    _mutate(() {
      _lockEdgeGestures = !_lockEdgeGestures;
      _activeEdgeGesture = null;
      if (_lockEdgeGestures) {
        _showBrightnessHud = false;
        _showVolumeHud = false;
      }
    });
    showOmnimeToast(
      context,
      message: _lockEdgeGestures
          ? 'Geser cahaya & volume dikunci'
          : 'Geser cahaya & volume aktif',
      icon: _lockEdgeGestures ? LucideIcons.lock : LucideIcons.lock_open,
    );
  }

  void _handleVerticalDragStart(
    DragStartDetails details,
    double stageWidth,
  ) {
    if (_isLocked || stageWidth <= 0 || !_isLandscape || _lockEdgeGestures) {
      _activeEdgeGesture = null;
      return;
    }
    // Only outer 22% edges control brightness/volume; middle 56% stays inactive.
    final x = details.localPosition.dx;
    if (x <= stageWidth * 0.22) {
      _activeEdgeGesture = 'brightness';
    } else if (x >= stageWidth * 0.78) {
      _activeEdgeGesture = 'volume';
    } else {
      _activeEdgeGesture = null;
    }
  }

  void _handleVerticalDragUpdate(
    DragUpdateDetails details,
    double stageWidth,
  ) {
    if (_isLocked || stageWidth <= 0) return;
    if (!_isLandscape) {
      final nextOffset = (_dragToPipOffset + details.delta.dy).clamp(0.0, 190.0);
      if (nextOffset > 0.0 || _isDraggingToPip) {
        _mutate(() {
          _isDraggingToPip = true;
          _dragToPipOffset = nextOffset;
        });
      }
      return;
    }
    if (_lockEdgeGestures || _activeEdgeGesture == null) return;
    final isBrightness = _activeEdgeGesture == 'brightness';
    final delta = -details.delta.dy / 170.0;
    _mutate(() {
      if (isBrightness) {
        _brightness = (_brightness + delta).clamp(0.05, 1.0);
        _hasAdjustedBrightness = true;
        _showBrightnessHud = true;
        unawaited(DeviceControlsService.setScreenBrightness(_brightness));
      } else {
        _volume = (_volume + delta).clamp(0.0, 1.0);
        _showVolumeHud = true;
        unawaited(DeviceControlsService.setMediaVolume(_volume));
        final vc = _videoController;
        if (vc != null) {
          unawaited(
            vc.setVolume(
              DeviceControlsService.isAndroid
                  ? (_volume > 0.01 ? 1.0 : 0.0)
                  : _volume,
            ),
          );
        }
      }
    });
    _gestureHudTimer?.cancel();
    _gestureHudTimer = Timer(const Duration(milliseconds: 1100), () {
      _mutate(() {
        _showBrightnessHud = false;
        _showVolumeHud = false;
      });
    });
  }

  void _handleVerticalDragEnd(DragEndDetails details) {
    _activeEdgeGesture = null;
    if (_isLandscape || !_isDraggingToPip) return;
    final velocity = details.primaryVelocity ?? 0.0;
    if (_dragToPipOffset >= 78.0 || velocity >= 580.0) {
      _enterFloatingPip();
      return;
    }
    _mutate(() {
      _isDraggingToPip = false;
      _dragToPipOffset = 0.0;
    });
  }

  void _handleVerticalDragCancel() {
    _activeEdgeGesture = null;
    if (!_isDraggingToPip && _dragToPipOffset == 0.0) return;
    _mutate(() {
      _isDraggingToPip = false;
      _dragToPipOffset = 0.0;
    });
  }

  Future<void> _openPlayerSettings() async {
    HapticFeedback.lightImpact();
    final qualities =
        _activeStreamData?.qualities ?? const <StreamQualityOption>[];
    final action = await showPlayerSettingsSheet(
      context,
      qualityLabel: _selectedQuality.isNotEmpty
          ? _selectedQuality
          : (qualities.isNotEmpty ? qualities.first.label : 'Auto'),
      speedLabel: _formatSpeedLabel(_playbackSpeed),
      hasQualities: qualities.isNotEmpty,
      gestureLocked: _lockEdgeGestures,
    );
    if (action == null || !mounted) return;
    switch (action) {
      case PlayerSettingsAction.quality:
      case PlayerSettingsAction.server:
        await _openQualitySheet();
      case PlayerSettingsAction.speed:
        await _openSpeedSheet();
      case PlayerSettingsAction.toggleGestureLock:
        _toggleEdgeGestureLock();
      case PlayerSettingsAction.pip:
        _enterFloatingPip();
      case PlayerSettingsAction.systemPip:
        await _enterOutOfAppSystemPip();
      case PlayerSettingsAction.fullscreen:
        _toggleFullscreen();
    }
  }

  Future<void> _openServerSheet() async {
    final data = _activeStreamData;
    final servers = data?.servers ?? const <StreamServerOption>[];
    if (data == null || servers.isEmpty) return;
    HapticFeedback.lightImpact();
    final selected = await showStreamServerSheet(
      context,
      servers: servers,
      currentServerId: _currentServer().id,
    );
    if (selected == null || !mounted || selected.id == _selectedServerId) return;
    final previousId = _selectedServerId;
    _mutate(() {
      _selectedServerId = selected.id;
      _streamErrorMessage = null;
      _isSwitchingResolution = true;
    });
    final switched = data.isDemoFallback
        ? true
        : await _bindStreamData(data, forceReload: true, seamlessHotSwap: true);
    if (!mounted) return;
    _mutate(() {
      _isSwitchingResolution = false;
      if (!switched) _selectedServerId = previousId;
    });
    if (!switched) {
      showOmnimeToast(
        context,
        message: 'Server tidak merespons',
        subtitle: 'Pemutaran tetap memakai server sebelumnya.',
        icon: LucideIcons.circle_alert,
        tone: OmnimeToastTone.warning,
      );
    }
  }

  Future<void> _openSpeedSheet() async {
    HapticFeedback.lightImpact();
    final chosen = await showPlaybackSpeedSheet(
      context,
      currentSpeed: _playbackSpeed,
    );
    if (chosen == null || !mounted) return;
    _mutate(() => _playbackSpeed = chosen);
    final vc = _videoController;
    if (vc != null) {
      unawaited(vc.setPlaybackSpeed(chosen));
    }
    showOmnimeToast(
      context,
      message: 'Kecepatan putar ${_formatSpeedLabel(chosen)}',
      icon: LucideIcons.gauge,
    );
  }

  Future<void> _openQualitySheet() async {
    HapticFeedback.lightImpact();
    final qualities =
        _activeStreamData?.qualities ?? const <StreamQualityOption>[];
    final chosen = await showVideoQualitySheet(
      context,
      qualities: qualities,
      currentQualityLabel: _selectedQuality,
    );
    if (chosen != null && mounted) {
      await _switchQuality(chosen);
    }
  }

  void _enterFloatingPip() {
    if (_handedOffToPip || !mounted) return;
    HapticFeedback.lightImpact();
    // Cancel any in-flight resolution hot-swap so it cannot dual-play or dispose the handed-off controller.
    _pendingSwapToken++;
    final detail = _resolvedDetail();
    final epThumb = _episodeThumbForCurrent(detail);
    // Detach live controller before mounting FloatingPipOverlay and pop on the
    // next frame so active drag teardown never triggers `_dependents.isEmpty`.
    final handoffController = _videoController;
    final wasPlaying = handoffController != null
        ? handoffController.value.isPlaying
        : _isPlaying;
    if (handoffController != null) {
      handoffController.removeListener(_onVideoControllerTick);
    }

    _mutate(() {
      _handedOffToPip = true;
      _isDraggingToPip = false;
      _dragToPipOffset = 0.0;
      _videoController = null;
    });

    final session = FloatingPipSession(
      animeId: detail.id,
      animeTitle: detail.title,
      episodeNumber: _currentEpisodeNumber,
      episodeId: _currentEpisodeId,
      posterUrl: detail.posterUrl,
      bannerUrl: epThumb ?? detail.bannerUrl,
      assetBanner: detail.assetBanner,
      assetPoster: detail.assetPoster,
      positionSeconds: _position.inSeconds,
      durationSeconds: _duration.inSeconds,
      isPlaying: wasPlaying,
      qualityLabel: _selectedQuality,
      serverShortLabel: _currentServer().shortLabel,
      seedItem: widget.args.seedItem ?? detail.toAnimeItem(),
      detail: detail,
      localFilePath: widget.args.localFilePath,
    );

    _restorePortraitOrientation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(floatingPipProvider.notifier).enterPip(
            session,
            controller: handoffController,
          );
      if (!mounted) return;
      final router = GoRouter.maybeOf(context);
      if (router != null && router.canPop()) {
        router.pop();
      } else {
        Navigator.of(context).maybePop();
      }
    });
  }

  void _persistProgressToFirestore({
    bool force = false,
    bool fromDispose = false,
  }) {
    final sec = _position.inSeconds;
    if (!force && (sec - _lastSyncedSecond).abs() < 15) return;
    if (sec < 5) return;

    final String? uid;
    final UserProfileRepository? repo;
    final AnimeDetail? detail;
    if (mounted && !fromDispose) {
      uid = ref.read(authStateProvider).value?.uid ??
          ref.read(authServiceProvider).currentUser?.uid;
      repo = ref.read(userProfileRepositoryProvider);
      detail = _resolvedDetail();
    } else {
      uid = _cachedUid;
      repo = _cachedProfileRepo;
      detail = _cachedDetail;
    }
    if (uid == null || uid.isEmpty || repo == null || detail == null) return;

    _lastSyncedSecond = sec;
    final totalSec = _duration.inSeconds > 0 ? _duration.inSeconds : 1440;

    var earnedMinutes = _pendingWatchedSeconds ~/ 60;
    if (earnedMinutes > 0) {
      _pendingWatchedSeconds -= earnedMinutes * 60;
    } else if (fromDispose && _pendingWatchedSeconds >= 30) {
      earnedMinutes = 1;
      _pendingWatchedSeconds = 0;
    }
    _syncedSessionMinutes += earnedMinutes;

    if (!_recordedCompletion && totalSec > 60 && sec / totalSec >= 0.92) {
      _recordedCompletion = true;
      final fullEpMinutes = (totalSec / 60).round().clamp(1, 180);
      final remainingMinutes = (fullEpMinutes - _syncedSessionMinutes).clamp(0, 180);
      _syncedSessionMinutes += remainingMinutes;
      unawaited(
        repo.recordCompletedEpisode(
          uid: uid,
          animeId: detail.id,
          title: detail.title,
          posterUrl: detail.posterUrl,
          episodeNumber: _currentEpisodeNumber,
          episodeLabel: 'Episode $_currentEpisodeNumber',
          watchedMinutes: remainingMinutes,
        ),
      );
      return;
    }

    unawaited(
      repo.saveWatchProgress(
        uid: uid,
        entry: WatchProgressEntry(
          animeId: detail.id,
          title: detail.title,
          posterUrl: detail.posterUrl,
          bannerUrl: detail.bannerUrl,
          episodeNumber: _currentEpisodeNumber,
          episodeLabel: 'EP $_currentEpisodeNumber',
          positionSeconds: sec,
          durationSeconds: totalSec,
          updatedAt: DateTime.now(),
        ),
        deltaWatchedMinutes: earnedMinutes,
      ),
    );
  }

  Future<void> _handleToggleSave(AnimeDetail detail) async {
    HapticFeedback.selectionClick();
    final user = ref.read(authStateProvider).value ??
        ref.read(authServiceProvider).currentUser;
    if (user == null) {
      showOmnimeToast(
        context,
        message: 'Masuk dengan Google dulu',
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
        showOmnimeToast(
          context,
          message: saved
              ? 'Disimpan ke Daftar Tersimpan'
              : 'Dihapus dari Daftar Tersimpan',
          subtitle: detail.title,
          tone: saved ? OmnimeToastTone.success : OmnimeToastTone.info,
          icon: saved ? LucideIcons.bookmark_check : LucideIcons.bookmark,
        );
      }
    } catch (_) {}
  }
}
