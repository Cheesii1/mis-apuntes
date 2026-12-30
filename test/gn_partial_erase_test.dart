import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:sbn/has_size.dart';
import 'package:sbn/tool_id.dart';

const _page = HasSize(Size(1000, 1400));

Stroke _stroke(List<Offset> points, {double size = 2}) {
  final stroke = Stroke(
    color: const Color(0xFF0000FF),
    pressureEnabled: false,
    options: StrokeOptions(size: size),
    pageIndex: 3,
    page: _page,
    toolId: ToolId.ballpointPen,
  );
  points.forEach(stroke.addPoint);
  return stroke;
}

void main() {
  test('cuts a two point line in the middle into two pieces', () {
    final stroke = _stroke(const [Offset(0, 0), Offset(100, 0)]);
    final pieces = stroke.erasedBy(const Offset(50, 0), 10)!;

    expect(pieces, hasLength(2));
    // the cut is at the eraser radius plus half the stroke width
    expect(pieces[0].points.first.dx, closeTo(0, 0.01));
    expect(pieces[0].points.last.dx, closeTo(39, 0.01));
    expect(pieces[1].points.first.dx, closeTo(61, 0.01));
    expect(pieces[1].points.last.dx, closeTo(100, 0.01));
  });

  test('pieces keep the look of the original, which is not modified', () {
    final stroke = _stroke(const [Offset(0, 0), Offset(100, 0)], size: 4);
    final pieces = stroke.erasedBy(const Offset(50, 0), 10)!;

    for (final piece in pieces) {
      expect(piece.color, stroke.color);
      expect(piece.options.size, 4);
      expect(piece.toolId, stroke.toolId);
      expect(piece.pageIndex, 3);
    }
    expect(stroke.points, hasLength(2));
  });

  test('a stroke that is not touched gives null', () {
    final stroke = _stroke(const [Offset(0, 0), Offset(100, 0)]);
    expect(stroke.erasedBy(const Offset(50, 40), 10), isNull);
  });

  test('a stroke fully inside the eraser gives no pieces', () {
    final stroke = _stroke(const [Offset(48, 50), Offset(52, 50)]);
    expect(stroke.erasedBy(const Offset(50, 50), 10), isEmpty);
  });

  test('a dot is removed or kept as a whole', () {
    final dot = _stroke(const [Offset(50, 50)]);
    expect(dot.erasedBy(const Offset(50, 50), 10), isEmpty);
    expect(dot.erasedBy(const Offset(90, 50), 10), isNull);
  });

  test('cutting the end leaves one piece', () {
    final stroke = _stroke(const [Offset(0, 0), Offset(50, 0), Offset(100, 0)]);
    final pieces = stroke.erasedBy(const Offset(100, 0), 10)!;
    expect(pieces, hasLength(1));
    expect(pieces.single.points.last.dx, closeTo(89, 0.01));
  });

  test('a circle shape can be rubbed out partially', () {
    final circle = CircleStroke(
      color: const Color(0xFF000000),
      pressureEnabled: false,
      options: StrokeOptions(size: 2),
      pageIndex: 0,
      page: _page,
      toolId: ToolId.shapePen,
      center: const Offset(100, 100),
      radius: 50,
    );
    final pieces = circle.erasedBy(const Offset(150, 100), 10)!;

    expect(pieces, isNotEmpty);
    for (final piece in pieces) {
      for (final point in piece.points) {
        expect(
          (Offset(point.dx, point.dy) - const Offset(150, 100)).distance,
          greaterThan(10.9),
        );
      }
    }
  });

  test('rubbing twice reports the original and only the final pieces', () {
    final original = _stroke(const [Offset(0, 0), Offset(100, 0)]);
    final strokes = [original];
    final eraser = Eraser(size: 5, partial: true);
    eraser.rubOut(const Offset(25, 0), const Offset(25, 0), strokes);
    eraser.rubOut(const Offset(75, 0), const Offset(75, 0), strokes);
    final (removed, added) = eraser.takeRubbedOut();

    expect(removed, [original]);
    expect(added, unorderedEquals(strokes));
    expect(strokes, hasLength(3));
  });

  test('a fast swipe does not jump over ink', () {
    final strokes = [
      _stroke(const [Offset(50, -5), Offset(50, 5)]),
    ];
    final eraser = Eraser(size: 5, partial: true);
    eraser.rubOut(const Offset(0, 0), const Offset(100, 0), strokes);

    final (removed, _) = eraser.takeRubbedOut();
    expect(removed, hasLength(1));
  });
}
