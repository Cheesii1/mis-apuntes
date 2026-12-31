import 'package:flutter/gestures.dart';

/// Tells a tap of one or more fingers from everything else that touches the
/// screen: drags, long presses, and the hand that rests while the pen writes.
class GnFingerTaps {
  /// From the first finger down to the last one up.
  static const maxTime = Duration(milliseconds: 350);

  /// How far a finger may slip and still be tapping.
  static const slop = 20.0;

  /// After the pen is lifted, the hand is still about.
  static const penRest = Duration(milliseconds: 500);

  final _down = <int, Offset>{};
  final _pens = <int>{};
  Duration? _start, _lastPen;
  var _most = 0;
  var _spoiled = false;

  /// How many fingers are on the screen.
  int get fingers => _down.length;

  static bool _isPen(PointerEvent event) =>
      event.kind == .stylus || event.kind == .invertedStylus;

  void down(PointerDownEvent event) {
    if (_isPen(event)) {
      _pens.add(event.pointer);
      _lastPen = event.timeStamp;
      _spoiled = true;
      return;
    }
    if (event.kind != .touch) return;

    if (_down.isEmpty) {
      _start = event.timeStamp;
      _most = 0;
      _spoiled = _pens.isNotEmpty || _penRestingAt(event.timeStamp);
    }
    _down[event.pointer] = event.position;
    if (_down.length > _most) _most = _down.length;
  }

  bool _penRestingAt(Duration now) {
    final last = _lastPen;
    return last != null && now >= last && now - last < penRest;
  }

  void move(PointerEvent event) {
    if (_isPen(event)) {
      _lastPen = event.timeStamp;
      return;
    }
    final from = _down[event.pointer];
    if (from != null && (event.position - from).distance > slop) {
      _spoiled = true;
    }
  }

  /// Once the last finger lifts: how many tapped together, if it was a tap.
  int? up(PointerEvent event) {
    if (_isPen(event)) {
      _pens.remove(event.pointer);
      _lastPen = event.timeStamp;
      return null;
    }
    move(event);
    if (_down.remove(event.pointer) == null || _down.isNotEmpty) return null;
    if (_spoiled || event.timeStamp - _start! > maxTime) return null;
    return _most;
  }

  void cancel(PointerEvent event) {
    _pens.remove(event.pointer);
    if (_down.remove(event.pointer) != null) _spoiled = true;
  }
}
