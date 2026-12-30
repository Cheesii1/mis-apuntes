import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/goodnotes/scribble.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/gn_editor.dart';

/// A line through [corners], with the many points a pen leaves.
List<Offset> along(List<Offset> corners) => [
  for (var i = 1; i < corners.length; i++)
    for (var step = 0; step < 10; step++)
      Offset.lerp(corners[i - 1], corners[i], step / 10)!,
  corners.last,
];

/// Up and down over (80..220, 80..220), moving to the right.
final zigzag = [
  for (var i = 0; i <= 7; i++) Offset(80 + i * 20, i.isEven ? 80 : 220),
];

/// Round and round the same word.
final circles = [
  for (var i = 0; i <= 150; i++)
    const Offset(150, 150) +
        Offset(cos(i / 50 * 2 * pi) * 110, sin(i / 50 * 2 * pi) * 80),
];

/// Left and right over the same line.
const backAndForth = [
  Offset(80, 150),
  Offset(220, 152),
  Offset(85, 148),
  Offset(225, 150),
  Offset(80, 152),
  Offset(220, 149),
];

void main() {
  group('a scribble', () {
    test('is going back and forth several times', () {
      expect(GnScribble.isScribble(along(zigzag)), isTrue);
      expect(GnScribble.isScribble(along(backAndForth)), isTrue);
    });

    test('is not a circle drawn over and over', () {
      expect(GnScribble.isScribble(circles), isFalse);
    });

    test('is not a letter or a crossing stroke', () {
      expect(
        GnScribble.isScribble(along(const [Offset(80, 80), Offset(220, 220)])),
        isFalse,
      );
      // an N
      expect(
        GnScribble.isScribble(
          along(const [
            Offset(80, 220),
            Offset(80, 80),
            Offset(160, 220),
            Offset(160, 80),
          ]),
        ),
        isFalse,
      );
    });
  });

  /// Takes the pen along [corners] on the first page.
  Future<void> write(
    WidgetTester tester,
    EditorState state,
    List<Offset> corners,
  ) async {
    Offset onScreen(Offset point) =>
        state.coreInfo.pages.first.renderBox!.localToGlobal(point);
    final path = along(corners);
    final gesture = await tester.startGesture(onScreen(path.first));
    for (final point in path.skip(1)) {
      await gesture.moveTo(onScreen(point));
      await tester.pump(const Duration(milliseconds: 8));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testGoldens('scratching over writing rubs it out, and undo brings it back', (
    tester,
  ) async {
    final state = await openEditor(tester);
    final word = addStroke(state);
    await tester.pumpAndSettle();

    await write(tester, state, zigzag);

    expect(state.coreInfo.pages.first.strokes, isEmpty);
    state.undo();
    await tester.pumpAndSettle();
    expect(state.coreInfo.pages.first.strokes, [word]);
  });

  testGoldens('scratching over blank paper stays as ink', (tester) async {
    final state = await openEditor(tester);

    await write(tester, state, zigzag);

    expect(state.coreInfo.pages.first.strokes, hasLength(1));
  });

  testGoldens('writing far from the scratching is left alone', (tester) async {
    final state = await openEditor(tester);
    final word = addStroke(state);
    await tester.pumpAndSettle();

    await write(tester, state, [
      for (final point in zigzag) point + const Offset(0, 400),
    ]);

    expect(state.coreInfo.pages.first.strokes, hasLength(2));
    expect(state.coreInfo.pages.first.strokes, contains(word));
  });

  testGoldens('writing that dips into a drawn line rubs nothing out', (
    tester,
  ) async {
    final state = await openEditor(tester);
    // a line ruled by hand, and "mmm" written sitting on it
    await write(tester, state, const [Offset(40, 214), Offset(420, 214)]);

    await write(tester, state, zigzag);

    expect(state.coreInfo.pages.first.strokes, hasLength(2));
  });

  testGoldens('scratching across a long line rubs it out', (tester) async {
    final state = await openEditor(tester);
    await write(tester, state, const [Offset(40, 150), Offset(420, 150)]);

    await write(tester, state, zigzag);

    expect(state.coreInfo.pages.first.strokes, isEmpty);
  });

  testGoldens('it can be turned off beside the pen', (tester) async {
    addTearDown(() => stows.gnScribbleErase.value = true);
    final state = await openEditor(tester);
    final word = addStroke(state);
    await tester.pumpAndSettle();

    // tapping the pen in use opens its options
    await tapKey(tester, 'gn-pen-fountain');
    await tapKey(tester, 'gn-scribble-erase');
    expect(stows.gnScribbleErase.value, isFalse);
    Navigator.of(tester.element(find.byKey(const Key('gn-scribble-erase'))))
        .pop();
    await tester.pumpAndSettle();
    await write(tester, state, zigzag);

    expect(state.coreInfo.pages.first.strokes, hasLength(2));
    expect(state.coreInfo.pages.first.strokes, contains(word));
  });

  testGoldens('the highlighter goes back and forth without rubbing out', (
    tester,
  ) async {
    final state = await openEditor(tester);
    addStroke(state);
    state.currentTool = Highlighter.currentHighlighter;
    redraw(state);
    await tester.pumpAndSettle();

    await write(tester, state, zigzag);

    expect(state.coreInfo.pages.first.strokes, hasLength(2));
  });
}
