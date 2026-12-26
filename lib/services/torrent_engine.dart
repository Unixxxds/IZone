import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'torrent_parser.dart';

/// Pure-Dart sequential BitTorrent streaming engine + local HTTP Range server.
/// Works on Windows, Android, and iOS without external servers or native builds.
class TorrentEngine {
  TorrentEngine._();

  static final TorrentEngine instance = TorrentEngine._();

  HttpServer? _server;
  int? _port;
  final Map<String, TorrentSession> _sessions = {};

  Future<int> _ensureServer() async {
    if (_server != null && _port != null) return _port!;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    _port = server.port;
    server.listen(_handleHttpRequest, onError: (_) {});
    return _port!;
  }

  /// Starts (or reuses) a P2P streaming session for [torrent] and returns
  /// a local `http://127.0.0.1:<port>/stream/...` URL for [file].
  Future<({Uri url, TorrentSession session})> startStream({
    required TorrentInfo torrent,
    required TorrentFileEntry file,
  }) async {
    if (torrent.pieceLength <= 0 || torrent.pieceHashes.isEmpty) {
      throw Exception(
        'В этом .torrent отсутствуют данные о частях (pieces). Выберите файл заново.',
      );
    }

    final port = await _ensureServer();
    var session = _sessions[torrent.infoHash];
    if (session == null || session.isDisposed) {
      session = TorrentSession(torrent: torrent);
      _sessions[torrent.infoHash] = session;
      unawaited(session.start());
    }

    session.prioritizeFile(file);

    final safeName = Uri.encodeComponent(file.fileName);
    final url = Uri.parse(
      'http://127.0.0.1:$port/stream/${torrent.infoHash}/${file.index}/$safeName',
    );
    return (url: url, session: session);
  }

  TorrentSession? sessionFor(String infoHash) => _sessions[infoHash];

  Future<void> stopSession(String infoHash) async {
    final s = _sessions.remove(infoHash);
    await s?.dispose();
  }

  Future<void> disposeAll() async {
    for (final s in _sessions.values.toList()) {
      await s.dispose();
    }
    _sessions.clear();
    await _server?.close(force: true);
    _server = null;
    _port = null;
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    final segments = request.uri.pathSegments;
    // Expected: /stream/<infoHash>/<fileIndex>/<fileName>
    if (segments.length < 3 || segments[0] != 'stream') {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    final infoHash = segments[1].toLowerCase();
    final fileIndex = int.tryParse(segments[2]);
    final session = _sessions[infoHash];
    if (session == null || fileIndex == null) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    TorrentFileEntry? file;
    for (final f in session.torrent.files) {
      if (f.index == fileIndex) {
        file = f;
        break;
      }
    }
    if (file == null) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    final totalSize = file.sizeBytes;
    final mime = _mimeTypeFor(file.extension);
    final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);

    var start = 0;
    var end = totalSize > 0 ? totalSize - 1 : 0;
    var isPartial = false;

    if (rangeHeader != null && totalSize > 0) {
      final parsed = _parseRangeHeader(rangeHeader, totalSize);
      if (parsed == null) {
        request.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        request.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes */$totalSize',
        );
        await request.response.close();
        return;
      }
      start = parsed.$1;
      end = parsed.$2;
      isPartial = true;
    }

