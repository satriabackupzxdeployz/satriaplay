enum DownloadStatus {
  downloading,
  paused,
  completed;

  static DownloadStatus fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return DownloadStatus.paused;
  }
}

/// Persistent offline download queue & library entry for `20 / Daftar Unduhan`.
class DownloadItem {
  const DownloadItem({
    required this.id,
    required this.animeId,
    required this.animeTitle,
    required this.episodeNumber,
    required this.qualityLabel,
    required this.totalMb,
    required this.downloadedMb,
    required this.status,
    required this.createdAtMs,
    this.episodeId,
    this.posterUrl,
    this.assetPoster,
    this.localFilePath,
    this.errorMessage,
  });

  final String id;
  final String animeId;
  final String animeTitle;
  final int episodeNumber;
  final String qualityLabel;
  final double totalMb;
  final double downloadedMb;
  final DownloadStatus status;
  final int createdAtMs;
  final String? episodeId;
  final String? posterUrl;
  final String? assetPoster;
  final String? localFilePath;
  final String? errorMessage;

  double get progress =>
      totalMb <= 0 ? 0.0 : (downloadedMb / totalMb).clamp(0.0, 1.0);

  int get progressPercent => (progress * 100).round().clamp(0, 100);

  int get estimatedSecondsRemaining => 0;

  DownloadItem copyWith({
    double? totalMb,
    double? downloadedMb,
    DownloadStatus? status,
    String? episodeId,
    String? localFilePath,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DownloadItem(
      id: id,
      animeId: animeId,
      animeTitle: animeTitle,
      episodeNumber: episodeNumber,
      qualityLabel: qualityLabel,
      totalMb: totalMb ?? this.totalMb,
      downloadedMb: downloadedMb ?? this.downloadedMb,
      status: status ?? this.status,
      createdAtMs: createdAtMs,
      episodeId: episodeId ?? this.episodeId,
      posterUrl: posterUrl,
      assetPoster: assetPoster,
      localFilePath: localFilePath ?? this.localFilePath,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'anime_id': animeId,
      'anime_title': animeTitle,
      'episode_number': episodeNumber,
      'quality_label': qualityLabel,
      'total_mb': totalMb,
      'downloaded_mb': downloadedMb,
      'status': status.name,
      'created_at_ms': createdAtMs,
      if (episodeId != null) 'episode_id': episodeId,
      'poster_url': posterUrl,
      'asset_poster': assetPoster,
      'local_file_path': localFilePath,
      if (errorMessage != null) 'error_message': errorMessage,
    };
  }

  factory DownloadItem.fromJson(Map<String, dynamic> json) {
    return DownloadItem(
      id: (json['id'] ?? '').toString(),
      animeId: (json['anime_id'] ?? '').toString(),
      animeTitle: (json['anime_title'] ?? '').toString(),
      episodeNumber: (json['episode_number'] as num?)?.toInt() ?? 1,
      qualityLabel: (json['quality_label'] ?? '720p HD').toString(),
      totalMb: (json['total_mb'] as num?)?.toDouble() ?? 180.0,
      downloadedMb: (json['downloaded_mb'] as num?)?.toDouble() ?? 0.0,
      status: DownloadStatus.fromName(json['status']?.toString()),
      createdAtMs: (json['created_at_ms'] as num?)?.toInt() ?? 0,
      episodeId: json['episode_id']?.toString(),
      posterUrl: json['poster_url']?.toString(),
      assetPoster: json['asset_poster']?.toString(),
      localFilePath: json['local_file_path']?.toString(),
      errorMessage: json['error_message']?.toString(),
    );
  }
}

/// Formats megabytes into clean Indonesian storage strings (`0 MB`, `142 MB`, `1.84 GB`).
String formatDownloadSizeMb(double mb) {
  if (mb <= 0.01) return '0 MB';
  if (mb >= 1024.0) {
    return '${(mb / 1024.0).toStringAsFixed(2)} GB';
  }
  return '${mb.round()} MB';
}
