import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/movie.dart';
import 'torr_server_client.dart';
import 'torrent_parser.dart';

/// Persists favorites, watch history (resume timestamps), user-added streams,
/// parsed torrents metadata, and TorrServer URL.
class LibraryStore extends ChangeNotifier {
  static const _favoritesKey = 'izona_favorites_v1';
  static const _historyKey = 'izona_history_v1';
  static const _customKey = 'izona_custom_streams_v1';
  static const _torrentsKey = 'izona_torrents_v1';
  static const _torrServerUrlKey = 'izona_torrserver_url_v1';

  SharedPreferences? _prefs;
  bool _initialized = false;

  final List<Movie> _favorites = [];
  final List<WatchProgress> _history = [];
  final List<Movie> _customStreams = [];
  final List<TorrentInfo> _torrents = [];
  String _torrServerUrl = TorrServerClient.defaultUrl;

  bool get initialized => _initialized;
  List<Movie> get favorites => List.unmodifiable(_favorites);
  List<WatchProgress> get history => List.unmodifiable(_history);
  List<Movie> get customStreams => List.unmodifiable(_customStreams);
  List<TorrentInfo> get torrents => List.unmodifiable(_torrents);
  String get torrServerUrl => _torrServerUrl;

  Future<void> init() async {
    if (_initialized) return;
    _prefs = await SharedPreferences.getInstance();
    _loadList(_favoritesKey, _favorites, Movie.fromJson);
    _loadList(_historyKey, _history, WatchProgress.fromJson);
    _loadList(_customKey, _customStreams, Movie.fromJson);
    _loadList(_torrentsKey, _torrents, TorrentInfo.fromJson);
    final savedUrl = _prefs?.getString(_torrServerUrlKey);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _torrServerUrl = savedUrl.trim();
    }
    _history.sort((a, b) => b.updatedAtMillis.compareTo(a.updatedAtMillis));
    _initialized = true;
    notifyListeners();
  }

  void _loadList<T>(
    String key,
    List<T> target,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final raw = _prefs?.getString(key);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      target
        ..clear()
        ..addAll(
          decoded
              .whereType<Map>()
              .map((e) => fromJson(Map<String, dynamic>.from(e))),
        );
    } catch (_) {
      target.clear();
    }
  }

  Future<void> _saveList<T>(
    String key,
    List<T> items,
    Map<String, dynamic> Function(T) toJson,
  ) async {
    final prefs = _prefs;
    if (prefs == null) return;
    final encoded = jsonEncode(items.map(toJson).toList());
    await prefs.setString(key, encoded);
  }

  bool isFavorite(String movieId) => _favorites.any((m) => m.id == movieId);

  Future<void> toggleFavorite(Movie movie) async {
    final idx = _favorites.indexWhere((m) => m.id == movie.id);
    if (idx >= 0) {
      _favorites.removeAt(idx);
    } else {
      _favorites.insert(0, movie);
    }
    notifyListeners();
    await _saveList(_favoritesKey, _favorites, (m) => m.toJson());
  }

  WatchProgress? progressFor(String movieId) {
    for (final entry in _history) {
      if (entry.movie.id == movieId) return entry;
    }
    return null;
  }

  Future<void> saveProgress({
    required Movie movie,
    required Duration position,
    required Duration duration,
  }) async {
    if (duration.inSeconds <= 0) return;

    final entry = WatchProgress(
      movie: movie,
      positionSeconds: position.inSeconds.clamp(0, duration.inSeconds),
      durationSeconds: duration.inSeconds,
      updatedAtMillis: DateTime.now().millisecondsSinceEpoch,
    );

    _history.removeWhere((e) => e.movie.id == movie.id);
    _history.insert(0, entry);
    if (_history.length > 50) {
      _history.removeRange(50, _history.length);
    }
    notifyListeners();
    await _saveList(_historyKey, _history, (e) => e.toJson());
  }

  Future<void> addCustomStream(Movie movie) async {
    _customStreams.removeWhere((m) => m.id == movie.id);
    _customStreams.insert(0, movie);
    notifyListeners();
    await _saveList(_customKey, _customStreams, (m) => m.toJson());
  }

  Future<void> removeCustomStream(String movieId) async {
    _customStreams.removeWhere((m) => m.id == movieId);
    notifyListeners();
    await _saveList(_customKey, _customStreams, (m) => m.toJson());
  }

  Future<void> clearHistory() async {
    _history.clear();
    notifyListeners();
    await _prefs?.remove(_historyKey);
  }

  Future<void> saveTorrent(TorrentInfo torrent) async {
    _torrents.removeWhere((t) => t.infoHash == torrent.infoHash);
    _torrents.insert(0, torrent);
    notifyListeners();
    await _saveList(_torrentsKey, _torrents, (t) => t.toJson());
  }

  Future<void> removeTorrent(String infoHash) async {
    _torrents.removeWhere((t) => t.infoHash == infoHash);
    notifyListeners();
    await _saveList(_torrentsKey, _torrents, (t) => t.toJson());
  }

  Future<void> setTorrServerUrl(String url) async {
    final cleaned = url.trim().isEmpty ? TorrServerClient.defaultUrl : url.trim();
    _torrServerUrl = cleaned;
    notifyListeners();
    await _prefs?.setString(_torrServerUrlKey, cleaned);
  }
}

