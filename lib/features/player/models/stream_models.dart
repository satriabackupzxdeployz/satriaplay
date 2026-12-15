import 'package:video_player/video_player.dart';

import '../../../core/models/anime_detail_models.dart';
import '../../../core/models/anime_models.dart';

/// Shared URL/origin validator for direct media streams and embed WebViews.
/// Prevents cleartext `http://`, LAN/metadata SSRF targets, binary downloads,
/// and 2-label public-suffix open redirects (e.g. `*.co.id`, `*.blogspot.com`).
abstract final class StreamUrlSecurity {
  static const List<String> _disallowedPayloadExtensions = <String>[
    '.apk', '.xapk', '.apkm', '.aab', '.exe', '.msi', '.bat', '.cmd', '.sh',
    '.dmg', '.pkg',
  ];

  static String _normalizeHost(String rawHost) {
    var h = rawHost.toLowerCase().trim().replaceAll(RegExp(r'\.+$'), '');
    if (h.startsWith('[') && h.endsWith(']') && h.length >= 2) {
      h = h.substring(1, h.length - 1);
    }
    return h;
  }

  static bool _isDisallowedIpv4Bytes(List<int> b) {
    if (b.length != 4) return true;
    final a = b[0];
    final c = b[1];
    if (a == 0 || a == 10 || a == 127 || a >= 224) return true;
    if (a == 100 && c >= 64 && c <= 127) return true; // CGNAT
    if (a == 169 && c == 254) return true; // Link-local / cloud metadata
    if (a == 172 && c >= 16 && c <= 31) return true; // RFC1918
    if (a == 192 && c == 168) return true; // RFC1918
    return false;
  }

  static List<int>? _tryParseIpv4(String host) {
    try {
      return Uri.parseIPv4Address(host);
    } on FormatException {
      return null;
    }
  }

  static List<int>? _tryParseIpv6(String host) {
    if (!host.contains(':')) return null;
    try {
      return Uri.parseIPv6Address(host);
    } on FormatException {
      return null;
    }
  }

  static bool _isDisallowedIpv6Bytes(List<int> b) {
    if (b.length != 16) return true;
    final allZero = b.every((v) => v == 0);
    if (allZero) return true;
    final isLoopback =
        b.sublist(0, 15).every((v) => v == 0) && b[15] == 1;
    if (isLoopback) return true;
    if (b[0] == 0xFE && (b[1] & 0xC0) == 0x80) return true; // fe80::/10
    if ((b[0] & 0xFE) == 0xFC) return true; // fc00::/7 ULA
    if (b[0] == 0xFF) return true; // ff00::/8 multicast
    final isV4Mapped = b.sublist(0, 10).every((v) => v == 0) &&
        b[10] == 0xFF &&
        b[11] == 0xFF;
    if (isV4Mapped) {
      return _isDisallowedIpv4Bytes(b.sublist(12, 16));
    }
    return false;
  }

  static bool isSafeExternalHost(String rawHost) {
    final host = _normalizeHost(rawHost);
    if (host.isEmpty ||
        host.contains(RegExp(r'\s')) ||
        host.contains('@')) {
      return false;
    }
    if (host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local') ||
        host.endsWith('.internal') ||
        host.endsWith('.arpa')) {
      return false;
    }
    final ipv4 = _tryParseIpv4(host);
    if (ipv4 != null) {
      return !_isDisallowedIpv4Bytes(ipv4);
    }
    final ipv6 = _tryParseIpv6(host);
    if (ipv6 != null) {
      return !_isDisallowedIpv6Bytes(ipv6);
    }
    return true;
  }

