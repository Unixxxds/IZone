import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// A single file entry inside a parsed `.torrent` archive.
class TorrentFileEntry {
  const TorrentFileEntry({
    required this.index,
    required this.path,
    required this.sizeBytes,
    this.offset = 0,
  });

  /// 1-based file index (matches TorrServer's `?index=` parameter).
  final int index;
  final String path;
  final int sizeBytes;

  /// Byte offset of this file inside the concatenated torrent data stream.
  final int offset;

  String get fileName {
    final normalized = path.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx >= 0 ? normalized.substring(idx + 1) : normalized;
  }

  String get extension {
    final name = fileName;
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  bool get isVideo => _videoExtensions.contains(extension);

  String get formattedSize => formatBytes(sizeBytes);

  static const Set<String> _videoExtensions = {
    'mp4',
    'mkv',
    'avi',
    'webm',
    'mov',
    'm4v',
    'ts',
    'wmv',
    'flv',
    'ogv',
    'mpg',
    'mpeg',
  };

  Map<String, dynamic> toJson() => {
        'index': index,
        'path': path,
        'sizeBytes': sizeBytes,
        'offset': offset,
      };

  factory TorrentFileEntry.fromJson(Map<String, dynamic> json) {
    return TorrentFileEntry(
      index: (json['index'] as num?)?.toInt() ?? 1,
      path: json['path'] as String? ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      offset: (json['offset'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Metadata parsed from a `.torrent` file (bencode).
class TorrentInfo {
  const TorrentInfo({
    required this.name,
    required this.infoHash,
    required this.totalBytes,
    required this.files,
    this.pieceLength = 0,
    this.pieceHashes = const [],
    this.trackers = const [],
    this.rawBytes,
  });

  final String name;
  final String infoHash;
  final int totalBytes;
  final List<TorrentFileEntry> files;
  final int pieceLength;
  final List<Uint8List> pieceHashes;
  final List<String> trackers;

  /// Original `.torrent` bytes kept in memory for uploading to TorrServer
  /// (not persisted in SharedPreferences).
  final Uint8List? rawBytes;

  List<TorrentFileEntry> get videoFiles =>
      files.where((f) => f.isVideo).toList();

  String get formattedTotalSize => formatBytes(totalBytes);

  Map<String, dynamic> toJson() => {
        'name': name,
        'infoHash': infoHash,
        'totalBytes': totalBytes,
        'pieceLength': pieceLength,
        'trackers': trackers,
        'piecesBase64': pieceHashes.isEmpty
            ? null
            : base64Encode(pieceHashes.expand((e) => e).toList()),
        'files': files.map((f) => f.toJson()).toList(),
      };

  factory TorrentInfo.fromJson(Map<String, dynamic> json) {
    final piecesB64 = json['piecesBase64'] as String?;
    final hashes = <Uint8List>[];
    if (piecesB64 != null && piecesB64.isNotEmpty) {
      final raw = base64Decode(piecesB64);
      for (var i = 0; i + 20 <= raw.length; i += 20) {
        hashes.add(Uint8List.sublistView(raw, i, i + 20));
      }
    }
    return TorrentInfo(
      name: json['name'] as String? ?? 'Без названия',
      infoHash: json['infoHash'] as String? ?? '',
      totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
      pieceLength: (json['pieceLength'] as num?)?.toInt() ?? 0,
      trackers: (json['trackers'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      pieceHashes: hashes,
      files: (json['files'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => TorrentFileEntry.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
    );
  }
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 Б';
  const kb = 1024.0;
  const mb = kb * 1024;
  const gb = mb * 1024;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(2)} ГБ';
  if (bytes >= mb) return '${(bytes / mb).toStringAsFixed(1)} МБ';
  if (bytes >= kb) return '${(bytes / kb).toStringAsFixed(0)} КБ';
  return '$bytes Б';
}

/// Pure Dart bencode parser for `.torrent` files.
class TorrentParser {
  static TorrentInfo parse(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('Файл .torrent пуст.');
    }

    final decoder = _BencodeDecoder(bytes);
    final root = decoder.decode();
    if (root is! Map<String, dynamic>) {
      throw const FormatException('Неверный формат .torrent: ожидался словарь.');
    }

    final infoRaw = root['info'];
    if (infoRaw is! Map<String, dynamic>) {
      throw const FormatException('В .torrent файле отсутствует секция "info".');
    }

    final infoStart = decoder.infoStart;
    final infoEnd = decoder.infoEnd;
    if (infoStart == null || infoEnd == null || infoEnd <= infoStart) {
      throw const FormatException('Не удалось вычислить info_hash.');
    }

    final infoSlice = Uint8List.sublistView(bytes, infoStart, infoEnd);
    final infoHash = sha1.convert(infoSlice).toString().toLowerCase();

    final name = _decodeString(infoRaw['name.utf-8'] ?? infoRaw['name']) ??
        'Без названия';

    final pieceLength =
        (infoRaw['piece length'] is int) ? infoRaw['piece length'] as int : 0;
    final pieceHashes = <Uint8List>[];
    final rawPieces = infoRaw['pieces'];
    if (rawPieces is Uint8List) {
      for (var i = 0; i + 20 <= rawPieces.length; i += 20) {
        pieceHashes.add(Uint8List.sublistView(rawPieces, i, i + 20));
      }
    }

    final trackers = <String>{};
    final announce = _decodeString(root['announce']);
    if (announce != null && announce.isNotEmpty) {
      trackers.add(announce);
    }
    final announceList = root['announce-list'];
    if (announceList is List) {
      for (final tier in announceList) {
        if (tier is List) {
          for (final item in tier) {
            final url = _decodeString(item);
            if (url != null && url.isNotEmpty) trackers.add(url);
          }
        }
      }
    }

    final files = <TorrentFileEntry>[];
    var totalBytes = 0;

    final rawFiles = infoRaw['files'];
    if (rawFiles is List) {
      var idx = 1;
      for (final item in rawFiles) {
        if (item is! Map<String, dynamic>) continue;
        final length = (item['length'] is int) ? item['length'] as int : 0;
        final rawPath = item['path.utf-8'] ?? item['path'];
        final pathParts = <String>[];
        if (rawPath is List) {
          for (final seg in rawPath) {
            final s = _decodeString(seg);
            if (s != null && s.isNotEmpty) pathParts.add(s);
          }
        }
        final fullPath = pathParts.isNotEmpty ? pathParts.join('/') : 'file_$idx';
        files.add(
          TorrentFileEntry(
            index: idx,
            path: fullPath,
            sizeBytes: length,
            offset: totalBytes,
          ),
        );
        totalBytes += length;
        idx += 1;
      }
    } else {
      final length = (infoRaw['length'] is int) ? infoRaw['length'] as int : 0;
      files.add(
        TorrentFileEntry(
          index: 1,
          path: name,
          sizeBytes: length,
          offset: 0,
        ),
      );
      totalBytes = length;
    }

    return TorrentInfo(
      name: name,
      infoHash: infoHash,
      totalBytes: totalBytes,
      files: files,
      pieceLength: pieceLength,
      pieceHashes: pieceHashes,
      trackers: trackers.toList(),
      rawBytes: bytes,
    );
  }

  /// Decodes any bencoded payload (used for HTTP tracker responses as well).
  static dynamic decodeBencode(Uint8List bytes) => _BencodeDecoder(bytes).decode();

  static String? _decodeString(dynamic value) {
    if (value == null) return null;
    if (value is String) return value;
    if (value is Uint8List) {
      return utf8.decode(value, allowMalformed: true);
    }
    return value.toString();
  }
}

class _BencodeDecoder {
  _BencodeDecoder(this._bytes);

  final Uint8List _bytes;
  int _pos = 0;
  int? infoStart;
  int? infoEnd;
  int _depth = 0;

  dynamic decode() {
    if (_pos >= _bytes.length) {
      throw const FormatException('Неожиданный конец файла .torrent.');
    }
    final byte = _bytes[_pos];
    if (byte == 0x69) {
      // 'i'
      return _decodeInt();
    }
    if (byte == 0x6c) {
      // 'l'
      return _decodeList();
    }
    if (byte == 0x64) {
      // 'd'
      return _decodeDict();
    }
    if (byte >= 0x30 && byte <= 0x39) {
      // '0'..'9'
      return _decodeBytes();
    }
    throw FormatException('Неожиданный байт $byte на позиции $_pos.');
  }

  int _decodeInt() {
    _pos += 1; // skip 'i'
    final start = _pos;
    while (_pos < _bytes.length && _bytes[_pos] != 0x65) {
      // 'e'
      _pos += 1;
    }
    if (_pos >= _bytes.length) {
      throw const FormatException('Незавершённое целое число в bencode.');
    }
    final text = ascii.decode(Uint8List.sublistView(_bytes, start, _pos));
    _pos += 1; // skip 'e'
    final parsed = int.tryParse(text);
    if (parsed == null) {
      throw FormatException('Некорректное целое число "$text" в bencode.');
    }
    return parsed;
  }

  Uint8List _decodeBytes() {
    final start = _pos;
    while (_pos < _bytes.length && _bytes[_pos] != 0x3a) {
      // ':'
      _pos += 1;
    }
    if (_pos >= _bytes.length) {
      throw const FormatException('Незавершённая длина строки в bencode.');
    }
    final lenText = ascii.decode(Uint8List.sublistView(_bytes, start, _pos));
    final length = int.tryParse(lenText);
    if (length == null || length < 0) {
      throw FormatException('Некорректная длина строки "$lenText" в bencode.');
    }
    _pos += 1; // skip ':'
    final end = _pos + length;
    if (end > _bytes.length) {
      throw const FormatException('Строка выходит за пределы файла .torrent.');
    }
    final slice = Uint8List.sublistView(_bytes, _pos, end);
    _pos = end;
    return slice;
  }

  List<dynamic> _decodeList() {
    _pos += 1; // skip 'l'
    _depth += 1;
    final list = <dynamic>[];
    while (_pos < _bytes.length && _bytes[_pos] != 0x65) {
      list.add(decode());
    }
    if (_pos >= _bytes.length) {
      throw const FormatException('Незавершённый список в bencode.');
    }
    _pos += 1; // skip 'e'
    _depth -= 1;
    return list;
  }

  Map<String, dynamic> _decodeDict() {
    _pos += 1; // skip 'd'
    final isRoot = _depth == 0;
    _depth += 1;
    final map = <String, dynamic>{};

    while (_pos < _bytes.length && _bytes[_pos] != 0x65) {
      final keyBytes = _decodeBytes();
      final key = utf8.decode(keyBytes, allowMalformed: true);
      final valueStart = _pos;
      final value = decode();
      final valueEnd = _pos;

      if (isRoot && key == 'info') {
        infoStart = valueStart;
        infoEnd = valueEnd;
      }
      map[key] = value;
    }

    if (_pos >= _bytes.length) {
      throw const FormatException('Незавершённый словарь в bencode.');
    }
    _pos += 1; // skip 'e'
    _depth -= 1;
    return map;
  }
}

