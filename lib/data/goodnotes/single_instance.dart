import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';

/// Windows starts a new copy of the app for every file opened with it. Only the
/// first copy stays, as two would write over each other's notes: the others
/// hand it their files and close.
abstract class GnSingleInstance {
  static const defaultPort = 47631;

  /// The first copy may take a while to answer, for example while starting.
  static const _patience = Duration(seconds: 6);

  static final _log = Logger('GnSingleInstance');
  static ServerSocket? _server;

  /// Tells this app's copies of the same user from anything else on the port.
  static final _greeting = 'borron ${Platform.environment['USERNAME'] ?? ''}'
      .trim();

  /// False if another copy took the [files], so this one should close.
  static Future<bool> start(
    List<String> files, {
    required void Function(List<String> files) onFiles,
    int port = defaultPort,
  }) async {
    // listening first costs nothing when no other copy is open
    try {
      final server = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        port,
      );
      _server = server;
      server.listen((socket) => _receive(socket, onFiles));
    } on SocketException catch (e) {
      if (await _handOver(files, port)) return false;
      _log.warning('Could not listen for other copies: $e');
    }
    return true;
  }

  static Future<void> stop() async {
    await _server?.close();
    _server = null;
  }

  static Stream<String> _lines(Socket socket) => socket
      .cast<List<int>>()
      .transform(utf8.decoder)
      .transform(const LineSplitter());

  static Future<bool> _handOver(List<String> files, int port) async {
    Socket? socket;
    try {
      socket = await Socket.connect(
        InternetAddress.loopbackIPv4,
        port,
        timeout: _patience,
      );
      final greeting = await _lines(socket).first.timeout(_patience);
      if (greeting != _greeting) return false;
      socket.writeln(jsonEncode(files));
      await socket.flush();
      await socket.close();
      return true;
    } catch (e) {
      // nothing there, or not this app
      return false;
    } finally {
      socket?.destroy();
    }
  }

  static Future<void> _receive(
    Socket socket,
    void Function(List<String>) onFiles,
  ) async {
    try {
      socket.writeln(_greeting);
      final line = await _lines(socket).first.timeout(_patience);
      onFiles((jsonDecode(line) as List).cast<String>());
    } catch (e) {
      _log.info('Ignored a connection: $e');
    } finally {
      socket.destroy();
    }
  }
}