  static bool isSafeExternalMediaUri(Uri? uri) {
    if (uri == null) return false;
    if (uri.scheme.toLowerCase() != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    return isSafeExternalHost(uri.host);
  }

  static bool isDisallowedPayloadUri(Uri uri) {
    final lowerPath = uri.path.toLowerCase();
    for (final ext in _disallowedPayloadExtensions) {
      if (lowerPath.endsWith(ext)) return true;
    }
    return false;
  }

  static bool isSameOriginOrSubdomain(String candidateHost, String baseHost) {
    final c = _normalizeHost(candidateHost);
    final b = _normalizeHost(baseHost);
    if (!isSafeExternalHost(c) || !isSafeExternalHost(b)) return false;
    if (c == b) return true;

    // Never share subdomain scopes when either side is a raw IP literal.
    if (_tryParseIpv4(b) != null ||
        _tryParseIpv6(b) != null ||
        _tryParseIpv4(c) != null ||
        _tryParseIpv6(c) != null) {
      return false;
    }

    return c.endsWith('.$b');
  }
}

/// Skip segment interval (OP / Intro or ED / Ending) parsed from
/// `data.skip_times` returned by `GET /anime/episode?id=<episodeId>`.
class SkipInterval {
  const SkipInterval({
    required this.startSeconds,
    required this.endSeconds,
  });

  final int startSeconds;
  final int endSeconds;

  int get durationSeconds => (endSeconds - startSeconds).clamp(0, 3600);

  bool contains(int positionSeconds) =>
      endSeconds > startSeconds &&
      positionSeconds >= startSeconds &&
      positionSeconds < endSeconds;

  @override
  String toString() => 'SkipInterval(${startSeconds}s..${endSeconds}s)';
}

/// Quality option parsed strictly from the backend `/anime/episode` response.
class StreamQualityOption {
  const StreamQualityOption({
    required this.label,
    required this.badge,
    required this.estimatedSizeLabel,
    required this.bitrateLabel,
    this.url,
    this.serverId,
    this.isDirectVideo = false,
    this.headers = const <String, String>{},
  });

  final String label; // e.g. '1080p', '720p', '480p', '360p', 'Auto'
  final String badge; // e.g. 'Full HD', 'HD', 'SD', 'Hemat Kuota', 'Adaptif'
  final String estimatedSizeLabel; // e.g. '~140 MB/eps'
  final String bitrateLabel; // e.g. '4.8 Mbps'
  final String? url;
  final String? serverId;
  final bool isDirectVideo;
  final Map<String, String> headers;

  String get displayWithBadge {
    if (badge == 'Full HD' || badge == 'HD' || badge == 'SD') {
      return '$label $badge';
    }
    return label;
  }

  String get tagLabel {
    switch (label) {
      case '2160p':
      case '4K':
      case '1080p':
        return 'Tajam maksimal';
      case '720p':
        return 'Hemat kuota';
      case '480p':
        return 'Ringan & stabil';
      case '360p':
      case '240p':
        return 'Super hemat';
      default:
        return 'Otomatis';
    }
  }
}

/// CDN / mirror option parsed strictly from the backend `/anime/episode` response.
class StreamServerOption {
  const StreamServerOption({
    required this.id,
    required this.name,
    required this.shortLabel,
    required this.subtitle,
    required this.url,
    this.downloadUrl,
    this.quality = 'Auto',
    this.isDirectVideo = false,
    this.headers = const <String, String>{},
  });

  final String id;
  final String name;
  final String shortLabel;
  final String subtitle;
  final String url;
  final String? downloadUrl;
  final String quality;
  final bool isDirectVideo;
  final Map<String, String> headers;

  bool get isHlsStream =>
      url.toLowerCase().contains('.m3u8') ||
      subtitle.toLowerCase().contains('hls');

  bool get isDownloadableMp4 =>
      isDirectVideo &&
      !isHlsStream &&
      (downloadUrl?.isNotEmpty == true || url.trim().isNotEmpty);

  /// True for any direct media stream (progressive MP4 or HLS `.m3u8`) that
  /// can be saved offline as a local `.mp4` file.
  bool get isDownloadable =>
      isDirectVideo &&
      (downloadUrl?.isNotEmpty == true || url.trim().isNotEmpty);

