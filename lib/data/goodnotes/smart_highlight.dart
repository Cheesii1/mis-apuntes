/// The highlighter that settles on the words of a PDF.
///
/// A PDF says where each of its letters is, so nothing has to be recognized.
library;

import 'dart:math';
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/editor/page.dart';

/// A letter and where it is, in page coordinates.
typedef GnLetter = ({String char, Rect rect});

/// A straight piece of highlighter over words of one line.
typedef GnMark = ({double left, double right, double centerY, double height});

typedef _Line = ({Rect bounds, List<Rect> words});

/// The letters of the PDF under [page], placed as they show on it.
Future<List<GnLetter>> gnPageLetters(EditorPage page) async {
  final image = page.backgroundImage;
  if (image is! PdfEditorImage) return const [];
  return image.letters(page.size);
}

/// The marks for a highlighter drawn along [path] over [letters], one for
/// each line of text it runs over. Empty when the path is not a highlight of
/// text, and so is to be left as drawn.
List<GnMark> gnSmartHighlight(List<Offset> path, List<GnLetter> letters) {
  final lines = _lines(letters);

  // for each line, from where to where the pen ran along it
  final ran = <int, (double, double)>{};
  var samples = 0, onText = 0;
  for (final at in _samples(path)) {
    samples++;
    int? nearest;
    var distance = double.infinity;
    for (final (index, line) in lines.indexed) {
      final bounds = line.bounds;
      final height = bounds.height;
      if (at.dy < bounds.top - height * 0.3) continue;
      if (at.dy > bounds.bottom + height * 0.3) continue;
      if (at.dx < bounds.left - height) continue;
      if (at.dx > bounds.right + height) continue;
      final away = (at.dy - bounds.center.dy).abs();
      if (away >= distance) continue;
      nearest = index;
      distance = away;
    }
    if (nearest == null) continue;
    onText++;
    final (from, to) = ran[nearest] ?? (at.dx, at.dx);
    ran[nearest] = (min(from, at.dx), max(to, at.dx));
  }
  // a drawing that only passes by some text is not a highlight of it
  if (onText < samples * 0.6) return const [];

  final marks = <GnMark>[];
  for (final index in ran.keys.toList()..sort()) {
    final (from, to) = ran[index]!;
    final (:bounds, :words) = lines[index];
    final marked = [
      for (final word in words)
        // enough of the word, not just its edge
        if (min(to, word.right) - max(from, word.left) >=
            min(word.width * 0.5, bounds.height * 0.4))
          word,
    ];
    if (marked.isEmpty) continue;
    marks.add((
      left: marked.map((word) => word.left).reduce(min),
      right: marked.map((word) => word.right).reduce(max),
      centerY: bounds.center.dy,
      height: bounds.height * 1.1,
    ));
  }
  return marks;
}

/// A straight, square-ended stroke of highlighter over [mark].
Stroke gnMarkStroke(GnMark mark, {required Stroke like}) =>
    Stroke(
      color: like.color,
      pressureEnabled: false,
      options: StrokeOptions(
        size: mark.height,
        thinning: 0,
        smoothing: 0,
        streamline: 0,
        simulatePressure: false,
        start: StrokeEndOptions.start(cap: false),
        end: StrokeEndOptions.end(cap: false),
        isComplete: true,
      ),
      pageIndex: like.pageIndex,
      page: like.page,
      toolId: like.toolId,
    )..addPoints([
      Offset(mark.left, mark.centerY),
      Offset((mark.left + mark.right) / 2, mark.centerY),
      Offset(mark.right, mark.centerY),
    ]);

/// Points every few units along [path].
Iterable<Offset> _samples(List<Offset> path) sync* {
  if (path.isEmpty) return;
  yield path.first;
  for (var i = 1; i < path.length; i++) {
    final from = path[i - 1], to = path[i];
    final steps = max(1, ((to - from).distance / 2).ceil());
    for (var step = 1; step <= steps; step++) {
      yield Offset.lerp(from, to, step / steps)!;
    }
  }
}

/// The lines of text, with the box of each of their words. Two columns side by
/// side count as separate lines.
List<_Line> _lines(List<GnLetter> letters) {
  final lines = <_Line>[];
  var words = <Rect>[];
  Rect? bounds, word;

  void endWord() {
    if (word case final ended?) words.add(ended);
    word = null;
  }

  void endLine() {
    endWord();
    if (bounds case final ended?) lines.add((bounds: ended, words: words));
    bounds = null;
    words = <Rect>[];
  }

  for (final (:char, :rect) in letters) {
    if (char == '\n' || char == '\r') {
      endLine();
      continue;
    }
    if (char.trim().isEmpty) {
      endWord();
      continue;
    }
    if (rect.width <= 0 || rect.height <= 0) continue;

    if (bounds case final line?) {
      if (rect.center.dy < line.top ||
          rect.center.dy > line.bottom ||
          rect.left - line.right > line.height * 2 ||
          line.left - rect.right > line.height * 2) {
        endLine();
      } else if (word != null && rect.left - word!.right > line.height * 0.3) {
        endWord(); // some PDFs have gaps and no spaces
      }
    }
    bounds = bounds?.expandToInclude(rect) ?? rect;
    word = word?.expandToInclude(rect) ?? rect;
  }
  endLine();
  return lines;
}
