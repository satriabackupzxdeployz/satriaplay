import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DeviceControlState {
  const DeviceControlState({
    required this.brightness,
    required this.volume,
    required this.supportsPip,
    required this.hasPipPermission,
  });

  final double brightness;
  final double volume;
  final bool supportsPip;
  final bool hasPipPermission;
}

/// Native Android bridge for hardware screen brightness, media stream volume,
/// and system Picture-in-Picture (out-of-app floating mini-player).
abstract final class DeviceControlsService {
  static const MethodChannel _channel =
      MethodChannel('com.omnifylabs.anime.app/device_controls');

  static final ValueNotifier<bool> inSystemPipMode = ValueNotifier<bool>(false);
  static final StreamController<String> _pipActionsController =
      StreamController<String>.broadcast(sync: true);
  static bool _handlerAttached = false;

  static Stream<String> get pipActions => _pipActionsController.stream;

  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void dispatchPipAction(String action) {
    final clean = action.trim();
    if (clean.isNotEmpty && !_pipActionsController.isClosed) {
      _pipActionsController.add(clean);
    }
  }

  static void ensureInitialized() {
    if (_handlerAttached || !isAndroid) return;
    _handlerAttached = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSystemPipChanged') {
        final active = call.arguments == true;
        if (inSystemPipMode.value != active) {
          inSystemPipMode.value = active;
        }
      } else if (call.method == 'onPipNotificationAction') {
        final action = call.arguments?.toString() ?? '';
        if (action.isNotEmpty) {
          dispatchPipAction(action);
        }
      }
    });
  }

  static Future<DeviceControlState> getDeviceState() async {
    if (!isAndroid) {
      return const DeviceControlState(
        brightness: 1.0,
        volume: 0.8,
        supportsPip: false,
        hasPipPermission: false,
      );
    }
    ensureInitialized();
    try {
      final raw =
          await _channel.invokeMapMethod<String, dynamic>('getDeviceState');
      if (raw != null) {
        return DeviceControlState(
          brightness:
              (raw['brightness'] as num?)?.toDouble().clamp(0.05, 1.0) ?? 1.0,
          volume: (raw['volume'] as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.8,
          supportsPip: raw['supportsPip'] == true,
          hasPipPermission: raw['hasPipPermission'] == true,
        );
      }
    } catch (_) {}
    return const DeviceControlState(
      brightness: 1.0,
      volume: 0.8,
      supportsPip: false,
      hasPipPermission: false,
    );
  }

  /// Sets per-window hardware screen brightness (`0.02..1.0`), or resets to
  /// system/auto brightness when [brightness] is `null`.
  static Future<void> setScreenBrightness(double? brightness) async {
    if (!isAndroid) return;
    ensureInitialized();
    try {
      await _channel.invokeMethod<bool>(
        'setScreenBrightness',
        <String, dynamic>{
          'brightness': brightness?.clamp(0.02, 1.0),
        },
      );
    } catch (_) {}
  }

  /// Sets hardware Android `AudioManager.STREAM_MUSIC` media volume (`0.0..1.0`).
  static Future<void> setMediaVolume(double volume) async {
    if (!isAndroid) return;
    ensureInitialized();
    try {
      await _channel.invokeMethod<bool>(
        'setMediaVolume',
        <String, dynamic>{'volume': volume.clamp(0.0, 1.0)},
      );
    } catch (_) {}
  }

  static Future<void> setPipState({
    required bool enabled,
    String animeId = '',
    String animeTitle = '',
    int episodeNumber = 1,
    bool isPlaying = false,
    bool inAppFloating = false,
    String? posterUrl,
    String? bannerUrl,
  }) async {
    if (!isAndroid) return;
    ensureInitialized();
    try {
      await _channel.invokeMethod<bool>(
        'setPipState',
        <String, dynamic>{
          'enabled': enabled,
          'animeId': animeId,
          'animeTitle': animeTitle,
          'episodeNumber': episodeNumber,
          'isPlaying': isPlaying,
          'inAppFloating': inAppFloating,
          if (posterUrl != null && posterUrl.trim().isNotEmpty)
            'posterUrl': posterUrl.trim(),
          if (bannerUrl != null && bannerUrl.trim().isNotEmpty)
            'bannerUrl': bannerUrl.trim(),
        },
      );
    } catch (_) {}
  }

  static Future<bool> enterSystemPip() async {
    if (!isAndroid) return false;
    ensureInitialized();
    try {
      final entered = await _channel.invokeMethod<bool>('enterSystemPip');
      return entered ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> exitSystemPip() async {
    if (!isAndroid) return;
    ensureInitialized();
    try {
      await _channel.invokeMethod<bool>('exitSystemPip');
    } catch (_) {}
  }

  static Future<void> openPipPermissionSettings() async {
    if (!isAndroid) return;
    ensureInitialized();
    try {
      await _channel.invokeMethod<bool>('openPipPermissionSettings');
    } catch (_) {}
  }
}