  String? get resolvedDownloadUrl {
    if (!isDownloadable) return null;
    if (isHlsStream) {
      final clean = url.trim();
      return clean.isEmpty ? null : clean;
    }
    if (downloadUrl != null && downloadUrl!.trim().isNotEmpty) {
      return downloadUrl!.trim();
    }
    final clean = url.trim();
    if (clean.isEmpty) return null;
    if (clean.contains('download=1')) return clean;
    final sep = clean.contains('?') ? '&' : '?';
    return '$clean${sep}download=1';
  }
}

/// Complete resolved stream payload from `GET /anime/episode?id=<episodeId>`.
class EpisodeStreamData {
  const EpisodeStreamData({
    required this.episodeId,
    required this.title,
    this.episodeNumber = 1,
    this.introSkip,
    this.endingSkip,
    this.durationSeconds = 1440,
    this.servers = const <StreamServerOption>[],
    this.qualities = const <StreamQualityOption>[],
    this.isDemoFallback = false,
  });

  final String episodeId;
  final String title;
  final int episodeNumber;
  final SkipInterval? introSkip;
  final SkipInterval? endingSkip;
  final int durationSeconds;
  final List<StreamServerOption> servers;
  final List<StreamQualityOption> qualities;
  final bool isDemoFallback;

  bool get hasPlayableStream =>
      servers.any((s) => s.url.trim().isNotEmpty) ||
      qualities.any((q) => (q.url ?? '').trim().isNotEmpty);

  static bool looksLikeDirectVideoUrl(String url, {String? mimeType}) {
    final lowerUrl = url.toLowerCase().trim();
    final lowerMime = (mimeType ?? '').toLowerCase().trim();
    if (lowerMime.contains('video/') ||
        lowerMime.contains('mpegurl') ||
        lowerMime.contains('mp4') ||
        lowerMime.contains('hls')) {
      return true;
    }
    final cleanPath = lowerUrl.split('?').first.split('#').first;
    return cleanPath.endsWith('.m3u8') ||
        cleanPath.endsWith('.mp4') ||
        cleanPath.endsWith('.mkv') ||
        cleanPath.endsWith('.webm') ||
        cleanPath.endsWith('.ts') ||
        lowerUrl.contains('master.m3u8') ||
        lowerUrl.contains('.m3u8?') ||
        lowerUrl.contains('.mp4?');
  }

  /// Appends `.m3u8` to extension-less HLS URLs.
  ///
  /// ExoPlayer picks its media source from the URL extension
  /// (`Util.inferContentType`); a `/proxy/stream/<token>` URL with no extension
  /// gets treated as progressive MP4 and fails with "None of the available
  /// extractors could read the stream". Server-side HLS URLs already carry the
  /// suffix, this is the safety net for cached payloads.
  static String withHlsUrlSuffix(String url, {String? mimeType}) {
    final mime = (mimeType ?? '').toLowerCase();
    final looksHls = mime.contains('mpegurl') || mime.contains('hls');
    if (!looksHls) return url;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.path.isEmpty || uri.path.endsWith('.m3u8')) {
      return url;
    }
    final lastSegment = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
    if (lastSegment.contains('.')) return url;
    return uri.replace(path: '${uri.path}.m3u8').toString();
  }

  /// Normalizes an API quality string without inventing a higher resolution.
  /// Returns `null` when no explicit resolution is present.
  static String? normalizeQualityLabel(String? raw) {
    final lower = (raw ?? '').toLowerCase().trim();
    if (lower.isEmpty) return null;
    if (lower.contains('2160') || lower.contains('4k')) return '4K';
    if (lower.contains('1440') || lower.contains('2k')) return '1440p';
    if (lower.contains('1080') || lower.contains('fhd') || lower.contains('full hd')) {
      return '1080p';
    }
    if (lower.contains('720') || lower == 'hd') return '720p';
    if (lower.contains('480') || lower == 'sd') return '480p';
    if (lower.contains('360')) return '360p';
    if (lower.contains('240')) return '240p';
    if (lower.contains('auto') || lower.contains('hls') || lower.contains('default')) {
      return 'Auto';
    }
    final numeric = RegExp(r'(\d{3,4})p?', caseSensitive: false).firstMatch(lower);
    if (numeric != null) return '${numeric.group(1)}p';
    return null;
  }

  static int qualitySortRank(String label) {
    switch (label) {
      case '4K':
      case '2160p':
        return 2160;
      case '1440p':
        return 1440;
      case '1080p':
        return 1080;
      case '720p':
        return 720;
      case '480p':
        return 480;
      case '360p':
        return 360;
      case '240p':
        return 240;
      case 'Auto':
        return 10000;
      default:
        final m = RegExp(r'(\d+)').firstMatch(label);
        return m != null ? (int.tryParse(m.group(1)!) ?? 0) : 0;
    }
  }

