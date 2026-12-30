import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/tool_id.dart';

import 'utils/gn_editor.dart';

/// A note with the lasso in hand.
Future<EditorState> openLasso(WidgetTester tester) async {
  final state = await openEditor(tester);
  state.currentTool = Select.currentSelect;
  redraw(state);
  await tester.pumpAndSettle();
  return state;
}

Offset onScreen(EditorState state, Offset point) =>
    state.coreInfo.pages.first.renderBox!.localToGlobal(point);

/// Takes the pen along [corners], in the coordinates of the first page.
Future<TestGesture> trace(
  WidgetTester tester,
  EditorState state,
  List<Offset> corners,
) async {
  final gesture = await tester.startGesture(onScreen(state, corners.first));
  for (var i = 1; i < corners.length; i++) {
    for (var step = 1; step <= 10; step++) {
      final point = Offset.lerp(corners[i - 1], corners[i], step / 10)!;
      await gesture.moveTo(onScreen(state, point));
      await tester.pump(const Duration(milliseconds: 8));
    }
  }
  return gesture;
}

Future<void> lasso(
  WidgetTester tester,
  EditorState state,
  List<Offset> corners,
) async {
  final gesture = await trace(tester, state, corners);
  await gesture.up();
  await tester.pumpAndSettle();
}

/// A loop left open, around everything near the top left corner.
const openLoop = [
  Offset(40, 40),
  Offset(300, 40),
  Offset(300, 300),
  Offset(40, 300),
];

void main() {
  testGoldens('whatever the loop touches is picked up', (tester) async {
    final state = await openLasso(tester);
    // from (100, 100) to (200, 200)
    final stroke = addStroke(state);
    await tester.pumpAndSettle();

    // only its first third is inside
    await lasso(tester, state, const [
      Offset(50, 50),
      Offset(135, 50),
      Offset(135, 135),
      Offset(50, 135),
    ]);

    expect(Select.currentSelect.selectResult.strokes, [stroke]);
  });

  testGoldens('an open loop is closed and shown when the pen is lifted', (
    tester,
  ) async {
    final state = await openLasso(tester);
    final stroke = addStroke(state);
    await tester.pumpAndSettle();

    final gesture = await trace(tester, state, openLoop);
    var redraws = 0;
    void count() => redraws++;
    state.coreInfo.pages.first.addListener(count);
    addTearDown(() => state.coreInfo.pages.first.removeListener(count));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(redraws, greaterThan(0), reason: 'the closed loop must be drawn');
    expect(Select.currentSelect.doneSelecting, isTrue);
    expect(Select.currentSelect.selectResult.strokes, [stroke]);
  });

  testGoldens('a loop that ends right where it began selects too', (
    tester,
  ) async {
    final state = await openLasso(tester);
    final stroke = addStroke(state);
    await tester.pumpAndSettle();

    // as a mouse easily does
    await lasso(tester, state, [...openLoop, openLoop.first]);

    expect(Select.currentSelect.doneSelecting, isTrue);
    expect(Select.currentSelect.selectResult.strokes, [stroke]);
  });

  testGoldens('what to pick up is chosen in one list', (tester) async {
    addTearDown(() => stows.gnLassoHighlighter.value = true);
    final state = await openLasso(tester);
    final ink = addStroke(state);
    addStroke(state, tool: ToolId.highlighter);
    await tester.pumpAndSettle();

    await tapKey(tester, 'gn-lasso-include');
    for (final kind in ['ink', 'highlighter', 'shapes', 'images']) {
      expect(find.byKey(Key('gn-lasso-kind-$kind')), findsOneWidget);
    }
    await tapKey(tester, 'gn-lasso-kind-highlighter');
    expect(stows.gnLassoHighlighter.value, isFalse);
    // the list stays open for the next choice
    expect(find.byKey(const Key('gn-lasso-kind-ink')), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const Key('gn-dropdown')))).pop();
    await tester.pumpAndSettle();

    await lasso(tester, state, openLoop);

    expect(Select.currentSelect.selectResult.strokes, [ink]);
  });
}
