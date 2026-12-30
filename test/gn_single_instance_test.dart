import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saber/data/goodnotes/single_instance.dart';

/// A free port for each test.
Future<int> freePort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

void main() {
  tearDown(GnSingleInstance.stop);

  test('a second copy hands its files to the first one and closes', () async {
    final port = await freePort();
    final received = <List<String>>[];
    final arrived = Completer<void>();

    expect(
      await GnSingleInstance.start(
        [],
        port: port,
        onFiles: (files) {
          received.add(files);
          arrived.complete();
        },
      ),
      true,
    );
    const file = r'C:\Users\carlo\Mis PDF\señales – tema 3.pdf';
    expect(
      await GnSingleInstance.start([file], port: port, onFiles: (_) {}),
      false,
    );
    await arrived.future.timeout(const Duration(seconds: 2));
    expect(received, [
      [file],
    ]);
  });

  test('waits for a first copy that is busy', () async {
    final port = await freePort();
    final busy = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
    addTearDown(busy.close);
    busy.listen((socket) async {
      socket.listen((_) {});
      await Future<void>.delayed(const Duration(seconds: 2));
      socket.writeln('borron ${Platform.environment['USERNAME'] ?? ''}'.trim());
    });

    expect(
      await GnSingleInstance.start(['a.pdf'], port: port, onFiles: (_) {}),
      false,
    );
  });

  test('starts anyway if something else is on the port', () async {
    final port = await freePort();
    // answers nothing, like a program that isn't this app
    final other = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
    final connections = <Socket>[];
    other.listen(connections.add);
    addTearDown(() async {
      for (final connection in connections) {
        connection.destroy();
      }
      await other.close();
    });

    expect(
      await GnSingleInstance.start(['a.pdf'], port: port, onFiles: (_) {}),
      true,
    );
  });
}
