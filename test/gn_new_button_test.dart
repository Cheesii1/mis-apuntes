import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/home/new_folder_dialog.dart';
import 'package:saber/components/home/new_note_button.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/routes.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/home/browse.dart';
import 'package:saber/pages/home/recent_notes.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  setUpAll(() async {
    FlavorConfig.setup();
    setupMockPathProvider();
    await FileManager.init(shouldWatchRootDirectory: false);
  });

  String? opened;

  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(1280, 800),
  }) async {
    opened = null;
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => page),
        GoRoute(
          path: RoutePaths.edit,
          builder: (context, state) {
            opened = state.uri.toString();
            return const Text('editor');
          },
        ),
      ],
    );
    await tester.pumpWidget(
      TranslationProvider(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();
  }

  for (final (name, page) in [
    ('recent', const RecentPage()),
    ('browse', const BrowsePage()),
  ]) {
    for (final size in const [Size(1280, 800), Size(360, 700)]) {
      testWidgets('$name has the New button on top ($size)', (tester) async {
        await pump(tester, page, size: size);

        expect(find.byType(FloatingActionButton), findsNothing);
        final button = find.byKey(const Key('gn-new'));
        expect(
          find.descendant(of: find.byType(SliverAppBar), matching: button),
          findsOneWidget,
        );
        expect(tester.getTopLeft(button).dy, lessThan(100));

        await tester.tap(button);
        await tester.pumpAndSettle();

        for (final entry in [
          'Bloc de notas',
          'Nota rápida',
          'Imagen',
          'Carpeta',
          'Importar',
        ]) {
          expect(find.text(entry), findsOneWidget, reason: entry);
        }
      });
    }
  }

  testWidgets('a quick note opens the editor', (tester) async {
    await pump(tester, const RecentPage());

    await tester.tap(find.byKey(const Key('gn-new')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nota rápida'));
    await tester.pumpAndSettle();

    expect(opened, RoutePaths.edit);
  });

  testWidgets('an image becomes a new note with it', (tester) async {
    await pump(
      tester,
      Scaffold(
        appBar: AppBar(
          actions: [NewNoteButton(pickImage: () async => '/tmp/foto.png')],
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('gn-new')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Imagen'));
      await Future.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(Uri.parse(opened!).queryParameters['imagePath'], '/tmp/foto.png');
  });

  testWidgets('a folder can be made from here', (tester) async {
    await pump(tester, const RecentPage());

    await tester.tap(find.byKey(const Key('gn-new')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carpeta'));
    await tester.pumpAndSettle();

    expect(find.byType(NewFolderDialog), findsOneWidget);
  });
}
