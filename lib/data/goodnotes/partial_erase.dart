import 'dart:math';
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart';

/// Pieces shorter than this are dropped.
const _minPieceLength = 0.5;

/// The pieces of the polyline [points] that lie outside the circle,
/// or null if the circle does not touch it.
List<List<PointVector>>? splitOutsideCircle(
  List<PointVector> points,
  Offset center,
  double radius,
) {
  if (points.isEmpty) return null;
  bool inside(Offset p) => (p - center).distance < radius;

  if (points.length == 1) return inside(points.single) ? [] : null;

  var touched = false;
  final pieces = <List<PointVector>>[];
  var piece = <PointVector>[];

  void closePiece() {
    var length = 0.0;
    for (var i = 1; i < piece.length; i++) {
      length += (piece[i] - piece[i - 1]).distance;
    }
    if (length >= _minPieceLength) pieces.add(piece);
    piece = <PointVector>[];
  }

  PointVector at(PointVector a, PointVector b, double t) => PointVector(
    a.dx + (b.dx - a.dx) * t,
    a.dy + (b.dy - a.dy) * t,
    a.pressure == null || b.pressure == null
        ? a.pressure
        : a.pressure! + (b.pressure! - a.pressure!) * t,
  );

  if (!inside(points.first)) piece.add(points.first);
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    final d = Offset(b.dx - a.dx, b.dy - a.dy);
    final f = Offset(a.dx - center.dx, a.dy - center.dy);
    final qa = d.distanceSquared;
    final qb = 2 * (f.dx * d.dx + f.dy * d.dy);
    final qc = f.distanceSquared - radius * radius;
    final discriminant = qb * qb - 4 * qa * qc;

    // where along this segment we are inside the circle
    double? enter, leave;
    if (qa > 0 && discriminant > 0) {
      final root = sqrt(discriminant);
      final t0 = (-qb - root) / (2 * qa), t1 = (-qb + root) / (2 * qa);
      if (t1 > 0 && t0 < 1) (enter, leave) = (max(t0, 0), min(t1, 1));
    }

    if (enter != null) {
      touched = true;
      if (enter > 0) piece.add(at(a, b, enter));
      closePiece();
      if (leave! < 1) piece.add(at(a, b, leave));
    }
    if (!inside(b)) {
      piece.add(b);
    } else {
      touched = true;
    }
  }
  closePiece();

  return touched || inside(points.first) ? pieces : null;
}
