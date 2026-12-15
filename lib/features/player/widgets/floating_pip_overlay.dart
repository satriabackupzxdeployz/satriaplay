import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../../app.dart';
import '../../../core/services/device_controls_service.dart';
import '../../../core/services/system_notification_service.dart';
import '../../../core/theme/omnime_colors.dart';
import '../../../core/widgets/liquid_glass.dart';
import '../../../core/widgets/omnime_artwork.dart';
import '../../../core/widgets/omnime_toast.dart';
import '../providers/player_providers.dart';
import '../stream_player_screen.dart';
import 'player_stage_huds.dart';

/// Global draggable 16:9 Floating PiP mini-player (`08b / Mode Popup`) mounted
/// above all routes so video & audio keep playing smoothly across Detail, Search,
/// Home, Schedule, Movies, and Profile.
class FloatingPipOverlay extends ConsumerStatefulWidget {
  const FloatingPipOverlay({super.key});

  @override
  ConsumerState<FloatingPipOverlay> createState() => _FloatingPipOverlayState();
}

class _FloatingPipOverlayState extends ConsumerState<FloatingPipOverlay> {
  static const double _cardWidth = 216.0;
  static const double _cardHeight = 122.0;

  double _rightOffset = 14.0;
  double _bottomOffset = 104.0;
  StreamSubscription<String>? _pipActionSub;

  @override
  void initState() {
    super.initState();
    DeviceControlsService.ensureInitialized();
    SystemNotificationService.setPipActionHandler(
      DeviceControlsService.dispatchPipAction,
    );
    _pipActionSub = DeviceControlsService.pipActions.listen(_handlePipAction);
  }

  @override
  void dispose() {
    _pipActionSub?.cancel();
    super.dispose();
  }

  void _handlePipAction(String action) {
    if (!mounted) return;
    final current = ref.read(floatingPipProvider);
    if (current == null) return;
    switch (action) {
      case 'toggle_play':
        ref.read(floatingPipProvider.notifier).togglePlayPause();
      case 'open':
        _expandBackToPlayer();
      case 'stop':
        ref.read(floatingPipProvider.notifier).closePip();
    }
  }

  Future<void> _enterOutOfAppSystemPip() async {
    HapticFeedback.lightImpact();
    if (!DeviceControlsService.isAndroid) return;
    await SystemNotificationService.ensurePermission();
    final state = await DeviceControlsService.getDeviceState();
    if (!mounted) return;
    if (!state.supportsPip) {
      showOmnimeToast(
        context,
        message: 'Pop-up keluar aplikasi tidak didukung perangkat ini',
        tone: OmnimeToastTone.warning,
        icon: LucideIcons.picture_in_picture_2,
      );
      return;
    }
    if (!state.hasPipPermission) {
      showOmnimeToast(
        context,
        message: 'Izinkan Picture-in-Picture untuk SatriaPlay',
        subtitle: 'Aktifkan izin agar pemutaran tetap tampil di luar aplikasi.',
        tone: OmnimeToastTone.warning,
        icon: LucideIcons.picture_in_picture_2,
      );
      await DeviceControlsService.openPipPermissionSettings();
      return;
    }
    final session = ref.read(floatingPipProvider);
    if (session != null) {
      await DeviceControlsService.setPipState(
        enabled: true,
        inAppFloating: true,
        animeId: session.animeId,
        animeTitle: session.animeTitle,
        episodeNumber: session.episodeNumber,
        isPlaying: session.isPlaying,
        posterUrl: session.posterUrl,
        bannerUrl: session.bannerUrl,
      );
    }
    await DeviceControlsService.enterSystemPip();
  }

