import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/open_document.dart';
import 'package:saber/data/goodnotes/open_tabs.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/main.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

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
    outside = Directory.systemTemp.createTempSync('gn-open');
    stows.gnOpenTabs.value = [];
    stows.gnOpenedDocuments.value = [];
  });

  tearDown(() {
    outside.deleteSync(recursive: true);
  });

  /// A file with its own content, so no two tests share a note.
  File pdf(String name, [String content = 'a']) =>
      File(p.join(outside.path, name))
        ..createSync(recursive: true)
        ..writeAsStringSync('%PDF ${outside.path} $content');

  /// Saves the note, as the editor does after importing.
  Future<void> save(String path) =>
      FileManager.writeFile('$path.sbn2', [1, 2, 3], awaitWrite: true);

  group('opening a PDF', () {
    test('makes a note once, and leaves the PDF as it was', () async {
      final file = pdf('Tema 3 – señales.pdf');
      final before = file.readAsBytesSync();

      final first = (await GnOpenDocument.resolve(file.path))!;
      expect(first.pdfPath, file.path);
      expect(p.basename(first.path), startsWith('Tema 3 – señales'));
      await save(first.path);

      // the same PDF from somewhere else, as Android hands over copies
      final copy = file.copySync(p.join(outside.path, 'copy.pdf'));
      final second = (await GnOpenDocument.resolve(copy.path))!;
      expect(second.path, first.path);
      expect(second.pdfPath, null);
      expect(file.readAsBytesSync(), before);
    });

    test('imports it again if its note was deleted', () async {
      final file = pdf('deleted.pdf');
      final first = (await GnOpenDocument.resolve(file.path))!;
      await save(first.path);
      await FileManager.deleteFile('${first.path}.sbn2');

      // another note takes the name the deleted one had
      await save(first.path);

      final second = (await GnOpenDocument.resolve(file.path))!;
      expect(second.pdfPath, file.path);
      expect(second.path, isNot(first.path));
    });

    test('finds its note after it was renamed, and so does its tab', () async {
      final file = pdf('renamed.pdf');
      final first = (await GnOpenDocument.resolve(file.path))!;
      await save(first.path);
      GnOpenTabs.open(first.path);
      final renamed = await FileManager.moveFile(
        '${first.path}.sbn2',
        '/gn open ${p.basename(outside.path)}.sbn2',
      );
      final name = renamed.substring(0, renamed.length - '.sbn2'.length);

      expect(GnOpenTabs.paths, [name]);
      final second = (await GnOpenDocument.resolve(file.path))!;
      expect(second.path, name);
      expect(second.pdfPath, null);

      await FileManager.deleteFile(renamed);
      expect(GnOpenTabs.paths, isEmpty);
    });
  });

  test('a PDF is told by its content, whatever its name', () async {
    final file = pdf('Factura 2.0');
    final document = (await GnOpenDocument.resolve(file.path))!;
    expect(document.pdfPath, file.path);
    expect(p.basename(document.path), startsWith('Factura 2.0'));
  });

  test('two PDFs with the same name get a note each, even unsaved', () async {
    final first = (await GnOpenDocument.resolve(
      pdf('una/Tema 1.pdf', 'a').path,
    ))!;
    final second = (await GnOpenDocument.resolve(
      pdf('otra/Tema 1.pdf', 'b').path,
    ))!;
    expect(second.path, isNot(first.path));
  });

  test('a note without extension is imported', () async {
    final file = File(p.join(outside.path, 'sin extension'))
      ..writeAsBytesSync([1, 2, 3]);
    final document = (await GnOpenDocument.resolve(file.path))!;
    expect(FileManager.doesFileExist('${document.path}.sbn2'), true);
  });

  test('a blank note that gets saved no longer counts as blank', () async {
    final name = '/gn blank ${p.basename(outside.path)}';
    GnOpenTabs.blank.add(name);
    await save(name);
    expect(GnOpenTabs.blank, isNot(contains(name)));
  });

  group('opening a note', () {
    test('of the library shows it where it is', () async {
      final name = '/gn carpeta/apuntes ${p.basename(outside.path)}';
      await save(name);
      final file = FileManager.getFile('$name.sbn2');

      final direct = (await GnOpenDocument.resolve(file.path))!;
      expect(direct.path, name);

      // the library reached through a link, as with a folder moved elsewhere
      final link = Link(p.join(outside.path, 'enlace'))
        ..createSync(FileManager.documentsDirectory);
      final linked = (await GnOpenDocument.resolve(
        p.join(link.path, 'gn carpeta', p.basename(file.path)),
      ))!;
      expect(linked.path, name);
    });

    test('from outside copies it into the library once', () async {
      final file = pdf('fuera ${p.basename(outside.path)}.sbn2');

      final first = (await GnOpenDocument.resolve(file.path))!;
      expect(first.pdfPath, null);
      expect(FileManager.doesFileExist('${first.path}.sbn2'), true);

      final second = (await GnOpenDocument.resolve(file.path))!;
      expect(second.path, first.path);
    });
  });

  group('a document that is new', () {
    test('is kept in the folder chosen for it', () async {
      final folder = '/gn elegida ${p.basename(outside.path)}/';
      final asked = <String>[];
      Future<String?> choose(String name) async {
        asked.add(name);
        return folder;
      }

      final file = pdf('Tema 4.pdf', 'en carpeta');
      final first = (await GnOpenDocument.resolve(
        file.path,
        chooseFolder: choose,
      ))!;
      expect(asked, ['Tema 4']);
      expect(first.path, '${folder}Tema 4');
      expect(first.pdfPath, file.path);
      await save(first.path);

      // once it is in the library there is nothing to ask
      final again = (await GnOpenDocument.resolve(
        file.path,
        chooseFolder: choose,
      ))!;
      expect(again.path, first.path);
      expect(asked, ['Tema 4']);

      final note = pdf('apuntes ${p.basename(outside.path)}.sbn2', 'nota');
      final copied = (await GnOpenDocument.resolve(
        note.path,
        chooseFolder: choose,
      ))!;
      expect(p.dirname(copied.path), p.dirname('${folder}x'));
      expect(FileManager.doesFileExist('${copied.path}.sbn2'), true);
    });

    test('is not kept if no folder is chosen', () async {
      var asked = 0;
      Future<String?> choose(String name) async {
        asked++;
        return null;
      }

      final file = pdf('No la quiero.pdf');
      final note = pdf('nota ${p.basename(outside.path)}.sbn2', 'n');
      for (final path in [file.path, note.path, file.path]) {
        expect(await GnOpenDocument.resolve(path, chooseFolder: choose), null);
      }
      expect(asked, 3);
      expect(stows.gnOpenedDocuments.value, isEmpty);
      expect(
        FileManager.doesFileExist('/nota ${p.basename(outside.path)}.sbn2'),
        false,
      );
    });
  });

  test('other files are not opened', () async {
    final photo = File(p.join(outside.path, 'photo.png'))
      ..writeAsBytesSync([0x89, 0x50, 0x4e, 0x47]);
    expect(await GnOpenDocument.resolve(photo.path), null);
    expect(
      await GnOpenDocument.resolve(p.join(outside.path, 'gone.pdf')),
      null,
    );
  });

  testGoldens('a file opened while editing takes the place of the editor', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> settle() async {
      // not pumpAndSettle: a note shows a spinner while its file is read
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final names = [
      '/gn abierta uno ${p.basename(outside.path)}',
      '/gn abierta dos ${p.basename(outside.path)}',
    ];
    await tester.runAsync(() async {
      final sample = File('test/sbn_examples/v17_squiggles.sbn2')
          .readAsBytesSync();
      for (final name in names) {
        await FileManager.writeFile('$name.sbn2', sample, awaitWrite: true);
      }
    });

    await tester.pumpWidget(TranslationProvider(child: const App()));
    await settle();

    Future<EditorState> open(String name) async {
      await tester.runAsync(() async {
        GnOpenDocument.open(FileManager.getFile('$name.sbn2').path);
      });
      await settle();
      final editor = tester.state<EditorState>(find.byType(Editor));
      addTearDown(editor.cancelAutosaveAndMarkSaved);
      expect(editor.coreInfo.filePath, name);
      return editor;
    }

    final first = await open(names[0]);
    // something written and not yet saved
    final pages = first.coreInfo.pages.length;
    first.insertPageAfter(0);
    await tester.pump();

    final second = await open(names[1]);
    expect(first.mounted, false);
    expect(GnOpenTabs.paths, names);

    await open(names[0]).then((editor) {
      expect(editor.coreInfo.pages.length, pages + 1);
      editor.cancelAutosaveAndMarkSaved();
    });
    second.cancelAutosaveAndMarkSaved();
  });
}