  /// Selects the best matching quality label for a user's preferred height
  /// (`null` means Auto / default server priority).
  static String pickPreferredQualityLabel(
    List<StreamQualityOption> qualities, {
    int? preferredHeight,
  }) {
    if (qualities.isEmpty) return '';
    if (preferredHeight == null) {
      return qualities.first.label;
    }
    final exact = qualities
        .where((q) => qualitySortRank(q.label) == preferredHeight)
        .cast<StreamQualityOption?>()
        .firstOrNull;
    if (exact != null) return exact.label;

    final numeric = qualities
        .where((q) {
          final r = qualitySortRank(q.label);
          return r > 0 && r < 10000;
        })
        .toList(growable: false);
    if (numeric.isEmpty) {
      return qualities.first.label;
    }

    final underOrEqual = numeric
        .where((q) => qualitySortRank(q.label) <= preferredHeight)
        .toList(growable: false);
    if (underOrEqual.isNotEmpty) {
      underOrEqual.sort(
        (a, b) => qualitySortRank(b.label).compareTo(qualitySortRank(a.label)),
      );
      return underOrEqual.first.label;
    }
    final sortedAsc = List<StreamQualityOption>.from(numeric)
      ..sort(
        (a, b) => qualitySortRank(a.label).compareTo(qualitySortRank(b.label)),
      );
    return sortedAsc.first.label;
  }

  static (String, String, String) _metadataForQuality(String label) {
    switch (label) {
      case '4K':
      case '2160p':
        return ('Ultra HD', 'Detail ultra tajam', '12.0 Mbps');
      case '1440p':
        return ('QHD', 'Sangat tajam', '7.5 Mbps');
      case '1080p':
        return ('Full HD', 'Tajam maksimal', '4.8 Mbps');
      case '720p':
        return ('HD', 'Jernih & seimbang', '2.4 Mbps');
      case '480p':
        return ('SD', 'Lancar & stabil', '1.2 Mbps');
      case '360p':
      case '240p':
        return ('Hemat Kuota', 'Ringan di jaringan lambat', '0.6 Mbps');
      default:
        return ('Adaptif', 'Sesuai kecepatan jaringan', 'Auto');
    }
  }

  static SkipInterval? _parseSkipInterval(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final inner = map['interval'] is Map
        ? Map<String, dynamic>.from(map['interval'] as Map)
        : map;

    int? readSec(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.round();
      if (v is String) {
        final s = v.trim();
        final asNum = double.tryParse(s);
        if (asNum != null) return asNum.round();
        // Support MM:SS or HH:MM:SS clock strings
        final parts = s.split(':').map((e) => int.tryParse(e.trim())).toList();
        if (parts.length == 2 && parts[0] != null && parts[1] != null) {
          return parts[0]! * 60 + parts[1]!;
        }
        if (parts.length == 3 &&
            parts[0] != null &&
            parts[1] != null &&
            parts[2] != null) {
          return parts[0]! * 3600 + parts[1]! * 60 + parts[2]!;
        }
      }
      return null;
    }

    final start = readSec(
      inner['start'] ??
          inner['start_time'] ??
          inner['startTime'] ??
          inner['from'] ??
          inner['begin'],
    );
    final end = readSec(
      inner['end'] ??
          inner['end_time'] ??
          inner['endTime'] ??
          inner['to'] ??
          inner['finish'],
    );
    if (start != null && end != null && start >= 0 && end > start) {
      return SkipInterval(startSeconds: start, endSeconds: end);
    }
    return null;
  }

