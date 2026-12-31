import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/gn_editor.dart';

/// An editor where a drag leaves just its ink: nothing tidies it up.
Future<EditorState> openPlain(WidgetTester tester) async {
  final state = await openEditor(tester);
  stows.autoStraightenLines.value = false;
  stows.gnScribbleErase.value = false;
  stows.gnDrawAndHold.value = false;
  addTearDown(() {
    stows.autoStraightenLines.value = true;
    stows.gnScribbleErase.value = true;
    stows.gnDrawAndHold.value = true;
  });
  return state;
}

/// Drags the pen through [points], given on the first page.
Future<TestGesture> dragOnPage(
  WidgetTester tester,
  EditorState state,
  List<Offset> points, {
  bool lift = true,
}) async {
  final box = state.coreInfo.pages.first.renderBox!;
  final gesture = await tester.startGesture(box.localToGlobal(points.first));
  for (var i = 1; i < points.length; i++) {
    // in small steps, as a pen moves
    for (var step = 1; step <= 8; step++) {
      await gesture.moveTo(
        box.localToGlobal(Offset.lerp(points[i - 1], points[i], step / 8)!),
      );
      await tester.pump(const Duration(milliseconds: 8));
    }
  }
  if (lift) {
    await gesture.up();
    await tester.pumpAndSettle();
  }
  return gesture;
}

void main() {
  testGoldens('nothing is drawn off the page, and drawing goes on back on it', (
    tester,
  ) async {
    final state = await openPlain(tester);
    final page = state.coreInfo.pages.first;

    await dragOnPage(tester, state, const [
      Offset(300, 300),
      Offset(-150, 300),
      Offset(-150, 500),
      Offset(300, 500),
    ]);

    expect(page.strokes, hasLength(2));
    for (final stroke in page.strokes) {
      for (final point in stroke.centerLine) {
        expect(point.dx, greaterThanOrEqualTo(-0.01));
      }
    }
    // cut at the edge, not short of it
    expect(page.strokes.first.centerLine.last.dx, closeTo(0, 1));
    expect(page.strokes.last.centerLine.first.dx, closeTo(0, 1));

    // it was one drag, so one undo takes it all
    state.undo();
    await tester.pumpAndSettle();
    expect(page.strokes, isEmpty);
  });

  testGoldens('lifting the pen off the page keeps only what was on it', (
    tester,
  ) async {
    final state = await openPlain(tester);
    final page = state.coreInfo.pages.first;

    await dragOnPage(tester, state, const [
      Offset(300, 300),
      Offset(-150, 300),
    ]);

    expect(page.strokes, hasLength(1));
    expect(page.strokes.single.centerLine.last.dx, closeTo(0, 1));
  });

  testGoldens('the eraser shows where it is rubbing', (tester) async {
    final state = await openPlain(tester);
    final page = state.coreInfo.pages.first;
    state.currentTool = Eraser(size: 20);
    expect(page.eraserCursor, isNull);

    final gesture = await dragOnPage(tester, state, const [
      Offset(300, 300),
      Offset(400, 350),
    ], lift: false);
    expect(page.eraserCursor?.radius, 20);
    expect(page.eraserCursor?.at.dx, closeTo(400, 1));
    expect(page.eraserCursor?.at.dy, closeTo(350, 1));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(page.eraserCursor, isNull);
    state.currentTool = Pen.fountainPen();
  });
}
