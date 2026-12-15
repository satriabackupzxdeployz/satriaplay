import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef DownloadNotifActionCallback = void Function(
  String action,
  String downloadId,
);
typedef PipNotifActionCallback = void Function(String action);
typedef OpenRouteCallback = void Function(String route);

/// Native Android system notification bridge:
/// - Episode releases & schedule reminders (`BigPictureStyle`, `IMPORTANCE_HIGH`)
/// - Live download progress:
///   - Android 16+ (API 36+): Live Updates with `Notification.ProgressStyle`
///   - Android < 16 (API 24..35): `Notification.DecoratedCustomViewStyle`
abstract final class SystemNotificationService {
  static const MethodChannel _channel =
      MethodChannel('com.omnifylabs.anime.app/notifications');
  static const String _pushedIdsKey = 'omnime_system_pushed_ids_v1';

  static bool _handlerAttached = false;
  static DownloadNotifActionCallback? _downloadActionCallback;
  static PipNotifActionCallback? _pipActionCallback;
  static OpenRouteCallback? _openRouteCallback;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void _ensureMethodCallHandler() {
    if (_handlerAttached) return;
    _handlerAttached = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onDownloadAction') {
        final args = call.arguments;
        if (args is Map) {
          final action = args['action']?.toString() ?? '';
          final downloadId = args['downloadId']?.toString() ?? '';
          if (action.isNotEmpty && downloadId.isNotEmpty) {
            _downloadActionCallback?.call(action, downloadId);
          }
        }
      } else if (call.method == 'onPipNotificationAction') {
        final action = call.arguments?.toString() ?? '';
        if (action.isNotEmpty) {
          _pipActionCallback?.call(action);
        }
      } else if (call.method == 'onOpenRoute') {
        final route = call.arguments?.toString() ?? '';
        if (route.isNotEmpty) {
          _openRouteCallback?.call(route);
        }
      }
    });
  }

  static void setDownloadActionHandler(DownloadNotifActionCallback? callback) {
    _downloadActionCallback = callback;
    if (callback != null) _ensureMethodCallHandler();
  }

  static void setPipActionHandler(PipNotifActionCallback? callback) {
    _pipActionCallback = callback;
    if (callback != null) _ensureMethodCallHandler();
  }

  static void setOpenRouteHandler(OpenRouteCallback? callback) {
    _openRouteCallback = callback;
    if (callback != null) {
      _ensureMethodCallHandler();
      if (_isAndroid) {
        _channel.invokeMethod<String>('consumePendingRoute').then((route) {
          final clean = route?.trim() ?? '';
          if (clean.isNotEmpty) {
            _openRouteCallback?.call(clean);
          }
        }).catchError((Object _) {});
      }
    }
  }

  /// Reads real Android internal storage stats (`totalGb`, `availableGb`, `usedGb`).
  static Future<({double totalGb, double availableGb, double usedGb})?>
      getDeviceStorageInfo() async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getDeviceStorage',
      );
      if (raw == null) return null;
      final total = (raw['totalBytes'] as num?)?.toDouble() ?? 0;
      final avail = (raw['availableBytes'] as num?)?.toDouble() ?? 0;
      final used = (raw['usedBytes'] as num?)?.toDouble() ?? 0;
      if (total <= 0) return null;
      const gb = 1024.0 * 1024.0 * 1024.0;
      return (
        totalGb: total / gb,
        availableGb: avail / gb,
        usedGb: used / gb,
      );
    } catch (_) {
      return null;
    }
  }

  /// Returns Android's `/Android/media/<package>/SatriaPlay` directory path so
  /// offline `.mp4` downloads are visible in ZArchiver, File Manager, Gallery,
  /// and shareable directly (e.g. WhatsApp Status) without storage permissions.
  static Future<String?> getOfflineDownloadsDir() async {
    if (!_isAndroid) return null;
    try {
      final path = await _channel.invokeMethod<String>('getOfflineDownloadsDir');
      return (path != null && path.trim().isNotEmpty) ? path.trim() : null;
    } catch (_) {
      return null;
    }
  }

  /// Triggers Android MediaScanner on a saved or deleted `.mp4` file so
  /// Gallery & share sheets (WhatsApp, etc.) reflect it immediately.
  static Future<void> scanMediaFile(String path) async {
    if (!_isAndroid || path.trim().isEmpty) return;
    try {
      await _channel.invokeMethod<bool>(
        'scanMediaFile',
        <String, dynamic>{'path': path},
      );
    } catch (_) {}
  }

  /// Remuxes downloaded HLS video (and optional separate audio) segments into a
  /// standard `.mp4` container using Android's native `MediaExtractor` +
  /// `MediaMuxer`. Returns `(ok, errorMessage)`.
  static Future<({bool ok, String? error})> remuxHlsToMp4({
    String? videoInitPath,
    required List<String> videoSegmentPaths,
    String? audioInitPath,
    List<String> audioSegmentPaths = const <String>[],
    required String outputPath,
  }) async {
    if (!_isAndroid || videoSegmentPaths.isEmpty || outputPath.trim().isEmpty) {
      return (ok: false, error: 'Daftar segmen video kosong');
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'remuxHlsToMp4',
        <String, dynamic>{
          if (videoInitPath != null && videoInitPath.isNotEmpty)
            'videoInitPath': videoInitPath,
          'videoSegmentPaths': videoSegmentPaths,
          if (audioInitPath != null && audioInitPath.isNotEmpty)
            'audioInitPath': audioInitPath,
          'audioSegmentPaths': audioSegmentPaths,
          'outputPath': outputPath,
        },
      );
      final ok = raw?['ok'] == true;
      final err = raw?['error']?.toString();
      return (ok: ok, error: err);
    } catch (e) {
      return (ok: false, error: e.toString());
    }
  }

  static int notificationIdForKey(String key) {
    final hash = key.hashCode & 0x7FFFFFFF;
    return hash == 0 ? 2001 : (2000 + (hash % 50000));
  }

  static Future<bool> hasPermission() async {
    if (!_isAndroid) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('hasPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    if (!_isAndroid) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Ensures notification permission (prompting on Android 13+ if needed).
  static Future<bool> ensurePermission() async {
    if (!_isAndroid) return false;
    if (await hasPermission()) return true;
    return requestPermission();
  }

  /// Posts or updates a native live download progress notification:
  /// - Android 16+ (API 36+): Live Updates with `Notification.ProgressStyle`
  /// - Android < 16: `Notification.DecoratedCustomViewStyle` custom RemoteViews
  static Future<bool> showDownloadProgress({
    required String downloadId,
    required String animeTitle,
    required int episodeNumber,
    required String qualityLabel,
    required int progress,
    required int downloadedMb,
    required int totalMb,
    required int etaSeconds,
    String speedLabel = '',
    required bool isPaused,
    String? posterUrl,
  }) async {
    if (!_isAndroid) return false;
    _ensureMethodCallHandler();
    try {
      final id = notificationIdForKey('dl_$downloadId');
      final posted = await _channel.invokeMethod<bool>(
        'showDownloadProgress',
        <String, dynamic>{
          'id': id,
          'downloadId': downloadId,
          'animeTitle': animeTitle,
          'episodeNumber': episodeNumber,
          'qualityLabel': qualityLabel,
          'progress': progress.clamp(0, 100),
          'downloadedMb': downloadedMb,
          'totalMb': totalMb,
          'etaSeconds': etaSeconds,
          'speedLabel': speedLabel,
          'isPaused': isPaused,
          if (posterUrl != null && posterUrl.trim().isNotEmpty)
            'posterUrl': posterUrl.trim(),
        },
      );
      return posted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancelDownloadNotification(String downloadId) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'cancelNotification',
        <String, dynamic>{'id': notificationIdForKey('dl_$downloadId')},
      );
    } catch (_) {}
  }

  /// Displays or updates an ongoing rich notification while Pop-up Layar (PiP)
  /// playback is active, letting users pause/resume, open the player, or stop PiP.
  static Future<bool> showPipNotification({
    required String animeId,
    required String animeTitle,
    required int episodeNumber,
    required bool isPlaying,
    String? posterUrl,
    String? bannerUrl,
  }) async {
    if (!_isAndroid) return false;
    _ensureMethodCallHandler();
    try {
      final posted = await _channel.invokeMethod<bool>(
        'showPipNotification',
        <String, dynamic>{
          'animeId': animeId,
          'animeTitle': animeTitle,
          'episodeNumber': episodeNumber > 0 ? episodeNumber : 1,
          'isPlaying': isPlaying,
          if (posterUrl != null && posterUrl.trim().isNotEmpty)
            'posterUrl': posterUrl.trim(),
          if (bannerUrl != null && bannerUrl.trim().isNotEmpty)
            'bannerUrl': bannerUrl.trim(),
        },
      );
      return posted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancelPipNotification() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('cancelPipNotification');
    } catch (_) {}
  }

  static Future<bool> isNotificationPushed(String stableKey) async {
    if (!_isAndroid || stableKey.trim().isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final pushed = prefs.getStringList(_pushedIdsKey) ?? const <String>[];
      return pushed.contains(stableKey);
    } catch (_) {
      return false;
    }
  }

  /// Posts a real Android heads-up status bar notification with monochrome
  /// Omnime icon, category subText, poster thumbnail, and 16:9 BigPicture banner.
  static Future<bool> showNotification({
    required String stableKey,
    required String title,
    required String body,
    String? subText,
    String? posterUrl,
    String? bannerUrl,
    String? route,
    bool force = false,
  }) async {
    if (!_isAndroid) return false;
    _ensureMethodCallHandler();

    try {
      if (!force) {
        final prefs = await SharedPreferences.getInstance();
        final pushed = (prefs.getStringList(_pushedIdsKey) ?? const <String>[])
            .toSet();
        if (pushed.contains(stableKey)) return false;
        pushed.add(stableKey);
        final list = pushed.toList(growable: false);
        await prefs.setStringList(
          _pushedIdsKey,
          list.length > 100 ? list.sublist(list.length - 100) : list,
        );
      }

      final id = stableKey.hashCode & 0x7FFFFFFF;
      final posted = await _channel.invokeMethod<bool>(
        'showNotification',
        <String, dynamic>{
          'id': id == 0 ? 1001 : id,
          'title': title,
          'body': body,
          if (subText != null && subText.trim().isNotEmpty) 'subText': subText,
          if (posterUrl != null && posterUrl.trim().isNotEmpty)
            'posterUrl': posterUrl.trim(),
          if (bannerUrl != null && bannerUrl.trim().isNotEmpty)
            'bannerUrl': bannerUrl.trim(),
          if (route != null && route.trim().isNotEmpty) 'route': route.trim(),
        },
      );
      return posted ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Schedules a native Android AlarmManager notification so airing reminders
  /// fire even when the app is closed.
  static Future<bool> scheduleNotification({
    required String stableKey,
    required DateTime triggerAt,
    required String title,
    required String body,
    String? subText,
    String? route,
  }) async {
    if (!_isAndroid) return false;
    final now = DateTime.now();
    if (!triggerAt.isAfter(now)) return false;
    _ensureMethodCallHandler();
    try {
      final id = notificationIdForKey('sched_$stableKey');
      final ok = await _channel.invokeMethod<bool>(
        'scheduleNotification',
        <String, dynamic>{
          'id': id,
          'triggerAtMs': triggerAt.millisecondsSinceEpoch,
          'title': title,
          'body': body,
          if (subText != null && subText.trim().isNotEmpty) 'subText': subText,
          if (route != null && route.trim().isNotEmpty) 'route': route.trim(),
        },
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Clears active Omnime notifications from the Android notification tray.
  static Future<void> cancelAll() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('cancelAll');
    } catch (_) {}
  }
}
