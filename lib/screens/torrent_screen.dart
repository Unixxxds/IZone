import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/movie.dart';
import '../models/video_source.dart';
import '../services/library_store.dart';
import '../services/torrent_engine.dart';
import '../services/torrent_parser.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import 'player_screen.dart';

/// Prompts the user to pick a local `.torrent` file, parses its metadata in
/// pure Dart, saves it to [LibraryStore], and opens [TorrentScreen].
Future<void> pickAndOpenTorrent(
  BuildContext context,
  LibraryStore libraryStore,
) async {
  try {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['torrent'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final picked = result.files.first;
    Uint8List? bytes = picked.bytes;
    if (bytes == null && !kIsWeb && picked.path != null) {
      bytes = await File(picked.path!).readAsBytes();
    }
    if (bytes == null) {
      throw Exception('Не удалось прочитать выбранный файл.');
    }

    final info = TorrentParser.parse(bytes);
    await libraryStore.saveTorrent(info);

    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TorrentScreen(
          torrent: info,
          libraryStore: libraryStore,
        ),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(e.toString().replaceFirst('Exception: ', '')),
      ),
    );
  }
}

class TorrentScreen extends StatefulWidget {
  const TorrentScreen({
    super.key,
    required this.torrent,
    required this.libraryStore,
  });

  final TorrentInfo torrent;
  final LibraryStore libraryStore;

  @override
  State<TorrentScreen> createState() => _TorrentScreenState();
}

class _TorrentScreenState extends State<TorrentScreen> {
  int _filterIndex = 0; // 0 = only video, 1 = all files
  bool _isStarting = false;
  int? _startingIndex;
  TorrentSession? _activeSession;

  @override
  void initState() {
    super.initState();
    _activeSession = TorrentEngine.instance.sessionFor(widget.torrent.infoHash);
  }

  Future<void> _playFile(TorrentFileEntry entry) async {
    if (_isStarting) return;
    setState(() {
      _isStarting = true;
      _startingIndex = entry.index;
    });

    try {
      final started = await TorrentEngine.instance.startStream(
        torrent: widget.torrent,
        file: entry,
      );
      _activeSession = started.session;
      final url = started.url.toString();

      final movie = Movie(
        id: 'torrent_${widget.torrent.infoHash}_${entry.index}',
        title: entry.fileName,
        sourceId: 'builtin_p2p',
        description: 'Файл из раздачи "${widget.torrent.name}"\n${entry.path}',
        directStreamUrl: url,
        isCustom: true,
      );

      final stream = StreamInfo(
        url: url,
        label: '${entry.extension.toUpperCase()} • ${entry.formattedSize}',
        format: entry.extension.isEmpty ? 'video' : entry.extension,
        sizeBytes: entry.sizeBytes,
      );

      final saved = widget.libraryStore.progressFor(movie.id);
      final startPos = saved != null && saved.progress < 0.96
          ? Duration(seconds: saved.positionSeconds)
          : Duration.zero;

      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            movie: movie,
            stream: stream,
            libraryStore: widget.libraryStore,
            startPosition: startPos,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isStarting = false;
          _startingIndex = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final torrent = widget.torrent;
    final onlyVideo = _filterIndex == 0;
    final visibleFiles = onlyVideo ? torrent.videoFiles : torrent.files;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(CupertinoIcons.back, size: 22),
        ),
        title: const Text('Раздача'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
            children: [
              LiquidGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      torrent.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _InfoChip(
                          icon: CupertinoIcons.film,
                          label: 'Видео: ${torrent.videoFiles.length}',
                        ),
                        _InfoChip(
                          icon: CupertinoIcons.doc,
                          label: 'Файлов: ${torrent.files.length}',
                        ),
                        _InfoChip(
                          icon: CupertinoIcons.tray_full,
                          label: torrent.formattedTotalSize,
                        ),
                        _InfoChip(
                          icon: CupertinoIcons.antenna_radiowaves_left_right,
                          label: 'Трекеров: ${torrent.trackers.length}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(
                          ClipboardData(text: torrent.infoHash),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('info_hash скопирован'),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              CupertinoIcons.number,
                              size: 14,
                              color: AppTheme.muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                torrent.infoHash,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.muted,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              CupertinoIcons.doc_on_clipboard,
                              size: 14,
                              color: AppTheme.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_activeSession != null) ...[
                const SizedBox(height: 16),
                ListenableBuilder(
                  listenable: _activeSession!,
                  builder: (context, _) {
                    final s = _activeSession!;
                    return LiquidGlassCard(
                      radius: 22,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppTheme.ink,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              CupertinoIcons.bolt_fill,
                              size: 16,
                              color: AppTheme.background,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'P2P: пиров ${s.connectedPeers} / ${s.knownPeersCount}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Загружено: ${formatBytes(s.downloadedBytes)} • частей в кэше: ${s.cachedPiecesCount}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              if (torrent.pieceHashes.isEmpty) ...[
                const SizedBox(height: 16),
                const LiquidGlassCard(
                  radius: 20,
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.info_circle,
                        color: AppTheme.ink,
                        size: 20,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Для запуска встроенного P2P выберите этот .torrent файл заново.',
                          style: TextStyle(fontSize: 13, color: AppTheme.body),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              const LiquidGlassSectionLabel('Содержимое раздачи'),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 260,
                  child: LiquidGlassSegmentedTabs(
                    labels: const ['Только видео', 'Все файлы'],
                    selectedIndex: _filterIndex,
                    onChanged: (i) => setState(() => _filterIndex = i),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (visibleFiles.isEmpty)
                const LiquidGlassCard(
                  child: Text(
                    'Видеофайлы не найдены. Переключите фильтр на «Все файлы».',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted),
                  ),
                )
              else
                ...visibleFiles.map((file) {
                  final busy = _isStarting && _startingIndex == file.index;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: LiquidGlassCard(
                      radius: 22,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      onTap: file.isVideo ? () => _playFile(file) : null,
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: file.isVideo
                                  ? AppTheme.ink
                                  : AppTheme.surface,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              file.isVideo
                                  ? CupertinoIcons.play_fill
                                  : CupertinoIcons.doc,
                              size: 16,
                              color: file.isVideo
                                  ? AppTheme.background
                                  : AppTheme.muted,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  file.fileName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    if (file.extension.isNotEmpty)
                                      file.extension.toUpperCase(),
                                    file.formattedSize,
                                  ].join(' • '),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (busy)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.ink,
                              ),
                            )
                          else if (file.isVideo)
                            const Icon(
                              CupertinoIcons.chevron_forward,
                              size: 17,
                              color: AppTheme.muted,
                            ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppTheme.muted),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}
