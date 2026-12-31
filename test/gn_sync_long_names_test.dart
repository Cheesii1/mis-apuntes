import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/nextcloud/saber_syncer.dart';
import 'package:saber/data/prefs.dart';

import 'utils/fake_nextcloud.dart';
import 'utils/test_mock_channel_handlers.dart';

/// Longer than 111 bytes, so its encrypted name is too long for a file.
const longPath =
    '/2º año/Matemáticas 3/Entregable 2 de ecuaciones diferenciales/'
    'Entregable 2 de ecuaciones diferenciales - resuelto y corregido del '
    'todo por mi grupo.sbn2';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // talk to the server on this machine
  FlavorConfig.setup();
  setupMockPathProvider();

  late FakeNextcloud server;
  late Directory library;
  const sync = SaberSyncInterface();

  setUp(() async {
    server = await FakeNextcloud.start();
    library = Directory.systemTemp.createTempSync('gn-sync');
    final documents = '${library.path}/Saber';
    Directory(documents).createSync();
    await FileManager.init(
      documentsDirectory: documents,
      shouldWatchRootDirectory: false,
    );
    stows.url.value = server.url;
    stows.username.value = 'carlos';
    stows.ncPassword.value = 'password';
    stows.encPassword.value = 'secret';
    stows.key.value = 'a2tra2tra2tra2tra2tra2tra2tra2tra2tra2tra2s=';
    stows.iv.value = 'aXZpdml2aXZpdml2aXZpdg==';
    stows.fileSyncResyncEverythingDate.value = DateTime.utc(2000);
    stows.fileSyncAlreadyDeleted.value = {};
    SaberSyncInterface.forgetRemote();
  });

  tearDown(() async {
    await server.stop();
    library.deleteSync(recursive: true);
  });

  File note(String path, [String content = 'apuntes']) =>
      FileManager.getFile(path)
        ..createSync(recursive: true)
        ..writeAsStringSync(content);

  Future<SaberSyncFile> upload(File file) async {
    final syncFile = await sync.getSyncFileFromLocalFile(file);
    await sync.uploadRemoteFile(syncFile, await sync.readLocalFile(syncFile));
    return syncFile;
  }

  /// What another device sees when it starts.
  Future<List<SaberSyncFile>> onAnotherDevice() async {
    SaberSyncInterface.forgetRemote();
    return sync.findRemoteChanges();
  }

  test('a note with a long path gets to the server and back', () async {
    final file = note(longPath);
    await upload(file);
    expect(server.files, hasLength(1));
    expect(
      server.files.keys.single.split('/').map((n) => n.length),
      everyElement(lessThanOrEqualTo(250)),
    );

    file.deleteSync();
    final found = (await onAnotherDevice()).single;
    expect(found.relativeLocalPath, longPath);
    await sync.writeLocalFile(
      found,
      await sync.downloadRemoteFile(found),
      awaitWrite: true,
    );
    expect(file.readAsStringSync(), 'apuntes');
  });

  test('every length of path works', () async {
    final sent = <String>{};
    for (final length in [20, 111, 112, 196, 207, 208, 400, 700]) {
      final folder = 'x' * 90;
      var path = '/';
      while (path.length + folder.length + 1 < length - 5) {
        path += '$folder/';
      }
      path += '${'n' * (length - path.length - 5)}.sbn2';
      expect(path, hasLength(length));
      sent.add(path);
      await upload(note(path, '$length'));
    }
    expect(await onAnotherDevice(), isEmpty, reason: 'they are all here');

    SaberSyncInterface.forgetRemote();
    final remote = await SaberSyncInterface.findRemoteFiles();
    expect(remote, hasLength(sent.length));
    final read = <String>{
      for (final file in remote)
        (await sync.getSyncFileFromRemoteFile(file)).relativeLocalPath,
    };
    expect(read, sent);
  });

  test('a short path keeps the name it always had', () async {
    final syncFile = await upload(note('/Tema 1.sbn2'));
    expect(syncFile.remotePath, matches(RegExp(r'^Saber/[0-9a-f]{32}\.sbe$')));
    expect(server.folders, {'Saber'});
  });

  test('deleting a note with a long path reaches the server', () async {
    final file = note(longPath);
    await upload(file);
    file.deleteSync();
    await upload(file);
    expect(server.files.values.single.bytes, isEmpty);
  });

  test('nothing is uploaded again the next time', () async {
    final short = note('/corta.sbn2');
    final long = note(longPath);
    for (final file in [short, long]) {
      // the server keeps whole seconds
      file.setLastModifiedSync(DateTime.utc(2026, 12, 30, 10, 0, 0, 789));
      await upload(file);
    }
    SaberSyncInterface.forgetRemote();
    expect(await sync.findRemoteChanges(), isEmpty);
    expect(await sync.findLocalChanges(), isEmpty);
  });

  test('after asking to send everything, it is sent once', () async {
    final file = note('/corta.sbn2')
      ..setLastModifiedSync(DateTime.utc(2026, 12, 1));
    await upload(file);
    // as the button in the settings does
    stows.fileSyncResyncEverythingDate.value = DateTime.utc(
      2026,
      12,
      30,
      12,
      0,
      0,
      456,
    );
    SaberSyncInterface.forgetRemote();
    await sync.findRemoteChanges();
    final again = await sync.findLocalChanges();
    expect(again.map((f) => f.relativeLocalPath), ['/corta.sbn2']);
    await upload(file);

    SaberSyncInterface.forgetRemote();
    await sync.findRemoteChanges();
    expect(await sync.findLocalChanges(), isEmpty);
  });
}
