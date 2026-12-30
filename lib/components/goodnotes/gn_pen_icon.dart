import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';

/// The four things you can write with.
enum GnPenKind { fountain, ballpoint, pencil, highlighter }

GnPenKind gnPenKind(Pen pen) => switch (pen) {
  Highlighter() => .highlighter,
  Pencil() => .pencil,
  _ when pen.icon == Pen.ballpointPenIcon => .ballpoint,
  _ => .fountain,
};

/// The icon of each kind of pen, the same everywhere in the editor. Each is
/// drawn with its own tip and body, so they can be told apart without a name:
/// a split nib, a clip, a sharpened wooden tip and a wide slanted one.
class GnPenIcon extends StatelessWidget {
  const new(this.kind, {super.key, this.size});

  final GnPenKind kind;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 24;
    return CustomPaint(
      size: .square(side),
      painter: _PenPainter(
        kind,
        theme.color ?? ColorScheme.of(context).onSurface,
      ),
    );
  }
}

class _PenPainter extends CustomPainter {
  const new(this.kind, this.color);

  final GnPenKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24 * 0.93;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      // the pen leans like in the hand, with its tip down and to the left
      ..rotate(pi / 4);

    final line = Paint()
      ..color = color
      ..style = .stroke
      ..strokeWidth = 1.65
      ..strokeCap = .round
      ..strokeJoin = .round;
    final solid = Paint()
      ..color = color
      ..style = .fill
      ..isAntiAlias = true;

    Path shape(List<(double, double)> points, {bool close = true}) {
      final path = Path()..moveTo(points.first.$1, points.first.$2);
      for (final (x, y) in points.skip(1)) {
        path.lineTo(x, y);
      }
      if (close) path.close();
      return path;
    }

    // the tip is at y = 13, the other end at y = -13
    switch (kind) {
      case .fountain:
        canvas
          ..drawPath(
            shape([(-3.2, -2), (-3.2, -12.5), (3.2, -12.5), (3.2, -2)]),
            line,
          )
          ..drawPath(
            Path()
              ..moveTo(-2.6, -2)
              ..lineTo(-4.6, 3)
              ..quadraticBezierTo(-3.6, 7.5, 0, 13)
              ..quadraticBezierTo(3.6, 7.5, 4.6, 3)
              ..lineTo(2.6, -2)
              ..close(),
            line,
          )
          ..drawCircle(const Offset(0, 4), 1.5, solid)
          ..drawLine(const Offset(0, 5), const Offset(0, 11.5), line);
      case .ballpoint:
        canvas
          ..drawPath(shape([(-3, 5), (-3, -10.5), (3, -10.5), (3, 5)]), line)
          ..drawPath(
            shape([(-1.4, -10.5), (-1.4, -13.2), (1.4, -13.2), (1.4, -10.5)]),
            line,
          )
          ..drawPath(shape([(-3, 5), (-0.9, 10.5), (0.9, 10.5), (3, 5)]), line)
          ..drawCircle(const Offset(0, 12), 1.4, solid)
          // the clip
          ..drawPath(shape([(3, -8), (5.8, -8), (5.8, 0)], close: false), line);
      case .pencil:
        canvas
          ..drawPath(
            shape([(-3.8, 3.5), (-3.8, -12.5), (3.8, -12.5), (3.8, 3.5)]),
            line,
          )
          ..drawLine(const Offset(-3.8, -8.6), const Offset(3.8, -8.6), line)
          ..drawLine(const Offset(0, -8.6), const Offset(0, 3), line)
          ..drawPath(
            shape([(-3.8, 3.5), (0, 13), (3.8, 3.5)], close: false),
            line,
          )
          ..drawPath(shape([(-1.7, 8.8), (0, 13), (1.7, 8.8)]), solid)
          ..drawPath(shape([(-1.7, 8.8), (0, 13), (1.7, 8.8)]), line);
      case .highlighter:
        canvas
          ..drawPath(
            shape([(-4.8, 2), (-4.8, -12), (4.8, -12), (4.8, 2)]),
            line,
          )
          ..drawPath(shape([(-4.8, 2), (-3, 6), (3, 6), (4.8, 2)]), line)
          ..drawPath(shape([(-3, 6), (-3, 9.5), (3, 13), (3, 6)]), solid)
          ..drawPath(shape([(-3, 6), (-3, 9.5), (3, 13), (3, 6)]), line);
    }
  }

  @override
  bool shouldRepaint(_PenPainter old) => old.kind != kind || old.color != color;
}
