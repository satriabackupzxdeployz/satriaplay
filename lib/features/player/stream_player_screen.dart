import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../app.dart';
import '../../core/auth/auth_service.dart';
import '../../core/data/user_profile_repository.dart';
import '../../core/models/anime_detail_models.dart';
import '../../core/models/anime_models.dart';
import '../../core/models/user_profile_models.dart';
import '../../core/network/network_status_provider.dart';
import '../../core/security/network_security_guard.dart';
import '../../core/services/device_controls_service.dart';
import '../../core/services/system_notification_service.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/theme/omnime_theme.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_offline_banner.dart';
import '../../core/widgets/omnime_refresh_pill.dart';
import '../../core/widgets/omnime_toast.dart';
import '../detail/anime_detail_screen.dart';
import '../detail/providers/anime_detail_provider.dart';
import '../downloads/models/download_item.dart';
import '../downloads/providers/downloads_providers.dart';
import '../downloads/widgets/download_episode_sheet.dart';
import '../home/providers/home_providers.dart';
import '../profile/providers/profile_providers.dart';
import '../settings/providers/settings_providers.dart';
import 'models/stream_models.dart';
import 'providers/player_providers.dart';
import 'widgets/player_episode_cards.dart';
import 'widgets/player_overlays.dart';
import 'widgets/player_stage_controls.dart';
import 'widgets/player_stage_huds.dart';

part 'parts/stream_player_engine.dart';
part 'parts/stream_player_controls.dart';
part 'parts/stream_player_portrait_body.dart';
part 'parts/stream_player_stage.dart';

/// Opens [StreamPlayerScreen] via GoRouter when available, falling back to Navigator.
Future<void> openStreamPlayer(
  BuildContext context,
  StreamPlayerArgs args,
) {
  if (args.animeId.trim().isEmpty) return Future<void>.value();
  HapticFeedback.lightImpact();
  final epNum = args.episodeNumber > 0 ? args.episodeNumber : 1;
  final normalizedArgs = epNum == args.episodeNumber
      ? args
      : StreamPlayerArgs(
          animeId: args.animeId,
          animeTitle: args.animeTitle,
          episodeNumber: epNum,
          episodeId: args.episodeId,
          seedItem: args.seedItem,
          detail: args.detail,
          initialPositionSeconds: args.initialPositionSeconds,
          startLandscape: args.startLandscape,
          localFilePath: args.localFilePath,
          adoptedController: args.adoptedController,
        );
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    return router.push<void>(
      '/watch/${Uri.encodeComponent(normalizedArgs.animeId)}?ep=$epNum',
      extra: normalizedArgs,
    );
  }
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => StreamPlayerScreen(args: normalizedArgs),
    ),
  );
}

/// Resumes playback directly from a saved [WatchProgressEntry].
Future<void> openWatchEntry(
  BuildContext context,
  WatchProgressEntry entry,
) {
  final epNum = entry.episodeNumber > 0 ? entry.episodeNumber : 1;
  return openStreamPlayer(
    context,
    StreamPlayerArgs(
      animeId: entry.animeId,
      animeTitle: entry.title,
      episodeNumber: epNum,
      initialPositionSeconds: entry.positionSeconds,
      seedItem: AnimeItem(
        id: entry.animeId,
        title: entry.title,
        posterUrl: entry.posterUrl,
        bannerUrl: entry.bannerUrl,
        currentEpisode: epNum,
      ),
    ),
  );
}

/// Opens [StreamPlayerScreen] for [item], resuming [continueList] progress when present.
Future<void> openAnimePlayback(
  BuildContext context,
  AnimeItem item, {
  List<WatchProgressEntry> continueList = const <WatchProgressEntry>[],
  int? explicitEpisodeNumber,
}) {
  final saved = continueList
      .where((e) => e.animeId == item.id)
      .cast<WatchProgressEntry?>()
      .firstOrNull;
  if (explicitEpisodeNumber != null && explicitEpisodeNumber > 0) {
    final posSec = (saved != null && saved.episodeNumber == explicitEpisodeNumber)
        ? saved.positionSeconds
        : 0;
    return openStreamPlayer(
      context,
      StreamPlayerArgs(
        animeId: item.id,
        animeTitle: item.title,
        episodeNumber: explicitEpisodeNumber,
        initialPositionSeconds: posSec,
        seedItem: item,
      ),
    );
  }
  if (saved != null) {
    return openWatchEntry(context, saved);
  }
  return openStreamPlayer(
    context,
    StreamPlayerArgs(
      animeId: item.id,
      animeTitle: item.title,
      episodeNumber: 1,
      seedItem: item,
    ),
  );
}

