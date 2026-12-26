import 'movie.dart';

/// A playable video stream returned by a [VideoSource].
class StreamInfo {
  const StreamInfo({
    required this.url,
    required this.label,
    this.format = 'mp4',
    this.sizeBytes,
    this.width,
    this.height,
    this.durationSeconds,
  });

  final String url;
  final String label;
  final String format;
  final int? sizeBytes;
  final int? width;
  final int? height;
  final int? durationSeconds;

  String get formattedSize {
    final bytes = sizeBytes;
    if (bytes == null || bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1024) {
      return '${(mb / 1024).toStringAsFixed(1)} ГБ';
    }
    return '${mb.toStringAsFixed(0)} МБ';
  }

  String get resolutionLabel {
    if (height != null && height! > 0) return '${height}p';
    return format.toUpperCase();
  }
}

/// Genre filter descriptor exposed in the catalog UI.
class CatalogCategory {
  const CatalogCategory({
    required this.id,
    required this.label,
    this.queryFilter,
  });

  final String id;
  final String label;
  final String? queryFilter;
}

/// Pluggable contract for any movie catalog and streaming provider
/// (e.g. Internet Archive, Jellyfin, WebDAV, local files, or custom HTTP APIs).
abstract class VideoSource {
  String get id;
  String get displayName;
  String get description;

  Future<List<Movie>> search({
    String query = '',
    String? categoryId,
    int page = 1,
    int pageSize = 24,
  });

  Future<List<StreamInfo>> resolveStreams(Movie movie);
}

