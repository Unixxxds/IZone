import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/movie.dart';
import '../models/video_source.dart';
import '../services/library_store.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import 'player_screen.dart';

class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({
    super.key,
    required this.movie,
    required this.libraryStore,
  });

  final Movie movie;
  final LibraryStore libraryStore;

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  List<StreamInfo> _streams = const [];
  StreamInfo? _selectedStream;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStreams();
  }

  void _loadStreams() {
    final directUrl = widget.movie.directStreamUrl;
    if (directUrl == null || directUrl.isEmpty) {
      _error = 'Для этого элемента не указана ссылка на видеопоток.';
      return;
    }

    final streams = [
      StreamInfo(
        url: directUrl,
        label: 'Прямой поток',
        format: directUrl.toLowerCase().contains('.m3u8') ? 'm3u8' : 'mp4',
      ),
    ];
    _streams = streams;
    _selectedStream = streams.first;
  }

  void _openPlayer({bool resume = false}) {
    final stream = _selectedStream;
    if (stream == null) return;
    final saved = widget.libraryStore.progressFor(widget.movie.id);
    final startPos = resume && saved != null
        ? Duration(seconds: saved.positionSeconds)
        : Duration.zero;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          movie: widget.movie,
          stream: stream,
          libraryStore: widget.libraryStore,
          startPosition: startPos,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;

    return ListenableBuilder(
      listenable: widget.libraryStore,
      builder: (context, _) {
        final isFav = widget.libraryStore.isFavorite(movie.id);
        final savedProgress = widget.libraryStore.progressFor(movie.id);
        final hasResume = savedProgress != null &&
            savedProgress.positionSeconds > 10 &&
            savedProgress.progress < 0.96;

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(CupertinoIcons.back, size: 22),
            ),
            actions: [
              IconButton(
                tooltip: isFav ? 'Убрать из избранного' : 'В избранное',
                onPressed: () => widget.libraryStore.toggleFavorite(movie),
                icon: Icon(
                  isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(width: 8),
            ],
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
                          movie.title,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.6,
                            color: AppTheme.ink,
                            height: 1.18,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (movie.year != null && movie.year!.isNotEmpty)
                              _MetaPill(
                                icon: CupertinoIcons.calendar,
                                label: movie.year!,
                              ),
                            const _MetaPill(
                              icon: CupertinoIcons.link,
                              label: 'Локальный поток',
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            LiquidGlassButton(
                              label: hasResume
                                  ? 'Продолжить (${_formatSeconds(savedProgress.positionSeconds)})'
                                  : 'Смотреть',
                              icon: CupertinoIcons.play_fill,
                              dark: true,
                              large: true,
                              onPressed: _selectedStream == null
                                  ? null
                                  : () => _openPlayer(resume: hasResume),
                            ),
                            if (hasResume)
                              LiquidGlassButton(
                                label: 'Сначала',
                                icon: CupertinoIcons.restart,
                                large: true,
                                onPressed: _selectedStream == null
                                    ? null
                                    : () => _openPlayer(resume: false),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    LiquidGlassCard(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppTheme.ink),
                      ),
                    ),
                  ] else if (_streams.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    const LiquidGlassSectionLabel('Источник'),
                    const SizedBox(height: 12),
                    ..._streams.map(
                      (s) => LiquidGlassCard(
                        radius: 22,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              CupertinoIcons.checkmark_circle_fill,
                              size: 18,
                              color: AppTheme.ink,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                s.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ),
                            Text(
                              s.format.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (movie.description != null &&
                      movie.description!.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    const LiquidGlassSectionLabel('Детали'),
                    const SizedBox(height: 12),
                    LiquidGlassCard(
                      child: Text(
                        movie.description!,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: AppTheme.body,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static String _formatSeconds(int totalSeconds) {
    final d = Duration(seconds: totalSeconds);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (h > 0) return '$h:$m:$s';
    return '$m:$s';
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label});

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
