import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/data/home_cache_store.dart';
import '../../../core/services/device_controls_service.dart';
import '../../../core/services/system_notification_service.dart';
import '../../home/providers/home_providers.dart';
import '../models/stream_models.dart';

/// In-memory 10-minute cache for resolved `/anime/episode` streams so
/// returning from Floating PiP or revisiting an episode skips the 5s backend scrape.
abstract final class EpisodeStreamCacheStore {
  static const Duration _ttl = Duration(minutes: 10);
  static final Map<String, CachedPayload<EpisodeStreamData>> _cache =
      <String, CachedPayload<EpisodeStreamData>>{};

  static EpisodeStreamData? readFresh(String episodeId) {
    final hit = _cache[episodeId.trim()];
    if (hit == null || !hit.isFresh(_ttl)) return null;
    return hit.data;
  }

  static void write(EpisodeStreamData data) {
    final key = data.episodeId.trim();
    if (key.isEmpty || data.isDemoFallback || !data.hasPlayableStream) return;
    _cache[key] = CachedPayload<EpisodeStreamData>(
      data: data,
      savedAt: DateTime.now(),
    );
  }

  static void invalidate(String episodeId) {
    _cache.remove(episodeId.trim());
  }
}

class EpisodeStreamArgs {
  const EpisodeStreamArgs({
    required this.episodeId,
    required this.animeTitle,
    required this.episodeNumber,
  });

  final String episodeId;
  final String animeTitle;
  final int episodeNumber;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EpisodeStreamArgs &&
          other.episodeId == episodeId &&
          other.episodeNumber == episodeNumber;

  @override
  int get hashCode => Object.hash(episodeId, episodeNumber);
}

final episodeStreamProvider = FutureProvider.autoDispose
    .family<EpisodeStreamData, EpisodeStreamArgs>((ref, arg) async {
  final user = ref.read(authStateProvider).value ??
      ref.read(authServiceProvider).currentUser;

  if (user == null || arg.episodeId.trim().isEmpty) {
    return EpisodeStreamData.demoFallback(
      episodeId: arg.episodeId.isNotEmpty
          ? arg.episodeId
          : 'demo-ep-${arg.episodeNumber}',
      title: arg.animeTitle,
      episodeNumber: arg.episodeNumber,
    );
  }

  final cached = EpisodeStreamCacheStore.readFresh(arg.episodeId);
  if (cached != null) return cached;

  final repo = ref.read(omnifyRepositoryProvider);
  final live = await repo.fetchEpisodeStream(
    arg.episodeId,
    fallbackTitle: arg.animeTitle,
    fallbackEpisodeNumber: arg.episodeNumber,
  );
  EpisodeStreamCacheStore.write(live);
  return live;
});

/// Manages the global in-app draggable Floating PiP mini-player (`08b / Mode Popup`)
/// across all screens, owning the handed-off live `VideoPlayerController` so
/// video & audio continue seamlessly without freezing or rebuffering.
class FloatingPipNotifier extends StateNotifier<FloatingPipSession?> {
  FloatingPipNotifier() : super(null);

  Timer? _ticker;
  VideoPlayerController? _liveController;

  VideoPlayerController? get liveController => _liveController;

  void enterPip(
    FloatingPipSession session, {
    VideoPlayerController? controller,
  }) {
    final prev = _liveController;
    if (prev != null && !identical(prev, controller)) {
      prev.removeListener(_onLiveControllerTick);
      unawaited(prev.dispose());
    }
    _liveController = controller;
    state = session;

    if (controller != null) {
      _ticker?.cancel();
      _ticker = null;
      controller.removeListener(_onLiveControllerTick);
      controller.addListener(_onLiveControllerTick);
      if (session.isPlaying && !controller.value.isPlaying) {
        unawaited(controller.play());
      }
    } else {
      _syncTicker();
    }

    unawaited(_syncSystemPipAndNotification(session, requestPerm: true));
  }

  Future<void> _syncSystemPipAndNotification(
    FloatingPipSession session, {
    bool requestPerm = false,
  }) async {
    await DeviceControlsService.setPipState(
      enabled: session.isPlaying,
      inAppFloating: true,
      animeId: session.animeId,
      animeTitle: session.animeTitle,
      episodeNumber: session.episodeNumber,
      isPlaying: session.isPlaying,
      posterUrl: session.posterUrl,
      bannerUrl: session.bannerUrl,
    );
    if (requestPerm) {
      await SystemNotificationService.ensurePermission();
    }
    await SystemNotificationService.showPipNotification(
      animeId: session.animeId,
      animeTitle: session.animeTitle,
      episodeNumber: session.episodeNumber,
      isPlaying: session.isPlaying,
      posterUrl: session.posterUrl,
      bannerUrl: session.bannerUrl,
    );
  }

