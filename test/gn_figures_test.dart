import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/goodnotes/figures.dart';
import 'package:saber/data/goodnotes/shapes.dart';

import 'utils/hand_drawn.dart';

void main() {
  GnFigure? held(List<Offset> drawn) =>
      recognizeFigure(drawn, minLine: 40, minShape: 40);

  /// How many of 100 different drawings come out as [matches] asks.
  int count(
    List<Offset> Function(HandDrawn hand) draw,
    bool Function(GnFigure? figure) matches,
  ) => [
    for (var seed = 0; seed < 100; seed++)
      if (matches(held(draw(HandDrawn(seed))))) seed,
  ].length;

  bool square(Rect rect) => (rect.width - rect.height).abs() < 0.01;
  bool isCircle(GnFigure? f) => f is GnOval && square(f.rect);

  group('held drawings as a hand makes them', () {
    test('circles come out as circles', () {
      expect(
        count((hand) {
          final d = hand.between(60, 350);
          return hand.ellipse(d * hand.between(0.92, 1.08), d);
        }, isCircle),
        greaterThanOrEqualTo(98),
      );
    });

    test('wide ellipses come out as ellipses', () {
      expect(
        count((hand) {
          final d = hand.between(60, 250);
          return hand.ellipse(d * hand.between(1.5, 2.2), d);
        }, (f) => f is GnOval && !isCircle(f)),
        greaterThanOrEqualTo(98),
      );
    });

    test('tilted, open and crooked boxes come out as rectangles', () {
      expect(
        count((hand) {
          final d = hand.between(50, 250);
          return hand.box(d * hand.between(1.4, 2.6), d);
        }, (f) => f is GnBox && f.rect.width > f.rect.height * 1.2),
        greaterThanOrEqualTo(98),
      );
    });

    test('crooked squares come out as rectangles with even sides', () {
      expect(
        count(
          (hand) {
            final d = hand.between(50, 300);
            return hand.box(d * hand.between(0.95, 1.05), d);
          },
          (f) =>
              f is GnBox &&
              f.rect.width > f.rect.height * 0.75 &&
              f.rect.width < f.rect.height * 1.33,
        ),
        greaterThanOrEqualTo(98),
      );
    });

    test('sides that nearly match are made equal, others are not', () {
      GnBox box(double width, double height) =>
          held(shapeOutline(.square, Offset.zero, Offset(width, height)))!
              as GnBox;
      expect(square(box(200, 224).rect), isTrue);
      expect(square(box(200, 270).rect), isFalse);
    });

    test('a clean rectangle sits where it was drawn', () {
      final box = const Rect.fromLTWH(100, 100, 300, 160);
      for (var seed = 0; seed < 100; seed++) {
        final hand = HandDrawn(seed);
        final figure = held(hand.box(box.width, box.height));
        final rect = (figure as GnBox).rect;
        expect(rect.center.dx, closeTo(box.center.dx, 20), reason: '$seed');
        expect(rect.center.dy, closeTo(box.center.dy, 20), reason: '$seed');
        expect(rect.width, closeTo(box.width, 30), reason: '$seed');
        expect(rect.height, closeTo(box.height, 30), reason: '$seed');
      }
    });
  });

  group('resizing a held figure', () {
    const rect = Rect.fromLTWH(100, 100, 200, 100);

    test('the corner of a rectangle nearest to the pen follows it', () {
      final bigger = const GnBox(rect)
          .dragged(const Offset(295, 205), const Offset(345, 245));
      expect(bigger.rect, const Rect.fromLTRB(100, 100, 350, 240));

      final fromTheTop = const GnBox(rect)
          .dragged(const Offset(110, 90), const Offset(60, 70));
      expect(fromTheTop.rect, const Rect.fromLTRB(50, 80, 300, 200));
    });

    test('a circle grows around its middle', () {
      const circle = GnOval(Rect.fromLTWH(100, 100, 100, 100));
      final bigger = circle.dragged(
        const Offset(200, 150),
        const Offset(250, 150),
      );
      expect(
        bigger.rect,
        Rect.fromCircle(center: const Offset(150, 150), radius: 100),
      );
    });

    test('a triangle stretches with its box', () {
      const triangle = GnPolygon([
        Offset(150, 100),
        Offset(200, 200),
        Offset(100, 200),
      ]);
      final bigger = triangle.dragged(
        const Offset(200, 200),
        const Offset(300, 300),
      );
      expect(bigger.corners, const [
        Offset(200, 100),
        Offset(300, 300),
        Offset(100, 300),
      ]);
    });

    test('it never collapses into nothing', () {
      const box = GnBox(rect);
      expect(box.dragged(rect.bottomRight, rect.topLeft).rect, rect);
    });
  });
}
