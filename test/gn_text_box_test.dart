import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/gn_editor.dart';

/// A new note with the text tool in hand.
Future<EditorState> openText(WidgetTester tester) async {
  final state = await openEditor(
    tester,
    device: GoldenScreenshotDevices.androidTablet.device,
  );
  await tapKey(tester, 'gn-tool-text');
  return state;
}

Offset onScreen(EditorState state, Offset point) =>
    state.coreInfo.pages.first.renderBox!.localToGlobal(point);

List<TextBoxImage> boxes(EditorState state) =>
    state.coreInfo.pages.first.images.whereType<TextBoxImage>().toList();

/// Puts a box at [at] and writes [text] in it.
Future<TextBoxImage> writeAt(
  WidgetTester tester,
  EditorState state,
  Offset at,
  String text,
) async {
  await tester.tapAt(onScreen(state, at));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('gn-text-field')), text);
  await tester.pumpAndSettle();
  await tapKey(tester, 'gn-text-done');
  return boxes(state).last;
}

void main() {
  // unloading a picture doesn't leave a timer behind
  setUpAll(() => EditorImage.shouldLoadOutImmediately = true);

  testGoldens('a box goes where the page is tapped', (tester) async {
    final state = await openText(tester);

    final box = await writeAt(
      tester,
      state,
      const Offset(300, 400),
      'Ley de Ohm',
    );

    expect(box.text, 'Ley de Ohm');
    expect(box.dstRect.contains(const Offset(300, 400)), isTrue);
    expect(find.byKey(const Key('gn-text-field')), findsNothing);
    expect(find.text('Ley de Ohm'), findsOneWidget);
    expect(state.history.isCurrentStateSaved, isFalse);
  });

  testGoldens('a box left empty is forgotten', (tester) async {
    final state = await openText(tester);

    await tester.tapAt(onScreen(state, const Offset(300, 400)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gn-text-field')), findsOneWidget);
    // tapping elsewhere finishes, without starting another box
    await tester.tapAt(onScreen(state, const Offset(700, 600)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('gn-text-field')), findsNothing);
    expect(boxes(state), isEmpty);
    expect(state.history.canUndo, isFalse);
  });

  testGoldens('undo takes a box away and redo brings it back', (tester) async {
    final state = await openText(tester);
    final box = await writeAt(tester, state, const Offset(300, 400), 'Hola');

    state.undo();
    await tester.pumpAndSettle();
    expect(boxes(state), isEmpty);

    state.redo();
    await tester.pumpAndSettle();
    expect(boxes(state), [box]);
    expect(box.text, 'Hola');
  });

  testGoldens('tapping a box edits it, and undo goes back', (tester) async {
    final state = await openText(tester);
    final box = await writeAt(tester, state, const Offset(300, 400), 'Hola');

    await tester.tapAt(onScreen(state, box.dstRect.center));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('gn-text-field')), 'Adiós');
    await tapKey(tester, 'gn-text-done');
    expect(box.text, 'Adiós');
    expect(boxes(state), hasLength(1));

    state.undo();
    await tester.pumpAndSettle();
    expect(box.text, 'Hola');
  });

  testGoldens('a box can be dragged elsewhere and made narrower', (
    tester,
  ) async {
    final state = await openText(tester);
    final box = await writeAt(
      tester,
      state,
      const Offset(200, 150),
      'La resistencia es la tensión entre la intensidad',
    );
    final before = box.dstRect;

    await tester.dragFrom(
      onScreen(state, before.center),
      onScreen(state, before.center + const Offset(100, 200)) -
          onScreen(state, before.center),
    );
    await tester.pumpAndSettle();
    expect(box.dstRect.left, greaterThan(before.left + 50));
    expect(box.dstRect.top, greaterThan(before.top + 150));

    await tester.tapAt(onScreen(state, box.dstRect.center));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('gn-text-width')),
      const Offset(-80, 0),
    );
    await tester.pumpAndSettle();
    expect(box.dstRect.width, lessThan(before.width));
    // the words take more lines
    expect(box.dstRect.height, greaterThan(before.height));
  });

  testGoldens('a box is deleted with its button', (tester) async {
    final state = await openText(tester);
    final box = await writeAt(tester, state, const Offset(300, 400), 'Hola');

    await tester.tapAt(onScreen(state, box.dstRect.center));
    await tester.pumpAndSettle();
    await tapKey(tester, 'gn-text-delete');
    expect(boxes(state), isEmpty);

    state.undo();
    await tester.pumpAndSettle();
    expect(boxes(state), [box]);
  });

  testGoldens('the size and color are picked in the strip', (tester) async {
    addTearDown(() {
      stows.gnTextSize.value = 1;
      stows.gnTextColor.value = 0xFF000000;
    });
    final state = await openText(tester);

    await tapKey(tester, 'gn-text-size-2');
    await tapKey(tester, 'gn-text-color-1');
    final box = await writeAt(tester, state, const Offset(300, 400), 'Hola');

    expect(box.fontSize, greaterThan(32));
    expect(box.color, isNot(Colors.black));
  });

  testGoldens('typing on the lines of the whole page is still there', (
    tester,
  ) async {
    addTearDown(() => stows.gnTextLines.value = false);
    final state = await openText(tester);

    await tapKey(tester, 'gn-text-lines');
    await tester.tapAt(onScreen(state, const Offset(300, 400)));
    await tester.pumpAndSettle();

    expect(boxes(state), isEmpty);
    expect(find.byKey(const Key('gn-text-field')), findsNothing);
  });

  testGoldens('the lasso picks up a box, unless text is left out', (
    tester,
  ) async {
    addTearDown(() => stows.gnLassoText.value = true);
    final state = await openText(tester);
    final box = await writeAt(tester, state, const Offset(300, 400), 'Hola');
    final around = box.dstRect.inflate(20);

    List<EditorImage> lasso() {
      final select = Select.currentSelect
        ..onDragStart(around.topLeft, 0)
        ..onDragUpdate(around.topRight)
        ..onDragUpdate(around.bottomRight)
        ..onDragUpdate(around.bottomLeft)
        ..onDragEnd([], state.coreInfo.pages.first.images);
      final picked = [...select.selectResult.images];
      select.unselect();
      return picked;
    }

    expect(lasso(), [box]);
    stows.gnLassoText.value = false;
    expect(lasso(), isEmpty);
  });

  testGoldens('a lassoed box grows with the selection, and undo shrinks it', (
    tester,
  ) async {
    final state = await openText(tester);
    final box = await writeAt(tester, state, const Offset(200, 150), 'Hola');
    final before = box.dstRect;
    state.currentTool = Select.currentSelect;
    redraw(state);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      onScreen(state, before.topLeft - const Offset(30, 30)),
    );
    for (final corner in [
      before.topRight + const Offset(30, -30),
      before.bottomRight + const Offset(30, 30),
      before.bottomLeft + const Offset(-30, 30),
    ]) {
      await gesture.moveTo(onScreen(state, corner));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('gn-select-resize')),
      const Offset(60, 30),
    );
    await tester.pumpAndSettle();
    expect(box.fontSize, greaterThan(32));
    expect(box.dstRect.width, greaterThan(before.width));

    state.undo();
    await tester.pumpAndSettle();
    expect(box.fontSize, 32);
    expect(box.dstRect, before);
  });

  test('a box is saved and loaded as it was', () {
    final box = TextBoxImage(
      id: 3,
      assetCache: AssetCache(),
      pageIndex: 0,
      pageSize: const Size(1000, 1400),
      onMoveImage: null,
      onDeleteImage: null,
      onMiscChange: null,
      position: const Offset(10, 20),
      width: 300,
      text: 'U = I · R',
      fontSize: 48,
      color: Colors.red,
    );

    final loaded = EditorImage.fromJson(
      box.toJson(OrderedAssetCache()),
      inlineAssets: null,
      sbnPath: '',
      assetCache: AssetCache(),
    ) as TextBoxImage;

    expect(loaded.text, 'U = I · R');
    expect(loaded.fontSize, 48);
    expect(loaded.color.toARGB32(), Colors.red.toARGB32());
    expect(loaded.dstRect, box.dstRect);
  });
}
