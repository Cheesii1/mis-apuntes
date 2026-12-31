import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/finger_scroll.dart';
import 'package:saber/data/prefs.dart';

import 'utils/gn_editor.dart';

TransformationController _view(WidgetTester tester) => tester
    .widget<InteractiveCanvasViewer>(find.byType(InteractiveCanvasViewer))
    .transformationController!;

/// Slides one finger up from the middle of the page.
Future<void> _slideUp(WidgetTester tester) async {
  await tester.timedDrag(
    find.byType(InteractiveCanvasViewer),
    const Offset(0, -200),
    const Duration(milliseconds: 300),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(FlavorConfig.setup);

  setUp(() {
    stows.gnFingerScrollSet.value = false;
    stows.editorFingerDrawing.value = true;
    stows.lastSingleFingerPanLock.value = false;
    stows.hideFingerDrawingToggle.value = false;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('On Android one finger scrolls from the first start', () async {
    stows.lastSingleFingerPanLock.value = true;

    await gnSetFingerScroll();

    expect(stows.editorFingerDrawing.value, isFalse);
    expect(stows.lastSingleFingerPanLock.value, isFalse);
  });

  test('and then the choice of each one is kept', () async {
    await gnSetFingerScroll();
    stows.editorFingerDrawing.value = true;

    await gnSetFingerScroll();

    expect(stows.editorFingerDrawing.value, isTrue);
  });

  test('a computer is left as it was', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    stows.lastSingleFingerPanLock.value = true;

    await gnSetFingerScroll();

    expect(stows.editorFingerDrawing.value, isTrue);
    expect(stows.lastSingleFingerPanLock.value, isTrue);
  });

  test('finger drawing that was fixed on purpose stays', () async {
    stows.hideFingerDrawingToggle.value = true;

    await gnSetFingerScroll();

    expect(stows.editorFingerDrawing.value, isTrue);
  });

  testWidgets('a finger that drew now goes down the page', (tester) async {
    final state = await openEditor(tester);
    // the view of another test is remembered
    _view(tester).value = Matrix4.identity();
    await tester.pump();

    await _slideUp(tester);
    expect(state.coreInfo.pages.first.strokes, hasLength(1));
    expect(_view(tester).value.getTranslation().y, 0);

    await gnSetFingerScroll();
    await _slideUp(tester);

    expect(state.coreInfo.pages.first.strokes, hasLength(1));
    expect(_view(tester).value.getTranslation().y, lessThan(-100));

    state.cancelAutosaveAndMarkSaved();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
