import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/line_style.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:sbn/has_size.dart';
import 'package:sbn/tool_id.dart';

void main() {
  setUpAll(FlavorConfig.setup);
  const page = HasSize(Size(1000, 1400));

  Stroke line(GnLineStyle style, {double width = 4}) =>
      Stroke(
          color: Colors.black,
          pressureEnabled: false,
          options: Pen.shapePenOptions..size = width,
          pageIndex: 0,
          page: page,
          toolId: ToolId.ballpointPen,
        )
        ..lineStyle = style
        ..addPoints([const Offset(100, 100), const Offset(400, 100)]);

  int pieces(Stroke stroke) => stroke.highQualityPath.computeMetrics().length;

  test('a dashed line has ink at both ends and gaps in between', () {
    final dashes = gnDashes(
      [Offset.zero, const Offset(100, 0)],
      4,
      .dashed,
    );
    final path = Path();
    for (final dash in dashes) {
      path.addPolygon(dash, true);
    }

    expect(dashes.length, greaterThan(2));
    expect(path.contains(const Offset(1, 0)), isTrue);
    expect(path.contains(const Offset(99, 0)), isTrue);
    final inked = [for (var x = 0; x <= 100; x++) x]
        .where((x) => path.contains(Offset(x.toDouble(), 0)))
        .length;
    expect(inked, inExclusiveRange(40, 90));
  });

  test('a dotted line is made of dots as wide as the line', () {
    final dots = gnDashes([Offset.zero, const Offset(90, 0)], 6, .dotted);

    expect(dots.length, greaterThan(5));
    for (final dot in dots) {
      final box = (Path()..addPolygon(dot, true)).getBounds();
      expect(box.width, closeTo(6, 0.5));
    }
  });

  test('a single tap still leaves a dot', () {
    expect(gnDashes([const Offset(5, 5)], 4, .dashed), hasLength(1));
    expect(gnDashes([], 4, .dotted), isEmpty);
  });

  test('the style is saved with the note and kept by copies', () {
    final dashed = line(.dashed);
    final read = Stroke.fromJson(
      dashed.toJson(),
      fileVersion: 19,
      pageIndex: 0,
      page: page,
    );

    expect(read.lineStyle, GnLineStyle.dashed);
    expect(dashed.copy().lineStyle, GnLineStyle.dashed);
    expect(dashed.scaled(.zero, 2).lineStyle, GnLineStyle.dashed);
    expect(
      dashed.erasedBy(const Offset(250, 100), 20)!.map((s) => s.lineStyle),
      everyElement(GnLineStyle.dashed),
    );
    // notes written before have no style, and whole lines do not save it
    expect(line(.solid).toJson(), isNot(contains('ls')));
    expect(pieces(line(.solid)), 1);
    expect(pieces(dashed), greaterThan(3));
    expect('M'.allMatches(dashed.toSvgPath()).length, greaterThan(3));
    expect(dashed.inkBounds.right, closeTo(402, 1));
  });

  test('circles and rectangles can be dashed too', () {
    final rect = RectangleStroke(
      color: Colors.black,
      pressureEnabled: false,
      options: Pen.shapePenOptions..size = 4,
      pageIndex: 0,
      page: page,
      toolId: .shapePen,
      rect: const Rect.fromLTWH(10, 10, 200, 100),
    )..lineStyle = .dashed;
    final circle = CircleStroke(
      color: Colors.black,
      pressureEnabled: false,
      options: Pen.shapePenOptions..size = 4,
      pageIndex: 0,
      page: page,
      toolId: .shapePen,
      center: const Offset(300, 300),
      radius: 100,
    )..lineStyle = .dotted;

    for (final shape in <Stroke>[rect, circle]) {
      final read = Stroke.fromJson(
        shape.toJson(),
        fileVersion: 19,
        pageIndex: 0,
        page: page,
      );
      expect(read.runtimeType, shape.runtimeType);
      expect(read.lineStyle, shape.lineStyle);
      expect(shape.copy().lineStyle, shape.lineStyle);
      expect(shape.scaled(.zero, 2).lineStyle, shape.lineStyle);
      expect(pieces(shape), greaterThan(10));
      expect('M'.allMatches(shape.toSvgPath()).length, greaterThan(10));
    }
  });
}
