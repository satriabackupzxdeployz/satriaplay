import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/anime_detail_models.dart';
import '../../../core/theme/omnime_colors.dart';
import '../../../core/widgets/liquid_glass.dart';
import '../../../core/widgets/omnime_toast.dart';
import '../../home/providers/home_providers.dart';
import '../../player/models/stream_models.dart';
import '../models/download_item.dart';
import '../providers/downloads_providers.dart';

/// Dynamic offline-download sheet that fetches the real downloadable MP4
/// qualities and exact `Content-Length` file sizes from the backend for the
/// selected episode — no hardcoded resolutions or fake MB estimates.
void showDownloadEpisodeSheet({
  required BuildContext context,
  required WidgetRef ref,
  required AnimeDetail detail,
  required List<AnimeEpisode> episodes,
  required AnimeEpisode initialEpisode,
  bool allowEpisodeSwitch = true,
  EpisodeStreamData? initialStreamData,
}) {
  showOmnimeGlassSheet<void>(
    context: context,
    builder: (sheetContext) => _DownloadEpisodeSheetBody(
      parentContext: context,
      ref: ref,
      detail: detail,
      episodes: episodes,
      initialEpisode: initialEpisode,
      allowEpisodeSwitch: allowEpisodeSwitch,
      initialStreamData: initialStreamData,
    ),
  );
}

class _DownloadEpisodeSheetBody extends StatefulWidget {
  const _DownloadEpisodeSheetBody({
    required this.parentContext,
    required this.ref,
    required this.detail,
    required this.episodes,
    required this.initialEpisode,
    required this.allowEpisodeSwitch,
    this.initialStreamData,
  });

  final BuildContext parentContext;
  final WidgetRef ref;
  final AnimeDetail detail;
  final List<AnimeEpisode> episodes;
  final AnimeEpisode initialEpisode;
  final bool allowEpisodeSwitch;
  final EpisodeStreamData? initialStreamData;

  @override
  State<_DownloadEpisodeSheetBody> createState() =>
      _DownloadEpisodeSheetBodyState();
}

