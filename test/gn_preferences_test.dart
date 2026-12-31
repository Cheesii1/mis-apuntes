import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_chrome.dart';
import 'package:saber/components/goodnotes/gn_preferences.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';

import 'utils/gn_editor.dart';
import 'utils/test_mock_channel_handlers.dart';

Future<void> openPreferences(WidgetTester tester) async {
  await tapKey(tester, 'gn-more');
  await tapKey(tester, 'gn-preferences');
}

void main() {
  testGoldens('the gestures are switched in their own window', (tester) async {
    await openEditor(tester);
    addTearDown(() => stows.gnScribbleErase.value = true);

    await openPreferences(tester);
    expect(find.byType(GnPreferences), findsOne);
    for (final key in const [
      'gn-pref-scribble',
      'gn-pref-shapes',
      'gn-pref-straighten',
      'gn-pref-finger-undo',
      'gn-pref-snap',
    ]) {
      expect(find.byKey(Key(key), skipOffstage: false), findsOne, reason: key);
    }

    await tapKey(tester, 'gn-pref-scribble');
    expect(stows.gnScribbleErase.value, isFalse);

    await tapKey(tester, 'gn-pref-close');
    expect(find.byType(GnPreferences), findsNothing);
  });

  testGoldens('the tools have their own section', (tester) async {
    await openEditor(tester);
    addTearDown(() {
      stows.editorFingerDrawing.value = true;
      stows.gnZoomControl.value = true;
      stows.gnInkColors.value = [];
      stows.gnHighlighterColors.value = [];
    });
    stows.gnInkColors.value = ['${Colors.red.toARGB32()}'];
    stows.gnHighlighterColors.value = ['${Colors.cyan.toARGB32()}'];

    await openPreferences(tester);
    await tapKey(tester, 'gn-pref-tab-tools');

    await tapKey(tester, 'gn-pref-pencil-only');
    expect(stows.editorFingerDrawing.value, isFalse);
    await tapKey(tester, 'gn-pref-zoom');
    expect(stows.gnZoomControl.value, isFalse);
    await tapKey(tester, 'gn-pref-restore-colors');
    expect(stows.gnInkColors.value, isEmpty);
    expect(stows.gnHighlighterColors.value, isEmpty);
  });

  testGoldens('nothing moved there is left where it was', (tester) async {
    await openEditor(tester);

    await tapKey(tester, 'gn-more');
    expect(find.byKey(const Key('gn-finger-drawing')), findsNothing);
    Navigator.of(tester.element(find.byKey(const Key('gn-preferences')))).pop();
    await tester.pumpAndSettle();

    await tapKey(tester, 'gn-pen-fountain'); // the pen in use: its settings
    expect(find.byKey(const Key('gn-stabilization')), findsOne);
    for (final key in const [
      'gn-auto-shapes',
      'gn-draw-and-hold',
      'gn-scribble-erase',
    ]) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
  });

  // the screenshot app of the other tests turns animations off, so this one
  // shows the window on its own
  testWidgets('each gesture is shown by a drawing that moves', (tester) async {
    setupMockPathProvider();
    FlavorConfig.setup();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: GnDark(child: GnPreferences())),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(GnGesturePreview), findsAtLeast(3));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