    final contentLength = totalSize == 0 ? 0 : (end - start + 1);
    final resp = request.response;
    resp.statusCode = isPartial ? HttpStatus.partialContent : HttpStatus.ok;
    resp.headers.set(HttpHeaders.contentTypeHeader, mime);
    resp.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
    resp.headers.set(HttpHeaders.contentLengthHeader, contentLength.toString());
    if (isPartial) {
      resp.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $start-$end/$totalSize',
      );
    }

    if (request.method.toUpperCase() == 'HEAD' || contentLength == 0) {
      await resp.close();
      return;
    }

    try {
      await for (final chunk in session.readFileRange(file, start, end)) {
        resp.add(chunk);
        await resp.flush();
      }
      await resp.close();
    } catch (_) {
      // Client closed connection or seeked elsewhere.
      try {
        await resp.close();
      } catch (_) {}
    }
  }

  static (int, int)? _parseRangeHeader(String header, int totalSize) {
    final trimmed = header.trim().toLowerCase();
    if (!trimmed.startsWith('bytes=')) return null;
    final spec = trimmed.substring(6).split(',').first.trim();
    final dash = spec.indexOf('-');
    if (dash < 0) return null;

    final startStr = spec.substring(0, dash).trim();
    final endStr = spec.substring(dash + 1).trim();

    if (startStr.isEmpty) {
      // Suffix range: bytes=-500
      final suffix = int.tryParse(endStr);
      if (suffix == null || suffix <= 0) return null;
      final start = (totalSize - suffix).clamp(0, totalSize - 1);
      return (start, totalSize - 1);
    }

    final start = int.tryParse(startStr);
    if (start == null || start < 0 || start >= totalSize) return null;
    final end = endStr.isEmpty
        ? totalSize - 1
        : (int.tryParse(endStr) ?? totalSize - 1).clamp(start, totalSize - 1);
    return (start, end);
  }

  static String _mimeTypeFor(String ext) {
    switch (ext.toLowerCase()) {
      case 'mp4':
      case 'm4v':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'webm':
        return 'video/webm';
      case 'mkv':
        return 'video/x-matroska';
      case 'avi':
        return 'video/x-msvideo';
      case 'ts':
        return 'video/mp2t';
      default:
        return 'application/octet-stream';
    }
  }
}

class _PeerEndpoint {
  const _PeerEndpoint(this.address, this.port);
  final InternetAddress address;
  final int port;

  String get key => '${address.address}:$port';
}

/// Manages peer discovery, BitTorrent wire connections, and sequential piece
/// scheduling for a single [TorrentInfo].
class TorrentSession extends ChangeNotifier {
  TorrentSession({required this.torrent})
      : _infoHashBytes = _hexToBytes(torrent.infoHash),
        _peerId = _generatePeerId(),
        _totalPieces = torrent.pieceHashes.length;

  final TorrentInfo torrent;
  final Uint8List _infoHashBytes;
  final Uint8List _peerId;
  final int _totalPieces;

  static const int _blockSize = 16384; // 16 KiB
  static const int _maxConnections = 16;
  static const int _maxCachedPieces = 96;

  bool _started = false;
  bool _disposed = false;
  bool get isDisposed => _disposed;

  // Verified piece cache (LRU ordered by insertion/use).
  final LinkedHashMap<int, Uint8List> _pieceCache = LinkedHashMap();
  final Map<int, Completer<Uint8List>> _pieceWaiters = {};

  // In-progress piece buffers and block tracking.
  final Map<int, _ActivePiece> _activePieces = {};
  final Set<int> _completedPieces = {};

  // Sequential priority window.
  int _priorityStartPiece = 0;
  int _priorityEndPiece = 8;
  int? _tailPiece;

  // Peer management.
  final Map<String, _PeerEndpoint> _knownPeers = {};
  final Set<String> _attemptedPeers = {};
  final List<_PeerConnection> _peers = [];

  int _downloadedBytes = 0;
  Timer? _schedulerTimer;

  int get connectedPeers => _peers.where((p) => p.handshakeDone).length;
  int get knownPeersCount => _knownPeers.length;
  int get downloadedBytes => _downloadedBytes;
  int get cachedPiecesCount => _pieceCache.length;

  void prioritizeFile(TorrentFileEntry file) {
    if (torrent.pieceLength <= 0 || _totalPieces == 0) return;
    final first = file.offset ~/ torrent.pieceLength;
    final last = file.sizeBytes > 0
        ? (file.offset + file.sizeBytes - 1) ~/ torrent.pieceLength
        : first;
    _priorityStartPiece = first.clamp(0, _totalPieces - 1);
    _priorityEndPiece = (first + 16).clamp(0, _totalPieces - 1);
    _tailPiece = last.clamp(0, _totalPieces - 1);
    _scheduleDownloads();
  }

  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;

