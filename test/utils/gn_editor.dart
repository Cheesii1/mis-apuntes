import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/tool_id.dart';

import 'test_mock_channel_handlers.dart';

/// A new note, open on a phone.
Future<EditorState> openEditor(
  WidgetTester tester, {
  ScreenshotDevice? device,
}) async {
  setupMockPathProvider();
  setupMockPrinting();
  FlavorConfig.setup();
  await tester.runAsync(FileManager.init);
  stows.editorFingerDrawing.value = true;

  await tester.pumpWidget(
    TranslationProvider(
      child: ScreenshotApp(
        device: device ?? GoldenScreenshotDevices.androidPhone.device,
        // as in the app, for typing on the lines of a page
        localizationsDelegates:
            FlutterQuillLocalizations.localizationsDelegates,
        home: Editor(),
      ),
    ),
  );
  final state = tester.state<EditorState>(find.byType(Editor));
  addTearDown(state.cancelAutosaveAndMarkSaved);
  state.gnPanels.options = true;
  state.currentTool = Pen.fountainPen();
  redraw(state);
  await tester.pumpAndSettle();
  return state;
}

void redraw(EditorState state) => (state as dynamic).setState(() {});

/// Scrolls to the widget with [key], taps it and waits for what it opens.
Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

/// Writes a short stroke of [tool] on the page at [pageIndex].
Stroke addStroke(
  EditorState state, {
  int pageIndex = 0,
  ToolId tool = .fountainPen,
}) {
  final page = state.coreInfo.pages[pageIndex];
  final stroke =
      Stroke(
          color: Colors.black,
          pressureEnabled: false,
          options: StrokeOptions(size: 5),
          pageIndex: pageIndex,
          page: page,
          toolId: tool,
        )
        ..addPoint(const Offset(100, 100))
        ..addPoint(const Offset(200, 200));
  page.insertStroke(stroke);
  state.createPage(pageIndex);
  redraw(state);
  return stroke;
}