  static (SkipInterval?, SkipInterval?) _parseSkipTimes(
    Map<String, dynamic> json,
  ) {
    SkipInterval? intro;
    SkipInterval? ending;

    void inspectNode(dynamic raw) {
      if (raw is List) {
        for (final item in raw) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final kind = (map['skip_type'] ??
                  map['skipType'] ??
                  map['type'] ??
                  map['kind'] ??
                  map['label'] ??
                  '')
              .toString()
              .toLowerCase()
              .trim();
          final parsed = _parseSkipInterval(map);
          if (parsed == null) continue;
          if (kind == 'op' ||
              kind == 'mixed-op' ||
              kind.contains('intro') ||
              kind.contains('opening')) {
            intro ??= parsed;
          } else if (kind == 'ed' ||
              kind == 'mixed-ed' ||
              kind.contains('outro') ||
              kind.contains('ending') ||
              kind.contains('credit')) {
            ending ??= parsed;
          }
        }
      } else if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        for (final key in const ['op', 'intro', 'opening', 'mixed_op', 'mixed-op']) {
          if (map[key] != null) {
            intro ??= _parseSkipInterval(map[key]);
          }
        }
        for (final key in const ['ed', 'outro', 'ending', 'credits', 'mixed_ed', 'mixed-ed']) {
          if (map[key] != null) {
            ending ??= _parseSkipInterval(map[key]);
          }
        }
        if (map['results'] is List) {
          inspectNode(map['results']);
        }
      }
    }

    if (json['skip_times'] != null) {
      inspectNode(json['skip_times']);
    }
    if (json['skipTimes'] != null) {
      inspectNode(json['skipTimes']);
    }
    if (intro == null && (json['intro'] != null || json['skip_intro'] != null)) {
      intro = _parseSkipInterval(json['intro'] ?? json['skip_intro']);
    }
    if (ending == null &&
        (json['outro'] != null ||
            json['ending'] != null ||
            json['skip_ending'] != null)) {
      ending = _parseSkipInterval(
        json['outro'] ?? json['ending'] ?? json['skip_ending'],
      );
    }

    return (intro, ending);
  }

  factory EpisodeStreamData.fromJson(
    Map<String, dynamic> json, {
    required String episodeId,
    String? fallbackTitle,
    int? fallbackEpisodeNumber,
  }) {
    String? parseStr(dynamic v) {
      final s = v?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    int? parseInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) {
        final match = RegExp(r'\d+').firstMatch(v);
        if (match != null) return int.tryParse(match.group(0)!);
      }
      return null;
    }

    const allowedStreamHeaders = <String>{'referer', 'origin', 'user-agent'};
    Map<String, String> parseHeaders(dynamic raw) {
      if (raw is! Map) return const <String, String>{};
      final out = <String, String>{};
      raw.forEach((k, v) {
        final key = k?.toString().trim() ?? '';
        final val = v?.toString().trim() ?? '';
        if (key.isNotEmpty &&
            val.isNotEmpty &&
            allowedStreamHeaders.contains(key.toLowerCase())) {
          out[key] = val;
        }
      });
      return out;
    }

    final rootHeaders = parseHeaders(json['headers']);
    final servers = <StreamServerOption>[];
    final qualityMap = <String, StreamQualityOption>{};
    final seenUrls = <String>{};

    void registerSource({
      required String url,
      String? downloadUrl,
      String? serverName,
      String? qualityRaw,
      String? mimeType,
      String? subtitle,
      Map<String, String>? headers,
    }) {
      final cleanedUrl = withHlsUrlSuffix(url.trim(), mimeType: mimeType);
      final parsedUri = Uri.tryParse(cleanedUrl);
      if (!StreamUrlSecurity.isSafeExternalMediaUri(parsedUri) ||
          StreamUrlSecurity.isDisallowedPayloadUri(parsedUri!)) {
        return;
      }
      String? safeDownloadUrl;
      final rawDl = downloadUrl?.trim();
      if (rawDl != null && rawDl.isNotEmpty) {
        final dlUri = Uri.tryParse(rawDl);
        if (StreamUrlSecurity.isSafeExternalMediaUri(dlUri) &&
            !StreamUrlSecurity.isDisallowedPayloadUri(dlUri!)) {
          safeDownloadUrl = rawDl;
        }
      }

      final qLabel =
          normalizeQualityLabel(qualityRaw) ??
          normalizeQualityLabel(serverName) ??
          'Auto';
      final isDirect = looksLikeDirectVideoUrl(cleanedUrl, mimeType: mimeType);
      final mergedHeaders = <String, String>{
        ...rootHeaders,
        ...?headers,
      };

      final idx = servers.length + 1;
      final serverId = 'srv_$idx';
      if (seenUrls.add(cleanedUrl)) {
        final cleanServerName = (serverName != null && serverName.isNotEmpty)
            ? serverName
            : (isDirect ? 'Server $idx · Direct Stream' : 'Server $idx · Embed');
        final shortLbl = idx == 1 ? 'Server 1' : 'Server $idx';
        final metaSub = subtitle ??
            (isDirect
                ? '$qLabel · ${cleanedUrl.contains('.m3u8') ? 'HLS Stream' : 'Direct MP4'}'
                : '$qLabel · Embed Player');
        servers.add(
          StreamServerOption(
            id: serverId,
            name: cleanServerName,
            shortLabel: shortLbl,
            subtitle: metaSub,
            url: cleanedUrl,
            downloadUrl: safeDownloadUrl,
            quality: qLabel,
            isDirectVideo: isDirect,
            headers: mergedHeaders,
          ),
        );
      }

      final existingQ = qualityMap[qLabel];
      // Prefer direct video streams over embed URLs for the same real quality tier.
      if (existingQ == null || (!existingQ.isDirectVideo && isDirect)) {
        final meta = _metadataForQuality(qLabel);
        qualityMap[qLabel] = StreamQualityOption(
          label: qLabel,
          badge: meta.$1,
          estimatedSizeLabel: meta.$2,
          bitrateLabel: meta.$3,
          url: cleanedUrl,
          serverId: serverId,
          isDirectVideo: isDirect,
          headers: mergedHeaders,
        );
      }
    }

    void walkEntry(
      dynamic node, {
      String? inheritedQuality,
      String? inheritedName,
    }) {
      if (node is String) {
        registerSource(
          url: node,
          serverName: inheritedName,
          qualityRaw: inheritedQuality,
        );
        return;
      }
      if (node is List) {
        for (final item in node) {
          walkEntry(
            item,
            inheritedQuality: inheritedQuality,
            inheritedName: inheritedName,
          );
        }
        return;
      }
      if (node is Map) {
        final map = Map<String, dynamic>.from(node);
        final localQ = parseStr(
              map['quality'] ?? map['resolution'] ?? map['res'] ?? map['label'],
            ) ??
            inheritedQuality;
        final localName = parseStr(
              map['server'] ??
                  map['provider'] ??
                  map['name'] ??
                  map['host'] ??
                  map['title'],
            ) ??
            inheritedName;
        final localMime = parseStr(map['type'] ?? map['mime'] ?? map['format']);
        final localHeaders = parseHeaders(map['headers']);

        final directUrl = parseStr(
          map['url'] ??
              map['stream_url'] ??
              map['video_url'] ??
              map['file'] ??
              map['src'] ??
              map['embed_url'] ??
              map['iframe'] ??
              map['link'],
        );
        final explicitDownloadUrl = parseStr(map['download_url']);
        if (directUrl != null) {
          registerSource(
            url: directUrl,
            downloadUrl: explicitDownloadUrl,
            serverName: localName,
            qualityRaw: localQ,
            mimeType: localMime,
            headers: localHeaders,
          );
        }

        for (final nestedKey in const [
          'streams',
          'servers',
          'sources',
          'mirrors',
          'videos',
          'embeds',
          'qualities',
          'links',
          'urls',
        ]) {
          if (map[nestedKey] != null) {
            walkEntry(
              map[nestedKey],
              inheritedQuality: localQ,
              inheritedName: localName,
            );
          }
        }

        // Handle quality-keyed maps like { "720p": [...], "480p": "..." }
        for (final entry in map.entries) {
          if (RegExp(r'^(2160|1440|1080|720|480|360|240)p?$',
                  caseSensitive: false)
              .hasMatch(entry.key.trim())) {
            walkEntry(
              entry.value,
              inheritedQuality: entry.key,
              inheritedName: localName,
            );
          }
        }
      }
    }

    walkEntry(json);

    // Sort direct native video streams first so ExoPlayer runs by default when available.
    servers.sort((a, b) {
      if (a.isDirectVideo != b.isDirectVideo) {
        return a.isDirectVideo ? -1 : 1;
      }
      return qualitySortRank(b.quality).compareTo(qualitySortRank(a.quality));
    });

    // Keep ONLY real qualities returned by the API, sorted highest to lowest.
    final realQualities = qualityMap.values.toList()
      ..sort(
        (a, b) => qualitySortRank(b.label).compareTo(qualitySortRank(a.label)),
      );

    final (introSkip, endingSkip) = _parseSkipTimes(json);

    return EpisodeStreamData(
      episodeId: parseStr(json['episode_id'] ?? json['id']) ?? episodeId,
      title: parseStr(json['title'] ?? json['name']) ??
          fallbackTitle ??
          'Episode ${fallbackEpisodeNumber ?? 1}',
      episodeNumber: parseInt(
            json['episode_number'] ?? json['number'] ?? json['episode'],
          ) ??
          fallbackEpisodeNumber ??
          1,
      introSkip: introSkip,
      endingSkip: endingSkip,
      durationSeconds: parseInt(json['duration_seconds'] ?? json['duration']) ??
          1440,
      servers: servers,
      qualities: realQualities,
    );
  }

  /// Picks the best downloadable server (direct `.mp4` or HLS `.m3u8` remuxed
  /// to `.mp4`) matching the requested quality, preferring progressive MP4 over
  /// HLS for the same resolution.
  StreamServerOption? pickDownloadableServer(String preferredQuality) {
    final downloadable =
        servers.where((s) => s.isDownloadable).toList(growable: false);
    if (downloadable.isEmpty) return null;

    final wanted =
        normalizeQualityLabel(preferredQuality)?.toLowerCase() ?? '';
    if (wanted.isNotEmpty) {
      for (final s in downloadable) {
        if (s.quality.toLowerCase() == wanted && s.isDownloadableMp4) return s;
      }
      for (final s in downloadable) {
        if (s.quality.toLowerCase() == wanted) return s;
      }
    }
    for (final s in downloadable) {
      if (s.isDownloadableMp4) return s;
    }
    return downloadable.first;
  }

  /// Picks the best direct `.mp4` server for offline download matching the
  /// requested quality (e.g. `'720p HD'`), falling back to any direct `.mp4`.
  StreamServerOption? pickDownloadableMp4Server(String preferredQuality) {
    final mp4Servers =
        servers.where((s) => s.isDownloadableMp4).toList(growable: false);
    if (mp4Servers.isEmpty) return null;

    final wanted =
        normalizeQualityLabel(preferredQuality)?.toLowerCase() ?? '';
    if (wanted.isNotEmpty) {
      for (final s in mp4Servers) {
        if (s.quality.toLowerCase() == wanted) return s;
      }
    }
    return mp4Servers.first;
  }

  /// Offline/Dev Mode fallback payload used when unauthenticated (tests / Dev Mode).
  factory EpisodeStreamData.demoFallback({
    required String episodeId,
    required String title,
    required int episodeNumber,
  }) {
    return EpisodeStreamData(
      episodeId: episodeId,
      title: title,
      episodeNumber: episodeNumber,
      introSkip: const SkipInterval(startSeconds: 50, endSeconds: 135),
      endingSkip: const SkipInterval(startSeconds: 1520, endSeconds: 1610),
      durationSeconds: 1634,
      isDemoFallback: true,
      servers: const <StreamServerOption>[
        StreamServerOption(
          id: 'srv_1',
          name: 'Server 1 · CDN Jakarta',
          shortLabel: 'CDN 1',
          subtitle: '18 ms · Aktif · Auto-Switch',
          url: '',
          quality: '1080p',
        ),
        StreamServerOption(
          id: 'srv_2',
          name: 'Backup 2 · CDN SG-02',
          shortLabel: 'Backup 2',
          subtitle: '24 ms · HLS Stabil · Disarankan',
          url: '',
          quality: '720p',
        ),
        StreamServerOption(
          id: 'srv_3',
          name: 'Mirror 3 · Multi-Bitrate MP4',
          shortLabel: 'Mirror 3',
          subtitle: '41 ms · Fallback Semua ISP',
          url: '',
          quality: '480p',
        ),
      ],
      qualities: const <StreamQualityOption>[
        StreamQualityOption(
          label: '1080p',
          badge: 'Full HD',
          estimatedSizeLabel: 'Tajam maksimal',
          bitrateLabel: '4.8 Mbps',
        ),
        StreamQualityOption(
          label: '720p',
          badge: 'HD',
          estimatedSizeLabel: 'Jernih & seimbang',
          bitrateLabel: '2.4 Mbps',
        ),
        StreamQualityOption(
          label: '480p',
          badge: 'SD',
          estimatedSizeLabel: 'Lancar & stabil',
          bitrateLabel: '1.2 Mbps',
        ),
        StreamQualityOption(
          label: '360p',
          badge: 'Hemat Kuota',
          estimatedSizeLabel: 'Ringan di jaringan lambat',
          bitrateLabel: '0.6 Mbps',
        ),
      ],
    );
  }
}

