import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/services/library_store.dart';

void main() {
  testWidgets('IZona renders Apple Liquid Glass layout and floating Tab Bar',
      (tester) async {
    final store = LibraryStore();

    await tester.pumpWidget(IZonaApp(libraryStore: store));
    await tester.pumpAndSettle();

    expect(find.text('IZona'), findsOneWidget);
    expect(find.text('Главная'), findsOneWidget);
    expect(find.text('Торренты'), findsOneWidget);
    expect(find.text('Избранное'), findsOneWidget);
    expect(find.text('Источники'), findsOneWidget);
    expect(find.text('Загрузить .torrent'), findsOneWidget);
  });
}
