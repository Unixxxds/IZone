import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Minimal HTTP client for a user-hosted TorrServer instance
/// (https://github.com/YouROK/TorrServer) used to sequentially stream
/// user-provided `.torrent` files into the built-in video player.
class TorrServerClient {
  TorrServerClient({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  static const String _localFallback = 'http://127.0.0.1:8090';

  /// Default TorrServer URL. Can be baked in at build time so end users
  /// (including iPhone users) don't need to configure or install anything:
  /// `flutter build web --dart-define=TORRSERVER_URL=https://stream.example.com`
  static const String defaultUrl = String.fromEnvironment(
    'TORRSERVER_URL',
    defaultValue: _localFallback,
  );

  /// True when a public/shared streaming server URL was baked into the build.
  static bool get hasBakedServerUrl => defaultUrl != _localFallback;

  String get normalizedBaseUrl {
    var trimmed = baseUrl.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Checks whether TorrServer responds on `/echo`.
  Future<String> checkHealth() async {
    final uri = Uri.parse('$normalizedBaseUrl/echo');
    final response = await _client.get(uri).timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) {
      throw Exception('TorrServer ответил кодом HTTP ${response.statusCode}');
    }
    return response.body.trim().isEmpty ? 'OK' : response.body.trim();
  }

  /// Uploads raw `.torrent` bytes to TorrServer via `/torrent/upload`
  /// and returns the resulting info-hash.
  Future<String> uploadTorrent({
    required Uint8List bytes,
    required String title,
    String? fileName,
  }) async {
    final uri = Uri.parse('$normalizedBaseUrl/torrent/upload');
    final request = http.MultipartRequest('POST', uri)
      ..fields['save'] = 'true'
      ..fields['title'] = title
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: (fileName != null && fileName.isNotEmpty)
              ? fileName
              : '$title.torrent',
        ),
      );

    final streamed =
        await _client.send(request).timeout(const Duration(seconds: 15));
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception(
        'Ошибка загрузки в TorrServer (HTTP ${streamed.statusCode}): $body',
      );
    }

    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final hash = decoded['hash']?.toString() ?? '';
        if (hash.isNotEmpty) return hash.toLowerCase();
      }
    } catch (_) {
      // Fallback handled below if response is plain text.
    }
    return '';
  }

  /// Builds the direct HTTP sequential-streaming URL for a file inside a torrent.
  String streamUrl({
    required String infoHash,
    required int fileIndex,
    String? fileName,
  }) {
    final safeName = Uri.encodeComponent(
      (fileName != null && fileName.isNotEmpty) ? fileName : 'video.mp4',
    );
    final query = Uri(
      queryParameters: {
        'link': infoHash,
        'index': fileIndex.toString(),
        'play': '',
      },
    ).query;
    return '$normalizedBaseUrl/stream/$safeName?$query';
  }
}

