import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/shape_tool.dart';
import 'package:saber/data/goodnotes/shapes.dart';

void main() {
  // the pens read the saved kind of line
  setUpAll(FlavorConfig.setup);

  Rect boundsOf(List<Offset> points) => points
      .skip(1)
      .fold(
        points.first & Size.zero,
        (rect, p) => rect.expandToInclude(p & Size.zero),
      );

  group('shape outlines', () {
    test('closed shapes fill the dragged box and end where they start', () {
      for (final shape in GnShape.values) {
        if (shape == .arrow) continue;
        // dragged from bottom right to top left
        final points = shapeOutline(
          shape,
          const Offset(300, 200),
          const Offset(100, 100),
        );
        expect(points.first, points.last, reason: shape.name);
        final bounds = boundsOf(points);
        expect(bounds.left, closeTo(100, 1), reason: shape.name);
        expect(bounds.top, closeTo(100, 1), reason: shape.name);
        expect(bounds.right, closeTo(300, 1), reason: shape.name);
        expect(bounds.bottom, closeTo(200, 1), reason: shape.name);
      }
    });

    test('a triangle has its tip in the middle of the top', () {
      final points = shapeOutline(
        .triangle,
        Offset.zero,
        const Offset(100, 80),
      );
      expect(points.first, const Offset(50, 0));
    });

    test('an arrow points at where the drag ended', () {
      final points = shapeOutline(.arrow, Offset.zero, const Offset(100, 0));
      expect(points.first, Offset.zero);
      expect(points, contains(const Offset(100, 0)));
      // the two halves of the head, behind the tip and on both sides
      expect(points.where((p) => p.dx < 100 && p.dy > 5), isNotEmpty);
      expect(points.where((p) => p.dx < 100 && p.dy < -5), isNotEmpty);
    });
  });

  group('shape tool', () {
    Stroke? drag(GnShape shape, Offset from, Offset to) {
      GnShapeTool.shape = shape;
      final tool = GnShapeTool.test();
      tool.onDragStart(from, EditorPage(), 0, null);
      tool.onDragUpdate(to, null);
      return tool.onDragEnd();
    }

    test('a rectangle and a circle are kept as real shapes', () {
      final rect = drag(.square, const Offset(10, 10), const Offset(110, 60));
      expect(
        (rect as RectangleStroke).rect,
        const Rect.fromLTRB(10, 10, 110, 60),
      );

      final circle = drag(.circle, Offset.zero, const Offset(100, 104));
      expect((circle as CircleStroke).radius, closeTo(51, 0.01));
    });

    test('a wide circle drag makes an ellipse', () {
      final ellipse = drag(.circle, Offset.zero, const Offset(200, 80));
      expect(ellipse, isNot(isA<CircleStroke>()));
      expect(ellipse!.isEmpty, isFalse);
    });

    test('a tap makes no shape', () {
      expect(drag(.diamond, Offset.zero, const Offset(2, 2)), isNull);
    });
  });
}
