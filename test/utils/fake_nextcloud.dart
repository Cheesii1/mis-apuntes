import 'dart:io';
import 'dart:typed_data';

/// A stand-in for the WebDAV of Nextcloud. Like the real one, it takes no name
/// longer than 250 characters and no file whose folder is missing.
class FakeNextcloud {
  new _(this._server);

  final HttpServer _server;

  /// Contents and date, in whole seconds, by path such as `Saber/x.sbe`.
  final files = <String, ({Uint8List bytes, DateTime modified})>{};
  final folders = <String>{'Saber'};

  /// Every file sent, in order.
  final uploads = <String>[];

  String get url => 'http://${_server.address.host}:${_server.port}';

  static Future<FakeNextcloud> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = FakeNextcloud._(server);
    server.listen(fake._handle);
    return fake;
  }

  Future<void> stop() => _server.close(force: true);

  static const _prefix = 'remote.php/webdav';

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.pathSegments
        .where((s) => s.isNotEmpty)
        .skip(2)
        .join('/');
    final body = await request.fold(
      BytesBuilder(),
      (all, bytes) => all..add(bytes),
    );
    final response = request.response;
    final tooLong = path.split('/').any((name) => name.length > 250);
    final hasParent = folders.contains(
      path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '',
    );

    switch (request.method) {
      case 'PROPFIND':
        _list(response, path, deep: request.headers.value('depth') != '0');
      case 'MKCOL':
        if (tooLong) {
          response.statusCode = HttpStatus.badRequest;
        } else if (folders.contains(path)) {
          response.statusCode = HttpStatus.methodNotAllowed;
        } else if (!hasParent) {
          response.statusCode = HttpStatus.conflict;
        } else {
          folders.add(path);
          response.statusCode = HttpStatus.created;
        }
      case 'PUT':
        if (tooLong) {
          response.statusCode = HttpStatus.badRequest;
        } else if (!hasParent) {
          response.statusCode = HttpStatus.conflict;
        } else {
          final seconds = int.tryParse(
            request.headers.value('x-oc-mtime') ?? '',
          );
          final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
          files[path] = (
            bytes: body.takeBytes(),
            modified: DateTime.fromMillisecondsSinceEpoch(
              (seconds ?? now) * 1000,
              isUtc: true,
            ),
          );
          uploads.add(path);
          response.statusCode = HttpStatus.created;
        }
      case 'GET':
        if (files[path] case final file?) {
          response.add(file.bytes);
        } else {
          response.statusCode = HttpStatus.notFound;
        }
      default:
        response.statusCode = HttpStatus.notImplemented;
    }
    await response.close();
  }

  /// The entry of [path] and, if it is a folder, of what is directly in it.
  void _list(HttpResponse response, String path, {required bool deep}) {
    bool isChild(String other) =>
        other.startsWith('$path/') &&
        !other.substring(path.length + 1).contains('/');

    final entries = <String>[];
    if (folders.contains(path)) {
      entries.add(_entry('$path/'));
      if (deep) {
        entries.addAll(folders.where(isChild).map((f) => _entry('$f/')));
        entries.addAll(files.keys.where(isChild).map(_entry));
      }
    } else if (files.containsKey(path)) {
      entries.add(_entry(path));
    } else {
      response.statusCode = HttpStatus.notFound;
      return;
    }
    response
      ..statusCode = 207
      ..headers.contentType = ContentType('application', 'xml')
      ..write(
        '<?xml version="1.0"?><d:multistatus xmlns:d="DAV:">'
        '${entries.join()}</d:multistatus>',
      );
  }

  String _entry(String path) {
    final file = files[path];
    final props = file == null
        ? ''
        : '<d:getlastmodified>${HttpDate.format(file.modified)}'
              '</d:getlastmodified>'
              '<d:getcontentlength>${file.bytes.length}</d:getcontentlength>';
    return '<d:response><d:href>/$_prefix/$path</d:href><d:propstat>'
        '<d:prop>$props</d:prop><d:status>HTTP/1.1 200 OK</d:status>'
        '</d:propstat></d:response>';
  }
}
