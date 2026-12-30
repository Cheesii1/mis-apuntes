import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_top_bar.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/home/settings.dart';

import 'utils/gn_editor.dart';
import 'utils/test_mock_channel_handlers.dart';

/// Every option is offered in one place only.
void main() {
  testGoldens('the pen popup does not repeat the strip beside it', (
    tester,
  ) async {
    await openEditor(tester);

    // tapping the pen in use opens its settings
    await tapKey(tester, 'gn-pen-fountain');

    expect(find.byKey(const Key('gn-stabilization')), findsOneWidget);
    expect(find.byKey(const Key('gn-popup-pen-ballpoint')), findsNothing);
    expect(find.byKey(const Key('gn-popup-line-style')), findsNothing);
  });

  testGoldens('no two buttons of the editor share a name', (tester) async {
    await openEditor(
      tester,
      device: GoldenScreenshotDevices.androidTablet.device,
    );

    // the buttons of the bar have no name written: their tooltips name them
    final names = [
      for (final tooltip in tester.widgetList<Tooltip>(
        find.descendant(
          of: find.byType(GnTopBar),
          matching: find.byType(Tooltip),
        ),
      ))
        ?tooltip.message,
    ];
    expect(names, contains('Escribir'));
    expect(names.toSet().length, names.length, reason: '$names');
  });

  testGoldens('the settings leave to the editor what is chosen there', (
    tester,
  ) async {
    setupMockPathProvider();
    FlavorConfig.setup();
    await tester.runAsync(FileManager.init);
    // tall enough to build the whole list
    tester.view.physicalSize = const Size(1000, 12000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(child: const MaterialApp(home: SettingsPage())),
    );
    await tester.pumpAndSettle();

    final labels = t.settings.prefLabels;
    expect(find.text(labels.maxImageSize), findsOneWidget);
    expect(find.text('Enderezar líneas y figuras solas'), findsNothing);
    expect(find.text(labels.editorToolbarAlignment), findsNothing);
    expect(find.text(labels.recentColorsLength), findsNothing);
    expect(find.text(labels.recentColorsDontSavePresets), findsNothing);
  });
}
