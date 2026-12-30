import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/goodnotes/figures.dart';

/// "Draw and hold": if the pen stays still before being lifted,
/// what was drawn turns into a straight line or a shape.
class GnDrawAndHold {
  new({this.delay = const Duration(milliseconds: 550)});

  final Duration delay;

  /// How far the pen may tremble, in screen pixels, and still count as still.
  static const stillRadius = 10.0;

  /// Smaller drawings are left alone, so handwriting is never changed.
  static const minSize = 40.0;

  /// How far the pen has to go, in page units, before it resizes the figure:
  /// lifting it often moves it a little.
  static const resizeAfter = 8.0;

  /// Without holding, the limits are higher, so that letters, numbers and
  /// their strokes are not taken for shapes. In page units: a page is about
  /// 1000 wide and handwriting 20 to 50 tall.
  static const minTidyLine = 100.0, minTidyShape = 80.0;

  /// The clean version of [stroke], just drawn, if it is clearly a line or a
  /// shape. Highlighter strokes are only ever made straight.
  static Stroke? tidy(Stroke stroke) => recognize(
    stroke,
    minLine: minTidyLine,
    minShape: minTidyShape,
    strict: true,
    linesOnly: stroke.toolId == .highlighter,
  )?.strokeLike(stroke);

  /// The figure [stroke] looks like, or null.
  static GnFigure? recognize(
    Stroke stroke, {
    double minLine = minSize,
    double minShape = minSize,
    bool strict = false,
    bool linesOnly = false,
  }) => recognizeFigure(
    stroke.centerLine,
    minLine: minLine,
    minShape: minShape,
    strict: strict,
    linesOnly: linesOnly,
  );

  Timer? _timer;
  Offset _anchor = .zero;
  VoidCallback? _onStill;

  /// The shape that replaces the stroke, once it was held.
  Stroke? get shape => _shape;
  Stroke? _shape;

  /// The figure as it was found, and where the pen was then, to resize it.
  GnFigure? _figure;
  Offset _pen = .zero;
  var _resizing = false;

  void start(Offset screen, VoidCallback onStill) {
    cancel();
    _onStill = onStill;
    _restart(screen);
  }

  void moved(Offset screen) {
    if (_shape != null || _onStill == null) return;
    if ((screen - _anchor).distance > stillRadius) _restart(screen);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _onStill = null;
    _shape = null;
    _figure = null;
    _resizing = false;
  }

  void _restart(Offset screen) {
    _anchor = screen;
    _timer?.cancel();
    _timer = Timer(delay, () => _onStill?.call());
  }

  /// Turns [stroke], the one on screen, into the shape it looks like,
  /// with the pen at [pen]. Returns false if it looks like none.
  bool snap(Stroke stroke, {required Offset pen}) {
    final figure = recognize(stroke);
    if (figure == null) return false;
    _figure = figure;
    _pen = pen;
    _show(stroke, figure);
    return true;
  }

  /// After snapping, the pen still held down changes the size of the figure.
  void resize(Stroke onScreen, Offset pen) {
    final figure = _figure;
    if (figure == null) return;
    if (!_resizing && (pen - _pen).distance < resizeAfter) return;
    _resizing = true;
    _show(onScreen, figure.dragged(_pen, pen));
  }

  void _show(Stroke onScreen, GnFigure figure) {
    _shape = figure.strokeLike(onScreen);
    final options = onScreen.options;
    options
      ..thinning = 0
      ..smoothing = 0
      ..streamline = 0
      ..simulatePressure = false
      // the ends are shared with the pen: replaced, not changed
      ..start = StrokeEndOptions.start(taperEnabled: false)
      ..end = StrokeEndOptions.end(taperEnabled: false);
    onScreen
      ..pressureEnabled = false
      ..setPoints(figure.outline);
  }
}