/// Arguments for navigating to `/watch/:animeId` (`StreamPlayerScreen`).
class StreamPlayerArgs {
  const StreamPlayerArgs({
    required this.animeId,
    this.animeTitle,
    this.episodeNumber = 1,
    this.episodeId,
    this.seedItem,
    this.detail,
    this.initialPositionSeconds = 0,
    this.startLandscape = false,
    this.localFilePath,
    this.adoptedController,
  });

  final String animeId;
  final String? animeTitle;
  final int episodeNumber;
  final String? episodeId;
  final AnimeItem? seedItem;
  final AnimeDetail? detail;
  final int initialPositionSeconds;
  final bool startLandscape;
  final String? localFilePath;
  final VideoPlayerController? adoptedController;
}

/// Active state for `08b / Mode Popup (Floating PiP)` (`4294973461`) floating
/// above `HomeShell` so users can keep watching while browsing Home/Schedule/Movies.
class FloatingPipSession {
  const FloatingPipSession({
    required this.animeId,
    required this.animeTitle,
    required this.episodeNumber,
    this.episodeId,
    this.posterUrl,
    this.bannerUrl,
    this.assetBanner,
    this.assetPoster,
    this.positionSeconds = 0,
    this.durationSeconds = 1634,
    this.isPlaying = true,
    this.qualityLabel = 'Auto',
    this.serverShortLabel = 'Server 1',
    this.seedItem,
    this.detail,
    this.localFilePath,
  });

