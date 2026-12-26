import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/movie.dart';
import '../theme/app_theme.dart';
import 'liquid_glass.dart';

/// Dialog allowing the user to add and play any direct HTTP/HTTPS video stream
/// (e.g. MP4, M3U8, personal server, Jellyfin/WebDAV direct link).
Future<Movie?> showCustomStreamDialog(BuildContext context) {
  return showDialog<Movie>(
    context: context,
    builder: (context) => const _CustomStreamDialog(),
  );
}

class _CustomStreamDialog extends StatefulWidget {
  const _CustomStreamDialog();

  @override
  State<_CustomStreamDialog> createState() => _CustomStreamDialogState();
}

class _CustomStreamDialogState extends State<_CustomStreamDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _urlController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final url = _urlController.text.trim();
    final rawTitle = _titleController.text.trim();
    final title = rawTitle.isNotEmpty
        ? rawTitle
        : (Uri.tryParse(url)?.pathSegments.lastOrNull ?? 'Свой поток');

    final movie = Movie(
      id: 'custom_${url.hashCode.abs()}',
      title: title,
      sourceId: 'custom',
      description: 'Пользовательский видеопоток:\n$url',
      directStreamUrl: url,
      isCustom: true,
    );

    Navigator.of(context).pop(movie);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Открыть по ссылке',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: AppTheme.ink,
        ),
      ),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Вставьте прямую ссылку на видеопоток (MP4, WebM, M3U8) или файл с домашнего сервера.',
                style: TextStyle(fontSize: 13, color: AppTheme.muted),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Название (необязательно)',
                  hintText: 'Например: Мой фильм',
                  prefixIcon: Icon(CupertinoIcons.textformat, size: 18),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _urlController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'URL видеопотока',
                  hintText: 'https://example.com/movie.mp4',
                  prefixIcon: Icon(CupertinoIcons.link, size: 18),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Введите ссылку на видео';
                  }
                  final uri = Uri.tryParse(trimmed);
                  if (uri == null ||
                      (!uri.isScheme('http') && !uri.isScheme('https')) ||
                      uri.host.isEmpty) {
                    return 'Укажите корректный http:// или https:// адрес';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        LiquidGlassButton(
          label: 'Отмена',
          onPressed: () => Navigator.of(context).pop(),
        ),
        LiquidGlassButton(
          label: 'Смотреть',
          icon: CupertinoIcons.play_fill,
          dark: true,
          onPressed: _submit,
        ),
      ],
    );
  }
}
