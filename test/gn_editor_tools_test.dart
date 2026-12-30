import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/goodnotes/gn_color_popup.dart';
import 'package:saber/components/goodnotes/gn_pen_popup.dart';
import 'package:saber/components/goodnotes/gn_selection_menu.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/line_style.dart';
import 'package:saber/data/goodnotes/pen_sizes.dart';
import 'package:saber/data/goodnotes/selection_ops.dart';
import 'package:saber/data/goodnotes/sticker_store.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select.dart';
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
    stows.gnInkColors.value = [];
    stows.gnPenSizes.value = [];
    stows.autoStraightenLines.value = true;
    GnClipboard.clear();

    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.androidTablet.device,
          home: Editor(),
        ),
      ),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    state.gnPanels.options = true;
    state.currentTool = Pen.ballpointPen()..color = Colors.black;
    (state as dynamic).setState(() {});
    await tester.pumpAndSettle();
    return state;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  /// Where the point ([x], [y]) of the first page is on screen.
  Offset onScreen(EditorState state, double x, double y) =>
      state.coreInfo.pages.first.renderBox!.localToGlobal(Offset(x, y));

  Future<void> draw(
    WidgetTester tester,
    EditorState state,
    List<Offset> corners, {
    Duration hold = Duration.zero,
    List<Offset> thenTo = const [],
  }) async {
    final path = [
      for (var i = 1; i < corners.length; i++)
        for (var step = 0; step < 10; step++)
          Offset.lerp(corners[i - 1], corners[i], step / 10)!,
      corners.last,
    ];
    final gesture = await tester.startGesture(
      onScreen(state, path.first.dx, path.first.dy),
    );
    for (final point in path.skip(1)) {
      await gesture.moveTo(onScreen(state, point.dx, point.dy));
      await tester.pump(const Duration(milliseconds: 8));
    }
    await tester.pump(hold);
    for (final point in thenTo) {
      await gesture.moveTo(onScreen(state, point.dx, point.dy));
      await tester.pump(const Duration(milliseconds: 8));
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
  }

  EditorPage pageOf(EditorState state) => state.coreInfo.pages.first;

  const rectangle = [
    Offset(200, 200),
    Offset(600, 200),
    Offset(600, 500),
    Offset(200, 500),
    Offset(200, 205),
  ];

  testGoldens('holding still turns the drawing into a shape', (tester) async {
    final state = await openEditor(tester);

    await draw(tester, state, rectangle, hold: const Duration(seconds: 1));

    expect(pageOf(state).strokes.single, isA<RectangleStroke>());
  });

  testGoldens('before lifting the pen the held shape can be resized', (
    tester,
  ) async {
    final state = await openEditor(tester);

    // held near the top left corner, which is then pulled out
    await draw(
      tester,
      state,
      rectangle,
      hold: const Duration(seconds: 1),
      thenTo: const [Offset(150, 155), Offset(100, 105)],
    );

    final rect = (pageOf(state).strokes.single as RectangleStroke).rect;
    expect(rect.left, closeTo(100, 3));
    expect(rect.top, closeTo(100, 3));
    expect(rect.right, closeTo(600, 3));
    expect(rect.bottom, closeTo(500, 3));
  });

  testGoldens('a pen that rests, trembling, still gets its circle', (
    tester,
  ) async {
    final state = await openEditor(tester);
    final circle = [
      for (var i = 0; i <= 40; i++)
        const Offset(400, 400) + Offset.fromDirection(i / 40 * 6.4, 150),
    ];
    await draw(
      tester,
      state,
      circle,
      thenTo: [
        for (var i = 0; i < 150; i++) circle.last + Offset(i % 3 - 1, i % 2),
      ],
    );

    expect(pageOf(state).strokes.single, isA<CircleStroke>());
  });

  testGoldens('a figure is straightened on lifting the pen', (tester) async {
    final state = await openEditor(tester);

    await draw(tester, state, rectangle);
    expect(pageOf(state).strokes.single, isA<RectangleStroke>());

    // undo gives the drawing back, and then takes it away
    state.undo();
    await tester.pumpAndSettle();
    expect(pageOf(state).strokes.single, isNot(isA<RectangleStroke>()));
    state.undo();
    await tester.pumpAndSettle();
    expect(pageOf(state).strokes, isEmpty);
  });

  testGoldens('the message also keeps the drawing as it was', (tester) async {
    final state = await openEditor(tester);
    await draw(tester, state, rectangle);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dejar el mío'));
    await tester.pumpAndSettle();

    expect(pageOf(state).strokes.single, isNot(isA<RectangleStroke>()));
  });

  testGoldens('with the option off it stays as drawn', (tester) async {
    final state = await openEditor(tester);
    stows.autoStraightenLines.value = false;
    addTearDown(() => stows.autoStraightenLines.value = true);

    await draw(tester, state, rectangle);

    expect(pageOf(state).strokes.single, isNot(isA<RectangleStroke>()));
  });

  testGoldens('the chosen kind of line is used for lines and figures', (
    tester,
  ) async {
    final state = await openEditor(tester);

    await tapKey(tester, 'gn-line-style');
    await tapKey(tester, 'gn-line-dashed');
    await draw(tester, state, rectangle);

    final figure = pageOf(state).strokes.single;
    expect(figure, isA<RectangleStroke>());
    expect(figure.lineStyle, GnLineStyle.dashed);
    expect(figure.highQualityPath.computeMetrics().length, greaterThan(10));

    await tapKey(tester, 'gn-line-style');
    await tapKey(tester, 'gn-line-dotted');
    expect(GnPenSizes.lineStyle(state.currentTool as Pen), GnLineStyle.dotted);
    // the other pens keep their own
    expect(GnPenSizes.lineStyle(Pen.fountainPen()), GnLineStyle.solid);
  });

  testGoldens('the arrow of the selected color changes that dot', (
    tester,
  ) async {
    final state = await openEditor(tester);

    await tapKey(tester, 'gn-color-0');
    expect(find.byType(GnColorPopup), findsOneWidget);
    await tapKey(tester, 'gn-preset-9');

    expect(find.byType(GnColorPopup), findsNothing);
    final orange = gnColorPresets[9].toARGB32();
    expect((state.currentTool as Pen).color.toARGB32(), orange);
    expect(stows.gnInkColors.value.first, '$orange');
    expect(stows.lastBallpointPenColor.value, orange);
  });

  testGoldens('each thickness button keeps its own size', (tester) async {
    final state = await openEditor(tester);
    final pen = state.currentTool as Pen;
    await tapKey(tester, 'gn-size-0');
    expect(pen.options.size, 2);

    // tapping it again shows the slider
    await tapKey(tester, 'gn-size-0');
    final slider = find.descendant(
      of: find.byType(SizePicker),
      matching: find.byType(CustomPaint),
    );
    final box = tester.getRect(slider.first);
    await tester.dragFrom(
      box.centerLeft + const Offset(1, 0),
      box.center - box.centerLeft,
    );
    await tester.pumpAndSettle();
    final chosen = pen.options.size;
    expect(chosen, isNot(anyOf(2, 5, 10)));

    await tapKey(tester, 'gn-size-1');
    expect(pen.options.size, 5);
    await tapKey(tester, 'gn-size-0');
    expect(pen.options.size, chosen);

    // and after the app starts again
    expect(GnPenSizes.of(Pen.ballpointPen()).first, chosen);
    // but other pens have their own
    expect(GnPenSizes.of(Pen.fountainPen()).first, 2);
  });

  testGoldens('the selected pen opens its settings', (tester) async {
    await openEditor(tester);

    await tapKey(tester, 'gn-pen-ballpoint');

    expect(find.byType(GnPenPopup), findsOneWidget);
    expect(find.byKey(const Key('gn-stabilization')), findsOneWidget);
    expect(find.byKey(const Key('gn-draw-and-hold')), findsOneWidget);
  });

  testGoldens('the lasso menu copies, deletes and resizes', (tester) async {
    final state = await openEditor(tester);
    await draw(tester, state, const [Offset(200, 200), Offset(400, 300)]);

    state.currentTool = Select.currentSelect;
    stows.gnLassoRect.value = true;
    addTearDown(() => stows.gnLassoRect.value = false);
    (state as dynamic).setState(() {});
    await tester.pumpAndSettle();
    await draw(tester, state, const [Offset(100, 100), Offset(500, 400)]);
    await tester.pumpAndSettle();
    expect(find.byType(GnSelectionOverlay), findsOneWidget);
    expect(find.byKey(const Key('gn-select-cut')), findsOneWidget);

    // pasting is offered beside the lasso's own options, not here too
    await tapKey(tester, 'gn-select-more');
    expect(find.text('Guardar como imagen'), findsOneWidget);
    expect(find.text('Pegar'), findsNothing);
    Navigator.of(tester.element(find.text('Guardar como imagen'))).pop();
    await tester.pumpAndSettle();

    final width = gnContentBounds(pageOf(state).strokes, [])!.width;
    await tester.drag(
      find.byKey(const Key('gn-select-resize')),
      const Offset(100, 50),
    );
    await tester.pumpAndSettle();
    final bigger = gnContentBounds(pageOf(state).strokes, [])!.width;
    expect(bigger, greaterThan(width * 1.2));
    state.undo();
    await tester.pumpAndSettle();
    expect(
      gnContentBounds(pageOf(state).strokes, [])!.width,
      closeTo(width, 1),
    );

    // undo drops the selection: select again and copy, then paste
    await draw(tester, state, const [Offset(100, 100), Offset(500, 400)]);
    await tester.pumpAndSettle();
    state.cut();
    await tester.pumpAndSettle();
    expect(pageOf(state).strokes, isEmpty);
    await tapKey(tester, 'gn-lasso-paste');
    expect(pageOf(state).strokes, hasLength(1));
    expect(find.byKey(const Key('gn-select-delete')), findsOneWidget);
    await tapKey(tester, 'gn-select-delete');
    expect(pageOf(state).strokes, isEmpty);
  });

  testGoldens('a selection does not follow to another document', (
    tester,
  ) async {
    final state = await openEditor(tester);
    await draw(tester, state, const [Offset(200, 200), Offset(400, 300)]);
    state.currentTool = Select.currentSelect;
    stows.gnLassoRect.value = true;
    addTearDown(() => stows.gnLassoRect.value = false);
    (state as dynamic).setState(() {});
    await tester.pumpAndSettle();
    await draw(tester, state, const [Offset(100, 100), Offset(500, 400)]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gn-select-delete')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    final other = await openEditor(tester);
    other.currentTool = Select.currentSelect;
    (other as dynamic).setState(() {});
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('gn-select-delete')), findsNothing);
  });

  testGoldens('a selection can be kept as a sticker', (tester) async {
    final state = await openEditor(tester);
    await tester.runAsync(() async {
      for (final file in await GnStickerStore.list()) {
        await GnStickerStore.remove(file);
      }
    });
    await draw(tester, state, const [Offset(200, 200), Offset(400, 300)]);

    await tester.runAsync(() async {
      final png = await gnRenderSelection(pageOf(state).strokes, []);
      expect(png!.sublist(1, 4), 'PNG'.codeUnits);
      await GnStickerStore.add(png, '.png');
      expect(await GnStickerStore.list(), hasLength(1));
    });
  });
}
