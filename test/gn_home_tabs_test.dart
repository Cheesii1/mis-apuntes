import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/home/preview_card.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/main.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  test('a card follows its note and the picture of its note', () {
    expect(PreviewCard.concerns('/a', '/a'), isTrue);
    expect(PreviewCard.concerns('/a.sbn2.p', '/a'), isTrue);
    expect(PreviewCard.concerns('/ab.sbn2.p', '/a'), isFalse);
    expect(PreviewCard.concerns('/a.sbn2.0', '/a'), isFalse);
  });

  testGoldens('going home and back keeps the tab bar where it is', (
    tester,
  ) async {
    FlavorConfig.setup();
    setupMockPathProvider();
    setupMockPrinting();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    stows.gnOpenTabs.value = [];
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
      }
    }

    final home = find.byKey(const Key('gn-home'));

    await tester.pumpWidget(TranslationProvider(child: const App()));
    await settle();
    // nothing is open yet, so there are no tabs
    expect(home, findsNothing);

    await tester.tap(find.byKey(const Key('gn-new')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nota rápida'));
    await settle();

    final editor = tester.state<EditorState>(find.byType(Editor));
    addTearDown(editor.cancelAutosaveAndMarkSaved);
    final note = stows.gnOpenTabs.value.single;
    final tab = find.byKey(Key('gn-tab-$note'));
    final homeAt = tester.getRect(home), tabAt = tester.getRect(tab);

    // half way there nothing has moved
    await tester.tap(home);
    await tester.pump();
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    for (final element in home.evaluate()) {
      expect(
        tester.getRect(find.byElementPredicate((e) => e == element)),
        homeAt,
      );
    }
    await settle();

    expect(find.byType(Editor), findsNothing);
    expect(tester.getRect(home), homeAt);
    expect(tester.getRect(tab), tabAt);

    await tester.tap(tab);
    await settle();

    expect(find.byType(Editor), findsOneWidget);
    expect(tester.getRect(home), homeAt);
    expect(tester.getRect(tab), tabAt);
    tester.state<EditorState>(find.byType(Editor)).cancelAutosaveAndMarkSaved();
  });
}
