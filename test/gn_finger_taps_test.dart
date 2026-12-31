import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/goodnotes/finger_taps.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/gn_editor.dart';

PointerDownEvent down(int pointer, {Offset at = Offset.zero, int ms = 0}) =>
    PointerDownEvent(
      pointer: pointer,
      position: at,
      timeStamp: Duration(milliseconds: ms),
    );
PointerUpEvent up(int pointer, {Offset at = Offset.zero, int ms = 0}) =>
    PointerUpEvent(
      pointer: pointer,
      position: at,
      timeStamp: Duration(milliseconds: ms),
    );

/// Taps the screen with [fingers] fingers at once, around [center].
Future<void> fingerTap(WidgetTester tester, Offset center, int fingers) async {
  final gestures = [
    for (var i = 0; i < fingers; i++)
      await tester.startGesture(
        center + Offset(50.0 * i - 25, 0),
        pointer: 20 + i,
      ),
  ];
  for (final gesture in gestures) {
    await gesture.up();
  }
  await tester.pumpAndSettle();
}

/// The middle of the first page, on the screen.
Offset onPage(EditorState state, [Offset at = const Offset(500, 500)]) =>
    state.coreInfo.pages.first.renderBox!.localToGlobal(at);

Future<void> drawLine(WidgetTester tester, EditorState state) async {
  // so that the line is one change
  stows.autoStraightenLines.value = false;
  addTearDown(() => stows.autoStraightenLines.value = true);
  final gesture = await tester.startGesture(onPage(state));
  for (var step = 1; step <= 6; step++) {
    await gesture.moveTo(onPage(state, Offset(500.0 + step * 40, 500)));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  group('a tap of the fingers', () {
    test('counts how many touched at once', () {
      final taps = GnFingerTaps();
      taps.down(down(1));
      taps.down(down(2, ms: 40));
      expect(taps.up(up(1, ms: 90)), isNull, reason: 'one is still down');
      expect(taps.up(up(2, ms: 120)), 2);

      for (var i = 1; i <= 3; i++) {
        taps.down(down(i, ms: 1000));
      }
      taps.up(up(1, ms: 1100));
      taps.up(up(2, ms: 1100));
      expect(taps.up(up(3, ms: 1100)), 3);
    });

    test('is not a drag, a press or a resting palm', () {
      final taps = GnFingerTaps();
      taps.down(down(1));
      taps.move(const PointerMoveEvent(pointer: 1, position: Offset(60, 0)));
      expect(taps.up(up(1, at: const Offset(60, 0), ms: 90)), isNull);

      taps.down(down(1, ms: 1000));
      expect(taps.up(up(1, ms: 1800)), isNull);

      // the pen is writing: what else touches is the hand
      taps.down(
        const PointerDownEvent(
          pointer: 9,
          kind: .stylus,
          timeStamp: Duration(milliseconds: 3000),
        ),
      );
      taps.down(down(1, ms: 3010));
      taps.down(down(2, ms: 3010));
      taps.up(up(1, ms: 3050));
      expect(taps.up(up(2, ms: 3050)), isNull);
    });
  });

  testGoldens('two fingers undo and three redo', (tester) async {
    final state = await openEditor(tester);
    final page = state.coreInfo.pages.first;
    await drawLine(tester, state);
    expect(page.strokes, hasLength(1));

    await fingerTap(tester, onPage(state, const Offset(300, 300)), 2);
    expect(page.strokes, isEmpty);
    await fingerTap(tester, onPage(state, const Offset(300, 300)), 3);
    expect(page.strokes, hasLength(1));
  });

  testGoldens('finger taps can be turned off', (tester) async {
    addTearDown(() => stows.gnFingerUndo.value = true);
    final state = await openEditor(tester);
    stows.gnFingerUndo.value = false;
    await drawLine(tester, state);

    await fingerTap(tester, onPage(state, const Offset(300, 300)), 2);
    expect(state.coreInfo.pages.first.strokes, hasLength(1));
  });

  testGoldens('the zoom is shown with its lock', (tester) async {
    addTearDown(() {
      stows.gnZoomControl.value = true;
      stows.lastZoomLock.value = false;
    });
    final state = await openEditor(tester);

    expect(find.text('100%'), findsOne);
    await tapKey(tester, 'gn-zoom-lock');
    expect(stows.lastZoomLock.value, isTrue);

    stows.gnZoomControl.value = false;
    redraw(state);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gn-zoom-lock')), findsNothing);
  });

  testGoldens('with the pencil only, a finger tap types there', (tester) async {
    addTearDown(() => stows.gnTapToType.value = false);
    final state = await openEditor(tester);
    final page = state.coreInfo.pages.first;
    stows.editorFingerDrawing.value = false;
    stows.gnTapToType.value = true;
    stows.gnTextLines.value = false;

    await fingerTap(tester, onPage(state, const Offset(200, 300)), 1);
    expect(state.currentTool, Tool.textEditing);
    expect(page.images.whereType<TextBoxImage>(), hasLength(1));

    // tapping elsewhere finishes it, and the pen is back in hand
    await tester.tapAt(onPage(state, const Offset(600, 900)));
    await tester.pumpAndSettle();
    expect(state.currentTool, isA<Pen>());
    expect(page.images, isEmpty, reason: 'nothing was typed');
  });

  testGoldens('without the switch a finger tap types nothing', (tester) async {
    final state = await openEditor(tester);
    stows.editorFingerDrawing.value = false;

    await fingerTap(tester, onPage(state, const Offset(200, 300)), 1);

    expect(state.currentTool, isA<Pen>());
    expect(state.coreInfo.pages.first.images, isEmpty);
  });
}