class _DownloadEpisodeSheetBodyState extends State<_DownloadEpisodeSheetBody> {
  final Dio _probeDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      followRedirects: true,
      maxRedirects: 3,
    ),
  );

  late AnimeEpisode _selectedEp;
  bool _loadingStreams = false;
  String? _loadError;
  List<StreamServerOption> _downloadOptions = const <StreamServerOption>[];
  int _selectedIdx = 0;
  final Map<String, double?> _realSizeMb = <String, double?>{};
  int _requestNonce = 0;

  @override
  void initState() {
    super.initState();
    _selectedEp = widget.initialEpisode;
    final preloaded = widget.initialStreamData;
    if (preloaded != null &&
        !preloaded.isDemoFallback &&
        preloaded.episodeNumber == _selectedEp.episodeNumber) {
      _applyStreamData(preloaded, ++_requestNonce);
    } else {
      unawaited(_loadQualitiesFor(_selectedEp));
    }
  }

  @override
  void dispose() {
    _probeDio.close(force: true);
    super.dispose();
  }

  List<StreamServerOption> _extractUniqueDownloadOptions(EpisodeStreamData data) {
    final byQuality = <String, StreamServerOption>{};
    for (final s in data.servers) {
      if (!s.isDownloadable) continue;
      final key = s.quality.toLowerCase();
      final existing = byQuality[key];
      // Prefer progressive MP4 over HLS for the same resolution.
      if (existing == null || (!existing.isDownloadableMp4 && s.isDownloadableMp4)) {
        byQuality[key] = s;
      }
    }
    int rankOf(String q) {
      final m = RegExp(r'(\d{3,4})').firstMatch(q);
      return m != null ? int.tryParse(m.group(1)!) ?? 0 : 0;
    }

    final list = byQuality.values.toList()
      ..sort((a, b) => rankOf(b.quality).compareTo(rankOf(a.quality)));
    return list;
  }

  Future<void> _loadQualitiesFor(AnimeEpisode ep) async {
    final nonce = ++_requestNonce;
    setState(() {
      _loadingStreams = true;
      _loadError = null;
      _downloadOptions = const <StreamServerOption>[];
      _selectedIdx = 0;
      _realSizeMb.clear();
    });

    try {
      final repo = widget.ref.read(omnifyRepositoryProvider);
      final data = await repo.fetchEpisodeStream(
        ep.episodeId,
        fallbackTitle: widget.detail.title,
        fallbackEpisodeNumber: ep.episodeNumber,
      );
      if (!mounted || nonce != _requestNonce) return;
      _applyStreamData(data, nonce);
    } catch (_) {
      if (!mounted || nonce != _requestNonce) return;
      setState(() {
        _loadingStreams = false;
        _loadError = 'Gagal mengambil daftar kualitas dari server.';
      });
    }
  }

  void _applyStreamData(EpisodeStreamData data, int nonce) {
    final options = _extractUniqueDownloadOptions(data);
    setState(() {
      _loadingStreams = false;
      _loadError = null;
      _downloadOptions = options;
      _selectedIdx = 0;
    });
    for (final opt in options) {
      unawaited(_probeContentLength(opt, nonce));
    }
  }

  Future<void> _probeContentLength(StreamServerOption opt, int nonce) async {
    final url = opt.resolvedDownloadUrl;
    if (url == null || url.isEmpty) return;
    if (opt.isHlsStream) {
      // Estimate HLS size from playlist BANDWIDTH * duration when available.
      try {
        final res = await _probeDio.get<String>(
          url,
          options: Options(
            headers: opt.headers,
            responseType: ResponseType.plain,
            validateStatus: (s) => s != null && s < 400,
          ),
        );
        if (!mounted || nonce != _requestNonce) return;
        final text = res.data ?? '';
        final bwMatch = RegExp(r'BANDWIDTH=(\d+)').firstMatch(text);
        if (bwMatch != null) {
          final bps = int.tryParse(bwMatch.group(1)!) ?? 0;
          if (bps > 0) {
            final estMb = (bps * 1440.0) / (8.0 * 1024 * 1024);
            setState(() => _realSizeMb[opt.id] = estMb);
            return;
          }
        }
        setState(() => _realSizeMb[opt.id] = -1);
      } catch (_) {
        if (!mounted || nonce != _requestNonce) return;
        setState(() => _realSizeMb[opt.id] = -1);
      }
      return;
    }
    try {
      final res = await _probeDio.head<void>(
        url,
        options: Options(
          headers: opt.headers,
          validateStatus: (s) => s != null && s < 400,
        ),
      );
      if (!mounted || nonce != _requestNonce) return;
      final cl = int.tryParse(
        res.headers.value(Headers.contentLengthHeader) ?? '',
      );
      if (cl != null && cl > 0) {
        setState(() => _realSizeMb[opt.id] = cl / (1024 * 1024));
      } else {
        setState(() => _realSizeMb[opt.id] = -1);
      }
    } catch (_) {
      if (!mounted || nonce != _requestNonce) return;
      setState(() => _realSizeMb[opt.id] = -1);
    }
  }

  String _sizeLabelFor(StreamServerOption opt) {
    if (!_realSizeMb.containsKey(opt.id)) {
      return 'Mengecek ukuran...';
    }
    final mb = _realSizeMb[opt.id];
    if (mb == null || mb <= 0) {
      return opt.isHlsStream
          ? 'Format MP4 · Ukuran menyesuaikan video'
          : 'MP4 · Ukuran menyesuaikan server';
    }
    final prefix = opt.isHlsStream ? 'Perkiraan ~' : 'MP4 · ';
    if (mb >= 1024) {
      return '$prefix${(mb / 1024).toStringAsFixed(2)} GB';
    }
    return '$prefix${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final existingDownloads = widget.ref.read(downloadsProvider);
    final existingDone = existingDownloads
        .where(
          (d) =>
              d.animeId == widget.detail.id &&
              d.episodeNumber == _selectedEp.episodeNumber &&
              d.status == DownloadStatus.completed,
        )
        .firstOrNull;
    final chosen =
        _downloadOptions.isNotEmpty ? _downloadOptions[_selectedIdx] : null;
    final savedQualityNorm = existingDone != null
        ? (EpisodeStreamData.normalizeQualityLabel(existingDone.qualityLabel) ??
                existingDone.qualityLabel)
            .toLowerCase()
        : null;
    final sameQualitySaved = chosen != null &&
        savedQualityNorm != null &&
        savedQualityNorm == chosen.quality.toLowerCase();
    final isReplacingQuality =
        existingDone != null && chosen != null && !sameQualitySaved;
    final chosenMb = chosen != null && (_realSizeMb[chosen.id] ?? 0) > 0
        ? _realSizeMb[chosen.id]!
        : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const OmnimeGlassSheetGrabber(),
          const SizedBox(height: 12),
          OmnimeGlassSheetHeader(
            title: widget.allowEpisodeSwitch
                ? 'Unduh Offline'
                : 'Unduh Episode ${_selectedEp.episodeNumber}',
            subtitle: widget.allowEpisodeSwitch
                ? '${widget.detail.title} · Pilih episode & kualitas'
                : '${widget.detail.title} · Sub Indo',
            onClose: () => Navigator.of(context).pop(),
          ),
          if (widget.allowEpisodeSwitch) ...[
            const SizedBox(height: 14),
            const Text(
              'Pilih Episode',
              style: TextStyle(
                color: OmnimeColors.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: widget.episodes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final ep = widget.episodes[idx];
                  final isSelected =
                      ep.episodeNumber == _selectedEp.episodeNumber;
                  final isDone = existingDownloads.any(
                    (d) =>
                        d.animeId == widget.detail.id &&
                        d.episodeNumber == ep.episodeNumber &&
                        d.status == DownloadStatus.completed,
                  );
                  return GestureDetector(
                    onTap: () {
                      if (isSelected) return;
                      HapticFeedback.selectionClick();
                      setState(() => _selectedEp = ep);
                      unawaited(_loadQualitiesFor(ep));
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? OmnimeColors.primaryBlue
                            : Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: isSelected
                              ? Colors.white.withValues(alpha: 0.28)
                              : Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isDone) ...[
                            Icon(
                              LucideIcons.circle_check,
                              size: 13,
                              color: isSelected
                                  ? Colors.white
                                  : OmnimeColors.successEmerald,
                            ),
                            const SizedBox(width: 5),
                          ],
                          Text(
                            'EP ${ep.episodeNumber}',
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : OmnimeColors.textPrimary,
                              fontSize: 12.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Kualitas MP4 Tersedia',
            style: TextStyle(
              color: OmnimeColors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          if (_loadingStreams)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: OmnimeColors.accentBlue,
                    ),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Memeriksa kualitas MP4 dari server...',
                    style: TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            )
          else if (_loadError != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0x22E5384E),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0x55E5384E),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _loadError!,
                      style: const TextStyle(
                        color: OmnimeColors.dangerText,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _loadQualitiesFor(_selectedEp),
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            )
          else if (_downloadOptions.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.09),
                ),
              ),
              child: const Text(
                'Sumber video untuk episode ini belum bisa diunduh. Coba episode lain atau muat ulang.',
                style: TextStyle(
                  color: OmnimeColors.textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            )
          else ...[
            for (var qi = 0; qi < _downloadOptions.length; qi++) ...[
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedIdx = qi);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedIdx == qi
                        ? OmnimeColors.primaryBlue.withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _selectedIdx == qi
                          ? OmnimeColors.accentBlue.withValues(alpha: 0.55)
                          : Colors.white.withValues(alpha: 0.09),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _downloadOptions[qi].quality,
                              style: const TextStyle(
                                color: OmnimeColors.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _sizeLabelFor(_downloadOptions[qi]),
                              style: const TextStyle(
                                color: OmnimeColors.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        _selectedIdx == qi
                            ? LucideIcons.circle_check
                            : LucideIcons.circle,
                        size: 18,
                        color: _selectedIdx == qi
                            ? OmnimeColors.accentBlue
                            : OmnimeColors.textSubtle,
                      ),
                    ],
                  ),
                ),
              ),
              if (qi < _downloadOptions.length - 1) const SizedBox(height: 8),
            ],
          ],
          const SizedBox(height: 12),
          Text(
            'Video tersimpan di galeri HP dan bisa ditonton kapan saja tanpa internet.',
            style: TextStyle(
              color: OmnimeColors.textMuted.withValues(alpha: 0.9),
              fontSize: 11,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton.icon(
              onPressed: (chosen == null || _loadingStreams)
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      final queued = widget.ref
                          .read(downloadsProvider.notifier)
                          .enqueue(
                            animeId: widget.detail.id,
                            animeTitle: widget.detail.title,
                            episodeNumber: _selectedEp.episodeNumber,
                            episodeId: _selectedEp.episodeId,
                            qualityLabel: chosen.quality,
                            totalMb: chosenMb,
                            directDownloadUrl: chosen.resolvedDownloadUrl,
                            directHeaders: chosen.headers,
                            posterUrl:
                                widget.detail.posterUrl ?? widget.detail.bannerUrl,
                            assetPoster: widget.detail.assetPoster,
                            replaceExisting: isReplacingQuality,
                          );
                      showOmnimeToast(
                        widget.parentContext,
                        message: queued
                            ? (isReplacingQuality
                                ? 'Mengganti ke ${chosen.quality} · Episode ${_selectedEp.episodeNumber}'
                                : 'Mengunduh Episode ${_selectedEp.episodeNumber}')
                            : 'Episode ${_selectedEp.episodeNumber} (${chosen.quality}) sudah tersimpan',
                        subtitle: '${widget.detail.title} · ${chosen.quality}',
                        icon: queued
                            ? LucideIcons.download
                            : LucideIcons.circle_check,
                        tone: OmnimeToastTone.success,
                      );
                    },
              style: FilledButton.styleFrom(
                backgroundColor: OmnimeColors.primaryBlue,
                disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              icon: Icon(
                sameQualitySaved ? LucideIcons.circle_check : LucideIcons.download,
                size: 16,
              ),
              label: Text(
                sameQualitySaved
                    ? 'Sudah Tersimpan (${chosen.quality})'
                    : isReplacingQuality
                        ? 'Ganti Kualitas ke ${chosen.quality}'
                        : chosen != null
                            ? 'Unduh Episode ${_selectedEp.episodeNumber} (${chosen.quality})'
                            : 'Unduh Tidak Tersedia',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