class StreamPlayerScreen extends ConsumerStatefulWidget {
  const StreamPlayerScreen({
    super.key,
    required this.args,
  });

  final StreamPlayerArgs args;

  @override
  ConsumerState<StreamPlayerScreen> createState() => _StreamPlayerScreenState();
}

class _StreamPlayerScreenState extends ConsumerState<StreamPlayerScreen>
    with RouteAware {
  static const double _refreshTriggerOffset = 68.0;
  bool _isRouteCovered = false;
  ModalRoute<void>? _subscribedRoute;

  late int _currentEpisodeNumber;
  late String _currentEpisodeId;
  bool _isLandscape = false;
  bool _controlsVisible = true;
  bool _isLocked = false;
  bool _showLockPrompt = false;
  bool _showLandscapeDrawer = false;
  bool _sortNewestFirst = false;
  int? _selectedEpisodeRangeIndex;

  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);
  final ScrollController _episodeStripController = ScrollController();
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;
  int? _lastCenteredEpisodeNumber;

  /// Episode ids whose stream URL was already warmed ahead of playback, so
  /// pressing "next episode" (or auto-next) resolves from cache instead of a
  /// cold 6s backend scrape.
  final Set<String> _prefetchedStreamIds = <String>{};

  VideoPlayerController? _videoController;
  WebViewController? _webViewController;
  bool _usingWebEmbed = false;
  bool _playingOfflineFile = false;
  bool _didSuppressOfflineBanner = false;
  StateController<int>? _offlineBannerCountNotifier;
  bool _isPlaying = true;
  bool _isBuffering = false;
  Duration _position = Duration.zero;
  Duration _duration = const Duration(seconds: 1634);
  Duration _buffered = const Duration(seconds: 620);
  double _playbackSpeed = 1.0;

  String _selectedQuality = '';
  String _selectedServerId = '';
  bool _hasManualQualitySelection = false;
  EpisodeStreamData? _activeStreamData;
  String? _loadedStreamKey;

  bool _isSwitchingResolution = false;
  String _switchFromQuality = '1080p';
  StreamQualityOption? _switchTargetQuality;
  String? _resolutionToastMessage;

  String? _streamErrorMessage;

  bool _autoNextDismissed = false;
  int _autoNextCountdown = 5;
  Timer? _autoNextTimer;

  double _brightness = 1.0;
  double _volume = 0.80;
  bool _hasAdjustedBrightness = false;
  bool _lockEdgeGestures = false;
  String? _activeEdgeGesture;
  bool _showBrightnessHud = false;
  bool _showVolumeHud = false;
  Timer? _gestureHudTimer;

  bool _showDoubleTapRipple = false;
  bool _doubleTapForward = true;
  int _doubleTapAccumulatedSec = 0;
  int _doubleTapNonce = 0;
  Timer? _doubleTapTimer;
  bool _hasAdoptedController = false;
  bool _handedOffToPip = false;
  String? _lastNativePipSignature;
  StreamSubscription<String>? _pipActionSub;

  Timer? _controlsHideTimer;
  Timer? _demoClockTimer;
  Timer? _resolutionToastTimer;
  Timer? _lockPromptTimer;
  Timer? _bufferStallTimer;
  final Set<String> _failedMirrorIds = <String>{};
  bool _autoSwitchingMirror = false;
  double _dragToPipOffset = 0.0;
  bool _isDraggingToPip = false;
  int _lastSyncedSecond = -999;
  bool _recordedCompletion = false;
  DateTime? _lastWatchTickAt;
  int _pendingWatchedSeconds = 0;
  int _syncedSessionMinutes = 0;
  int _videoSurfaceVersion = 0;
  int _pendingSwapToken = 0;
  UserProfileRepository? _cachedProfileRepo;
  String? _cachedUid;
  AnimeDetail? _cachedDetail;

  AnimeDetailArgs get _detailArgs => AnimeDetailArgs(
        animeId: widget.args.animeId,
        seedItem: widget.args.seedItem,
      );

  void _mutate(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }

  @override
  void initState() {
    super.initState();
    _currentEpisodeNumber =
        widget.args.episodeNumber > 0 ? widget.args.episodeNumber : 1;
    _currentEpisodeId = (widget.args.episodeId?.trim().isNotEmpty == true)
        ? widget.args.episodeId!.trim()
        : '${widget.args.animeId}-ep-$_currentEpisodeNumber';
    _position = Duration(
      seconds: widget.args.initialPositionSeconds > 0
          ? widget.args.initialPositionSeconds
          : 0,
    );
    _isLandscape = widget.args.startLandscape;

    final adopted = widget.args.adoptedController;
    if (adopted != null && adopted.value.isInitialized) {
      _videoController = adopted;
      _hasAdoptedController = true;
      _position = adopted.value.position;
      if (adopted.value.duration > Duration.zero) {
        _duration = adopted.value.duration;
      }
      _isPlaying = adopted.value.isPlaying;
      _isBuffering = adopted.value.isBuffering;
      adopted.addListener(_onVideoControllerTick);
    }

    DeviceControlsService.inSystemPipMode.addListener(_handleSystemPipChange);
    SystemNotificationService.setPipActionHandler(
      DeviceControlsService.dispatchPipAction,
    );
    _pipActionSub =
        DeviceControlsService.pipActions.listen(_handleNativePipAction);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(floatingPipProvider.notifier).closePip(clearSystemPip: false);
      if (_isLandscape) {
        _applyLandscapeOrientation();
      } else {
        _restorePortraitOrientation();
      }
      unawaited(_initDeviceHardwareControls());
      unawaited(_tryStartOfflinePlayback());
    });

    _scheduleControlsAutoHide();
    _startDemoFallbackTicker();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _subscribedRoute) {
      if (_subscribedRoute != null) {
        omnimeRouteObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      omnimeRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    // Another route (e.g. /downloads from a notification tap, or /anime detail)
    // was pushed above this player: immediately pause audio/video and disable
    // native auto-PiP so leaving the app from that screen never enters PiP.
    _isRouteCovered = true;
    final vc = _videoController;
    if (vc != null && vc.value.isPlaying) {
      unawaited(vc.pause());
    }
    if (mounted && _isPlaying) {
      setState(() => _isPlaying = false);
    }
    if (_isLandscape) {
      _isLandscape = false;
      _restorePortraitOrientation();
    }
    _lastNativePipSignature = null;
    unawaited(
      DeviceControlsService.setPipState(
        enabled: false,
        inAppFloating: false,
      ),
    );
    unawaited(SystemNotificationService.cancelPipNotification());
  }

  @override
  void didPopNext() {
    _isRouteCovered = false;
    _lastNativePipSignature = null;
  }

  @override
  void dispose() {
    omnimeRouteObserver.unsubscribe(this);
    _subscribedRoute = null;
    if (_didSuppressOfflineBanner) {
      _didSuppressOfflineBanner = false;
      final notifier = _offlineBannerCountNotifier;
      if (notifier != null) {
        Future.microtask(() {
          if (notifier.state > 0) {
            notifier.state = notifier.state - 1;
          }
        });
      }
    }
    DeviceControlsService.inSystemPipMode.removeListener(_handleSystemPipChange);
    _pipActionSub?.cancel();
    _controlsHideTimer?.cancel();
    _demoClockTimer?.cancel();
    _resolutionToastTimer?.cancel();
    _lockPromptTimer?.cancel();
    _autoNextTimer?.cancel();
    _gestureHudTimer?.cancel();
    _doubleTapTimer?.cancel();
    _bufferStallTimer?.cancel();
    _pullOffset.dispose();
    _episodeStripController.dispose();
    _persistProgressToFirestore(force: true, fromDispose: true);
    _disposeVideoController();
    _disposeWebViewController();
    _restorePortraitOrientation();
    if (_hasAdjustedBrightness) {
      unawaited(DeviceControlsService.setScreenBrightness(null));
    }
    if (!_handedOffToPip) {
      unawaited(
        DeviceControlsService.setPipState(
          enabled: false,
          inAppFloating: false,
        ),
      );
      unawaited(SystemNotificationService.cancelPipNotification());
    }
    super.dispose();
  }

  void _disposeVideoController() {
    final old = _videoController;
    _videoController = null;
    if (old != null) {
      old.removeListener(_onVideoControllerTick);
      unawaited(old.dispose());
    }
  }

  void _disposeWebViewController() {
    final old = _webViewController;
    _webViewController = null;
    _usingWebEmbed = false;
    if (old != null) {
      unawaited(old.loadRequest(Uri.parse('about:blank')));
    }
  }

  AnimeDetail _resolvedDetail() {
    final asyncDetail = ref.read(animeDetailProvider(_detailArgs)).valueOrNull;
    if (asyncDetail != null) return asyncDetail;
    if (widget.args.detail != null) return widget.args.detail!;
    if (widget.args.seedItem != null) {
      return AnimeDetail.fromSeedItem(widget.args.seedItem!);
    }
    return AnimeDetail.seedFallback(widget.args.animeId);
  }

  String? _resolveOfflineMp4Path() {
    if (kIsWeb) return null;
    if (_currentEpisodeNumber == widget.args.episodeNumber) {
      final argPath = widget.args.localFilePath?.trim();
      if (argPath != null && argPath.toLowerCase().endsWith('.mp4')) {
        return argPath;
      }
    }
    final downloads = ref.read(downloadsProvider);
    for (final dl in downloads) {
      if (dl.animeId == widget.args.animeId &&
          dl.episodeNumber == _currentEpisodeNumber &&
          dl.status == DownloadStatus.completed) {
        final p = dl.localFilePath?.trim();
        if (p != null && p.toLowerCase().endsWith('.mp4')) {
          return p;
        }
      }
    }
    return null;
  }

  DownloadItem? _currentOfflineDownloadItem() {
    final downloads = ref.read(downloadsProvider);
    for (final dl in downloads) {
      if (dl.animeId == widget.args.animeId &&
          dl.episodeNumber == _currentEpisodeNumber &&
          dl.status == DownloadStatus.completed) {
        final p = dl.localFilePath?.trim();
        if (p != null && p.toLowerCase().endsWith('.mp4')) {
          return dl;
        }
      }
    }
    return null;
  }

  Future<void> _tryStartOfflinePlayback() async {
    if (_hasAdoptedController) return;
    final path = _resolveOfflineMp4Path();
    if (path == null) return;
    final file = File(path);
    if (!await file.exists()) return;
    if (!mounted) return;
    final offlineDl = _currentOfflineDownloadItem();
    final dlQuality = offlineDl != null
        ? (EpisodeStreamData.normalizeQualityLabel(offlineDl.qualityLabel) ??
            offlineDl.qualityLabel)
        : '';
    _playingOfflineFile = true;
    if (dlQuality.isNotEmpty) {
      _selectedQuality = dlQuality;
    }
    _streamErrorMessage = null;
    if (!_didSuppressOfflineBanner) {
      _didSuppressOfflineBanner = true;
      _offlineBannerCountNotifier ??=
          ref.read(suppressOfflineBannerCountProvider.notifier);
      _offlineBannerCountNotifier!.state =
          _offlineBannerCountNotifier!.state + 1;
    }
    await _initializeNativeVideo(
      file: file,
      seekTo: _position,
    );
  }

  String _formatSpeedLabel(double s) {
    if (s == s.roundToDouble()) return '${s.toInt()}x';
    return '${s}x';
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appSettingsProvider);
    ref.listen<bool>(isNetworkSecurityBlockedProvider, (prev, blocked) {
      if (blocked) {
        final vc = _videoController;
        if (vc != null && vc.value.isPlaying) {
          unawaited(vc.pause());
        }
        final web = _webViewController;
        if (web != null && _usingWebEmbed) {
          unawaited(web.loadRequest(Uri.parse('about:blank')));
        }
        if (mounted && (_isPlaying || _usingWebEmbed)) {
          setState(() {
            _isPlaying = false;
            _usingWebEmbed = false;
          });
        }
      }
    });
    ref.listen<AppSettingsState>(appSettingsProvider, (prev, next) {
      if (!next.autoNextEpisode && _autoNextTimer != null) {
        _autoNextTimer?.cancel();
        _autoNextTimer = null;
        if (mounted) {
          setState(() {});
        }
      }
      final streamData = _activeStreamData;
      if (prev?.defaultQuality != next.defaultQuality &&
          !_hasManualQualitySelection &&
          streamData != null) {
        final targetLabel = EpisodeStreamData.pickPreferredQualityLabel(
          streamData.qualities,
          preferredHeight: next.defaultQuality.targetHeight,
        );
        if (targetLabel.isNotEmpty && targetLabel != _selectedQuality) {
          _selectedQuality = '';
          _selectedServerId = '';
          unawaited(_bindStreamData(streamData));
        }
      }
    });

    final detailAsync = ref.watch(animeDetailProvider(_detailArgs));
    final detail = detailAsync.valueOrNull ??
        widget.args.detail ??
        (widget.args.seedItem != null
            ? AnimeDetail.fromSeedItem(widget.args.seedItem!)
            : AnimeDetail.seedFallback(widget.args.animeId));

    _cachedDetail = detail;
    _cachedProfileRepo = ref.read(userProfileRepositoryProvider);
    _cachedUid = ref.read(authStateProvider).value?.uid ??
        ref.read(authServiceProvider).currentUser?.uid;

    if (detail.episodes.isNotEmpty) {
      final matching = detail.episodes
          .where((e) => e.episodeNumber == _currentEpisodeNumber)
          .cast<AnimeEpisode?>()
          .firstOrNull;
      if (matching != null &&
          matching.episodeId.trim().isNotEmpty &&
          _currentEpisodeId == '${widget.args.animeId}-ep-$_currentEpisodeNumber') {
        _currentEpisodeId = matching.episodeId.trim();
      }
    }

    final offlineMp4Path = _resolveOfflineMp4Path();
    final streamArgs = EpisodeStreamArgs(
      episodeId: _currentEpisodeId,
      animeTitle: detail.title,
      episodeNumber: _currentEpisodeNumber,
    );
    final streamAsync = ref.watch(episodeStreamProvider(streamArgs));

    if (_playingOfflineFile) {
      // Silently cache online stream metadata in the background when connected
      // so the user can switch to higher online qualities without refreshing.
      streamAsync.whenOrNull(
        data: (streamData) {
          if (!streamData.isDemoFallback && _activeStreamData != streamData) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _activeStreamData != streamData) {
                setState(() => _activeStreamData = streamData);
              }
            });
          }
        },
      );
    } else if (offlineMp4Path == null) {
      streamAsync.whenOrNull(
        data: (streamData) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_playingOfflineFile) {
              unawaited(_bindStreamData(streamData));
            }
          });
        },
        error: (_, _) {
          if (_streamErrorMessage == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted &&
                  !_playingOfflineFile &&
                  _streamErrorMessage == null) {
                final offline = ref.read(isOfflineProvider);
                setState(() {
                  _streamErrorMessage = offline
                      ? 'Anda tidak terhubung ke internet. Periksa Wi-Fi atau data seluler lalu ketuk Muat Ulang.'
                      : 'Koneksi stream terputus. Ketuk Muat Ulang untuk lanjut di ${formatPlayerClock(_position)}.';
                });
              }
            });
          }
        },
      );
    }

    final isSaved = ref.watch(isAnimeSavedProvider(detail.id));
    final prevEp = _findAdjacentEpisode(detail, delta: -1);
    final nextEp = _findAdjacentEpisode(detail, delta: 1);
    _syncNativePipState(detail);

    if (DeviceControlsService.inSystemPipMode.value) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: _buildVideoStage(
              detail: detail,
              streamAsync: streamAsync,
              prevEp: prevEp,
              nextEp: nextEp,
              isLandscape: true,
              topInset: 0,
              inSystemPip: true,
            ),
          ),
        ),
      );
    }

    if (_isLandscape) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _isLandscape) {
            _toggleFullscreen();
          }
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: _buildVideoStage(
            detail: detail,
            streamAsync: streamAsync,
            prevEp: prevEp,
            nextEp: nextEp,
            isLandscape: true,
            topInset: 0,
          ),
        ),
      );
    }

    final screenSize = MediaQuery.of(context).size;
    final screenWidth = screenSize.width;
    final screenHeight = screenSize.height;
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final rawPortraitStageHeight = (screenWidth * 9 / 16) + topInset;
    // Clamp stage height during the 1-frame rotation transition back from landscape.
    final maxSafeStageHeight =
        (screenHeight * 0.54).clamp(112.0, screenHeight);
    final portraitStageHeight = rawPortraitStageHeight > maxSafeStageHeight
        ? maxSafeStageHeight
        : rawPortraitStageHeight;
    final sortedEpisodes = List<AnimeEpisode>.from(detail.episodes)
      ..sort(
        (a, b) => _sortNewestFirst
            ? b.episodeNumber.compareTo(a.episodeNumber)
            : a.episodeNumber.compareTo(b.episodeNumber),
      );

    if (sortedEpisodes.isNotEmpty &&
        _lastCenteredEpisodeNumber != _currentEpisodeNumber) {
      _lastCenteredEpisodeNumber = _currentEpisodeNumber;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollEpisodeStripToActive(sortedEpisodes);
      });
    }

    final effectiveStream = streamAsync.valueOrNull ?? _activeStreamData;
    final qualities =
        effectiveStream?.qualities ?? const <StreamQualityOption>[];
    final activeQualityForDock = _selectedQuality.isNotEmpty
        ? _selectedQuality
        : (qualities.isNotEmpty ? qualities.first.label : '');

    final dragProgress = (_dragToPipOffset / 120.0).clamp(0.0, 1.0);
    final readyForPip = _dragToPipOffset >= 78.0;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _restorePortraitOrientation();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: AnimatedContainer(
          duration: _isDraggingToPip
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _dragToPipOffset, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(dragProgress * 26.0),
            ),
            child: ColoredBox(
              color: OmnimeColors.obsidian,
              child: Stack(
                children: [
                  Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: portraitStageHeight,
                        child: _buildVideoStage(
                          detail: detail,
                          streamAsync: streamAsync,
                          prevEp: prevEp,
                          nextEp: nextEp,
                          isLandscape: false,
                          topInset: topInset,
                        ),
                      ),
                      Expanded(
                        child: Opacity(
                          opacity:
                              (1.0 - dragProgress * 0.55).clamp(0.35, 1.0),
                          child: _buildPortraitScrollBody(
                            detail: detail,
                            streamAsync: streamAsync,
                            isSaved: isSaved,
                            sortedEpisodes: sortedEpisodes,
                            qualities: qualities,
                            activeQualityForDock: activeQualityForDock,
                            bottomInset: bottomInset,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_dragToPipOffset > 12)
                    Positioned(
                      top: topInset + 10,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: readyForPip
                                  ? OmnimeColors.primaryBlue
                                      .withValues(alpha: 0.92)
                                  : const Color(0xD9101420),
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(
                                color: Colors.white.withValues(
                                  alpha: readyForPip ? 0.30 : 0.16,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  readyForPip
                                      ? LucideIcons.picture_in_picture_2
                                      : LucideIcons.chevron_down,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  readyForPip
                                      ? 'Lepas untuk Mode Popup'
                                      : 'Tarik ke bawah untuk Mode Popup',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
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
  }
}
