import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/pages/editor/editor.dart';

void main() {
  EditorPage roundTrip(EditorPage page) => EditorPage.fromJson(
    page.toJson(OrderedAssetCache()),
    inlineAssets: null,
    readOnly: false,
    fileVersion: EditorCoreInfo.sbnVersion,
    sbnPath: '/note',
    assetCache: AssetCache(),
  );

  test('a page keeps its bookmark and its outline title', () {
    final back = roundTrip(
      EditorPage(bookmarked: true, outlineTitle: 'Tema 1'),
    );

    expect(back.bookmarked, isTrue);
    expect(back.outlineTitle, 'Tema 1');
  });

  test('a page without marks writes nothing extra', () {
    final json = EditorPage().toJson(OrderedAssetCache());

    expect(json.keys, ['w', 'h']);
    expect(roundTrip(EditorPage()).bookmarked, isFalse);
  });

  test('a marked blank page is not thrown away', () {
    expect(EditorPage().isDisposable, isTrue);
    expect(EditorPage(bookmarked: true).isDisposable, isFalse);
    expect(EditorPage(outlineTitle: 'Tema 2').isDisposable, isFalse);
  });

  group('the current page is the one most in view', () {
    // each page is 16 of gap and then its height
    final pages = [
      for (var i = 0; i < 3; i++) EditorPage(size: const Size(100, 200)),
    ];
    int at(double top) => EditorState.getMostVisiblePage(
      viewTop: top,
      viewBottom: top + 300,
      screenWidth: 100,
      pages: pages,
    );

    test('at the start it is the first', () => expect(at(0), 0));

    test(
      'just after going to a page, with the end of the one before above',
      () {
        expect(at(216 - 50), 1);
      },
    );

    test('past the end it is the last', () => expect(at(5000), 2));
  });
}