  void _expandBackToPlayer() {
    HapticFeedback.lightImpact();
    final handoff =
        ref.read(floatingPipProvider.notifier).consumeForExpandWithController();
    if (handoff == null) return;
    final args = handoff.session.toPlayerArgs(
      adoptedController: handoff.controller,
    );
    final targetPath =
        '/watch/${Uri.encodeComponent(args.animeId)}?ep=${args.episodeNumber}';
    final contextRouter = GoRouter.maybeOf(context);
    if (contextRouter != null) {
      contextRouter.push(targetPath, extra: args);
      return;
    }
    final nav = Navigator.maybeOf(context);
    if (nav != null) {
      nav.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => StreamPlayerScreen(args: args),
        ),
      );
      return;
    }
    // When mounted in MaterialApp.router.builder (above Navigator), use goRouterProvider directly.
    // Run on next microtask/frame if called synchronously during an Activity PiP resize transition.
    final router = ref.read(goRouterProvider);
    router.push(targetPath, extra: args);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(floatingPipProvider);
    if (session == null) return const SizedBox.shrink();

    final liveController =
        ref.read(floatingPipProvider.notifier).liveController;
    final hasLiveVideo =
        liveController != null && liveController.value.isInitialized;

    return ValueListenableBuilder<bool>(
      valueListenable: DeviceControlsService.inSystemPipMode,
      builder: (context, inSystemPip, _) {
        final videoOrBannerSurface = Stack(
          fit: StackFit.expand,
          children: [
            if (hasLiveVideo)
              ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: liveController.value.size.width > 0
                        ? liveController.value.size.width
                        : 1280,
                    height: liveController.value.size.height > 0
                        ? liveController.value.size.height
                        : 720,
                    child: VideoPlayer(liveController),
                  ),
                ),
              )
            else
              OmnimeBlurredVideoBackdrop(
                bannerUrl: session.bannerUrl,
                posterUrl: session.posterUrl,
                assetBanner: session.assetBanner,
                assetPoster: session.assetPoster,
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: inSystemPip ? 0.16 : 0.56),
                    Colors.black.withValues(alpha: 0.10),
                    Colors.black.withValues(alpha: inSystemPip ? 0.58 : 0.78),
                  ],
                ),
              ),
            ),
          ],
        );

        // Inside OS System PiP window: render full-bleed video + subtle bottom progress strip
        if (inSystemPip) {
          return Positioned.fill(
            child: Material(
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  videoOrBannerSurface,
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 6,
                    child: Text(
                      'EP ${session.episodeNumber} · ${session.animeTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3,
                    child: LinearProgressIndicator(
                      value: session.progress,
                      backgroundColor: Colors.white.withValues(alpha: 0.20),
                      color: OmnimeColors.primaryBlue,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final size = MediaQuery.of(context).size;
        final padding = MediaQuery.of(context).padding;
        final minBottom = padding.bottom + 94.0;
        final maxBottom =
            (size.height - padding.top - _cardHeight - 16.0)
                .clamp(minBottom, 900.0);
        final maxRight = (size.width - _cardWidth - 12.0).clamp(12.0, 900.0);

        final clampedRight = _rightOffset.clamp(12.0, maxRight);
        final clampedBottom = _bottomOffset.clamp(minBottom, maxBottom);

        return Positioned(
          right: clampedRight,
          bottom: clampedBottom,
          child: Material(
            type: MaterialType.transparency,
            child: GestureDetector(
              onPanUpdate: (details) {
                setState(() {
                  _rightOffset =
                      (_rightOffset - details.delta.dx).clamp(12.0, maxRight);
                  _bottomOffset = (_bottomOffset - details.delta.dy)
                      .clamp(minBottom, maxBottom);
                });
              },
              onTap: _expandBackToPlayer,
              child: Container(
                width: _cardWidth,
                height: _cardHeight,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.65),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    videoOrBannerSurface,
                    // Top bar: EP badge + OS PiP + Expand + Close
                    Positioned(
                      top: 7,
                      left: 8,
                      right: 8,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: OmnimeColors.primaryBlue,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'EP ${session.episodeNumber}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const Spacer(),
                          _PipTinyOrb(
                            icon: LucideIcons.external_link,
                            onTap: _enterOutOfAppSystemPip,
                          ),
                          const SizedBox(width: 5),
                          _PipTinyOrb(
                            icon: LucideIcons.maximize_2,
                            onTap: _expandBackToPlayer,
                          ),
                          const SizedBox(width: 5),
                          _PipTinyOrb(
                            icon: LucideIcons.x,
                            onTap: () {
                              HapticFeedback.lightImpact();
                              ref.read(floatingPipProvider.notifier).closePip();
                            },
                          ),
                        ],
                      ),
                    ),
                    // Center iOS 26 Liquid Glass Play/Pause Orb
                    Center(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref
                              .read(floatingPipProvider.notifier)
                              .togglePlayPause();
                        },
                        child: SizedBox(
                          width: 38,
                          height: 38,
                          child: LiquidGlassSurface(
                            borderRadius: BorderRadius.circular(9999),
                            blurSigma: 5.0,
                            refraction: 0.85,
                            dispersion: 0.55,
                            tintAlpha: 0.36,
                            tintColor: const Color(0x730B0F1A),
                            borderWidth: 1.2,
                            showShadow: false,
                            child: Center(
                              child: Icon(
                                session.isPlaying
                                    ? LucideIcons.pause
                                    : LucideIcons.play,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Bottom title + live timecode
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 7,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              session.animeTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            formatPlayerClock(
                              Duration(seconds: session.positionSeconds),
                            ),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Thin progress bar along bottom edge
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 3,
                      child: LinearProgressIndicator(
                        value: session.progress,
                        backgroundColor: Colors.white.withValues(alpha: 0.20),
                        color: OmnimeColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PipTinyOrb extends StatelessWidget {
  const _PipTinyOrb({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 26,
        height: 26,
        child: LiquidGlassSurface(
          borderRadius: BorderRadius.circular(9999),
          blurSigma: 4.5,
          refraction: 0.85,
          dispersion: 0.55,
          tintAlpha: 0.34,
          tintColor: const Color(0x730B0F1A),
          borderWidth: 1.1,
          showShadow: false,
          child: Center(
            child: Icon(icon, size: 12, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
