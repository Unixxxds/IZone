import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../services/library_store.dart';
import '../widgets/liquid_glass.dart';
import 'library_screen.dart';
import 'sources_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.libraryStore,
  });

  final LibraryStore libraryStore;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  static const _tabs = [
    LiquidGlassTabItem(icon: CupertinoIcons.house, label: 'Главная'),
    LiquidGlassTabItem(icon: CupertinoIcons.doc_on_doc, label: 'Торренты'),
    LiquidGlassTabItem(icon: CupertinoIcons.heart, label: 'Избранное'),
    LiquidGlassTabItem(
      icon: CupertinoIcons.slider_horizontal_3,
      label: 'Источники',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final screens = [
      LibraryScreen(
        libraryStore: widget.libraryStore,
        section: LibrarySection.overview,
      ),
      LibraryScreen(
        libraryStore: widget.libraryStore,
        section: LibrarySection.torrents,
      ),
      LibraryScreen(
        libraryStore: widget.libraryStore,
        section: LibrarySection.favorites,
      ),
      SourcesScreen(libraryStore: widget.libraryStore),
    ];

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(index: _selectedIndex, children: screens),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LiquidGlassTabBar(
              items: _tabs,
              selectedIndex: _selectedIndex,
              onSelected: (i) => setState(() => _selectedIndex = i),
            ),
          ),
        ],
      ),
    );
  }
}
