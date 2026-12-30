import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/open_tabs.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  group('open tabs', () {
    setUp(() {
      FlavorConfig.setup();
      stows.gnOpenTabs.value = [];
    });

    test('opening adds each document once, dropping the oldest', () {
      for (var i = 0; i < GnOpenTabs.max + 2; i++) {
        GnOpenTabs.open('/note$i');
      }
      GnOpenTabs.open('/note5');

      expect(GnOpenTabs.paths, hasLength(GnOpenTabs.max));
      expect(GnOpenTabs.paths.first, '/note2');
      expect(GnOpenTabs.paths.where((p) => p == '/note5'), hasLength(1));
    });

    test('renaming keeps the place of the tab', () {
      GnOpenTabs.open('/a');
      GnOpenTabs.open('/b');
      GnOpenTabs.rename('/a', '/c');

      expect(GnOpenTabs.paths, ['/c', '/b']);
    });

    test('closing says which tab to show next', () {
      for (final path in ['/a', '/b', '/c']) {
        GnOpenTabs.open(path);
      }

      expect(GnOpenTabs.close('/b'), '/c');
      expect(GnOpenTabs.close('/c'), '/a');
      expect(GnOpenTabs.close('/a'), isNull);
    });
  });

  testGoldens('tapping another tab shows that document', (tester) async {
    setupMockPathProvider();
    setupMockPrinting();
    FlavorConfig.setup();
    await tester.runAsync(() async {
      await FileManager.init();
      final note = File('test/sbn_examples/v19_separate_assets.sbn2');
      await FileManager.writeFile(
        '/tab-b.sbn2',
        await note.readAsBytes(),
        awaitWrite: true,
      );
    });
    stows.gnOpenTabs.value = ['/tab-b', '/tab-gone'];

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.androidTablet.device,
          home: Editor(),
        ),
      ),
    );
    await settle();
    final first = tester.state<EditorState>(find.byType(Editor));
    expect(GnOpenTabs.paths, hasLength(3));

    // a tab of a deleted document just goes away
    await tester.tap(find.byKey(const Key('gn-tab-/tab-gone')));
    await settle();
    expect(GnOpenTabs.paths, ['/tab-b', first.coreInfo.filePath]);

    await tester.tap(find.byKey(const Key('gn-tab-/tab-b')));
    await settle();
    final second = tester.state<EditorState>(find.byType(Editor));
    expect(second.coreInfo.filePath, '/tab-b');
    second.cancelAutosaveAndMarkSaved();

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
