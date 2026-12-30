import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/nextcloud/nc_login_step.dart';
import 'package:saber/components/settings/app_info.dart';
import 'package:saber/data/app_name.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/nextcloud/nextcloud_client_extension.dart';
import 'package:saber/i18n/strings.g.dart';

/// The old name only stays in the license notice, which the license requires,
/// and in the name of the folder where the notes are.
final _allowed = RegExp(r'''Copyright|©|["'“”«»„「」]Saber["'“”«»„「」]''');

String _read(String path) => File(path).readAsStringSync();

void main() {
  setUpAll(FlavorConfig.setup);

  test('no translation shows the old name', () {
    final left = [
      for (final file in Directory('lib/i18n').listSync().whereType<File>())
        if (file.path.endsWith('.i18n.yaml'))
          for (final line in file.readAsLinesSync())
            if (line.contains('Saber') && !_allowed.hasMatch(line))
              '${file.path}: ${line.trim()}',
    ];
    expect(left, isEmpty);
  });

  test('the built translations use the new name', () async {
    expect(appName, 'Borrón');
    for (final locale in AppLocale.values) {
      final strings = await locale.build();
      expect(strings.home.welcome, isNot(contains('Saber')), reason: '$locale');
      expect(strings.sentry.consent.title, isNot(contains('Saber')));
    }
    expect((await AppLocale.es.build()).home.welcome, contains('Borrón'));
  });

  test('the system shows the new name, and the settings are kept', () {
    expect(
      _read('android/app/src/main/AndroidManifest.xml'),
      contains('android:label="Borrón"'),
    );
    expect(_read('windows/runner/main.cpp'), contains(r'L"Borr\u00f3n"'));

    final resources = _read('windows/runner/Runner.rc');
    expect(resources, contains('"FileDescription", "Borrón"'));
    expect(resources, isNot(contains('Saber')));
    // Windows keeps the settings in a folder named after these two: changing
    // them would lose the login, the pens and the open tabs
    expect(resources, contains('"ProductName", "Mis apuntes"'));
    expect(resources, contains('"CompanyName", "com.misapuntes"'));

    final installer = _read('installers/mis_apuntes.iss');
    expect(File('installers/mis_apuntes.iss').readAsBytesSync().take(3), [
      0xEF,
      0xBB,
      0xBF,
    ], reason: 'without the BOM the installer garbles the accent');
    expect(installer, contains('#define MyAppName "Borrón"'));
    // installed versions look for this file name to update themselves
    expect(installer, contains('OutputBaseFilename=MisApuntesSetup'));
    expect(installer, contains(r'{autoprograms}\Mis apuntes.lnk'));
  });

  test('links and requests are ours', () {
    expect('${AppInfo.licenseUrl}', contains('Cheesii1/mis-apuntes'));
    expect('${AppInfo.releasesUrl}', contains('Cheesii1/mis-apuntes'));
    final agent = NextcloudClientExtension.userAgent;
    expect(agent, startsWith('Borron/'));
    expect(agent.codeUnits, everyElement(lessThan(128)));
  });

  testWidgets('the login only asks for your own server', (tester) async {
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(body: NcLoginStep(recheckCurrentStep: () {})),
        ),
      ),
    );

    expect(find.textContaining('Saber'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });
}
