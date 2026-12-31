import 'package:flutter/foundation.dart';
import 'package:saber/data/prefs.dart';

/// On Android one finger moves the pages and the pencil writes, as in
/// GoodNotes. Set once: what each one chooses afterwards is kept.
Future<void> gnSetFingerScroll() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  await Future.wait([
    stows.gnFingerScrollSet.waitUntilRead(),
    stows.editorFingerDrawing.waitUntilRead(),
    stows.lastSingleFingerPanLock.waitUntilRead(),
    stows.hideFingerDrawingToggle.waitUntilRead(),
  ]);
  if (stows.gnFingerScrollSet.value) return;
  // a hidden button means that finger drawing was fixed on purpose
  if (!stows.hideFingerDrawingToggle.value) {
    stows.editorFingerDrawing.value = false;
  }
  stows.lastSingleFingerPanLock.value = false;
  stows.gnFingerScrollSet.value = true;
}
