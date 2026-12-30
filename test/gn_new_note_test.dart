import 'package:flutter_test/flutter_test.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/new_note.dart';
import 'package:saber/data/goodnotes/paper.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  Future<void> setUpFiles(WidgetTester tester) async {
    setupMockPathProvider();
    FlavorConfig.setup();
    await tester.runAsync(FileManager.init);
  }

  testWidgets('a new note is written with the chosen paper', (tester) async {
    await setUpFiles(tester);
    await tester.runAsync(() async {
      const chosen = GnNewNote(
        title: 'Cálculo: tema 1/2',
        template: GnTemplate('columns2', 'Dos columnas', .twoColumns),
        color: .blue,
        size: .a5,
        landscape: true,
      );
      final path = await chosen.create();
      expect(path, startsWith('/Cálculo- tema 1-2'));

      final note = await EditorCoreInfo.loadFromFilePath(path);
      expect(note.backgroundPattern, chosen.template.pattern);
      expect(note.backgroundColor, PaperColor.blue.color);
      expect(note.pages.single.size, PaperSize.a5.portrait.flipped);

      // offered again next time, without the title
      expect(GnNewNote.last().template.id, 'columns2');
      expect(GnNewNote.last().title, isEmpty);
    });
  });

  testWidgets('a cover is a first page of its own', (tester) async {
    await setUpFiles(tester);
    await tester.runAsync(() async {
      final path = await const GnNewNote(
        title: 'Con portada',
        cover: .blue,
      ).create();
      final note = await EditorCoreInfo.loadFromFilePath(path);
      expect(note.pages, hasLength(2));
      expect(note.pages.first.backgroundImage, isNotNull);
      expect(note.pages.last.isEmpty, isTrue);
    });
  });
}
