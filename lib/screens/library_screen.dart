import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/movie.dart';
import '../services/library_store.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_stream_dialog.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/movie_card.dart';
import 'movie_detail_screen.dart';
import 'torrent_screen.dart';

enum LibrarySection { overview, torrents, favorites }

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({
    super.key,
    required this.libraryStore,
    this.section = LibrarySection.overview,
  });

  final LibraryStore libraryStore;
  final LibrarySection section;

  void _openMovie(BuildContext context, Movie movie) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MovieDetailScreen(
          movie: movie,
          libraryStore: libraryStore,
        ),
      ),
    );
  }

  Future<void> _addCustomStream(BuildContext context) async {
    final movie = await showCustomStreamDialog(context);
    if (movie == null || !context.mounted) return;
    await libraryStore.addCustomStream(movie);
    if (!context.mounted) return;
    _openMovie(context, movie);
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (section) {
      LibrarySection.overview => 'IZona',
      LibrarySection.torrents => 'Торренты',
      LibrarySection.favorites => 'Избранное',
    };

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListenableBuilder(
              listenable: libraryStore,
              builder: (context, _) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 128),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ),
                        if (section != LibrarySection.favorites)
                          LiquidGlassButton(
                            label: '.torrent',
                            icon: CupertinoIcons.plus,
                            dark: true,
                            onPressed: () =>
                                pickAndOpenTorrent(context, libraryStore),
                          ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    if (section == LibrarySection.overview)
                      ..._buildOverview(context)
                    else if (section == LibrarySection.torrents)
                      ..._buildTorrents(context)
                    else
                      ..._buildFavorites(context),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildOverview(BuildContext context) {
    final history = libraryStore.history;
    final torrents = libraryStore.torrents;
    final custom = libraryStore.customStreams;

    return [
      const LiquidGlassSectionLabel('Быстрые действия'),
      const SizedBox(height: 14),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          LiquidGlassButton(
            label: 'Загрузить .torrent',
            icon: CupertinoIcons.doc_on_doc,
            dark: true,
            large: true,
            onPressed: () => pickAndOpenTorrent(context, libraryStore),
          ),
          LiquidGlassButton(
            label: 'Открыть по ссылке',
            icon: CupertinoIcons.link,
            large: true,
            onPressed: () => _addCustomStream(context),
          ),
        ],
      ),
      if (history.isEmpty && torrents.isEmpty && custom.isEmpty) ...[
        const SizedBox(height: 36),
        const LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Минимализм и локальный P2P',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: AppTheme.ink,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Выберите любой .torrent файл или вставьте прямую ссылку на видео — встроенный движок запустит просмотр без сторонних серверов.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: AppTheme.body,
                ),
              ),
            ],
          ),
        ),
      ],
      if (history.isNotEmpty) ...[
        const SizedBox(height: 36),
        Row(
          children: [
            const Expanded(
              child: LiquidGlassSectionLabel('Продолжить просмотр'),
            ),
            GestureDetector(
              onTap: libraryStore.clearHistory,
              child: const Text(
                'Очистить',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.muted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 228,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: history.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final entry = history[index];
              return SizedBox(
                width: 152,
                child: MovieCard(
                  movie: entry.movie,
                  isFavorite: libraryStore.isFavorite(entry.movie.id),
                  progress: entry.progress,
                  onTap: () => _openMovie(context, entry.movie),
                ),
              );
            },
          ),
        ),
      ],
      if (torrents.isNotEmpty) ...[
        const SizedBox(height: 36),
        const LiquidGlassSectionLabel('Недавние раздачи'),
        const SizedBox(height: 14),
        ...torrents.take(4).map((t) => _torrentTile(context, t)),
      ],
      if (custom.isNotEmpty) ...[
        const SizedBox(height: 36),
        const LiquidGlassSectionLabel('Свои потоки'),
        const SizedBox(height: 14),
        ...custom.map((m) => _customStreamTile(context, m)),
      ],
    ];
  }

  List<Widget> _buildTorrents(BuildContext context) {
    final torrents = libraryStore.torrents;
    if (torrents.isEmpty) {
      return [
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Пока нет .torrent файлов',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Загрузите .torrent с устройства — приложение разберёт видеофайлы и запустит просмотр через встроенный P2P.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: AppTheme.body,
                ),
              ),
              const SizedBox(height: 18),
              LiquidGlassButton(
                label: 'Выбрать .torrent',
                icon: CupertinoIcons.doc_on_doc,
                dark: true,
                onPressed: () => pickAndOpenTorrent(context, libraryStore),
              ),
            ],
          ),
        ),
      ];
    }

    return [
      const LiquidGlassSectionLabel('Загруженные раздачи'),
      const SizedBox(height: 14),
      ...torrents.map((t) => _torrentTile(context, t)),
    ];
  }

  List<Widget> _buildFavorites(BuildContext context) {
    final favorites = libraryStore.favorites;
    if (favorites.isEmpty) {
      return [
        const LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Избранное пусто',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.ink,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Отмечайте фильмы и потоки сердечком, чтобы быстро возвращаться к ним.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: AppTheme.body,
                ),
              ),
            ],
          ),
        ),
      ];
    }

    return [
      const LiquidGlassSectionLabel('Сохранённое'),
      const SizedBox(height: 14),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 0.68,
        ),
        itemCount: favorites.length,
        itemBuilder: (context, index) {
          final movie = favorites[index];
          return MovieCard(
            movie: movie,
            isFavorite: true,
            progress: libraryStore.progressFor(movie.id)?.progress,
            onTap: () => _openMovie(context, movie),
          );
        },
      ),
    ];
  }

  Widget _torrentTile(BuildContext context, dynamic torrent) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LiquidGlassCard(
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TorrentScreen(
                torrent: torrent,
                libraryStore: libraryStore,
              ),
            ),
          );
        },
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppTheme.surface,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                CupertinoIcons.film,
                size: 19,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    torrent.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Видео: ${torrent.videoFiles.length} • ${torrent.formattedTotalSize}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Удалить',
              onPressed: () => libraryStore.removeTorrent(torrent.infoHash),
              icon: const Icon(
                CupertinoIcons.trash,
                size: 18,
                color: AppTheme.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _customStreamTile(BuildContext context, Movie movie) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LiquidGlassCard(
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        onTap: () => _openMovie(context, movie),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppTheme.surface,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                CupertinoIcons.link,
                size: 18,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    movie.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    movie.directStreamUrl ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Удалить',
              onPressed: () => libraryStore.removeCustomStream(movie.id),
              icon: const Icon(
                CupertinoIcons.trash,
                size: 18,
                color: AppTheme.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
