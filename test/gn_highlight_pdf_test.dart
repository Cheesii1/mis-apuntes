import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';
import 'package:saber/data/goodnotes/smart_highlight.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/gn_editor.dart';

/// Lets the PDF engine, which works outside the test's clock, answer.
Future<void> settleEngine(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

/// A note with a PDF page of one line of text first.
Future<(EditorState, List<GnLetter>)> openPdf(WidgetTester tester) async {
  final state = await openEditor(tester);
  late List<GnLetter> letters;
  await tester.runAsync(() async {
    await pdfrxFlutterInitialize();
    final document = pw.Document()
      ..addPage(
        pw.Page(
          build: (_) => pw.Text(
            'resaltar estas palabras del texto',
            style: const pw.TextStyle(fontSize: 24),
          ),
        ),
      );
    final file = File(
      '${Directory.systemTemp.createTempSync('gn-pdf').path}/texto.pdf',
    )..writeAsBytesSync(await document.save());
    await state.importPdfFromFilePath(file.path, at: 0);
    letters = await gnPageLetters(state.coreInfo.pages.first);
  });
  state.currentTool = Highlighter.currentHighlighter;
  redraw(state);
  await settleEngine(tester);
  return (state, letters);
}

/// Takes the editor down and lets what it was holding be let go of.
Future<void> closeEditor(WidgetTester tester, EditorState state) async {
  state.cancelAutosaveAndMarkSaved();
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

/// The box of the [index]th word.
Rect word(List<GnLetter> letters, int index) {
  final words = <Rect>[];
  Rect? current;
  for (final letter in letters) {
    if (letter.char.trim().isEmpty) {
      if (current != null) words.add(current);
      current = null;
    } else {
      current = current?.expandToInclude(letter.rect) ?? letter.rect;
    }
  }
  if (current != null) words.add(current);
  return words[index];
}

Future<void> swipe(
  WidgetTester tester,
  EditorState state,
  Offset from,
  Offset to,
) async {
  final box = state.coreInfo.pages.first.renderBox!;
  final gesture = await tester.startGesture(box.localToGlobal(from));
  for (var step = 1; step <= 8; step++) {
    await gesture.moveTo(box.localToGlobal(Offset.lerp(from, to, step / 8)!));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await settleEngine(tester);
}

void main() {
  testGoldens('the highlighter settles on the words of a PDF', (tester) async {
    final (state, letters) = await openPdf(tester);
    final page = state.coreInfo.pages.first;
    final second = word(letters, 1), third = word(letters, 2);
    expect(second.width, greaterThan(20), reason: 'the PDF has its text');

    // from inside the second word to inside the third, a bit crooked
    await swipe(
      tester,
      state,
      second.centerLeft + const Offset(8, 3),
      third.centerRight - const Offset(8, 2),
    );

    expect(page.strokes, hasLength(1));
    final mark = page.strokes.single.inkBounds;
    expect(mark.left, closeTo(second.left, 1.5));
    expect(mark.right, closeTo(third.right, 1.5));
    expect(mark.center.dy, closeTo(second.center.dy, 1.5));
    expect(mark.height, closeTo(second.height * 1.1, 2));

    // the first undo gives the hand-drawn stroke back, the next removes it
    state.undo();
    await tester.pumpAndSettle();
    expect(page.strokes, hasLength(1));
    expect(
      page.strokes.single.centerLine.first.dx,
      closeTo(second.left + 8, 2),
      reason: 'as it was drawn',
    );
    state.undo();
    await tester.pumpAndSettle();
    expect(page.strokes, isEmpty);
    await closeEditor(tester, state);
  });

  testGoldens('switched off, the stroke stays as drawn', (tester) async {
    final (state, letters) = await openPdf(tester);
    stows.gnSnapHighlighter.value = false;
    stows.autoStraightenLines.value = false;
    addTearDown(() {
      stows.gnSnapHighlighter.value = true;
      stows.autoStraightenLines.value = true;
    });
    final page = state.coreInfo.pages.first;
    final second = word(letters, 1);

    await swipe(
      tester,
      state,
      second.center - const Offset(10, 0),
      second.center + const Offset(10, 0),
    );

    expect(
      page.strokes.single.centerLine.first.dx,
      closeTo(second.center.dx - 10, 2),
      reason: 'as it was drawn',
    );
    state.undo();
    await tester.pumpAndSettle();
    expect(page.strokes, isEmpty, reason: 'a single change');
    await closeEditor(tester, state);
  });
}