    _schedulerTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) {
        _evictStaleInflight();
        _scheduleDownloads();
        _fillPeerSlots();
      },
    );

    await _announceAllTrackers();
    _fillPeerSlots();
  }

  /// Streams bytes `[start..end]` (inclusive) of [file], prioritizing and
  /// awaiting pieces sequentially as needed.
  Stream<Uint8List> readFileRange(
    TorrentFileEntry file,
    int start,
    int end,
  ) async* {
    final pieceLen = torrent.pieceLength;
    if (pieceLen <= 0) return;

    var absPos = file.offset + start;
    final absEnd = file.offset + end;

    while (absPos <= absEnd && !_disposed) {
      final pieceIndex = absPos ~/ pieceLen;
      final offsetInPiece = absPos % pieceLen;

      // Keep priority window ahead of playback.
      _priorityStartPiece = pieceIndex;
      _priorityEndPiece = (pieceIndex + 16).clamp(0, _totalPieces - 1);
      _scheduleDownloads();

      final pieceBytes = await _getPiece(pieceIndex);
      if (_disposed) break;

      final available = pieceBytes.length - offsetInPiece;
      final remaining = absEnd - absPos + 1;
      final take = available < remaining ? available : remaining;
      if (take <= 0) break;

      yield Uint8List.sublistView(
        pieceBytes,
        offsetInPiece,
        offsetInPiece + take,
      );
      absPos += take;
    }
  }

  Future<Uint8List> _getPiece(int pieceIndex) async {
    final cached = _pieceCache.remove(pieceIndex);
    if (cached != null) {
      _pieceCache[pieceIndex] = cached; // refresh LRU order
      return cached;
    }

    var waiter = _pieceWaiters[pieceIndex];
    if (waiter == null) {
      waiter = Completer<Uint8List>();
      _pieceWaiters[pieceIndex] = waiter;
    }
    _scheduleDownloads();
    return waiter.future.timeout(
      const Duration(seconds: 60),
      onTimeout: () => throw TimeoutException('Таймаут ожидания части $pieceIndex'),
    );
  }

  int _pieceSize(int index) {
    if (index < _totalPieces - 1) return torrent.pieceLength;
    final rem = torrent.totalBytes % torrent.pieceLength;
    return rem == 0 ? torrent.pieceLength : rem;
  }

  Future<void> _announceAllTrackers() async {
    final futures = <Future<void>>[];
    for (final tracker in torrent.trackers) {
      final lower = tracker.toLowerCase();
      if (lower.startsWith('http://') || lower.startsWith('https://')) {
        futures.add(_announceHttp(tracker));
      } else if (lower.startsWith('udp://')) {
        futures.add(_announceUdp(tracker));
      }
    }
    await Future.wait(futures);
  }

  Future<void> _announceHttp(String trackerUrl) async {
    try {
      final encodedHash = _percentEncodeBytes(_infoHashBytes);
      final encodedPeerId = _percentEncodeBytes(_peerId);
      final sep = trackerUrl.contains('?') ? '&' : '?';
      final fullUrl = '$trackerUrl${sep}info_hash=$encodedHash'
          '&peer_id=$encodedPeerId'
          '&port=6881'
          '&uploaded=0'
          '&downloaded=0'
          '&left=${torrent.totalBytes}'
          '&compact=1'
          '&numwant=50'
          '&event=started';

      final resp = await http
          .get(Uri.parse(fullUrl))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return;

      final decoded = TorrentParser.decodeBencode(resp.bodyBytes);
      if (decoded is! Map<String, dynamic>) return;
      final peersRaw = decoded['peers'];
      if (peersRaw is Uint8List) {
        _addCompactPeers(peersRaw);
      } else if (peersRaw is List) {
        for (final p in peersRaw.whereType<Map>()) {
          final ipRaw = p['ip'];
          final ipStr = ipRaw is Uint8List
              ? utf8.decode(ipRaw, allowMalformed: true)
              : ipRaw?.toString();
          final port = (p['port'] as num?)?.toInt();
          if (ipStr != null && port != null && port > 0 && port < 65536) {
            final addr = InternetAddress.tryParse(ipStr);
            if (addr != null) {
              _addPeerEndpoint(_PeerEndpoint(addr, port));
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _announceUdp(String trackerUrl) async {
    RawDatagramSocket? socket;
    try {
      final uri = Uri.parse(trackerUrl);
      if (uri.host.isEmpty) return;
      final port = uri.port > 0 ? uri.port : 80;
      final addresses = await InternetAddress.lookup(
        uri.host,
        type: InternetAddressType.IPv4,
      ).timeout(const Duration(seconds: 5));
      if (addresses.isEmpty) return;
      final target = addresses.first;

      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final rnd = Random.secure();
      final txConnect = rnd.nextInt(0x7FFFFFFF);

      // BEP-15 Connect Request (16 bytes)
      final connectReq = ByteData(16)
        ..setUint64(0, 0x41727101980, Endian.big)
        ..setUint32(8, 0, Endian.big)
        ..setUint32(12, txConnect, Endian.big);

      final connectResp = await _udpRoundTrip(
        socket,
        connectReq.buffer.asUint8List(),
        target,
        port,
      );
      if (connectResp == null || connectResp.length < 16) return;

      final cData = ByteData.sublistView(connectResp);
      if (cData.getUint32(0, Endian.big) != 0 ||
          cData.getUint32(4, Endian.big) != txConnect) {
        return;
      }
      final connectionId = cData.getUint64(8, Endian.big);

      // BEP-15 Announce Request (98 bytes)
      final txAnnounce = rnd.nextInt(0x7FFFFFFF);
      final announceReq = ByteData(98)
        ..setUint64(0, connectionId, Endian.big)
        ..setUint32(8, 1, Endian.big) // action = announce
        ..setUint32(12, txAnnounce, Endian.big)
        ..setUint64(56, 0, Endian.big) // downloaded
        ..setUint64(64, torrent.totalBytes, Endian.big) // left
        ..setUint64(72, 0, Endian.big) // uploaded
        ..setUint32(80, 2, Endian.big) // event = started
        ..setUint32(84, 0, Endian.big) // ip = default
        ..setUint32(88, rnd.nextInt(0x7FFFFFFF), Endian.big) // key
        ..setInt32(92, 50, Endian.big) // num_want
        ..setUint16(96, 6881, Endian.big); // port

      final announceBytes = announceReq.buffer.asUint8List();
      announceBytes.setRange(16, 36, _infoHashBytes);
      announceBytes.setRange(36, 56, _peerId);

      final announceResp = await _udpRoundTrip(
        socket,
        announceBytes,
        target,
        port,
      );
      if (announceResp == null || announceResp.length < 20) return;

      final aData = ByteData.sublistView(announceResp);
      if (aData.getUint32(0, Endian.big) != 1 ||
          aData.getUint32(4, Endian.big) != txAnnounce) {
        return;
      }

      _addCompactPeers(Uint8List.sublistView(announceResp, 20));
    } catch (_) {
    } finally {
      socket?.close();
    }
  }

  Future<Uint8List?> _udpRoundTrip(
    RawDatagramSocket socket,
    Uint8List payload,
    InternetAddress addr,
    int port,
  ) async {
    final completer = Completer<Uint8List?>();
    late final StreamSubscription<RawSocketEvent> sub;
    sub = socket.listen((event) {
      if (event == RawSocketEvent.read) {
        final dg = socket.receive();
        if (dg != null && !completer.isCompleted) {
          completer.complete(dg.data);
        }
      }
    });
    socket.send(payload, addr, port);
    try {
      return await completer.future.timeout(
        const Duration(seconds: 4),
        onTimeout: () => null,
      );
    } finally {
      await sub.cancel();
    }
  }

  void _addCompactPeers(Uint8List bytes) {
    for (var i = 0; i + 6 <= bytes.length; i += 6) {
      final ip = InternetAddress.fromRawAddress(
        Uint8List.sublistView(bytes, i, i + 4),
      );
      final port = (bytes[i + 4] << 8) | bytes[i + 5];
      if (port > 0) {
        _addPeerEndpoint(_PeerEndpoint(ip, port));
      }
    }
  }

  void _addPeerEndpoint(_PeerEndpoint ep) {
    if (_knownPeers.length >= 120) return;
    _knownPeers.putIfAbsent(ep.key, () => ep);
  }

  void _fillPeerSlots() {
    if (_disposed) return;
    _peers.removeWhere((p) => p.isClosed);
    if (_peers.length >= _maxConnections) return;

    for (final ep in _knownPeers.values) {
      if (_peers.length >= _maxConnections) break;
      if (_attemptedPeers.contains(ep.key)) continue;
      _attemptedPeers.add(ep.key);
      final conn = _PeerConnection(
        endpoint: ep,
        infoHash: _infoHashBytes,
        peerId: _peerId,
        totalPieces: _totalPieces,
        onHandshake: () {
          notifyListeners();
          _scheduleDownloads();
        },
        onPieceBlock: _onBlockReceived,
        onPeerUpdate: _scheduleDownloads,
      );
      _peers.add(conn);
      unawaited(conn.connect());
    }
  }

  List<int> _desiredPieceOrder() {
    if (_totalPieces == 0) return const [];
    final order = <int>[];
    final seen = <int>{};

    void addPiece(int idx) {
      if (idx < 0 || idx >= _totalPieces) return;
      if (_pieceCache.containsKey(idx) || _completedPieces.contains(idx)) {
        return;
      }
      if (seen.add(idx)) order.add(idx);
    }

    // 1. Pieces currently awaited by active HTTP readers.
    for (final p in _pieceWaiters.keys) {
      addPiece(p);
    }
    // 2. Current sequential playback window.
    for (var p = _priorityStartPiece; p <= _priorityEndPiece; p++) {
      addPiece(p);
    }
    // 3. Tail piece of the file (often holds MP4 moov atom).
    if (_tailPiece != null) {
      addPiece(_tailPiece!);
    }
    return order;
  }

  void _scheduleDownloads() {
    if (_disposed) return;
    final desired = _desiredPieceOrder();
    if (desired.isEmpty) return;

    for (final peer in _peers) {
      if (!peer.handshakeDone || peer.peerChoking || peer.isClosed) continue;
      while (peer.inFlightCount < _PeerConnection.maxInFlight) {
        final nextReq = _pickNextBlockForPeer(peer, desired);
        if (nextReq == null) break;
        peer.sendRequest(nextReq.$1, nextReq.$2, nextReq.$3);
      }
    }
  }

  (int, int, int)? _pickNextBlockForPeer(
    _PeerConnection peer,
    List<int> desiredPieces,
  ) {
    final now = DateTime.now();
    for (final pieceIndex in desiredPieces) {
      if (!peer.hasPiece(pieceIndex)) continue;
      final pieceLen = _pieceSize(pieceIndex);
      final active = _activePieces.putIfAbsent(
        pieceIndex,
        () => _ActivePiece(pieceIndex, pieceLen, _blockSize),
      );
      final block = active.claimNextBlock(now);
      if (block != null) {
        return (pieceIndex, block.offset, block.length);
      }
    }
    return null;
  }

  void _evictStaleInflight() {
    final now = DateTime.now();
    for (final active in _activePieces.values) {
      active.expireStale(now);
    }
    for (final peer in _peers) {
      peer.expireStale(now);
    }
  }

  void _onBlockReceived(int pieceIndex, int begin, Uint8List data) {
    if (_disposed) return;
    final active = _activePieces[pieceIndex];
    if (active == null) return;

    active.writeBlock(begin, data);
    _downloadedBytes += data.length;

    if (active.isComplete) {
      final fullBytes = active.bytes;
      final digest = sha1.convert(fullBytes).bytes;
      final expected = torrent.pieceHashes[pieceIndex];

      var matches = digest.length == expected.length;
      if (matches) {
        for (var i = 0; i < digest.length; i++) {
          if (digest[i] != expected[i]) {
            matches = false;
            break;
          }
        }
      }

      _activePieces.remove(pieceIndex);
      if (!matches) {
        // Hash mismatch: retry piece cleanly.
        _scheduleDownloads();
        return;
      }

      _completedPieces.add(pieceIndex);
      _storeInCache(pieceIndex, fullBytes);
      final waiter = _pieceWaiters.remove(pieceIndex);
      if (waiter != null && !waiter.isCompleted) {
        waiter.complete(fullBytes);
      }
      notifyListeners();
      _scheduleDownloads();
    }
  }

  void _storeInCache(int pieceIndex, Uint8List bytes) {
    _pieceCache.remove(pieceIndex);
    _pieceCache[pieceIndex] = bytes;
    while (_pieceCache.length > _maxCachedPieces) {
      // Evict oldest entry that isn't right at the playback head.
      final firstKey = _pieceCache.keys.first;
      if (firstKey >= _priorityStartPiece &&
          firstKey <= _priorityStartPiece + 4 &&
          _pieceCache.length > 1) {
        final v = _pieceCache.remove(firstKey)!;
        _pieceCache[firstKey] = v;
        continue;
      }
      _pieceCache.remove(firstKey);
      _completedPieces.remove(firstKey);
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _schedulerTimer?.cancel();
    for (final waiter in _pieceWaiters.values) {
      if (!waiter.isCompleted) {
        waiter.completeError(StateError('Сессия завершена'));
      }
    }
    _pieceWaiters.clear();
    for (final p in _peers) {
      p.close();
    }
    _peers.clear();
    _pieceCache.clear();
    _activePieces.clear();
    super.dispose();
  }

  static Uint8List _hexToBytes(String hex) {
    final out = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  static Uint8List _generatePeerId() {
    final rnd = Random.secure();
    final bytes = Uint8List(20);
    final prefix = ascii.encode('-IZ0001-');
    bytes.setRange(0, prefix.length, prefix);
    for (var i = prefix.length; i < 20; i++) {
      bytes[i] = rnd.nextInt(256);
    }
    return bytes;
  }

  static String _percentEncodeBytes(Uint8List bytes) {
    final buf = StringBuffer();
    for (final b in bytes) {
      if ((b >= 0x30 && b <= 0x39) ||
          (b >= 0x41 && b <= 0x5a) ||
          (b >= 0x61 && b <= 0x7a) ||
          b == 0x2d ||
          b == 0x2e ||
          b == 0x5f ||
          b == 0x7e) {
        buf.writeCharCode(b);
      } else {
        buf.write('%');
        buf.write(b.toRadixString(16).padLeft(2, '0').toUpperCase());
      }
    }
    return buf.toString();
  }
}

class _ActivePiece {
  _ActivePiece(this.index, this.length, this.blockSize)
      : bytes = Uint8List(length),
        _blockCount = (length + blockSize - 1) ~/ blockSize,
        _received = List<bool>.filled(
          (length + blockSize - 1) ~/ blockSize,
          false,
        ),
        _requestedAt = List<DateTime?>.filled(
          (length + blockSize - 1) ~/ blockSize,
          null,
        );

  final int index;
  final int length;
  final int blockSize;
  final Uint8List bytes;
  final int _blockCount;
  final List<bool> _received;
  final List<DateTime?> _requestedAt;
  int _receivedCount = 0;

  bool get isComplete => _receivedCount >= _blockCount;

  ({int offset, int length})? claimNextBlock(DateTime now) {
    for (var i = 0; i < _blockCount; i++) {
      if (_received[i] || _requestedAt[i] != null) continue;
      _requestedAt[i] = now;
      final offset = i * blockSize;
      final len = (offset + blockSize <= length) ? blockSize : (length - offset);
      return (offset: offset, length: len);
    }
    return null;
  }

  void writeBlock(int begin, Uint8List data) {
    if (begin < 0 || begin + data.length > length) return;
    final blockIdx = begin ~/ blockSize;
    if (blockIdx >= _blockCount || _received[blockIdx]) return;
    bytes.setRange(begin, begin + data.length, data);
    _received[blockIdx] = true;
    _requestedAt[blockIdx] = null;
    _receivedCount += 1;
  }

  void expireStale(DateTime now) {
    for (var i = 0; i < _blockCount; i++) {
      final req = _requestedAt[i];
      if (req != null && now.difference(req).inSeconds >= 8) {
        _requestedAt[i] = null;
      }
    }
  }
}

class _PeerConnection {
  _PeerConnection({
    required this.endpoint,
    required this.infoHash,
    required this.peerId,
    required this.totalPieces,
    required this.onHandshake,
    required this.onPieceBlock,
    required this.onPeerUpdate,
  }) : _bitfield = Uint8List((totalPieces + 7) ~/ 8);

  static const int maxInFlight = 6;

  final _PeerEndpoint endpoint;
  final Uint8List infoHash;
  final Uint8List peerId;
  final int totalPieces;
  final VoidCallback onHandshake;
  final void Function(int piece, int begin, Uint8List data) onPieceBlock;
  final VoidCallback onPeerUpdate;

  Socket? _socket;
  bool isClosed = false;
  bool handshakeDone = false;
  bool peerChoking = true;

  final Uint8List _bitfield;
  final List<int> _buffer = [];
  final Map<String, DateTime> _inFlight = {};

  int get inFlightCount => _inFlight.length;

  bool hasPiece(int index) {
    if (index < 0 || index >= totalPieces) return false;
    final byteIdx = index ~/ 8;
    final bitIdx = 7 - (index % 8);
    return (_bitfield[byteIdx] & (1 << bitIdx)) != 0;
  }

  Future<void> connect() async {
    try {
      final sock = await Socket.connect(
        endpoint.address,
        endpoint.port,
        timeout: const Duration(seconds: 6),
      );
      if (isClosed) {
        sock.destroy();
        return;
      }
      _socket = sock;
      sock.listen(
        _onData,
        onError: (_) => close(),
        onDone: close,
        cancelOnError: true,
      );
      _sendHandshake();
    } catch (_) {
      close();
    }
  }

  void _sendHandshake() {
    final msg = Uint8List(68);
    msg[0] = 19;
    msg.setRange(1, 20, ascii.encode('BitTorrent protocol'));
    msg.setRange(28, 48, infoHash);
    msg.setRange(48, 68, peerId);
    _socket?.add(msg);
  }

  void _sendInterested() {
    _socket?.add(const [0, 0, 0, 1, 2]);
  }

  void sendRequest(int piece, int begin, int length) {
    if (isClosed || _socket == null) return;
    _inFlight['$piece:$begin'] = DateTime.now();
    final msg = ByteData(17)
      ..setUint32(0, 13, Endian.big)
      ..setUint8(4, 6) // request
      ..setUint32(5, piece, Endian.big)
      ..setUint32(9, begin, Endian.big)
      ..setUint32(13, length, Endian.big);
    _socket?.add(msg.buffer.asUint8List());
  }

  void expireStale(DateTime now) {
    _inFlight.removeWhere((_, t) => now.difference(t).inSeconds >= 8);
  }

  void _onData(Uint8List chunk) {
    _buffer.addAll(chunk);

    if (!handshakeDone) {
      if (_buffer.length < 68) return;
      final pstrlen = _buffer[0];
      if (pstrlen != 19) {
        close();
        return;
      }
      for (var i = 0; i < 20; i++) {
        if (_buffer[28 + i] != infoHash[i]) {
          close();
          return;
        }
      }
      _buffer.removeRange(0, 68);
      handshakeDone = true;
      _sendInterested();
      onHandshake();
    }

    while (_buffer.length >= 4) {
      final len = (_buffer[0] << 24) |
          (_buffer[1] << 16) |
          (_buffer[2] << 8) |
          _buffer[3];
      if (len == 0) {
        // keep-alive
        _buffer.removeRange(0, 4);
        continue;
      }
      if (len > 2 * 1024 * 1024) {
        close();
        return;
      }
      if (_buffer.length < 4 + len) return;

      final payload = Uint8List.fromList(_buffer.sublist(4, 4 + len));
      _buffer.removeRange(0, 4 + len);
      _handleMessage(payload);
    }
  }

  void _handleMessage(Uint8List payload) {
    if (payload.isEmpty) return;
    final id = payload[0];
    switch (id) {
      case 0: // choke
        peerChoking = true;
        break;
      case 1: // unchoke
        peerChoking = false;
        onPeerUpdate();
        break;
      case 4: // have
        if (payload.length >= 5) {
          final idx = ByteData.sublistView(payload, 1, 5).getUint32(0, Endian.big);
          if (idx < totalPieces) {
            _bitfield[idx ~/ 8] |= 1 << (7 - (idx % 8));
            onPeerUpdate();
          }
        }
        break;
      case 5: // bitfield
        final copyLen =
            payload.length - 1 < _bitfield.length ? payload.length - 1 : _bitfield.length;
        _bitfield.setRange(0, copyLen, payload, 1);
        onPeerUpdate();
        break;
      case 7: // piece
        if (payload.length >= 9) {
          final view = ByteData.sublistView(payload);
          final idx = view.getUint32(1, Endian.big);
          final begin = view.getUint32(5, Endian.big);
          _inFlight.remove('$idx:$begin');
          onPieceBlock(idx, begin, Uint8List.sublistView(payload, 9));
        }
        break;
      default:
        break;
    }
  }

  void close() {
    if (isClosed) return;
    isClosed = true;
    try {
      _socket?.destroy();
    } catch (_) {}
    _socket = null;
  }
}
