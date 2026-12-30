import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/gn_editor.dart';

Finder key(String key) => find.byKey(Key(key));

/// A note with three written pages, and the blank one at the end.
Future<EditorState> openPages(WidgetTester tester) async {
  final state = await openEditor(
    tester,
    device: GoldenScreenshotDevices.androidTablet.device,
  );
  for (var i = 0; i < 3; i++) {
    addStroke(state, pageIndex: i);
  }
  await tester.pumpAndSettle();
  await tapKey(tester, 'gn-pages');
  return state;
}

/// Names each page after its place, to follow where it goes.
void name(EditorState state) {
  for (var i = 0; i < 3; i++) {
    state.coreInfo.pages[i].outlineTitle = 'Tema ${i + 1}';
  }
  redraw(state);
}

List<String?> titles(EditorState state) => [
  for (final page in state.coreInfo.pages) page.outlineTitle,
];

void main() {
  testGoldens('the pages hang at the side and are put away again', (
    tester,
  ) async {
    final state = await openPages(tester);

    final panel = tester.getRect(key('gn-pages-panel'));
    final editor = tester.getRect(find.byType(Editor));
    expect(panel.left, editor.left);
    expect(panel.width, lessThan(editor.width / 2));
    for (var i = 0; i < 4; i++) {
      expect(key('gn-thumb-$i'), findsOneWidget);
    }
    expect(state.coreInfo.pages, hasLength(4));

    await tapKey(tester, 'gn-pages');
    expect(key('gn-pages-panel'), findsNothing);
  });

  testGoldens('a thumbnail goes to its page', (tester) async {
    final state = await openPages(tester);

    await tapKey(tester, 'gn-thumb-2');

    expect(state.currentPageIndex, 2);
  });

  testGoldens('the outline lists the named pages and goes to them', (
    tester,
  ) async {
    final state = await openPages(tester);
    state.coreInfo.pages[0].outlineTitle = 'Introducción';
    state.coreInfo.pages[2].outlineTitle = 'Ejercicios';
    redraw(state);

    await tapKey(tester, 'gn-panel-tab-outline');

    expect(find.text('Introducción'), findsOneWidget);
    expect(key('gn-outline-1'), findsNothing);
    await tapKey(tester, 'gn-outline-2');
    expect(state.currentPageIndex, 2);

    await tapKey(tester, 'gn-outline-edit-2');
    await tester.enterText(key('gn-outline-name'), 'Problemas');
    await tapKey(tester, 'gn-outline-save');
    expect(state.coreInfo.pages[2].outlineTitle, 'Problemas');
    expect(find.text('Problemas'), findsOneWidget);
  });

  testGoldens('bookmarks are set on the thumbnails and listed apart', (
    tester,
  ) async {
    final state = await openPages(tester);

    await tapKey(tester, 'gn-thumb-bookmark-1');
    expect(state.coreInfo.pages[1].bookmarked, isTrue);

    await tapKey(tester, 'gn-panel-tab-bookmarks');
    expect(key('gn-thumb-1'), findsOneWidget);
    expect(key('gn-thumb-0'), findsNothing);
  });

  testGoldens('the dots of a thumbnail act on that page', (tester) async {
    final state = await openPages(tester);
    name(state);
    await tester.pumpAndSettle();

    await tapKey(tester, 'gn-thumb-menu-1');
    expect(find.text('Página 2'), findsOneWidget);
    await tapKey(tester, 'gn-page-delete');

    expect(titles(state), ['Tema 1', 'Tema 3', null]);
  });

  testGoldens('a page added from the panel goes to the end', (tester) async {
    final state = await openPages(tester);
    name(state);
    await tester.pumpAndSettle();

    await tapKey(tester, 'gn-panel-add');
    await tapKey(tester, 'gn-add-current');

    expect(titles(state), ['Tema 1', 'Tema 2', 'Tema 3', null, null]);
  });

  testGoldens('several pages are chosen to be copied or deleted', (
    tester,
  ) async {
    final state = await openPages(tester);
    name(state);
    await tester.pumpAndSettle();

    await tapKey(tester, 'gn-panel-select');
    await tapKey(tester, 'gn-thumb-0');
    await tapKey(tester, 'gn-thumb-1');
    await tapKey(tester, 'gn-panel-duplicate');
    // each copy goes after its page, without the heading
    expect(titles(state), ['Tema 1', null, 'Tema 2', null, 'Tema 3', null]);

    await tapKey(tester, 'gn-panel-select');
    await tapKey(tester, 'gn-thumb-0');
    await tapKey(tester, 'gn-thumb-2');
    await tapKey(tester, 'gn-panel-delete');
    expect(titles(state), [null, null, 'Tema 3', null]);
  });

  testGoldens('a thumbnail dragged onto another moves the page', (
    tester,
  ) async {
    final state = await openPages(tester);
    name(state);
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(key('gn-thumb-0')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(tester.getCenter(key('gn-thumb-2')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(titles(state), ['Tema 2', 'Tema 3', 'Tema 1', null]);
    expect(state.coreInfo.pages[2].strokes.single.pageIndex, 2);
    expect(state.history.isCurrentStateSaved, isFalse);
  });

  testGoldens('undoing a copy removes it even after it was moved', (
    tester,
  ) async {
    final state = await openPages(tester);
    name(state);
    await tester.pumpAndSettle();
    await tapKey(tester, 'gn-thumb-menu-0');
    await tapKey(tester, 'gn-page-duplicate');

    final gesture = await tester.startGesture(
      tester.getCenter(key('gn-thumb-1')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(tester.getCenter(key('gn-thumb-3')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(titles(state), ['Tema 1', 'Tema 2', 'Tema 3', null, null]);

    state.undo();
    await tester.pumpAndSettle();

    expect(titles(state), ['Tema 1', 'Tema 2', 'Tema 3', null]);
  });

  testGoldens('a page with typed text can be shown small', (tester) async {
    final state = await openEditor(
      tester,
      device: GoldenScreenshotDevices.androidTablet.device,
    );
    state.coreInfo.pages[0].quill.controller.document.insert(0, 'Hola');
    addStroke(state);
    await tester.pumpAndSettle();

    await tapKey(tester, 'gn-pages');
    await tapKey(tester, 'gn-pages');
    await tapKey(tester, 'gn-pages');

    expect(tester.takeException(), isNull);
    expect(key('gn-thumb-0'), findsOneWidget);
  });
}
