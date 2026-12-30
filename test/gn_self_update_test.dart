import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saber/data/goodnotes/self_update.dart';

void main() {
  String release(String tag, [List<String> files = const []]) => jsonEncode({
    'tag_name': tag,
    'body': 'Cosas nuevas',
    'assets': [
      for (final name in files)
        {'name': name, 'browser_download_url': 'https://example.com/$name'},
    ],
  });

  const files = ['MisApuntes.apk', 'MisApuntesSetup.exe'];

  group('reading a release', () {
    test('picks the installer of the platform', () {
      final android = GnSelfUpdate.parse(
        release('build-139004', files),
        .android,
      );
      expect(android!.build, 139004);
      expect(android.url, 'https://example.com/MisApuntes.apk');
      expect(android.notes, 'Cosas nuevas');

      final windows = GnSelfUpdate.parse(
        release('build-139004', files),
        .windows,
      );
      expect(windows!.url, 'https://example.com/MisApuntesSetup.exe');
    });

    test('ignores releases it cannot use', () {
      expect(GnSelfUpdate.parse(release('v1.0', files), .android), isNull);
      expect(GnSelfUpdate.parse(release('build-139004'), .android), isNull);
      expect(GnSelfUpdate.parse(release('build-139004', files), .iOS), isNull);
      expect(GnSelfUpdate.parse('{"message": "Not Found"}', .android), isNull);
      expect(GnSelfUpdate.parse('<html>', .android), isNull);
    });
  });

  group('looking for an update', () {
    MockClient server(String body, [int status = 200]) =>
        MockClient((request) async => http.Response(body, status));

    Future<GnRelease?> check(MockClient client, int installed) =>
        GnSelfUpdate.check(
          client: client,
          installed: installed,
          platform: TargetPlatform.windows,
        );

    test('offers only a newer build', () async {
      final client = server(release('build-139004', files));
      expect((await check(client, 139003))?.build, 139004);
      expect(await check(client, 139004), isNull);
      expect(await check(client, 139005), isNull);
    });

    test('stays quiet in builds without a number and when offline', () async {
      expect(await check(server(release('build-139004', files)), 0), isNull);
      expect(await check(server('boom', 500), 139003), isNull);
      final offline = MockClient((request) => throw http.ClientException('x'));
      expect(await check(offline, 139003), isNull);
    });
  });
}
