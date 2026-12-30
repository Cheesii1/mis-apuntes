import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_folder.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/folder_style.dart';
import 'package:saber/data/goodnotes/open_tabs.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/routes.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/home/browse.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  setUp(() async {
    setupMockPathProvider();
    FlavorConfig.setup();
    await FileManager.init(shouldWatchRootDirectory: false);
    await FileManager.deleteDirectory('/gn');
    await FileManager.createFolder('/gn/a');
    await FileManager.createFolder('/gn/b');
    stows.gnOpenTabs.value = [];
    stows.recentFiles.value.clear();
  });

  tearDownAll(() => FileManager.deleteDirectory('/gn'));

  group('folder looks', () {
    test('are saved inside the folder and read back', () async {
      expect(GnFolderStyle.read('/gn/a').shownColor, gnFolderColors.first);

      await const GnFolderStyle()
          .withColor(gnFolderColors[3])
          .withIcon('atom')
          .withFavorite(true)
          .save('/gn/a');

      final style = GnFolderStyle.read('/gn/a');
      expect(style.shownColor, gnFolderColors[3]);
      expect(style.icon, 'atom');
      expect(style.favorite, isTrue);
    });

    test('their file is not shown as a note', () async {
      await const GnFolderStyle(icon: 'gear').save('/gn/a');

      final children = await FileManager.getChildrenOfDirectory('/gn/a');
      expect(children!.files, isEmpty);
      expect(stows.recentFiles.value, isEmpty);
    });

    test('a damaged file only loses the looks', () async {
      await FileManager.writeFile(
        '/gn/a/${GnFolderStyle.fileName}',
        '{'.codeUnits,
        awaitWrite: true,
      );

      expect(GnFolderStyle.read('/gn/a').icon, isNull);
    });

    test('stay with a folder that moves, as do its open tabs', () async {
      await const GnFolderStyle(icon: 'gear').save('/gn/a');
      GnOpenTabs.open('/gn/a/note');
      GnOpenTabs.open('/gn/ab');

      expect(await FileManager.moveDirectory('/gn/a', '/gn/b'), isTrue);

      expect(GnFolderStyle.read('/gn/b/a').icon, 'gear');
      expect(GnOpenTabs.paths, ['/gn/b/a/note', '/gn/ab']);
    });

    test('a folder cannot move into itself or replace another', () async {
      await FileManager.createFolder('/gn/b/a');

      expect(await FileManager.moveDirectory('/gn/b', '/gn/b/a'), isFalse);
      expect(await FileManager.moveDirectory('/gn/a', '/gn/b'), isFalse);
      expect(FileManager.isDirectory('/gn/a'), isTrue);
    });

    test('dates read like in Goodnotes', () {
      expect(
        gnDate(DateTime(2026, 2, 12, 11, 4)),
        '12 feb 2026 a las 11:04 a. m.',
      );
      expect(
        gnDate(DateTime(2025, 9, 30, 0, 12)),
        '30 sept 2025 a las 12:12 a. m.',
      );
      expect(
        gnDate(DateTime(2025, 9, 25, 13, 51)),
        '25 sept 2025 a las 1:51 p. m.',
      );
    });
  });

  group('folder tiles', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: HomeRoutes.browseFilePath('/gn'),
        routes: [
          GoRoute(
            path: RoutePaths.home,
            builder: (context, state) =>
                BrowsePage(path: state.uri.queryParameters['path']),
          ),
        ],
      );
      await tester.pumpWidget(
        TranslationProvider(child: MaterialApp.router(routerConfig: router)),
      );
      await settle(tester);
    }

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(Key(key)));
      await settle(tester);
    }

    testWidgets('the menu changes color and icon', (tester) async {
      await open(tester);

      await tapKey(tester, 'gn-folder-menu-a');
      await tapKey(tester, 'gn-folder-action-color');
      await tapKey(tester, 'gn-preset-4');
      await tapKey(tester, 'gn-folder-menu-a');
      await tapKey(tester, 'gn-folder-action-icon');
      await tapKey(tester, 'gn-icon-book');

      final style = GnFolderStyle.read('/gn/a');
      expect(style.shownColor.toARGB32(), gnFolderColors[4].toARGB32());
      expect(style.icon, 'book');
    });

    testWidgets('a starred folder is listed first', (tester) async {
      await open(tester);
      double left(String name) => tester.getTopLeft(find.text(name)).dx;
      expect(left('a'), lessThan(left('b')));

      await tapKey(tester, 'gn-folder-star-b');

      expect(left('b'), lessThan(left('a')));
    });

    testWidgets('the menu moves a folder into another', (tester) async {
      await open(tester);

      await tapKey(tester, 'gn-folder-menu-a');
      await tapKey(tester, 'gn-folder-action-move');
      await tester.scrollUntilVisible(
        find.byKey(const Key('gn-move-to-/gn/b')),
        200,
        scrollable: find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Scrollable),
        ),
      );
      await tapKey(tester, 'gn-move-to-/gn/b');
      // moving takes a few trips to the disk
      await settle(tester);
      await settle(tester);

      expect(FileManager.isDirectory('/gn/b/a'), isTrue);
      expect(find.byKey(const Key('gn-folder-menu-a')), findsNothing);
      expect(find.byType(GnFolderArt), findsOneWidget);
    });
  });
}
