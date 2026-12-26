import 'package:flutter/material.dart';

import '../services/library_store.dart';
import '../services/torr_server_client.dart';
import '../theme/app_theme.dart';

/// Dialog for configuring and testing the TorrServer base URL.
Future<void> showTorrServerDialog(
  BuildContext context,
  LibraryStore libraryStore,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _TorrServerDialog(libraryStore: libraryStore),
  );
}

class _TorrServerDialog extends StatefulWidget {
  const _TorrServerDialog({required this.libraryStore});

  final LibraryStore libraryStore;

  @override
  State<_TorrServerDialog> createState() => _TorrServerDialogState();
}

class _TorrServerDialogState extends State<_TorrServerDialog> {
  late final TextEditingController _controller;
  bool _checking = false;
  String? _status;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.libraryStore.torrServerUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _checking = true;
      _status = null;
      _isError = false;
    });
    try {
      final client = TorrServerClient(baseUrl: _controller.text.trim());
      final echo = await client.checkHealth();
      if (!mounted) return;
      setState(() {
        _status = 'Подключено ($echo)';
        _isError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = 'Нет связи: ${e.toString().replaceFirst('Exception: ', '')}';
        _isError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _checking = false);
      }
    }
  }

  Future<void> _save() async {
    await widget.libraryStore.setTorrServerUrl(_controller.text.trim());
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      title: const Text('Настройка TorrServer'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Укажите адрес запущенного TorrServer (на этом устройстве, ПК или роутере в локальной сети).',
              style: TextStyle(fontSize: 13, color: AppTheme.muted),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Адрес сервера',
                hintText: 'http://127.0.0.1:8090',
                prefixIcon: Icon(Icons.dns_outlined),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _checking ? null : _testConnection,
                  icon: _checking
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering, size: 18),
                  label: const Text('Проверить'),
                ),
                const SizedBox(width: 10),
                if (_status != null)
                  Expanded(
                    child: Text(
                      _status!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: _isError ? AppTheme.ink : Colors.green,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(backgroundColor: AppTheme.ink),
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}

