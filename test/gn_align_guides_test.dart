import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/goodnotes/align_guides.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/gn_editor.dart';

const page = Size(1000, 1400);

/// Picks up [stroke] with the lasso and drags it by [by].
Future<void> drag(WidgetTester tester, EditorState state, Offset by) async {
  final box = state.coreInfo.pages.first.renderBox!;
  final from = Select.currentSelect.selectResult.path.getBounds().center;
  final gesture = await tester.startGesture(box.localToGlobal(from));
  for (var step = 1; step <= 10; step++) {
    await gesture.moveTo(box.localToGlobal(from + by * (step / 10)));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

/// A note with one stroke, picked up.
Future<EditorState> openWithSelection(WidgetTester tester) async {
  final state = await openEditor(tester);
  final stroke = addStroke(state); // from (100,100) to (200,200)
  final select = Select.currentSelect;
  select.selectResult = SelectResult(
    pageIndex: 0,
    pageIndexStart: 0,
    strokes: [stroke],
    images: [],
    path: Path()..addRect(stroke.inkBounds.inflate(20)),
  );
  select.doneSelecting = true;
  state.currentTool = select;
  redraw(state);
  await tester.pumpAndSettle();
  addTearDown(select.unselect);
  return state;
}

void main() {
  group('lining up', () {
    test('with the middle of the page', () {
      final found = gnAlign(
        const Rect.fromLTWH(455, 320, 100, 60),
        const [],
        page,
      );
      expect(found.nudge, const Offset(-5, 0));
      expect(found.vertical, [500]);
      expect(found.horizontal, isEmpty);
    });

    test('with the edge of another thing', () {
      final found = gnAlign(const Rect.fromLTWH(96, 304, 50, 50), const [
        Rect.fromLTWH(100, 100, 80, 200),
      ], page);
      expect(found.nudge, const Offset(4, -4));
      expect(found.vertical, [100]);
      expect(found.horizontal, [300]);
    });

    test('not from far away', () {
      final found = gnAlign(
        const Rect.fromLTWH(300, 300, 50, 50),
        const [],
        page,
      );
      expect(found.nudge, Offset.zero);
      expect(found.vertical, isEmpty);
    });
  });

  testGoldens('what is moved settles on the middle of the page', (
    tester,
  ) async {
    final state = await openWithSelection(tester);
    final note = state.coreInfo.pages.first;
    final stroke = note.strokes.single;
    final before = stroke.inkBounds;
    final middle = note.size.width / 2;

    // a little short of the middle
    await drag(tester, state, Offset(middle - before.center.dx - 6, 300));

    expect(stroke.inkBounds.center.dx, closeTo(middle, 0.5));
    expect(note.alignGuides, isNull, reason: 'gone with the pen');

    state.undo();
    await tester.pumpAndSettle();
    expect(stroke.inkBounds.center.dx, closeTo(before.center.dx, 0.5));
    expect(stroke.inkBounds.center.dy, closeTo(before.center.dy, 0.5));
  });

  testGoldens('without the guides it stays where it is left', (tester) async {
    addTearDown(() => stows.gnAlignGuides.value = true);
    final state = await openWithSelection(tester);
    stows.gnAlignGuides.value = false;
    final note = state.coreInfo.pages.first;
    final stroke = note.strokes.single;
    final middle = note.size.width / 2;

    await drag(
      tester,
      state,
      Offset(middle - stroke.inkBounds.center.dx - 6, 300),
    );

    expect(stroke.inkBounds.center.dx, closeTo(middle - 6, 1));
  });
}