  void _onLiveControllerTick() {
    final vc = _liveController;
    final current = state;
    if (vc == null || current == null) return;
    final val = vc.value;
    final nextPos = val.position.inSeconds;
    final nextDur = val.duration.inSeconds > 0
        ? val.duration.inSeconds
        : current.durationSeconds;
    final nextPlaying = val.isPlaying;

    if (nextPos != current.positionSeconds ||
        nextDur != current.durationSeconds ||
        nextPlaying != current.isPlaying) {
      state = current.copyWith(
        positionSeconds: nextPos,
        durationSeconds: nextDur,
        isPlaying: nextPlaying,
      );
    }
  }

  void togglePlayPause() {
    final current = state;
    if (current == null) return;
    final vc = _liveController;
    if (vc != null && vc.value.isInitialized) {
      final nextPlaying = !vc.value.isPlaying;
      if (nextPlaying) {
        unawaited(vc.play());
      } else {
        unawaited(vc.pause());
      }
      final updated = current.copyWith(isPlaying: nextPlaying);
      state = updated;
      unawaited(_syncSystemPipAndNotification(updated));
      return;
    }
    final updated = current.copyWith(isPlaying: !current.isPlaying);
    state = updated;
    _syncTicker();
    unawaited(_syncSystemPipAndNotification(updated));
  }

  void pauseIfPlaying() {
    final current = state;
    if (current == null || !current.isPlaying) return;
    final vc = _liveController;
    if (vc != null && vc.value.isInitialized && vc.value.isPlaying) {
      unawaited(vc.pause());
    }
    final updated = current.copyWith(isPlaying: false);
    state = updated;
    _syncTicker();
    unawaited(_syncSystemPipAndNotification(updated));
  }

  void closePip({
    bool disposeController = true,
    bool clearSystemPip = true,
  }) {
    _ticker?.cancel();
    _ticker = null;
    final vc = _liveController;
    _liveController = null;
    if (vc != null) {
      vc.removeListener(_onLiveControllerTick);
      if (disposeController) {
        unawaited(vc.dispose());
      }
    }
    state = null;
    if (clearSystemPip) {
      unawaited(SystemNotificationService.cancelPipNotification());
      unawaited(
        DeviceControlsService.setPipState(
          enabled: false,
          inAppFloating: false,
        ),
      );
      if (DeviceControlsService.inSystemPipMode.value) {
        unawaited(DeviceControlsService.exitSystemPip());
      }
    }
  }

  ({FloatingPipSession session, VideoPlayerController? controller})?
      consumeForExpandWithController() {
    final current = state;
    if (current == null) return null;
    final vc = _liveController;
    // Never call exitSystemPip() / moveTaskToBack() when expanding back to full player!
    closePip(disposeController: false, clearSystemPip: false);
    unawaited(SystemNotificationService.cancelPipNotification());
    unawaited(
      DeviceControlsService.setPipState(
        enabled: true,
        inAppFloating: false,
        animeId: current.animeId,
        animeTitle: current.animeTitle,
        episodeNumber: current.episodeNumber,
        isPlaying: current.isPlaying,
        posterUrl: current.posterUrl,
        bannerUrl: current.bannerUrl,
      ),
    );
    return (session: current, controller: vc);
  }

  FloatingPipSession? consumeForExpand() {
    final current = state;
    closePip(disposeController: true);
    return current;
  }

  void _syncTicker() {
    _ticker?.cancel();
    _ticker = null;
    final current = state;
    if (current == null || !current.isPlaying || _liveController != null) {
      return;
    }
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final active = state;
      if (active == null || !active.isPlaying || _liveController != null) {
        _ticker?.cancel();
        _ticker = null;
        return;
      }
      final nextSec = active.positionSeconds + 1;
      if (nextSec >= active.durationSeconds) {
        state = active.copyWith(
          positionSeconds: active.durationSeconds,
          isPlaying: false,
        );
        _ticker?.cancel();
        _ticker = null;
      } else {
        state = active.copyWith(positionSeconds: nextSec);
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ticker = null;
    final vc = _liveController;
    _liveController = null;
    if (vc != null) {
      vc.removeListener(_onLiveControllerTick);
      unawaited(vc.dispose());
    }
    super.dispose();
  }
}

final floatingPipProvider =
    StateNotifierProvider<FloatingPipNotifier, FloatingPipSession?>(
  (ref) => FloatingPipNotifier(),
);
