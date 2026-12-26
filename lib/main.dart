import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_shell.dart';
import 'services/library_store.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );
  final libraryStore = LibraryStore();
  await libraryStore.init();
  runApp(IZonaApp(libraryStore: libraryStore));
}

class IZonaApp extends StatelessWidget {
  const IZonaApp({
    super.key,
    required this.libraryStore,
  });

  final LibraryStore libraryStore;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IZona',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: HomeShell(libraryStore: libraryStore),
    );
  }
}