  final String animeId;
  final String animeTitle;
  final int episodeNumber;
  final String? episodeId;
  final String? posterUrl;
  final String? bannerUrl;
  final String? assetBanner;
  final String? assetPoster;
  final int positionSeconds;
  final int durationSeconds;
  final bool isPlaying;
  final String qualityLabel;
  final String serverShortLabel;
  final AnimeItem? seedItem;
  final AnimeDetail? detail;
  final String? localFilePath;

  double get progress => durationSeconds > 0
      ? (positionSeconds / durationSeconds).clamp(0.0, 1.0)
      : 0.0;

  FloatingPipSession copyWith({
    int? positionSeconds,
    int? durationSeconds,
    bool? isPlaying,
  }) {
    return FloatingPipSession(
      animeId: animeId,
      animeTitle: animeTitle,
      episodeNumber: episodeNumber,
      episodeId: episodeId,
      posterUrl: posterUrl,
      bannerUrl: bannerUrl,
      assetBanner: assetBanner,
      assetPoster: assetPoster,
      positionSeconds: positionSeconds ?? this.positionSeconds,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      isPlaying: isPlaying ?? this.isPlaying,
      qualityLabel: qualityLabel,
      serverShortLabel: serverShortLabel,
      seedItem: seedItem,
      detail: detail,
      localFilePath: localFilePath,
    );
  }

  StreamPlayerArgs toPlayerArgs({VideoPlayerController? adoptedController}) {
    return StreamPlayerArgs(
      animeId: animeId,
      animeTitle: animeTitle,
      episodeNumber: episodeNumber,
      episodeId: episodeId,
      seedItem: seedItem,
      detail: detail,
      initialPositionSeconds: positionSeconds,
      localFilePath: localFilePath,
      adoptedController: adoptedController,
    );
  }
}
