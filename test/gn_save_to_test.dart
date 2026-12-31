import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/open_document.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/main.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

// on its own: the app can only be shown once per file
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.setup();
  setupMockPathProvider();
  setupMockPrinting();

  late Directory outside;

  setUpAll(() async {
    await FileManager.init(shouldWatchRootDirectory: false);
  });

  setUp(() {
    outside = Directory.systemTemp.createTempSync('gn-save-to');
    stows.gnOpenTabs.value = [];
    stows.gnOpenedDocuments.value = [];
  });

  tearDown(() {
    outside.deleteSync(recursive: true);
  });

  testGoldens('opening a new file asks in which folder to keep it', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final unique = p.basename(outside.path);
    final folder = 'Asignatura $unique';
    final name = 'entregada $unique';
    final sample = File('test/sbn_examples/v17_squiggles.sbn2');
    final file = sample.copySync(p.join(outside.path, '$name.sbn2'));
    await tester.runAsync(() => FileManager.createFolder('/$folder'));

    await tester.pumpWidget(TranslationProvider(child: const App()));
    await settle();

    Future<void> open() async {
      await tester.runAsync(() async {
        // not awaited: it ends when the folder is chosen
        GnOpenDocument.open(file.path);
      });
      await settle();
    }

    await open();
    expect(find.text('Guardar en…'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await settle();
    expect(find.byType(Editor), findsNothing);

    await open();
    final list = find.byKey(const Key('gn-save-to-folders'));
    final row = find.descendant(of: list, matching: find.text(folder));
    await tester.scrollUntilVisible(
      row,
      100,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    await tester.ensureVisible(row);
    await settle();
    await tester.tap(row);
    await settle();
    expect(find.byKey(const Key('gn-save-to-up')), findsOneWidget);
    await tester.tap(find.text('Guardar aquí'));
    await settle();

    final editor = tester.state<EditorState>(find.byType(Editor));
    addTearDown(editor.cancelAutosaveAndMarkSaved);
    expect(editor.coreInfo.filePath, '/$folder/$name');
    editor.cancelAutosaveAndMarkSaved();
  });
}
