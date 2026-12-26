import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../services/library_store.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_stream_dialog.dart';
import '../widgets/liquid_glass.dart';
import 'movie_detail_screen.dart';
import 'torrent_screen.dart';

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({
    super.key,
    required this.libraryStore,
  });

  final LibraryStore libraryStore;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 128),
              children: [
                Text(
                  'Источники',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 28),
                const LiquidGlassSectionLabel('Подключение медиа'),
                const SizedBox(height: 14),
                LiquidGlassCard(
                  onTap: () => pickAndOpenTorrent(context, libraryStore),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: AppTheme.ink,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.doc_on_doc,
                          size: 20,
                          color: AppTheme.background,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Загрузить .torrent файл',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.ink,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Встроенный P2P-движок парсит файлы и стримит видео без сторонних серверов.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        CupertinoIcons.chevron_forward,
                        size: 18,
                        color: AppTheme.muted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                LiquidGlassCard(
                  onTap: () async {
                    final movie = await showCustomStreamDialog(context);
                    if (movie == null || !context.mounted) return;
                    await libraryStore.addCustomStream(movie);
                    if (!context.mounted) return;
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => MovieDetailScreen(
                          movie: movie,
                          libraryStore: libraryStore,
                        ),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: AppTheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.link,
                          size: 20,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Свой поток (URL)',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.ink,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Прямые ссылки MP4 / WebM / M3U8, домашний сервер, WebDAV или Jellyfin.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        CupertinoIcons.chevron_forward,
                        size: 18,
                        color: AppTheme.muted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 36),
                const LiquidGlassSectionLabel('О движке'),
                const SizedBox(height: 14),
                const LiquidGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Автономный потоковый клиент',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.ink,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'IZona работает на чистом Dart: локальный HTTP Range-прокси и последовательная загрузка частей запускаются прямо внутри приложения на iOS, Android и Windows.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppTheme.body,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
