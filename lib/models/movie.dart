/// Represents a movie or video item displayed in the catalog and library.
class Movie {
  const Movie({
    required this.id,
    required this.title,
    required this.sourceId,
    this.year,
    this.description,
    this.posterUrl,
    this.downloads,
    this.genres = const [],
    this.creator,
    this.directStreamUrl,
    this.isCustom = false,
  });

  final String id;
  final String title;
  final String sourceId;
  final String? year;
  final String? description;
  final String? posterUrl;
  final int? downloads;
  final List<String> genres;
  final String? creator;
  final String? directStreamUrl;
  final bool isCustom;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'sourceId': sourceId,
        'year': year,
        'description': description,
        'posterUrl': posterUrl,
        'downloads': downloads,
        'genres': genres,
        'creator': creator,
        'directStreamUrl': directStreamUrl,
        'isCustom': isCustom,
      };

  factory Movie.fromJson(Map<String, dynamic> json) {
    return Movie(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Без названия',
      sourceId: json['sourceId'] as String? ?? 'custom',
      year: json['year'] as String?,
      description: json['description'] as String?,
      posterUrl: json['posterUrl'] as String?,
      downloads: (json['downloads'] as num?)?.toInt(),
      genres: (json['genres'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      creator: json['creator'] as String?,
      directStreamUrl: json['directStreamUrl'] as String?,
      isCustom: json['isCustom'] as bool? ?? false,
    );
  }
}

/// Playback progress entry stored locally for "Continue watching".
class WatchProgress {
  const WatchProgress({
    required this.movie,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.updatedAtMillis,
  });

  final Movie movie;
  final int positionSeconds;
  final int durationSeconds;
  final int updatedAtMillis;

  double get progress {
    if (durationSeconds <= 0) return 0;
    return (positionSeconds / durationSeconds).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
        'movie': movie.toJson(),
        'positionSeconds': positionSeconds,
        'durationSeconds': durationSeconds,
        'updatedAtMillis': updatedAtMillis,
      };

  factory WatchProgress.fromJson(Map<String, dynamic> json) {
    return WatchProgress(
      movie: Movie.fromJson(
        Map<String, dynamic>.from(json['movie'] as Map? ?? const {}),
      ),
      positionSeconds: (json['positionSeconds'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      updatedAtMillis: (json['updatedAtMillis'] as num?)?.toInt() ?? 0,
    );
  }
}

