import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_color_popup.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';

import 'utils/gn_editor.dart';

void main() {
  testGoldens('a color of my own is added as one more dot', (tester) async {
    addTearDown(() => stows.gnInkColors.value = []);
    final state = await openEditor(tester);

    await tapKey(tester, 'gn-color-add');
    await tapKey(tester, 'gn-preset-9');

    final orange = gnColorPresets[9].toARGB32();
    expect(stows.gnInkColors.value, hasLength(7));
    expect(stows.gnInkColors.value.last, '$orange');
    expect((state.currentTool as Pen).color.toARGB32(), orange);
    expect(find.byKey(const Key('gn-color-6')), findsOne);
  });

  testGoldens('a dot can be taken away from its palette', (tester) async {
    addTearDown(() => stows.gnInkColors.value = []);
    final state = await openEditor(tester);
    await tapKey(tester, 'gn-color-add');
    await tapKey(tester, 'gn-preset-9');

    await tapKey(tester, 'gn-color-6');
    await tapKey(tester, 'gn-color-remove');

    expect(find.byType(GnColorPopup), findsNothing);
    expect(stows.gnInkColors.value, hasLength(6));
    expect(find.byKey(const Key('gn-color-6')), findsNothing);
    // the pen takes the color of the dot before it
    expect(
      '${(state.currentTool as Pen).color.toARGB32()}',
      stows.gnInkColors.value.last,
    );
  });

  testGoldens('the last dot stays', (tester) async {
    addTearDown(() => stows.gnInkColors.value = []);
    final state = await openEditor(tester);
    stows.gnInkColors.value = ['${Colors.black.toARGB32()}'];
    (state.currentTool as Pen).color = Colors.black;
    redraw(state);
    await tester.pumpAndSettle();

    await tapKey(tester, 'gn-color-0');

    expect(find.byType(GnColorPopup), findsOne);
    expect(find.byKey(const Key('gn-color-remove')), findsNothing);
  });
}
