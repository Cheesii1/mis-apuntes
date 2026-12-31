import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/folder_style.dart';
import 'package:saber/data/goodnotes/trash.dart';
import 'package:saber/data/prefs.dart';
import 'package:sbn/tool_id.dart';

import 'utils/test_mock_channel_handlers.dart';

Future<void> write(String path, String content) =>
    FileManager.writeFile(path, utf8.encode(content), awaitWrite: true);

String read(String path) => FileManager.getFile(path).readAsStringSync();

bool exists(String path) => FileManager.getFile(path).existsSync();

/// A page with one line written [y] down.
EditorPage pageWithLine(int index, double y) {
  final page = EditorPage(size: const Size(1000, 1400));
  page.insertStroke(
    Stroke(
        color: Colors.black,
        pressureEnabled: false,
        options: StrokeOptions(size: 5),
        pageIndex: index,
        page: page,
        toolId: ToolId.fountainPen,
      )
      ..addPoint(Offset(100, y))
      ..addPoint(Offset(300, y)),
  );
  return page;
}

double lineAt(EditorPage page) => page.strokes.single.inkBounds.center.dy;

Future<void> save(EditorCoreInfo note) async {
  final (bson, assets) = note.saveToBinary(currentPageIndex: 0);
  final path = '${note.filePath}.sbn2';
  final bytes = [
    for (var i = 0; i < assets.length; i++) await assets.getBytes(i),
  ];
  await FileManager.writeFile(path, bson, awaitWrite: true);
  for (var i = 0; i < bytes.length; i++) {
    await FileManager.writeFile('$path.$i', bytes[i], awaitWrite: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupMockPathProvider();

  setUp(() async {
    setupMockPathProvider();
    FlavorConfig.setup();
    await FileManager.init(shouldWatchRootDirectory: false);
    await FileManager.deleteDirectory('/papelera_test');
    await FileManager.createFolder('/papelera_test');
    await GnTrash.empty();
    GnTrash.now = DateTime.now;
    stows.recentFiles.value.clear();
  });

  tearDownAll(() async {
    GnTrash.now = DateTime.now;
    await FileManager.deleteDirectory('/papelera_test');
    await GnTrash.empty();
  });

  group('a deleted note', () {
    setUp(() async {
      await write('/papelera_test/a.sbn2', 'note');
      await write('/papelera_test/a.sbn2.0', 'picture');
      await write('/papelera_test/a.sbn2.p', 'preview');
    });

    test('can be recovered with its pictures', () async {
      await FileManager.deleteFile('/papelera_test/a.sbn2');
      expect(exists('/papelera_test/a.sbn2'), false);
      expect(exists('/papelera_test/a.sbn2.0'), false);

      final entry = (await GnTrash.list()).single;
      expect(entry.kind, GnTrashKind.note);
      expect(entry.name, 'a');
      expect(entry.daysLeft(DateTime.now()), 30);

      await GnTrash.restore(entry);
      expect(read('/papelera_test/a.sbn2'), 'note');
      expect(read('/papelera_test/a.sbn2.0'), 'picture');
      expect(read('/papelera_test/a.sbn2.p'), 'preview');
      expect(await GnTrash.list(), isEmpty);
    });

    test('does not replace one made since with the same name', () async {
      await FileManager.deleteFile('/papelera_test/a.sbn2');
      await write('/papelera_test/a.sbn2', 'newer');

      await GnTrash.restore((await GnTrash.list()).single);
      expect(read('/papelera_test/a.sbn2'), 'newer');
      expect(read('/papelera_test/a (recuperado).sbn2'), 'note');
      expect(read('/papelera_test/a (recuperado).sbn2.0'), 'picture');
    });

    test('keeps the pictures that sync removed first', () async {
      await FileManager.deleteFile(
        '/papelera_test/a.sbn2.0',
        alsoUpload: false,
      );
      // nothing to show for a picture alone
      expect(await GnTrash.list(), isEmpty);

      await FileManager.deleteFile('/papelera_test/a.sbn2', alsoUpload: false);
      await GnTrash.restore((await GnTrash.list()).single);
      expect(read('/papelera_test/a.sbn2.0'), 'picture');
    });

    test('is gone for good after thirty days', () async {
      await FileManager.deleteFile('/papelera_test/a.sbn2');

      GnTrash.now = () => DateTime.now().add(const Duration(days: 29));
      expect((await GnTrash.list()).single.daysLeft(GnTrash.now()), 1);
      GnTrash.now = () => DateTime.now().add(const Duration(days: 31));
      expect(await GnTrash.list(), isEmpty);
      // and it does not come back
      GnTrash.now = DateTime.now;
      expect(await GnTrash.list(), isEmpty);
    });

    test('can be deleted for good', () async {
      await FileManager.deleteFile('/papelera_test/a.sbn2');
      await GnTrash.destroy((await GnTrash.list()).single);
      expect(await GnTrash.list(), isEmpty);
    });
  });

  test('pictures dropped when saving are not kept', () async {
    await write('/papelera_test/a.sbn2', 'note');
    await write('/papelera_test/a.sbn2.0', 'old picture');
    await FileManager.removeUnusedAssets('/papelera_test/a.sbn2', numAssets: 0);
    expect(exists('/papelera_test/a.sbn2.0'), false);
    await FileManager.deleteFile('/papelera_test/a.sbn2');

    await GnTrash.restore((await GnTrash.list()).single);
    expect(exists('/papelera_test/a.sbn2.0'), false);
  });

  test('a folder comes back whole', () async {
    await write('/papelera_test/asig/a.sbn2', 'one');
    await write('/papelera_test/asig/tema/b.sbn2', 'two');
    await const GnFolderStyle(color: 0xFF14C98B).save('/papelera_test/asig');
    await FileManager.deleteDirectory('/papelera_test/asig');
    expect(FileManager.isDirectory('/papelera_test/asig'), false);

    final entry = (await GnTrash.list()).single;
    expect(entry.kind, GnTrashKind.folder);
    expect(entry.name, 'asig');

    await GnTrash.restore(entry);
    expect(read('/papelera_test/asig/a.sbn2'), 'one');
    expect(read('/papelera_test/asig/tema/b.sbn2'), 'two');
    expect(GnFolderStyle.read('/papelera_test/asig').color, 0xFF14C98B);
    expect(await GnTrash.list(), isEmpty);
  });

  group('a deleted page', () {
    late EditorCoreInfo note;
    setUp(() async {
      note = EditorCoreInfo(filePath: '/papelera_test/p')
        ..pages.addAll([
          pageWithLine(0, 100),
          pageWithLine(1, 500),
          pageWithLine(2, 900),
          EditorPage(size: const Size(1000, 1400)),
        ]);
      await save(note);
    });

    Future<EditorCoreInfo> reload() =>
        EditorCoreInfo.loadFromFilePath('/papelera_test/p');

    /// Deletes the second page, as the editor does.
    Future<void> deleteSecond({EditorImage? image}) async {
      if (image != null) note.pages[1].images.add(image);
      await GnTrash.keepPage(note, 1);
      note.pages.removeAt(1);
      note.pages[1].updatePageIndex(1);
      await save(note);
    }

    test('goes back where it was', () async {
      await deleteSecond();
      final entry = (await GnTrash.list()).single;
      expect(entry.kind, GnTrashKind.page);
      expect(entry.name, 'p');
      expect(entry.page, 1);

      await GnTrash.restore(entry);
      final restored = await reload();
      expect(restored.pages.length, 4);
      expect(lineAt(restored.pages[0]), 100);
      expect(lineAt(restored.pages[1]), 500);
      expect(lineAt(restored.pages[2]), 900);
      expect(
        [
          for (var i = 0; i < 3; i++)
            restored.pages[i].strokes.single.pageIndex,
        ],
        [0, 1, 2],
      );
      expect(await GnTrash.list(), isEmpty);
    });

    test('brings its pictures', () async {
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      );
      await deleteSecond(
        image: PngEditorImage(
          id: note.nextImageId++,
          assetCache: note.assetCache,
          extension: '.png',
          imageProvider: MemoryImage(bytes),
          pageIndex: 1,
          pageSize: const Size(1000, 1400),
          onMoveImage: null,
          onDeleteImage: null,
          onMiscChange: null,
          dstRect: const Rect.fromLTWH(10, 10, 100, 100),
          naturalSize: const Size(1, 1),
          srcRect: const Rect.fromLTWH(0, 0, 1, 1),
        ),
      );
      expect(exists('/papelera_test/p.sbn2.0'), false);

      await GnTrash.restore((await GnTrash.list()).single);
      expect(
        FileManager.getFile('/papelera_test/p.sbn2.0').readAsBytesSync(),
        bytes,
      );
      final restored = await reload();
      expect(restored.pages[1].images.single.dstRect.width, 100);
    });

    test('becomes a note of its own if its note is gone', () async {
      await deleteSecond();
      await FileManager.deleteFile('/papelera_test/p.sbn2');
      final entry = (await GnTrash.list()).firstWhere(
        (entry) => entry.kind == GnTrashKind.page,
      );

      await GnTrash.restore(entry);
      final restored = await EditorCoreInfo.loadFromFilePath(
        '/papelera_test/p (página recuperada)',
      );
      expect(lineAt(restored.pages.first), 500);
      expect(restored.pages.first.strokes.single.pageIndex, 0);
    });

    test('that was blank is not kept', () async {
      await GnTrash.keepPage(note, 3);
      expect(await GnTrash.list(), isEmpty);
    });
  });
}
