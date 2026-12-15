import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/system_notification_service.dart';
import '../../home/providers/home_providers.dart';
import '../models/download_item.dart';

/// Persistent offline download queue & completed library controller for
/// `20 / Daftar Unduhan - Omnime`, synchronized in real time with native
/// Android Live Update (`ProgressStyle` on A16+ / `DecoratedCustomViewStyle`
/// on < A16) notifications.
class DownloadsNotifier extends Notifier<List<DownloadItem>> {
  static const String _storageKey = 'omnime_downloads_v1';
  static const double storageQuotaMb = 6.0 * 1024.0; // 6.0 GB

  final Map<String, CancelToken> _cancelTokens = <String, CancelToken>{};
  final Dio _downloadDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(minutes: 25),
      followRedirects: true,
      maxRedirects: 5,
    ),
  );
  bool _disposed = false;
  int _mutationEpoch = 0;

  @visibleForTesting
  static Directory? testDownloadsRootOverride;

  bool _isCurrentItem(DownloadItem item) {
    if (_disposed) return false;
    return state.any(
      (e) => e.id == item.id && e.createdAtMs == item.createdAtMs,
    );
  }

  Future<Directory?> _resolveDownloadsRoot({bool create = false}) async {
    if (kIsWeb) return null;
    try {
      if (testDownloadsRootOverride != null) {
        final root = Directory(
          '${testDownloadsRootOverride!.path}/omnime_downloads',
        );
        if (create && !await root.exists()) {
          await root.create(recursive: true);
        }
        return root;
      }
      if (Platform.isAndroid) {
        final mediaPath =
            await SystemNotificationService.getOfflineDownloadsDir();
        if (mediaPath != null && mediaPath.isNotEmpty) {
          final root = Directory(mediaPath);
          if (create && !await root.exists()) {
            await root.create(recursive: true);
          }
          return root;
        }
      }
      final baseDir = await getApplicationDocumentsDirectory();
      final root = Directory('${baseDir.path}/omnime_downloads');
      if (create && !await root.exists()) {
        await root.create(recursive: true);
      }
      return root;
    } catch (_) {
      return null;
    }
  }

  String _readableMp4BaseName(DownloadItem item) {
    final titlePart = _safeSegment(item.animeTitle);
    final shortTitle = titlePart.length > 48
        ? titlePart.substring(0, 48)
        : titlePart;
    final qPart = _safeSegment(item.qualityLabel.split(' ').first);
    return '${shortTitle}_Ep_${item.episodeNumber}_$qPart';
  }

  String _safeSegment(String raw) {
    // Disallow dots and path separators so '.' / '..' can never traverse outside root.
    final cleaned = raw.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (cleaned.isEmpty || cleaned.replaceAll('_', '').isEmpty) {
      return 'item';
    }
    return cleaned.length > 120 ? cleaned.substring(0, 120) : cleaned;
  }

  String _normalizePathForCheck(String rawPath) {
    final normalized = Uri.file(rawPath).normalizePath().toFilePath();
    final slashForm = normalized.replaceAll('\\', '/');
    return Platform.isWindows ? slashForm.toLowerCase() : slashForm;
  }

  bool _isPathInsideRoot(Directory root, String candidatePath) {
    if (candidatePath.trim().isEmpty) return false;
    final normRoot = _normalizePathForCheck(
      root.path,
    ).replaceAll(RegExp(r'/+$'), '');
    final normCandidate = _normalizePathForCheck(candidatePath);
    return normCandidate.startsWith('$normRoot/');
  }

  Future<String?> _syncLocalFileForItem(DownloadItem item) async {
    if (kIsWeb || !_isCurrentItem(item)) return null;
    try {
      final root = await _resolveDownloadsRoot(create: true);
      if (root == null || !_isCurrentItem(item)) return null;

      final animeFolder = Directory(
        '${root.path}/${_safeSegment(item.animeId)}',
      );
      if (!_isPathInsideRoot(root, animeFolder.path)) return null;
      if (!await animeFolder.exists()) {
        if (!_isCurrentItem(item)) return null;
        await animeFolder.create(recursive: true);
      }

      final storedPath = item.localFilePath;
      if (storedPath != null &&
          storedPath.toLowerCase().endsWith('.mp4') &&
          _isPathInsideRoot(root, storedPath) &&
          await File(storedPath).exists()) {
        // Real binary MP4 already exists in media storage; avoid creating
        // sidecar .omnime JSON files so ZArchiver / Gallery stay clean.
        return storedPath;
      }

      final baseName = _safeSegment(item.id);
      final partFile = File('${animeFolder.path}/$baseName.part');
      final readyFile = File('${animeFolder.path}/$baseName.omnime');
      final mp4File = File('${animeFolder.path}/$baseName.mp4');

      final targetMetadataFile = item.status == DownloadStatus.completed
          ? readyFile
          : partFile;
      if (!_isPathInsideRoot(root, targetMetadataFile.path)) return null;

      if (item.status == DownloadStatus.completed &&
          _isCurrentItem(item) &&
          await partFile.exists()) {
        try {
          if (await readyFile.exists()) {
            await readyFile.delete();
          }
          if (_isCurrentItem(item)) {
            await partFile.rename(readyFile.path);
          }
        } catch (_) {}
      }

      final hasRealMp4 = await mp4File.exists();
      if (hasRealMp4) {
        return mp4File.path;
      }
      final resolvedLocalPath = targetMetadataFile.path;

      // Never recreate files or directories if the user removed/cleared the item while awaiting I/O.
      if (!_isCurrentItem(item)) return null;

      // Write JSON metadata to the sidecar (.part / .omnime) file only so it
      // never overwrites a real binary .mp4 video file.
      final payload = jsonEncode(<String, dynamic>{
        ...item.toJson(),
        'local_file_path': resolvedLocalPath,
        'synced_at': DateTime.now().toIso8601String(),
      });
      await targetMetadataFile.writeAsString(payload, flush: true);

      if (_isCurrentItem(item)) {
        final idx = state.indexWhere((e) => e.id == item.id);
        if (idx != -1 && state[idx].localFilePath != resolvedLocalPath) {
          final updated = [...state];
          updated[idx] = state[idx].copyWith(localFilePath: resolvedLocalPath);
          state = updated;
          unawaited(_persist(updated));
        }
      }
      return resolvedLocalPath;
    } catch (_) {
      return null;
    }
  }

  Future<void> _deleteLocalFilesForItem(DownloadItem item) async {
    if (kIsWeb) return;
    try {
      final root = await _resolveDownloadsRoot(create: false);
      if (root == null) return;

      final candidates = <String>{};
      final storedPath = item.localFilePath;
      if (storedPath != null &&
          storedPath.isNotEmpty &&
          (_isPathInsideRoot(root, storedPath) ||
              storedPath.contains('omnime_downloads'))) {
        candidates.add(storedPath);
      }

      final animeFolder = Directory(
        '${root.path}/${_safeSegment(item.animeId)}',
      );
      if (_isPathInsideRoot(root, animeFolder.path)) {
        final baseName = _safeSegment(item.id);
        final readableBase = _readableMp4BaseName(item);
        candidates.add('${animeFolder.path}/$baseName.part');
        candidates.add('${animeFolder.path}/$baseName.omnime');
        candidates.add('${animeFolder.path}/$baseName.mp4');
        candidates.add('${animeFolder.path}/$baseName.mp4.part');
        candidates.add('${animeFolder.path}/$readableBase.mp4');
        candidates.add('${animeFolder.path}/$readableBase.mp4.part');
        final hlsTmpDir = Directory('${animeFolder.path}/.${readableBase}_hls_tmp');
        if (_isPathInsideRoot(root, hlsTmpDir.path) && await hlsTmpDir.exists()) {
          await hlsTmpDir.delete(recursive: true);
        }
      }

      for (final filePath in candidates) {
        final f = File(filePath);
        if (await f.exists()) {
          await f.delete();
          if (filePath.toLowerCase().endsWith('.mp4')) {
            unawaited(SystemNotificationService.scanMediaFile(filePath));
          }
        }
      }

      if (_isPathInsideRoot(root, animeFolder.path) &&
          await animeFolder.exists()) {
        final remaining = await animeFolder.list().toList();
        if (remaining.isEmpty) {
          await animeFolder.delete();
        }
      }
    } catch (_) {}
  }

  Future<void> _deleteAllLocalDownloadFiles(List<DownloadItem> items) async {
    for (final item in items) {
      await _deleteLocalFilesForItem(item);
    }
    if (kIsWeb) return;
    try {
      final root = await _resolveDownloadsRoot(create: false);
      if (root != null && await root.exists()) {
        await root.delete(recursive: true);
      }
    } catch (_) {}
  }

  @override
  List<DownloadItem> build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      for (final token in _cancelTokens.values) {
        if (!token.isCancelled) token.cancel('disposed');
      }
      _cancelTokens.clear();
      _downloadDio.close(force: true);
      SystemNotificationService.setDownloadActionHandler(null);
    });

    SystemNotificationService.setDownloadActionHandler((action, downloadId) {
      if (_disposed) return;
      if (action == 'toggle_pause') {
        togglePause(downloadId);
      } else if (action == 'cancel') {
        removeItem(downloadId);
      }
    });

    unawaited(_hydrate());
    return const <DownloadItem>[];
  }

  Future<void> _hydrate() async {
    final hydrateEpoch = _mutationEpoch;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || _mutationEpoch != hydrateEpoch) return;
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;

      final restored = <DownloadItem>[];
      for (final entry in decoded) {
        if (entry is Map) {
          final item = DownloadItem.fromJson(Map<String, dynamic>.from(entry));
          if (item.id.isNotEmpty) {
            restored.add(
              item.status == DownloadStatus.downloading
                  ? item.copyWith(status: DownloadStatus.paused)
                  : item,
            );
          }
        }
      }
      if (restored.isEmpty || _disposed || _mutationEpoch != hydrateEpoch) {
        return;
      }

      final existingIds = state.map((e) => e.id).toSet();
      final merged = <DownloadItem>[
        ...state,
        ...restored.where((item) => !existingIds.contains(item.id)),
      ];
      state = merged;
      unawaited(_migrateLegacyOfflineMp4s());
    } catch (_) {
      // Safe no-op in headless widget tests.
    }
  }

  /// Moves any previously downloaded `.mp4` files from old private
  /// `app_flutter/omnime_downloads` into `/Android/media/.../Omnime` so they
  /// immediately appear in ZArchiver, Gallery, and share sheets.
  Future<void> _migrateLegacyOfflineMp4s() async {
    if (kIsWeb || !Platform.isAndroid || testDownloadsRootOverride != null) {
      return;
    }
    try {
      final root = await _resolveDownloadsRoot(create: true);
      if (root == null) return;
      var changed = false;
      final next = [...state];
      for (var i = 0; i < next.length; i++) {
        final item = next[i];
        final oldPath = item.localFilePath?.trim();
        if (item.status != DownloadStatus.completed ||
            oldPath == null ||
            !oldPath.toLowerCase().endsWith('.mp4') ||
            _isPathInsideRoot(root, oldPath)) {
          continue;
        }
        final oldFile = File(oldPath);
        if (!await oldFile.exists()) continue;

        final animeFolder = Directory(
          '${root.path}/${_safeSegment(item.animeId)}',
        );
        if (!await animeFolder.exists()) {
          await animeFolder.create(recursive: true);
        }
        final newPath = '${animeFolder.path}/${_readableMp4BaseName(item)}.mp4';
        if (!_isPathInsideRoot(root, newPath)) continue;
        final target = File(newPath);
        if (!await target.exists()) {
          await oldFile.copy(newPath);
        }
        try {
          await oldFile.delete();
        } catch (_) {}
        unawaited(SystemNotificationService.scanMediaFile(newPath));
        next[i] = item.copyWith(localFilePath: newPath);
        changed = true;
      }
      if (changed && !_disposed) {
        state = next;
        unawaited(_persist(next));
      }
    } catch (_) {}
  }

  Future<void> _persist(List<DownloadItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        items.map((e) => e.toJson()).toList(growable: false),
      );
      await prefs.setString(_storageKey, encoded);
    } catch (_) {}
  }

  Future<void> _pushLiveProgress(
    DownloadItem item, {
    bool requestPermissionIfNeeded = false,
    String speedLabel = '',
    int? etaSecondsOverride,
  }) async {
    if (!_isCurrentItem(item)) return;
    if (requestPermissionIfNeeded) {
      final granted = await SystemNotificationService.ensurePermission();
      if (!granted || !_isCurrentItem(item)) return;
    }
    if (!_isCurrentItem(item)) return;
    await SystemNotificationService.showDownloadProgress(
      downloadId: item.id,
      animeTitle: item.animeTitle,
      episodeNumber: item.episodeNumber,
      qualityLabel: item.qualityLabel,
      progress: item.progressPercent,
      downloadedMb: item.downloadedMb.round(),
      totalMb: item.totalMb.round(),
      etaSeconds: etaSecondsOverride ?? item.estimatedSecondsRemaining,
      speedLabel: speedLabel,
      isPaused: item.status == DownloadStatus.paused,
      posterUrl: item.posterUrl,
    );
  }

  Future<void> _pushCompletedNotification(DownloadItem item) async {
    if (!_isCurrentItem(item)) return;
    await SystemNotificationService.cancelDownloadNotification(item.id);
    if (!_isCurrentItem(item)) return;
    await SystemNotificationService.showNotification(
      stableKey: 'dl_done_${item.id}_${item.createdAtMs}',
      title: 'Episode ${item.episodeNumber} Siap Ditonton Offline',
      body:
          '${item.animeTitle} · ${item.qualityLabel} (${formatDownloadSizeMb(item.totalMb)}) · Ketuk untuk putar',
      subText: 'Selesai Offline',
      posterUrl: item.posterUrl,
      bannerUrl: item.posterUrl,
      route: '/downloads',
      force: true,
    );
  }

  void _updateItemById(
    String id,
    DownloadItem Function(DownloadItem) transform,
  ) {
    if (_disposed) return;
    final idx = state.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final updated = [...state];
    updated[idx] = transform(state[idx]);
    state = updated;
    unawaited(_persist(updated));
  }

  void _cancelActiveDownload(String id, {String reason = 'paused'}) {
    final existing = _cancelTokens.remove(id);
    if (existing != null && !existing.isCancelled) {
      existing.cancel(reason);
    }
  }

  Future<void> _startRealDownload(
    DownloadItem item, {
    String? directDownloadUrl,
    Map<String, String>? directHeaders,
  }) async {
    if (kIsWeb || !_isCurrentItem(item)) return;
    _cancelActiveDownload(item.id, reason: 'restart');
    final cancelToken = CancelToken();
    _cancelTokens[item.id] = cancelToken;

    try {
      final root = await _resolveDownloadsRoot(create: true);
      if (root == null || cancelToken.isCancelled || !_isCurrentItem(item)) {
        return;
      }

      final animeFolder = Directory(
        '${root.path}/${_safeSegment(item.animeId)}',
      );
      if (!_isPathInsideRoot(root, animeFolder.path)) return;
      if (!await animeFolder.exists()) {
        await animeFolder.create(recursive: true);
      }

      var downloadUrl = directDownloadUrl?.trim();
      var reqHeaders = directHeaders ?? const <String, String>{};
      if (downloadUrl == null || downloadUrl.isEmpty) {
        final epId = (item.episodeId?.trim().isNotEmpty == true)
            ? item.episodeId!.trim()
            : '${item.animeId}-ep-${item.episodeNumber}';
        final repo = ref.read(omnifyRepositoryProvider);
        final streamData = await repo.fetchEpisodeStream(
          epId,
          fallbackTitle: item.animeTitle,
          fallbackEpisodeNumber: item.episodeNumber,
        );
        if (cancelToken.isCancelled || !_isCurrentItem(item)) return;

        final targetServer = streamData.pickDownloadableServer(
          item.qualityLabel,
        );
        downloadUrl = targetServer?.resolvedDownloadUrl;
        reqHeaders = targetServer?.headers ?? const <String, String>{};
      }
      if (downloadUrl == null || downloadUrl.isEmpty) {
        _markDownloadPausedWithError(
          item.id,
          'Sumber video untuk episode ini belum bisa diunduh.',
        );
        return;
      }

      final baseName = _readableMp4BaseName(item);
      final tmpMp4Path = '${animeFolder.path}/$baseName.mp4.part';
      final finalMp4Path = '${animeFolder.path}/$baseName.mp4';
      if (!_isPathInsideRoot(root, tmpMp4Path) ||
          !_isPathInsideRoot(root, finalMp4Path)) {
        return;
      }

      if (downloadUrl.toLowerCase().contains('.m3u8')) {
        await _downloadHlsAsMp4(
          item: item,
          hlsUrl: downloadUrl,
          reqHeaders: reqHeaders,
          animeFolder: animeFolder,
          baseName: baseName,
          finalMp4Path: finalMp4Path,
          cancelToken: cancelToken,
        );
        return;
      }

      final tmpFile = File(tmpMp4Path);
      var existingBytes = await tmpFile.exists() ? await tmpFile.length() : 0;

      final response = await _downloadDio.get<ResponseBody>(
        downloadUrl,
        cancelToken: cancelToken,
        options: Options(
          headers: <String, dynamic>{
            ...reqHeaders,
            'Accept': 'video/mp4,application/octet-stream,*/*',
            if (existingBytes > 0) 'Range': 'bytes=$existingBytes-',
          },
          responseType: ResponseType.stream,
          validateStatus: (s) => s != null && (s == 200 || s == 206 || s == 416),
        ),
      );

      final statusCode = response.statusCode ?? 200;
      final contentType =
          (response.headers.value(Headers.contentTypeHeader) ?? '')
              .toLowerCase();
      if (contentType.contains('text/html')) {
        if (await tmpFile.exists()) {
          try {
            await tmpFile.delete();
          } catch (_) {}
        }
        _markDownloadPausedWithError(
          item.id,
          'Sumber video tidak valid. Coba unduh ulang.',
        );
        return;
      }

      if (statusCode != 416) {
        final isResume = statusCode == 206 && existingBytes > 0;
        var receivedBytes = isResume ? existingBytes : 0;
        int totalBytes = 0;
        final contentRange = response.headers.value('content-range') ?? '';
        final rangeMatch = RegExp(r'/(\d+)\s*$').firstMatch(contentRange);
        if (rangeMatch != null) {
          totalBytes = int.tryParse(rangeMatch.group(1)!) ?? 0;
        } else {
          final cl = int.tryParse(
                response.headers.value(Headers.contentLengthHeader) ?? '',
              ) ??
              0;
          if (cl > 0) {
            totalBytes = isResume ? existingBytes + cl : cl;
          }
        }

        final sink = tmpFile.openWrite(
          mode: isResume ? FileMode.append : FileMode.write,
        );
        var lastNotifMs = 0;
        var lastSampleMs = DateTime.now().millisecondsSinceEpoch;
        var lastSampleBytes = receivedBytes;
        var emaBytesPerSec = 0.0;

        try {
          final stream = response.data?.stream;
          if (stream == null) {
            throw StateError('Empty stream');
          }
          await for (final chunk in stream) {
            if (_disposed || cancelToken.isCancelled) {
              break;
            }
            sink.add(chunk);
            receivedBytes += chunk.length;

            final nowMs = DateTime.now().millisecondsSinceEpoch;
            if (nowMs - lastNotifMs < 650 &&
                (totalBytes <= 0 || receivedBytes < totalBytes)) {
              continue;
            }
            final deltaMs = nowMs - lastSampleMs;
            final deltaBytes = receivedBytes - lastSampleBytes;
            if (deltaMs >= 250 && deltaBytes > 0) {
              final instantBps = (deltaBytes * 1000.0) / deltaMs;
              emaBytesPerSec = emaBytesPerSec <= 0
                  ? instantBps
                  : (emaBytesPerSec * 0.65 + instantBps * 0.35);
              lastSampleMs = nowMs;
              lastSampleBytes = receivedBytes;
            }
            lastNotifMs = nowMs;
            final receivedMb = receivedBytes / (1024 * 1024);
            final totalMb =
                totalBytes > 0 ? totalBytes / (1024 * 1024) : item.totalMb;
            final speedLabel = emaBytesPerSec >= 1024 * 1024
                ? '${(emaBytesPerSec / (1024 * 1024)).toStringAsFixed(1)} MB/s'
                : (emaBytesPerSec >= 1024
                      ? '${(emaBytesPerSec / 1024).round()} KB/s'
                      : '');
            final etaSec = (totalBytes > receivedBytes && emaBytesPerSec > 0)
                ? ((totalBytes - receivedBytes) / emaBytesPerSec)
                    .ceil()
                    .clamp(1, 3599)
                : 0;
            _updateItemById(
              item.id,
              (curr) => curr.copyWith(
                downloadedMb: receivedMb,
                totalMb: totalMb > receivedMb ? totalMb : receivedMb + 1,
                clearError: true,
              ),
            );
            final current = state.where((e) => e.id == item.id).firstOrNull;
            if (current != null) {
              unawaited(
                _pushLiveProgress(
                  current,
                  speedLabel: speedLabel,
                  etaSecondsOverride: etaSec,
                ),
              );
            }
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
      }

      // On pause, keep tmpMp4Path on disk so tapping Lanjut resumes via Range.
      if (cancelToken.isCancelled || !_isCurrentItem(item)) {
        return;
      }

      final exists = await tmpFile.exists();
      final bytes = exists ? await tmpFile.length() : 0;
      if (!exists || bytes < 64 * 1024) {
        if (exists) {
          try {
            await tmpFile.delete();
          } catch (_) {}
        }
        _markDownloadPausedWithError(
          item.id,
          'File video tidak lengkap. Coba unduh ulang.',
        );
        return;
      }

      final finalFile = File(finalMp4Path);
      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await tmpFile.rename(finalMp4Path);
      unawaited(SystemNotificationService.scanMediaFile(finalMp4Path));

      final actualMb = bytes / (1024 * 1024);
      _updateItemById(
        item.id,
        (curr) => curr.copyWith(
          totalMb: actualMb,
          downloadedMb: actualMb,
          status: DownloadStatus.completed,
          localFilePath: finalMp4Path,
          clearError: true,
        ),
      );

      final doneItem = state.where((e) => e.id == item.id).firstOrNull;
      if (doneItem != null) {
        unawaited(_syncLocalFileForItem(doneItem));
        unawaited(_pushCompletedNotification(doneItem));
      }
    } on DioException catch (err) {
      if (CancelToken.isCancel(err) || cancelToken.isCancelled) return;
      _markDownloadPausedWithError(
        item.id,
        'Unduhan terhenti (${err.type.name}). Ketuk Lanjut untuk mencoba lagi.',
      );
    } catch (_) {
      if (cancelToken.isCancelled) return;
      _markDownloadPausedWithError(
        item.id,
        'Gagal mengunduh episode. Coba lagi nanti.',
      );
    } finally {
      if (identical(_cancelTokens[item.id], cancelToken)) {
        _cancelTokens.remove(item.id);
      }
    }
  }

  Future<void> _downloadHlsAsMp4({
    required DownloadItem item,
    required String hlsUrl,
    required Map<String, String> reqHeaders,
    required Directory animeFolder,
    required String baseName,
    required String finalMp4Path,
    required CancelToken cancelToken,
  }) async {
    Future<String> fetchText(String url) async {
      final res = await _downloadDio.get<String>(
        url,
        cancelToken: cancelToken,
        options: Options(
          headers: reqHeaders,
          responseType: ResponseType.plain,
          validateStatus: (s) => s != null && s < 400,
        ),
      );
      return res.data ?? '';
    }

    var playlistUri = Uri.parse(hlsUrl);
    var playlistText = await fetchText(hlsUrl);
    if (cancelToken.isCancelled || !_isCurrentItem(item)) return;

    // Resolve master playlist to media playlist (+ optional separate audio track).
    String? audioPlaylistUrl;
    if (playlistText.contains('#EXT-X-STREAM-INF')) {
      final lines = playlistText.split(RegExp(r'\r?\n'));
      final audioGroupUris = <String, String>{};
      String? defaultAudioUri;
      for (final raw in lines) {
        final line = raw.trim();
        if (!line.startsWith('#EXT-X-MEDIA:') || !line.contains('TYPE=AUDIO')) {
          continue;
        }
        final uriMatch = RegExp(r'URI="([^"]+)"').firstMatch(line);
        if (uriMatch == null || uriMatch.group(1) == null) continue;
        final resolved = playlistUri.resolve(uriMatch.group(1)!).toString();
        final groupMatch = RegExp(r'GROUP-ID="([^"]+)"').firstMatch(line);
        if (groupMatch != null && groupMatch.group(1) != null) {
          audioGroupUris.putIfAbsent(groupMatch.group(1)!, () => resolved);
        }
        if (defaultAudioUri == null || line.contains('DEFAULT=YES')) {
          defaultAudioUri = resolved;
        }
      }

      final wantedHeight =
          int.tryParse(RegExp(r'(\d{3,4})').firstMatch(item.qualityLabel)?.group(1) ?? '') ?? 0;
      String? bestUri;
      String? bestAudioGroup;
      int bestScore = -1;
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (!line.startsWith('#EXT-X-STREAM-INF')) continue;
        String? nextUrl;
        for (var j = i + 1; j < lines.length; j++) {
          final cand = lines[j].trim();
          if (cand.isEmpty || cand.startsWith('#')) continue;
          nextUrl = cand;
          break;
        }
        if (nextUrl == null) continue;
        final resMatch = RegExp(r'RESOLUTION=\d+x(\d+)').firstMatch(line);
        final bwMatch = RegExp(r'BANDWIDTH=(\d+)').firstMatch(line);
        final audioMatch = RegExp(r'AUDIO="([^"]+)"').firstMatch(line);
        final height = int.tryParse(resMatch?.group(1) ?? '') ?? 0;
        final bw = int.tryParse(bwMatch?.group(1) ?? '') ?? 0;
        final score = (wantedHeight > 0 && height == wantedHeight)
            ? 1000000000 + bw
            : (height * 10000) + (bw ~/ 1000);
        if (score > bestScore) {
          bestScore = score;
          bestUri = playlistUri.resolve(nextUrl).toString();
          bestAudioGroup = audioMatch?.group(1);
        }
      }
      if (bestAudioGroup != null && audioGroupUris.containsKey(bestAudioGroup)) {
        audioPlaylistUrl = audioGroupUris[bestAudioGroup];
      } else {
        audioPlaylistUrl = defaultAudioUri;
      }
      if (bestUri != null) {
        playlistUri = Uri.parse(bestUri);
        playlistText = await fetchText(bestUri);
        if (cancelToken.isCancelled || !_isCurrentItem(item)) return;
      }
    }

    if (RegExp(r'#EXT-X-KEY:.*METHOD=(?!NONE)', caseSensitive: false)
        .hasMatch(playlistText)) {
      _markDownloadPausedWithError(
        item.id,
        'Video ini terenkripsi dan belum bisa diunduh.',
      );
      return;
    }

    ({String? initUrl, List<String> segments}) parseMediaPlaylist(
      Uri baseUri,
      String text,
    ) {
      String? initUrl;
      final mapMatch = RegExp(r'#EXT-X-MAP:.*URI="([^"]+)"').firstMatch(text);
      if (mapMatch != null && mapMatch.group(1) != null) {
        initUrl = baseUri.resolve(mapMatch.group(1)!).toString();
      }
      final segs = <String>[];
      for (final rawLine in text.split(RegExp(r'\r?\n'))) {
        final line = rawLine.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        segs.add(baseUri.resolve(line).toString());
      }
      return (initUrl: initUrl, segments: segs);
    }

    final videoParsed = parseMediaPlaylist(playlistUri, playlistText);
    final videoInitUrl = videoParsed.initUrl;
    final videoSegmentUrls = videoParsed.segments;

    String? audioInitUrl;
    var audioSegmentUrls = const <String>[];
    if (audioPlaylistUrl != null && audioPlaylistUrl.isNotEmpty) {
      try {
        final audioText = await fetchText(audioPlaylistUrl);
        if (cancelToken.isCancelled || !_isCurrentItem(item)) return;
        final audioParsed = parseMediaPlaylist(Uri.parse(audioPlaylistUrl), audioText);
        audioInitUrl = audioParsed.initUrl;
        audioSegmentUrls = audioParsed.segments;
      } catch (_) {
        // Proceed with video-only if audio playlist fetch fails.
      }
    }

    if (videoSegmentUrls.isEmpty) {
      _markDownloadPausedWithError(
        item.id,
        'Daftar segmen video kosong. Coba unduh ulang.',
      );
      return;
    }

    final tmpDir = Directory('${animeFolder.path}/.${baseName}_hls_tmp');
    if (!await tmpDir.exists()) {
      await tmpDir.create(recursive: true);
    }

    final videoSegPaths = List<String>.generate(
      videoSegmentUrls.length,
      (i) => '${tmpDir.path}/seg_${i.toString().padLeft(5, '0')}.ts',
    );
    final audioSegPaths = List<String>.generate(
      audioSegmentUrls.length,
      (i) => '${tmpDir.path}/aud_${i.toString().padLeft(5, '0')}.ts',
    );

    final allJobs = <({String url, String path})>[
      for (var i = 0; i < videoSegmentUrls.length; i++)
        (url: videoSegmentUrls[i], path: videoSegPaths[i]),
      for (var i = 0; i < audioSegmentUrls.length; i++)
        (url: audioSegmentUrls[i], path: audioSegPaths[i]),
    ];

    final totalSegments = allJobs.length;
    var completedSegments = 0;
    var downloadedBytes = 0;

    // Skip already-downloaded segments so pause/resume continues seamlessly.
    final pendingJobs = <({String url, String path})>[];
    for (final job in allJobs) {
      final segFile = File(job.path);
      if (await segFile.exists()) {
        final len = await segFile.length();
        if (len > 0) {
          completedSegments++;
          downloadedBytes += len;
          continue;
        }
      }
      pendingJobs.add(job);
    }

    String? videoInitPath;
    if (videoInitUrl != null) {
      final initFile = File('${tmpDir.path}/init.mp4');
      if (!await initFile.exists() || await initFile.length() == 0) {
        await _downloadDio.download(
          videoInitUrl,
          initFile.path,
          cancelToken: cancelToken,
          options: Options(headers: reqHeaders),
        );
      }
      if (await initFile.exists() && await initFile.length() > 0) {
        videoInitPath = initFile.path;
      }
    }

    String? audioInitPath;
    if (audioInitUrl != null) {
      final audInitFile = File('${tmpDir.path}/aud_init.mp4');
      if (!await audInitFile.exists() || await audInitFile.length() == 0) {
        await _downloadDio.download(
          audioInitUrl,
          audInitFile.path,
          cancelToken: cancelToken,
          options: Options(headers: reqHeaders),
        );
      }
      if (await audInitFile.exists() && await audInitFile.length() > 0) {
        audioInitPath = audInitFile.path;
      }
    }

    var lastNotifMs = 0;
    var lastSampleMs = DateTime.now().millisecondsSinceEpoch;
    var lastSampleBytes = downloadedBytes;
    var emaBytesPerSec = 0.0;
    var nextQueueIdx = 0;
    Object? workerError;

    void reportProgress({bool force = false}) {
      if (_disposed || cancelToken.isCancelled) return;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (!force && nowMs - lastNotifMs < 650) return;
      final deltaMs = nowMs - lastSampleMs;
      final deltaBytes = downloadedBytes - lastSampleBytes;
      if (deltaMs >= 250 && deltaBytes > 0) {
        final instantBps = (deltaBytes * 1000.0) / deltaMs;
        emaBytesPerSec = emaBytesPerSec <= 0
            ? instantBps
            : (emaBytesPerSec * 0.65 + instantBps * 0.35);
        lastSampleMs = nowMs;
        lastSampleBytes = downloadedBytes;
      }
      lastNotifMs = nowMs;

      final avgSegBytes = completedSegments > 0
          ? downloadedBytes / completedSegments
          : 0.0;
      final estTotalBytes = avgSegBytes > 0
          ? (avgSegBytes * totalSegments).round()
          : (item.totalMb * 1024 * 1024).round();
      final receivedMb = downloadedBytes / (1024 * 1024);
      final totalMb = estTotalBytes > downloadedBytes
          ? estTotalBytes / (1024 * 1024)
          : receivedMb + 1;
      final speedLabel = emaBytesPerSec >= 1024 * 1024
          ? '${(emaBytesPerSec / (1024 * 1024)).toStringAsFixed(1)} MB/s'
          : (emaBytesPerSec >= 1024
                ? '${(emaBytesPerSec / 1024).round()} KB/s'
                : '');
      final etaSec = (estTotalBytes > downloadedBytes && emaBytesPerSec > 0)
          ? ((estTotalBytes - downloadedBytes) / emaBytesPerSec)
              .ceil()
              .clamp(1, 3599)
          : 0;

      _updateItemById(
        item.id,
        (curr) => curr.copyWith(
          downloadedMb: receivedMb,
          totalMb: totalMb,
          clearError: true,
        ),
      );
      final current = state.where((e) => e.id == item.id).firstOrNull;
      if (current != null) {
        unawaited(
          _pushLiveProgress(
            current,
            speedLabel: speedLabel,
            etaSecondsOverride: etaSec,
          ),
        );
      }
    }

    Future<void> runWorker() async {
      while (workerError == null && !_disposed && !cancelToken.isCancelled) {
        final pos = nextQueueIdx++;
        if (pos >= pendingJobs.length) return;
        final job = pendingJobs[pos];
        final partPath = '${job.path}.part';

        var saved = false;
        Object? lastErr;
        for (var attempt = 0; attempt < 5 && !saved; attempt++) {
          if (_disposed || cancelToken.isCancelled) return;
          if (attempt > 0) {
            final is429 = lastErr is DioException &&
                lastErr.response?.statusCode == 429;
            final delayMs = is429
                ? (3500 + attempt * 1500)
                : (500 * attempt * attempt);
            await Future<void>.delayed(Duration(milliseconds: delayMs));
            if (_disposed || cancelToken.isCancelled) return;
          }
          try {
            await _downloadDio.download(
              job.url,
              partPath,
              cancelToken: cancelToken,
              deleteOnError: true,
              options: Options(headers: reqHeaders),
            );
            final partFile = File(partPath);
            if (await partFile.exists() && await partFile.length() > 0) {
              final len = await partFile.length();
              await partFile.rename(job.path);
              completedSegments++;
              downloadedBytes += len;
              saved = true;
              reportProgress();
              // Gentle pacing keeps long 700-segment episodes under proxy rate limits.
              await Future<void>.delayed(const Duration(milliseconds: 50));
            }
          } catch (e) {
            lastErr = e;
            if (cancelToken.isCancelled) return;
          }
        }
        if (!saved && !cancelToken.isCancelled) {
          workerError = lastErr ?? StateError('Segment $pos failed');
          return;
        }
      }
    }

    const workerCount = 3;
    await Future.wait<void>(
      List<Future<void>>.generate(workerCount, (_) => runWorker()),
    );

    if (cancelToken.isCancelled || !_isCurrentItem(item)) {
      return;
    }

    if (workerError != null || completedSegments < totalSegments) {
      _markDownloadPausedWithError(
        item.id,
        'Koneksi terputus saat mengunduh segmen. Ketuk Lanjut untuk melanjutkan.',
      );
      return;
    }

    reportProgress(force: true);

    final remux = await SystemNotificationService.remuxHlsToMp4(
      videoInitPath: videoInitPath,
      videoSegmentPaths: videoSegPaths,
      audioInitPath: audioInitPath,
      audioSegmentPaths: audioSegPaths,
      outputPath: finalMp4Path,
    );

    if (!remux.ok) {
      _markDownloadPausedWithError(
        item.id,
        remux.error ?? 'Gagal menggabungkan video ke MP4. Coba kualitas lain.',
      );
      return;
    }

    try {
      await tmpDir.delete(recursive: true);
    } catch (_) {}

    final outFile = File(finalMp4Path);
    final finalBytes = await outFile.exists() ? await outFile.length() : 0;
    if (finalBytes < 64 * 1024) {
      _markDownloadPausedWithError(
        item.id,
        'Hasil video tidak lengkap. Coba unduh ulang.',
      );
      return;
    }

    unawaited(SystemNotificationService.scanMediaFile(finalMp4Path));

    final actualMb = finalBytes / (1024 * 1024);
    _updateItemById(
      item.id,
      (curr) => curr.copyWith(
        totalMb: actualMb,
        downloadedMb: actualMb,
        status: DownloadStatus.completed,
        localFilePath: finalMp4Path,
        clearError: true,
      ),
    );

    final doneItem = state.where((e) => e.id == item.id).firstOrNull;
    if (doneItem != null) {
      unawaited(_syncLocalFileForItem(doneItem));
      unawaited(_pushCompletedNotification(doneItem));
    }
  }

  void _markDownloadPausedWithError(String id, String message) {
    if (_disposed) return;
    _updateItemById(
      id,
      (curr) =>
          curr.copyWith(status: DownloadStatus.paused, errorMessage: message),
    );
    unawaited(SystemNotificationService.cancelDownloadNotification(id));
    final failedItem = state.where((e) => e.id == id).firstOrNull;
    if (failedItem != null) {
      unawaited(
        SystemNotificationService.showNotification(
          stableKey: 'dl_err_${failedItem.id}_${DateTime.now().millisecondsSinceEpoch ~/ 3000}',
          title: 'Unduhan Gagal · Episode ${failedItem.episodeNumber}',
          body: '${failedItem.animeTitle} · $message',
          subText: 'Gagal',
          posterUrl: failedItem.posterUrl,
          route: '/downloads',
          force: true,
        ),
      );
    }
  }

  /// Adds an episode download to the active queue (or resumes if already queued)
  /// and starts a real `.mp4` download via Dio.
  /// Returns `true` if newly queued/resumed, `false` if already completed offline.
  bool enqueue({
    required String animeId,
    required String animeTitle,
    required int episodeNumber,
    required String qualityLabel,
    required double totalMb,
    String? episodeId,
    String? directDownloadUrl,
    Map<String, String>? directHeaders,
    String? posterUrl,
    String? assetPoster,
    bool replaceExisting = false,
  }) {
    final id = '${animeId}_ep_$episodeNumber';
    final existingIndex = state.indexWhere((e) => e.id == id);
    if (existingIndex != -1) {
      final existing = state[existingIndex];
      if (existing.status == DownloadStatus.completed) {
        final sameQuality = existing.qualityLabel.toLowerCase() ==
            qualityLabel.toLowerCase();
        if (!replaceExisting || sameQuality) {
          return false;
        }
        // Replacing an already-downloaded episode with a different quality:
        // remove the old local file and enqueue the newly selected quality.
        _mutationEpoch++;
        unawaited(_deleteLocalFilesForItem(existing));
        final replaced = DownloadItem(
          id: id,
          animeId: animeId,
          animeTitle: animeTitle,
          episodeNumber: episodeNumber,
          qualityLabel: qualityLabel,
          totalMb: totalMb,
          downloadedMb: 0.0,
          status: DownloadStatus.downloading,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
          episodeId: episodeId ?? existing.episodeId,
          posterUrl: posterUrl ?? existing.posterUrl,
          assetPoster: assetPoster ?? existing.assetPoster,
        );
        final updated = [...state];
        updated[existingIndex] = replaced;
        state = updated;
        unawaited(_persist(updated));
        unawaited(_pushLiveProgress(replaced, requestPermissionIfNeeded: true));
        unawaited(
          _startRealDownload(
            replaced,
            directDownloadUrl: directDownloadUrl,
            directHeaders: directHeaders,
          ),
        );
        return true;
      }
      _mutationEpoch++;
      final resumed = existing.copyWith(
        status: DownloadStatus.downloading,
        episodeId: episodeId ?? existing.episodeId,
        totalMb: totalMb > 0 ? totalMb : existing.totalMb,
        clearError: true,
      );
      final updated = [...state];
      updated[existingIndex] = resumed;
      state = updated;
      unawaited(_persist(updated));
      unawaited(_pushLiveProgress(resumed, requestPermissionIfNeeded: true));
      unawaited(
        _startRealDownload(
          resumed,
          directDownloadUrl: directDownloadUrl,
          directHeaders: directHeaders,
        ),
      );
      return true;
    }

    _mutationEpoch++;
    final item = DownloadItem(
      id: id,
      animeId: animeId,
      animeTitle: animeTitle,
      episodeNumber: episodeNumber,
      qualityLabel: qualityLabel,
      totalMb: totalMb,
      downloadedMb: 0.0,
      status: DownloadStatus.downloading,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      episodeId: episodeId,
      posterUrl: posterUrl,
      assetPoster: assetPoster,
    );
    final next = <DownloadItem>[item, ...state];
    state = next;
    unawaited(_persist(next));
    unawaited(_pushLiveProgress(item, requestPermissionIfNeeded: true));
    unawaited(
      _startRealDownload(
        item,
        directDownloadUrl: directDownloadUrl,
        directHeaders: directHeaders,
      ),
    );
    return true;
  }

  void togglePause(String id) {
    _mutationEpoch++;
    DownloadItem? toggled;
    final next = state
        .map((item) {
          if (item.id != id || item.status == DownloadStatus.completed) {
            return item;
          }
          final nextStatus = item.status == DownloadStatus.downloading
              ? DownloadStatus.paused
              : DownloadStatus.downloading;
          final updated = item.copyWith(
            status: nextStatus,
            clearError: nextStatus == DownloadStatus.downloading,
          );
          toggled = updated;
          return updated;
        })
        .toList(growable: false);
    state = next;
    unawaited(_persist(next));
    if (toggled != null) {
      if (toggled!.status == DownloadStatus.paused) {
        _cancelActiveDownload(id, reason: 'paused');
        unawaited(_pushLiveProgress(toggled!));
      } else {
        unawaited(_pushLiveProgress(toggled!, requestPermissionIfNeeded: true));
        unawaited(_startRealDownload(toggled!));
      }
    }
  }

  Future<void> removeItem(String id) async {
    _mutationEpoch++;
    _cancelActiveDownload(id, reason: 'removed');
    DownloadItem? removed;
    final remaining = <DownloadItem>[];
    for (final item in state) {
      if (item.id == id) {
        removed = item;
      } else {
        remaining.add(item);
      }
    }
    state = remaining;
    await _persist(remaining);
    if (removed != null) {
      await _deleteLocalFilesForItem(removed);
    }
    unawaited(SystemNotificationService.cancelDownloadNotification(id));
  }

  Future<void> clearAll() async {
    _mutationEpoch++;
    for (final token in _cancelTokens.values) {
      if (!token.isCancelled) token.cancel('clearAll');
    }
    _cancelTokens.clear();
    final previous = state;
    state = const <DownloadItem>[];
    await _persist(const <DownloadItem>[]);
    await _deleteAllLocalDownloadFiles(previous);
    for (final item in previous) {
      unawaited(SystemNotificationService.cancelDownloadNotification(item.id));
    }
  }
}

final downloadsProvider =
    NotifierProvider<DownloadsNotifier, List<DownloadItem>>(
      DownloadsNotifier.new,
    );

/// Real live total downloaded storage label (e.g., `0 MB`, `320 MB`, `1.84 GB`).
final totalDownloadStorageLabelProvider = Provider<String>((ref) {
  final items = ref.watch(downloadsProvider);
  final totalMb = items.fold<double>(0.0, (sum, e) => sum + e.downloadedMb);
  return formatDownloadSizeMb(totalMb);
});
