import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

/// Adds a page when the reader keeps pulling past the end of the note.
///
/// The view tells it what the fingers or the wheel do there. After [distance]
/// past the end the wait starts, and after [hold] the page is added, once per
/// gesture.
class PullNewPage extends ChangeNotifier {
  new({required this.onAdd});

  /// How far past the end the finger has to go before the wait starts.
  static const distance = 60.0;

  /// How long it has to stay there.
  static const hold = Duration(milliseconds: 700);

  /// A wheel has no finger to hold down: it has to keep turning.
  static const wheelPause = Duration(milliseconds: 350);

  /// How far from the end still counts as there, for a finger that trembles.
  static const slack = 24.0;

  final VoidCallback onAdd;

  var _pulled = 0.0;
  Timer? _holdTimer;
  Timer? _wheelTimer;

  /// The page is being waited for.
  bool get waiting => _holdTimer != null;

  /// The page was added and the gesture that did it is still going on.
  bool get done => _done;
  var _done = false;

  /// The fingers moved [dy] screen pixels (up is negative) and the view is now
  /// [toEnd] screen pixels short of its end.
  void drag({required double dy, required double toEnd}) {
    if (_done) return;
    if (toEnd > slack) return cancel();
    // short of the end, moving up only scrolls: that is not pulling yet
    if (dy < 0 && toEnd >= 1) return;

    _pulled = min(max(_pulled - dy, 0), distance);
    if (_holdTimer == null && _pulled >= distance) {
      _holdTimer = Timer(hold, _add);
      notifyListeners();
    } else if (_pulled < distance / 2) {
      _stopWaiting();
    }
  }

  /// A turn of the wheel by [dy] (down is positive), with the view [toEnd]
  /// screen pixels short of its end.
  void wheel({required double dy, required double toEnd}) {
    _wheelTimer?.cancel();
    _wheelTimer = Timer(wheelPause, release);
    drag(dy: -dy, toEnd: toEnd);
  }

  /// Calls it off, as when the fingers zoom or go back up.
  void cancel() {
    _pulled = 0;
    _stopWaiting();
  }

  /// The fingers left the screen, or the wheel stopped.
  void release() {
    _wheelTimer?.cancel();
    _done = false;
    cancel();
  }

  void _stopWaiting() {
    if (_holdTimer == null) return;
    _holdTimer!.cancel();
    _holdTimer = null;
    notifyListeners();
  }

  void _add() {
    _holdTimer = null;
    _pulled = 0;
    _done = true;
    notifyListeners();
    onAdd();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _wheelTimer?.cancel();
    super.dispose();
  }
}
