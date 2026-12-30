import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_sticker_panel.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/goodnotes/sticker_store.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  testWidgets('every built-in sticker is bundled', (tester) async {
    for (final sticker in GnSticker.builtIn) {
      final data = await rootBundle.load(sticker.asset!);
      expect(data.lengthInBytes, greaterThan(500), reason: sticker.asset);
    }
  });

  testWidgets('own stickers can be kept and removed', (tester) async {
    setupMockPathProvider();
    await tester.runAsync(() async {
      for (final file in await GnStickerStore.list()) {
        await GnStickerStore.remove(file);
      }
      final file = await GnStickerStore.add(
        Uint8List.fromList([1, 2, 3]),
        '.png',
      );
      expect((await GnStickerStore.list()).map((f) => f.path), [file.path]);
      await GnStickerStore.remove(file);
      expect(await GnStickerStore.list(), isEmpty);
    });
  });

  testGoldens('a tapped sticker lands on the page as an image', (tester) async {
    setupMockPathProvider();
    setupMockPrinting();
    FlavorConfig.setup();
    await tester.runAsync(FileManager.init);
    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.androidTablet.device,
          home: Editor(),
        ),
      ),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pump();

    // stickers live in the "more" menu
    await tester.tap(find.byKey(const Key('gn-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gn-tool-sticker')));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }
    expect(find.byType(GnStickerPanel), findsOneWidget);
    await tester.tap(find.byKey(const Key('gn-sticker-estrella')));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }

    final page = state.coreInfo.pages.first;
    expect(page.images, hasLength(1));
    final rect = page.images.single.dstRect;
    expect(rect.size, const Size(200, 200));
    expect((Offset.zero & page.size).contains(rect.center), isTrue);
    // the page is centered, so the middle of the screen is its middle
    expect(rect.center.dx, closeTo(page.size.width / 2, 1));

    state.cancelAutosaveAndMarkSaved();
    // images are unloaded a few seconds after leaving the screen
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
