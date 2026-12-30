import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_update_button.dart';
import 'package:saber/components/goodnotes/gn_update_dialog.dart';
import 'package:saber/data/goodnotes/self_update.dart';

void main() {
  Future<void> tap(
    WidgetTester tester,
    Future<GnRelease?> Function() lookForNewer,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GnUpdateButton(lookForNewer: lookForNewer)),
      ),
    );
    await tester.tap(find.text('Buscar actualizaciones'));
    await tester.pumpAndSettle();
  }

  testWidgets('says when there is nothing newer', (tester) async {
    await tap(tester, () async => null);

    expect(find.text('Ya tienes la última versión.'), findsOneWidget);
  });

  testWidgets('says when it could not look', (tester) async {
    await tap(tester, () async => throw Exception('offline'));

    expect(find.textContaining('No se pudo comprobar'), findsOneWidget);
  });

  testWidgets('offers a newer version', (tester) async {
    await tap(
      tester,
      () async => const GnRelease(build: 2, url: 'x', notes: 'Cosas nuevas'),
    );

    expect(find.byType(GnUpdateDialog), findsOneWidget);
    expect(find.text('Cosas nuevas'), findsOneWidget);
  });
}
