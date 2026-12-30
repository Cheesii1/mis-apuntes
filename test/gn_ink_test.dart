import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/draw_and_hold.dart';
import 'package:saber/data/goodnotes/figures.dart';
import 'package:saber/data/goodnotes/shape_tool.dart';
import 'package:saber/data/goodnotes/shapes.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select.dart';
import 'package:sbn/tool_id.dart';

void main() {
  setUpAll(FlavorConfig.setup);

  Stroke strokeThrough(List<Offset> points, {ToolId toolId = .fountainPen}) =>
      Stroke(
        color: Colors.black,
        pressureEnabled: false,
        options: Pen.ballpointPenOptions,
        pageIndex: 0,
        page: EditorPage(),
        toolId: toolId,
      )..addPoints(points);

  test('a dragged shape is previewed on the stroke already on screen', () {
    GnShapeTool.shape = .square;
    final tool = GnShapeTool.test()
      ..onDragStart(Offset.zero, EditorPage(), 0, null);
    final onScreen = Pen.currentStroke!;

    tool.onDragUpdate(const Offset(100, 50), null);

    expect(Pen.currentStroke, same(onScreen));
    expect(onScreen.centerLine, contains(const Offset(100, 50)));
    tool.onDragEnd();
  });

  test('color and thickness are kept for the next time', () {
    Pen.ballpointPen()
      ..color = Colors.red
      ..options.size = 10
      ..saveSettings();
    expect(Pen.ballpointPen().color.toARGB32(), Colors.red.toARGB32());
    expect(stows.lastBallpointPenOptions.value.size, 10);

    Highlighter()
      ..color = Colors.cyan.withAlpha(Highlighter.alpha)
      ..saveSettings();
    expect(
      Highlighter().color.toARGB32(),
      Colors.cyan.withAlpha(Highlighter.alpha).toARGB32(),
    );
  });

  test('stabilization smooths the line but keeps both ends', () {
    addTearDown(() => stows.gnStabilization.value = 0);
    stows.gnStabilization.value = 100;
    final pen = Pen.ballpointPen()
      ..onDragStart(Offset.zero, EditorPage(), 0, null)
      ..onDragUpdate(const Offset(100, 0), null);
    expect(Pen.currentStroke!.centerLine.last.dx, lessThan(50));

    final stroke = pen.onDragEnd()!;
    expect(stroke.centerLine.first, Offset.zero);
    expect(stroke.centerLine.last, const Offset(100, 0));
  });

  group('draw and hold', () {
    /// A drawing through [corners] with the tremble of a hand.
    List<Offset> byHand(List<Offset> corners) {
      final random = Random(1);
      return [
        for (final point in pointsThrough(corners))
          point +
              Offset(random.nextDouble() * 6 - 3, random.nextDouble() * 6 - 3),
      ];
    }

    Stroke? held(List<Offset> points) {
      final stroke = strokeThrough(points);
      return GnDrawAndHold.recognize(stroke)?.strokeLike(stroke);
    }

    final circle = [
      for (var i = 0; i <= 60; i++)
        Offset(
          200 + 100 * cos(2 * pi * i / 60),
          200 + 100 * sin(2 * pi * i / 60),
        ),
    ];

    test('a line, even a perfect one, becomes straight', () {
      for (final points in [
        byHand([Offset.zero, const Offset(300, 4)]),
        pointsThrough([Offset.zero, const Offset(300, 0)]),
      ]) {
        final stroke = strokeThrough(points);
        final figure = GnDrawAndHold.recognize(stroke)!;
        expect(figure, isA<GnLine>());
        final kept = figure.strokeLike(stroke);
        final level = kept.centerLine.first.dy;
        for (final point in kept.centerLine) {
          expect(point.dy, closeTo(level, 0.001));
        }
      }
    });

    test('rectangles, squares and circles become real shapes', () {
      for (final size in [const Size(300, 200), const Size(200, 200)]) {
        final box = Offset.zero & size;
        final drawn = byHand([
          box.topCenter,
          box.topRight,
          box.bottomRight,
          box.bottomLeft,
          box.topLeft,
          box.topCenter,
        ]);
        expect(held(drawn), isA<RectangleStroke>(), reason: '$size');
      }
      expect(held(byHand(circle)), isA<CircleStroke>());
    });

    test('triangles and rhombuses keep their corners', () {
      for (final shape in [GnShape.triangle, GnShape.diamond]) {
        final drawn = byHand(
          shapeOutline(shape, Offset.zero, const Offset(240, 200)),
        );
        final result = held(drawn);
        expect(result, isNotNull, reason: shape.name);
        expect(result, isNot(isA<RectangleStroke>()), reason: shape.name);
        expect(result, isNot(isA<CircleStroke>()), reason: shape.name);
      }
    });

    test('handwriting and scribbles are left alone', () {
      final letter = shapeOutline(.circle, Offset.zero, const Offset(30, 30));
      expect(held(letter), isNull);
      final zigzag = [
        for (var i = 0; i <= 40; i++) Offset(i * 8, (i % 10) * 20),
      ];
      expect(held(zigzag), isNull);
    });

    test('without holding, figures and long lines are tidied', () {
      Stroke? tidy(List<Offset> points) =>
          GnDrawAndHold.tidy(strokeThrough(points));

      final box = Offset.zero & const Size(160, 120);
      expect(
        tidy(
          byHand([
            box.topLeft,
            box.topRight,
            box.bottomRight,
            box.bottomLeft,
            box.topLeft,
          ]),
        ),
        isA<RectangleStroke>(),
      );
      expect(tidy(byHand(circle)), isA<CircleStroke>());
      expect(tidy(byHand([Offset.zero, const Offset(200, 3)])), isNotNull);
    });

    test('without holding, letters and numbers are never touched', () {
      // about the size of handwriting, big titles included
      List<Offset> round(double width, double height) =>
          shapeOutline(.circle, Offset.zero, Offset(width, height));
      final writing = {
        'o': round(24, 26),
        'a capital O': round(50, 60),
        '0': round(30, 46),
        'D': [
          Offset.zero,
          const Offset(0, 60),
          const Offset(30, 50),
          const Offset(40, 30),
          const Offset(30, 10),
          Offset.zero,
        ],
        'l': [Offset.zero, const Offset(2, 70)],
        '1': [const Offset(0, 15), const Offset(14, 0), const Offset(14, 60)],
        '7': [Offset.zero, const Offset(40, 0), const Offset(10, 70)],
        'a minus sign': [Offset.zero, const Offset(60, 1)],
        'L': [Offset.zero, const Offset(0, 90), const Offset(60, 90)],
        'a word in one go': [
          for (var i = 0; i <= 120; i++)
            Offset(i * 2.5 + 12 * sin(i / 3), 18 * cos(i / 3)),
        ],
        'a big scribble': [
          const Offset(0, 0),
          const Offset(200, 20),
          const Offset(30, 90),
          const Offset(180, 140),
          const Offset(90, 10),
          const Offset(10, 150),
          const Offset(4, 6),
        ],
      };
      for (final MapEntry(key: name, value: points) in writing.entries) {
        expect(
          GnDrawAndHold.tidy(strokeThrough(byHand(points))),
          isNull,
          reason: name,
        );
      }
    });

    test('the highlighter is only made straight, never into a shape', () {
      expect(
        GnDrawAndHold.tidy(strokeThrough(byHand(circle), toolId: .highlighter)),
        isNull,
      );
      expect(
        GnDrawAndHold.tidy(
          strokeThrough(
            byHand([Offset.zero, const Offset(300, 0)]),
            toolId: .highlighter,
          ),
        ),
        isNotNull,
      );
    });

    test('the end of a held line can still be moved', () {
      final onScreen = strokeThrough([
        for (var x = 0; x <= 300; x += 10) Offset(x + 0, 0),
      ]);
      final hold = GnDrawAndHold();
      expect(hold.snap(onScreen, pen: const Offset(300, 0)), isTrue);

      hold.resize(onScreen, const Offset(200, 200));

      expect(hold.shape!.centerLine.last, const Offset(200, 200));
      expect(onScreen.centerLine.last, const Offset(200, 200));
      hold.cancel();
    });
  });

  group('lasso', () {
    final ink = strokeThrough([const Offset(10, 10), const Offset(40, 40)]);
    final shape = strokeThrough([
      const Offset(20, 20),
      const Offset(60, 60),
    ], toolId: .shapePen);

    List<Stroke> select() {
      final select = Select.currentSelect
        ..onDragStart(Offset.zero, 0)
        ..onDragUpdate(const Offset(100, 100))
        ..onDragEnd([ink, shape], []);
      final result = [...select.selectResult.strokes];
      select.unselect();
      return result;
    }

    test('a rectangle is enough with its two corners', () {
      addTearDown(() => stows.gnLassoRect.value = false);
      expect(select(), isEmpty);
      stows.gnLassoRect.value = true;
      expect(select(), [ink, shape]);
    });

    test('it can leave out shapes or handwriting', () {
      addTearDown(() {
        stows.gnLassoRect.value = false;
        stows.gnLassoShapes.value = true;
        stows.gnLassoInk.value = true;
      });
      stows.gnLassoRect.value = true;
      stows.gnLassoShapes.value = false;
      expect(select(), [ink]);
      stows.gnLassoShapes.value = true;
      stows.gnLassoInk.value = false;
      expect(select(), [shape]);
    });
  });

  test('resizing keeps the kind of shape and scales the thickness', () {
    final rect = RectangleStroke(
      color: Colors.black,
      pressureEnabled: false,
      options: Pen.shapePenOptions,
      pageIndex: 0,
      page: EditorPage(),
      toolId: .shapePen,
      rect: const Rect.fromLTWH(10, 10, 100, 50),
    );
    final bigger = rect.scaled(const Offset(10, 10), 2);
    expect(bigger.rect, const Rect.fromLTWH(10, 10, 200, 100));
    expect(bigger.options.size, rect.options.size * 2);
    expect(rect.rect.width, 100);
  });
}
