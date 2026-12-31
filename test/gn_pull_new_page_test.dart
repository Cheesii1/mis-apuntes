import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_gesture_detector.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/extensions/matrix4_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/gn_editor.dart';

const _hint = Key('gn-pull-new-page');

/// A note with a written page and the blank one that follows it.
Future<EditorState> _twoPages(
  WidgetTester tester, {
  bool fingerDraws = false,
}) async {
  final state = await openEditor(tester);
  stows.editorFingerDrawing.value = fingerDraws;
  addStroke(state);
  await tester.pumpAndSettle();
  expect(state.coreInfo.pages, hasLength(2));
  // the view of the test before is remembered
  _view(tester).value = Matrix4.identity();
  await tester.pump();
  return state;
}

TransformationController _view(WidgetTester tester) => tester
    .widget<InteractiveCanvasViewer>(find.byType(InteractiveCanvasViewer))
    .transformationController!;

/// Scrolls to where the last page ends.
Future<void> _goToEnd(WidgetTester tester, EditorState state) async {
  final length = CanvasGestureDetector.getTopOfPage(
    pageIndex: state.coreInfo.pages.length,
    pages: state.coreInfo.pages,
    screenWidth: tester.getSize(find.byType(InteractiveCanvasViewer)).width,
  );
  _view(tester).value = Matrix4.translationValues(
    0,
    tester.getSize(find.byType(InteractiveCanvasViewer)).height -
        length -
        Editor.gapBetweenPages * 3,
    0,
  );
  await tester.pump();
}

Offset _middle(WidgetTester tester) =>
    tester.getCenter(find.byType(InteractiveCanvasViewer));

Future<void> _move(
  WidgetTester tester,
  List<TestGesture> fingers,
  double dy, {
  int times = 1,
}) async {
  for (var i = 0; i < times; i++) {
    for (final finger in fingers) {
      await finger.moveBy(Offset(0, dy));
    }
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Drags up, far enough to reach the end and keep pulling, and stays there.
Future<TestGesture> _pullPastEnd(WidgetTester tester) async {
  final finger = await tester.startGesture(_middle(tester));
  await _move(tester, [finger], -100, times: 16);
  return finger;
}

Future<void> _finish(WidgetTester tester, EditorState state) async {
  state.cancelAutosaveAndMarkSaved();
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

/// The part of the note on screen, from [top] to [bottom], in note pixels.
({double top, double bottom}) _onScreen(WidgetTester tester) {
  final matrix = _view(tester).value;
  final scale = matrix.approxScale;
  final top = -matrix.getTranslation().y / scale;
  final height = tester.getSize(find.byType(InteractiveCanvasViewer)).height;
  return (top: top, bottom: top + height / scale);
}

void main() {
  testWidgets('holding past the end adds a page like the one before', (
    tester,
  ) async {
    final state = await _twoPages(tester);
    final finger = await _pullPastEnd(tester);
    final endBefore = _onScreen(tester).bottom;

    await tester.pump(const Duration(milliseconds: 300));
    expect(state.coreInfo.pages, hasLength(2), reason: 'not held long enough');
    expect(find.byKey(_hint), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    expect(state.coreInfo.pages, hasLength(3));
    expect(state.coreInfo.pages[2].size, state.coreInfo.pages[1].size);
    expect(state.coreInfo.pages[2].isEmpty, true);

    // one page each time, however long the finger stays
    await _move(tester, [finger], -100, times: 8);
    await tester.pump(const Duration(seconds: 2));
    expect(state.coreInfo.pages, hasLength(3));

    await finger.up();
    await tester.pumpAndSettle();
    expect(find.byKey(_hint), findsNothing);
    expect(
      _onScreen(tester).bottom,
      greaterThan(endBefore + 200),
      reason: 'the new page is shown',
    );

    state.undo();
    await tester.pump();
    expect(state.coreInfo.pages, hasLength(2));

    await _finish(tester, state);
  });

  testWidgets('letting go before the hold adds nothing', (tester) async {
    final state = await _twoPages(tester);
    final finger = await _pullPastEnd(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));

    expect(state.coreInfo.pages, hasLength(2));
    expect(find.byKey(_hint), findsNothing);
    await _finish(tester, state);
  });

  testWidgets('going back up calls it off', (tester) async {
    final state = await _twoPages(tester);
    final finger = await _pullPastEnd(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await _move(tester, [finger], 20, times: 6);
    await tester.pump(const Duration(seconds: 2));

    expect(state.coreInfo.pages, hasLength(2));
    expect(find.byKey(_hint), findsNothing);
    await finger.up();
    await tester.pumpAndSettle();
    await _finish(tester, state);
  });

  testWidgets('a trembling finger keeps holding', (tester) async {
    final state = await _twoPages(tester);
    final finger = await _pullPastEnd(tester);
    for (var i = 0; i < 20; i++) {
      await _move(tester, [finger], i.isEven ? 2 : -2);
      await tester.pump(const Duration(milliseconds: 30));
    }

    expect(state.coreInfo.pages, hasLength(3));
    await finger.up();
    await tester.pumpAndSettle();
    await _finish(tester, state);
  });

  testWidgets('two fingers pull too, while one of them draws', (tester) async {
    final state = await _twoPages(tester, fingerDraws: true);
    final middle = _middle(tester);
    final fingers = [
      await tester.startGesture(middle - const Offset(40, 0), pointer: 1),
      await tester.startGesture(middle + const Offset(40, 0), pointer: 2),
    ];
    await _move(tester, fingers, -100, times: 16);
    await tester.pump(const Duration(milliseconds: 800));

    expect(state.coreInfo.pages, hasLength(3));
    for (final finger in fingers) {
      await finger.up();
    }
    await tester.pumpAndSettle();
    await _finish(tester, state);
  });

  testWidgets('drawing at the end of the last page is not pulling', (
    tester,
  ) async {
    final state = await _twoPages(tester, fingerDraws: true);
    await _goToEnd(tester, state);
    final top = _onScreen(tester).top;
    final finger = await tester.startGesture(_middle(tester));
    await _move(tester, [finger], -20, times: 8);
    expect(find.byKey(_hint), findsNothing);
    await tester.pump(const Duration(seconds: 2));

    expect(_onScreen(tester).top, top);
    await finger.up();
    await tester.pumpAndSettle();
    // writing on the last page adds the usual blank one, and no other
    expect(state.coreInfo.pages, hasLength(3));
    await _finish(tester, state);
  });

  testWidgets('a mouse wheel has to keep turning at the end', (tester) async {
    final state = await _twoPages(tester);
    final mouse = TestPointer(9, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(_middle(tester)));
    Future<void> turn(double dy) async {
      await tester.sendEventToBinding(mouse.scroll(Offset(0, dy)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    // to the end, and one notch more
    await turn(5000);
    await turn(100);
    await tester.pump(const Duration(seconds: 2));
    expect(state.coreInfo.pages, hasLength(2));

    for (var i = 0; i < 12; i++) {
      await turn(100);
    }
    expect(state.coreInfo.pages, hasLength(3));
    await tester.pump(const Duration(seconds: 2));
    expect(state.coreInfo.pages, hasLength(3));
    await _finish(tester, state);
  });
}
