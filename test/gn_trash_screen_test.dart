import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_trash.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/trash.dart';

import 'utils/gn_editor.dart';
import 'utils/test_mock_channel_handlers.dart';

void main() {
  Future<void> reset(WidgetTester tester) async {
    setupMockPathProvider();
    FlavorConfig.setup();
    await tester.runAsync(() async {
      await FileManager.init(shouldWatchRootDirectory: false);
      await FileManager.deleteDirectory('/papelera_ui');
      await GnTrash.empty();
    });
  }

  Future<List<GnTrashEntry>> kept(WidgetTester tester) async {
    await tester.pumpAndSettle();
    return (await tester.runAsync(GnTrash.list))!;
  }

  testWidgets('a deleted page is kept until it is brought back with undo', (
    tester,
  ) async {
    final state = await openEditor(tester);
    await tester.runAsync(GnTrash.empty);
    addStroke(state);
    await tester.pumpAndSettle();

    state.deletePage(0);
    var entries = await kept(tester);
    expect(entries.single.kind, GnTrashKind.page);
    expect(entries.single.page, 0);

    state.undo();
    expect(await kept(tester), isEmpty);
    expect(state.coreInfo.pages.first.strokes, hasLength(1));

    state.redo();
    entries = await kept(tester);
    expect(entries.single.kind, GnTrashKind.page);

    state.cancelAutosaveAndMarkSaved();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await tester.runAsync(GnTrash.empty);
  });

  testWidgets('deleting every page keeps the note as it was', (tester) async {
    final state = await openEditor(tester);
    await tester.runAsync(GnTrash.empty);
    addStroke(state);
    addStroke(state, pageIndex: 1);
    await tester.pumpAndSettle();

    state.clearAllPages();
    final entry = (await kept(tester)).single;
    expect(entry.kind, GnTrashKind.note);
    expect(entry.name, state.coreInfo.fileName);

    await tester.runAsync(() => GnTrash.restore(entry));
    final restored = (await tester.runAsync(
      () => EditorCoreInfo.loadFromFilePath(state.coreInfo.filePath),
    ))!;
    expect(restored.pages[0].strokes, hasLength(1));
    expect(restored.pages[1].strokes, hasLength(1));

    state.cancelAutosaveAndMarkSaved();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await tester.runAsync(() async {
      await FileManager.deleteFile(
        '${state.coreInfo.filePath}.sbn2',
        keepInTrash: false,
      );
      await GnTrash.empty();
    });
  });

  Future<void> openTrash(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: GnTrashPage()));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// Taps and lets the files be read and written.
  Future<void> press(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> deleteNote(WidgetTester tester, String name) =>
      tester.runAsync(() async {
        final path = '/papelera_ui/$name.sbn2';
        await FileManager.writeFile(path, utf8.encode(name), awaitWrite: true);
        await FileManager.deleteFile(path);
      });

  testWidgets('the trash lists what was deleted and brings it back', (
    tester,
  ) async {
    await reset(tester);
    await deleteNote(tester, 'Apuntes de redes');
    await openTrash(tester);

    expect(find.text('Apuntes de redes'), findsOneWidget);
    expect(find.textContaining('Se borra en 30 días'), findsOneWidget);

    await press(tester, 'gn-trash-restore-0');
    expect(
      FileManager.getFile('/papelera_ui/Apuntes de redes.sbn2').existsSync(),
      true,
    );
    expect(find.text('Apuntes de redes'), findsNothing);
    expect(find.text('La papelera está vacía'), findsOneWidget);
  });

  testWidgets('deleting for good asks first', (tester) async {
    await reset(tester);
    await deleteNote(tester, 'uno');
    await deleteNote(tester, 'dos');
    await openTrash(tester);

    // newest first
    await press(tester, 'gn-trash-destroy-0');
    await press(tester, 'gn-trash-cancel');
    expect(await kept(tester), hasLength(2));

    await press(tester, 'gn-trash-destroy-0');
    await press(tester, 'gn-trash-confirm');
    expect((await kept(tester)).single.name, 'uno');
    expect(find.text('dos'), findsNothing);

    await press(tester, 'gn-trash-empty');
    await press(tester, 'gn-trash-confirm');
    expect(await kept(tester), isEmpty);
    expect(find.text('La papelera está vacía'), findsOneWidget);
  });
}
