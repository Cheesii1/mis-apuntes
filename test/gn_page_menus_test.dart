import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_add_page_panel.dart';
import 'package:sbn/canvas_background_pattern.dart';
import 'package:sbn/tool_id.dart';

import 'utils/gn_editor.dart';

Finder key(String key) => find.byKey(Key(key));

Future<void> closeMenu(WidgetTester tester) async {
  Navigator.of(tester.element(key('gn-dropdown'))).pop();
  await tester.pumpAndSettle();
}

void main() {
  testGoldens('each of the three buttons opens a menu of its own', (
    tester,
  ) async {
    await openEditor(tester);

    await tapKey(tester, 'gn-add-page');
    expect(find.text('Añadir página'), findsOneWidget);
    for (final item in ['gn-add-current', 'gn-add-templates', 'gn-add-image']) {
      expect(key(item), findsOneWidget, reason: item);
    }
    expect(key('gn-export-pdf'), findsNothing);
    expect(key('gn-page-duplicate'), findsNothing);
    await closeMenu(tester);

    await tapKey(tester, 'gn-share');
    expect(find.text('Compartir y exportar'), findsOneWidget);
    for (final item in ['gn-share-send', 'gn-export-pdf', 'gn-export-png']) {
      expect(key(item), findsOneWidget, reason: item);
    }
    expect(key('gn-add-current'), findsNothing);
    expect(key('gn-page-duplicate'), findsNothing);
    await closeMenu(tester);

    await tapKey(tester, 'gn-more');
    expect(find.text('Página 1'), findsOneWidget);
    for (final item in [
      'gn-page-bookmark',
      'gn-page-outline',
      'gn-page-duplicate',
      'gn-change-template',
      'gn-page-goto',
      'gn-page-delete-items',
      'gn-page-clear',
      'gn-page-delete',
    ]) {
      expect(key(item), findsOneWidget, reason: item);
    }
    expect(key('gn-add-current'), findsNothing);
    expect(key('gn-export-pdf'), findsNothing);
  });

  testGoldens('the menu hangs below its button', (tester) async {
    await openEditor(
      tester,
      device: GoldenScreenshotDevices.androidTablet.device,
    );
    final button = tester.getRect(key('gn-add-page'));

    await tapKey(tester, 'gn-add-page');

    final menu = tester.getRect(key('gn-dropdown'));
    expect(menu.top - button.bottom, inInclusiveRange(0, 16));
    expect(menu.left, lessThan(button.center.dx));
    expect(menu.right, greaterThan(button.center.dx));
  });

  testGoldens('a new page like the current one takes one tap', (tester) async {
    final state = await openEditor(tester);
    state.coreInfo.pages[0].outlineTitle = 'primera';
    addStroke(state);
    final before = state.coreInfo.pages.length;

    await tapKey(tester, 'gn-add-page');
    await tapKey(tester, 'gn-insert-before');
    await tapKey(tester, 'gn-add-current');

    expect(state.coreInfo.pages.length, before + 1);
    expect(state.coreInfo.pages[0].isEmpty, isTrue);
    expect(state.coreInfo.pages[1].outlineTitle, 'primera');
  });

  testGoldens('more templates keeps where the page was going', (tester) async {
    final state = await openEditor(tester);
    addStroke(state);

    await tapKey(tester, 'gn-add-page');
    await tapKey(tester, 'gn-insert-before');
    await tapKey(tester, 'gn-add-templates');
    expect(find.byType(GnPaperPanel), findsOneWidget);
    await tapKey(tester, 'gn-paper-apply');

    expect(state.coreInfo.pages[0].isEmpty, isTrue);
    expect(state.coreInfo.pages[1].strokes, hasLength(1));
  });

  testGoldens('the template picker sets the line spacing', (tester) async {
    final state = await openEditor(tester);

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-change-template');
    await tapKey(tester, 'gn-template-${CanvasBackgroundPattern.lined.name}');
    tester.widget<Slider>(key('gn-line-height')).onChanged!(60);
    tester.widget<Slider>(key('gn-line-thickness')).onChanged!(5);
    await tester.pump();
    await tapKey(tester, 'gn-paper-apply');

    expect(state.coreInfo.lineHeight, 60);
    expect(state.coreInfo.lineThickness, 5);
  });

  testGoldens('a change of color alone is saved too', (tester) async {
    final state = await openEditor(tester);
    expect(state.history.isCurrentStateSaved, isTrue);

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-change-template');
    await tapKey(tester, 'gn-paper-yellow');
    await tapKey(tester, 'gn-paper-apply');

    expect(state.history.isCurrentStateSaved, isFalse);
  });

  testGoldens('a page is put in the outline, renamed and taken out', (
    tester,
  ) async {
    final state = await openEditor(tester);
    addStroke(state);

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-outline');
    await tester.enterText(key('gn-outline-name'), '  Tema 1  ');
    await tapKey(tester, 'gn-outline-save');
    expect(state.coreInfo.pages[0].outlineTitle, 'Tema 1');

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-outline');
    expect(find.text('Tema 1'), findsOneWidget);
    await tester.enterText(key('gn-outline-name'), 'Tema 2');
    await tapKey(tester, 'gn-outline-save');
    expect(state.coreInfo.pages[0].outlineTitle, 'Tema 2');

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-outline');
    await tapKey(tester, 'gn-outline-remove');
    expect(state.coreInfo.pages[0].outlineTitle, isNull);
  });

  testGoldens('a page is bookmarked and unbookmarked', (tester) async {
    final state = await openEditor(tester);
    addStroke(state);

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-bookmark');
    expect(state.coreInfo.pages[0].bookmarked, isTrue);
    expect(state.history.isCurrentStateSaved, isFalse);

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-bookmark');
    expect(state.coreInfo.pages[0].bookmarked, isFalse);
  });

  testGoldens('the current page is duplicated, cleared and deleted', (
    tester,
  ) async {
    final state = await openEditor(tester);
    addStroke(state);
    final before = state.coreInfo.pages.length;

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-duplicate');
    expect(state.coreInfo.pages.length, before + 1);
    expect(state.coreInfo.pages[1].strokes, hasLength(1));

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-delete');
    expect(state.coreInfo.pages.length, before);

    // the blank page after it is on screen now
    state.scrollToPage(0);
    await tester.pumpAndSettle();
    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-clear');
    expect(state.coreInfo.pages[0].strokes, isEmpty);
    state.undo();
    await tester.pumpAndSettle();
    expect(state.coreInfo.pages[0].strokes, hasLength(1));
  });

  testGoldens('only the chosen kind of thing is deleted from the page', (
    tester,
  ) async {
    final state = await openEditor(tester);
    final ink = addStroke(state);
    addStroke(state, tool: ToolId.highlighter);

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-delete-items');
    await tapKey(tester, 'gn-delete-highlighter');
    await tapKey(tester, 'gn-delete-apply');

    expect(state.coreInfo.pages[0].strokes, [ink]);
    state.undo();
    await tester.pumpAndSettle();
    expect(state.coreInfo.pages[0].strokes, hasLength(2));
  });

  testGoldens('go to page scrolls there', (tester) async {
    final state = await openEditor(tester);
    for (var i = 0; i < 3; i++) {
      addStroke(state, pageIndex: i);
    }
    await tester.pumpAndSettle();

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-page-goto');
    await tester.enterText(key('gn-goto-number'), '3');
    await tapKey(tester, 'gn-goto-ok');

    expect(state.currentPageIndex, 2);
  });

  testGoldens('a read-only note only offers what does not change it', (
    tester,
  ) async {
    final state = await openEditor(tester);
    state.coreInfo.readOnlyReason = .watchingServer;
    redraw(state);
    await tester.pumpAndSettle();

    await tapKey(tester, 'gn-more');

    expect(key('gn-page-goto'), findsOneWidget);
    for (final item in [
      'gn-page-bookmark',
      'gn-page-outline',
      'gn-page-duplicate',
      'gn-change-template',
      'gn-page-delete',
    ]) {
      expect(key(item), findsNothing, reason: item);
    }
  });
}
