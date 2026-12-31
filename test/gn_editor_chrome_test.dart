import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/tools/laser_pointer.dart';
import 'package:saber/components/goodnotes/gn_add_page_panel.dart';
import 'package:saber/components/goodnotes/gn_top_bar.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/paper.dart';
import 'package:saber/data/goodnotes/shape_tool.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  Future<EditorState> openEditor(WidgetTester tester) async {
    setupMockPathProvider();
    setupMockPrinting();
    FlavorConfig.setup();
    await tester.runAsync(FileManager.init);
    stows.editorFingerDrawing.value = true;

    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.androidPhone.device,
          home: Editor(),
        ),
      ),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    state.gnPanels.options = true;
    state.currentTool = Pen.fountainPen();
    (state as dynamic).setState(() {});
    await tester.pump();
    return state;
  }

  testGoldens('the tools are in a bar above the page', (tester) async {
    await openEditor(tester);

    expect(find.byType(GnTopBar), findsOneWidget);
    final bar = tester.getRect(find.byType(GnTopBar));
    for (final tool in ['lasso', 'pen', 'eraser', 'text', 'image', 'shapes']) {
      final button = find.byKey(Key('gn-tool-$tool'), skipOffstage: false);
      expect(button, findsOneWidget, reason: tool);
      expect(tester.getRect(button).bottom, lessThanOrEqualTo(bar.bottom));
    }
  });

  testGoldens('stickers, laser and preferences are under "more"', (
    tester,
  ) async {
    final state = await openEditor(tester);
    final finger = stows.editorFingerDrawing.value;
    addTearDown(() => stows.editorFingerDrawing.value = finger);

    Future<void> tap(String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    expect(find.byKey(const Key('gn-tool-sticker')), findsNothing);
    expect(find.byKey(const Key('gn-tool-laser')), findsNothing);

    await tap('gn-more');
    expect(find.byKey(const Key('gn-tool-sticker')), findsOneWidget);
    await tap('gn-preferences');
    await tap('gn-pref-tab-tools');
    await tap('gn-pref-pencil-only');
    expect(stows.editorFingerDrawing.value, !finger);
    await tap('gn-pref-close');

    await tap('gn-more');
    await tap('gn-tool-laser');
    expect(state.currentTool, isA<LaserPointer>());

    // while in use it is in the bar, and tapping it goes back to writing
    await tap('gn-tool-laser');
    expect(state.currentTool, isA<Pen>());
    expect(find.byKey(const Key('gn-tool-laser')), findsNothing);
  });

  testGoldens('the pen shows thicknesses and colors', (tester) async {
    final state = await openEditor(tester);

    for (var i = 0; i < 3; i++) {
      expect(find.byKey(Key('gn-size-$i')), findsOneWidget);
    }
    for (var i = 0; i < 6; i++) {
      expect(find.byKey(Key('gn-color-$i'), skipOffstage: false), findsOne);
    }

    await tester.tap(find.byKey(const Key('gn-size-2')));
    await tester.pump();
    expect((state.currentTool as Pen).options.size, 10);
  });

  testGoldens('the eraser offers its two modes and three sizes', (
    tester,
  ) async {
    final state = await openEditor(tester);

    await tester.tap(find.byKey(const Key('gn-tool-eraser')));
    await tester.pump();

    expect(state.currentTool, isA<Eraser>());
    expect(find.byKey(const Key('gn-eraser-mode')), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(Key('gn-eraser-size-$i')), findsOneWidget);
    }

    // tapping the selected tool again hides its options
    await tester.tap(find.byKey(const Key('gn-tool-eraser')));
    await tester.pump();
    expect(state.currentTool, isA<Eraser>());
    expect(find.byKey(const Key('gn-eraser-mode')), findsNothing);
  });

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testGoldens('a new page takes the chosen paper, the next one inherits it', (
    tester,
  ) async {
    final state = await openEditor(tester);
    final before = state.coreInfo.pages.length;

    await tapKey(tester, 'gn-add-page');
    await tapKey(tester, 'gn-add-templates');
    await tapKey(tester, 'gn-paper-size-a5');
    await tapKey(tester, 'gn-paper-black');
    await tapKey(tester, 'gn-template-grid');
    await tapKey(tester, 'gn-paper-apply');

    expect(state.coreInfo.pages.length, before + 1);
    expect(state.coreInfo.pages[1].size, PaperSize.a5.portrait);
    expect(state.coreInfo.backgroundColor, PaperColor.black.color);
    expect(state.coreInfo.backgroundPattern.name, 'grid');

    state.createPage(state.coreInfo.pages.length - 1);
    expect(state.coreInfo.pages.last.size, PaperSize.a5.portrait);
  });

  testGoldens('an empty page can be turned to landscape', (tester) async {
    final state = await openEditor(tester);

    await tapKey(tester, 'gn-more');
    await tapKey(tester, 'gn-change-template');
    await tapKey(tester, 'gn-landscape-true');
    await tapKey(tester, 'gn-paper-yellow');
    await tapKey(tester, 'gn-paper-apply');

    expect(state.coreInfo.pages[0].size, PaperSize.a4.portrait.flipped);
    expect(state.coreInfo.backgroundColor, PaperColor.yellow.color);
  });

  testGoldens('a read-only note keeps its paper', (tester) async {
    final state = await openEditor(tester);
    state.coreInfo.readOnlyReason = .watchingServer;
    final before = state.coreInfo.pages.length;

    await tapKey(tester, 'gn-add-page');

    expect(find.byKey(const Key('gn-add-current')), findsNothing);
    expect(find.byType(GnPaperPanel), findsNothing);
    expect(state.coreInfo.pages.length, before);
  });

  testGoldens('the shapes button offers shapes to drag', (tester) async {
    final state = await openEditor(tester);

    await tapKey(tester, 'gn-tool-shapes');
    await tapKey(tester, 'gn-shape-diamond');

    expect(state.currentTool, isA<GnShapeTool>());
    expect(GnShapeTool.shape.name, 'diamond');
    expect(find.byKey(const Key('gn-pen-pencil')), findsNothing);

    // the pen button goes back to writing
    await tapKey(tester, 'gn-tool-pen');
    expect(state.currentTool, isNot(isA<GnShapeTool>()));
    expect(find.byKey(const Key('gn-pen-pencil')), findsOneWidget);
  });
}
