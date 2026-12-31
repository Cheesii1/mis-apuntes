import 'dart:convert';
import 'dart:io';

import 'package:bson/bson.dart';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/prefs.dart';

enum GnTrashKind { note, folder, page }

/// One thing that was deleted and can still come back.
class GnTrashEntry {
  const new _({
    required this.directory,
    required this.kind,
    required this.path,
    required this.deletedAt,
    this.page,
  });

  /// Where it is kept.
  final Directory directory;
  final GnTrashKind kind;

  /// Where it was, like `/folder/name`, without extension.
  /// For a page, the note it was in.
  final String path;
  final DateTime deletedAt;

  /// For a page, where it was in its note, from 0.
  final int? page;

  String get name => p.posix.basename(path);

  /// The whole days left before it is gone for good.
  int daysLeft(DateTime now) =>
      (deletedAt.add(GnTrash.keep).difference(now).inHours + 1) ~/ 24;

  Directory get _content => Directory('${directory.path}/contenido');

  bool get _hasNote =>
      File('${_content.path}/nota.sbn2').existsSync() ||
      File('${_content.path}/nota.sbn').existsSync();
}

/// Deleted notes, folders and pages, kept for [keep].
///
/// It is only on this device: it is not among the notes, so it is not synced.
abstract class GnTrash {
  static const keep = Duration(days: 30);

  /// The files of one note are deleted one by one, and sync may bring the
  /// deletions far apart. Within this time they are the same note.
  static const _together = Duration(minutes: 10);

  static final _log = Logger('GnTrash');

  /// The clock, changed by tests.
  static DateTime Function() now = DateTime.now;

  /// A note, or one of the files that go with it.
  static final _noteFile = RegExp(r'^(.*)(\.sbn2?)(\.(?:\d+|p))?$');

  static Future<Directory?> _root() async {
    try {
      final support = await getApplicationSupportDirectory();
      return Directory('${support.path}/papelera');
    } catch (e) {
      // there is nowhere to keep anything
      _log.warning('No folder for the trash: $e');
      return null;
    }
  }

  /// Everything that is kept, newest first.
  static List<GnTrashEntry> _entries(Directory root) {
    if (!root.existsSync()) return [];
    final entries = <GnTrashEntry>[];
    for (final directory in root.listSync().whereType<Directory>()) {
      try {
        final info = jsonDecode(
          File('${directory.path}/info.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        entries.add(
          GnTrashEntry._(
            directory: directory,
            kind: GnTrashKind.values.byName(info['kind'] as String),
            path: info['path'] as String,
            deletedAt: DateTime.fromMillisecondsSinceEpoch(info['at'] as int),
            page: info['page'] as int?,
          ),
        );
      } catch (e) {
        _log.warning('Unreadable entry in the trash: $directory: $e');
      }
    }
    return entries..sort((a, b) {
      final byTime = b.deletedAt.compareTo(a.deletedAt);
      return byTime != 0
          ? byTime
          : b.directory.path.compareTo(a.directory.path);
    });
  }

  static var _count = 0;

  static GnTrashEntry _create(
    Directory root,
    GnTrashKind kind,
    String path, {
    int? page,
  }) {
    final at = now();
    final directory = Directory(
      '${root.path}/${at.millisecondsSinceEpoch}-${_count++}',
    );
    Directory('${directory.path}/contenido').createSync(recursive: true);
    File('${directory.path}/info.json').writeAsStringSync(
      jsonEncode({
        'kind': kind.name,
        'path': path,
        'at': at.millisecondsSinceEpoch,
        'page': ?page,
      }),
    );
    return GnTrashEntry._(
      directory: directory,
      kind: kind,
      path: path,
      deletedAt: at,
      page: page,
    );
  }

  /// Keeps a copy of [file], which is at [filePath] in the documents and is
  /// about to be deleted. Only notes and the files of notes are kept.
  static Future<void> keepFile(String filePath, File file) async {
    final match = _noteFile.firstMatch(filePath);
    if (match == null) return;
    final root = await _root();
    if (root == null) return;

    final path = match[1]!;
    final suffix = filePath.substring(path.length);
    final at = now();
    var entry = _entries(root)
        .where(
          (entry) =>
              entry.kind == .note &&
              entry.path == path &&
              at.difference(entry.deletedAt) < _together,
        )
        .firstOrNull;
    // a note made and deleted again is another one
    if (match[3] == null && (entry?._hasNote ?? false)) entry = null;
    entry ??= _create(root, .note, path);

    file.copySync('${entry._content.path}/nota$suffix');
  }

  /// Keeps a copy of [folder], which is at [folderPath] in the documents and
  /// is about to be deleted.
  static Future<void> keepFolder(String folderPath, Directory folder) async {
    final root = await _root();
    if (root == null) return;

    final content = _create(root, .folder, folderPath)._content.path;
    for (final entity in folder.listSync(recursive: true)) {
      final target = '$content/${p.relative(entity.path, from: folder.path)}';
      if (entity is Directory) {
        Directory(target).createSync(recursive: true);
      } else if (entity is File) {
        File(target).parent.createSync(recursive: true);
        entity.copySync(target);
      }
    }
  }

  /// Keeps the page at [pageIndex] of [note], which is about to be deleted,
  /// as a note of one page. Blank pages aren't kept.
  ///
  /// The page is read before this returns its future, so [note] can change
  /// straight away.
  static Future<GnTrashEntry?> keepPage(EditorCoreInfo note, int pageIndex) {
    final page = note.pages[pageIndex];
    if (page.isEmpty) return Future.value();

    final assets = OrderedAssetCache();
    final pageJson = page.toJson(assets);
    _setPageIndex(pageJson, 0);
    final bson = BsonCodec.serialize({
      'v': EditorCoreInfo.sbnVersion,
      'ni': note.nextImageId,
      'b': note.backgroundColor?.toARGB32(),
      'p': note.backgroundPattern.name,
      'l': note.lineHeight,
      'lt': note.lineThickness,
      'z': [pageJson],
      'c': 0,
    }).byteList;
    final bytes = Future.wait([
      for (var i = 0; i < assets.length; i++) assets.getBytes(i),
    ]);

    return _keep(.page, note.filePath, bson, bytes, page: pageIndex);
  }

  /// Keeps [note] as it is now, when all of it is about to be rubbed out.
  ///
  /// As [keepPage], it has read the note before this returns its future.
  static Future<GnTrashEntry?> keepNote(EditorCoreInfo note) {
    final (json, assets) = note.toJson();
    final bson = BsonCodec.serialize(json).byteList;
    final bytes = Future.wait([
      for (var i = 0; i < assets.length; i++) assets.getBytes(i),
    ]);
    return _keep(.note, note.filePath, bson, bytes);
  }

  static Future<GnTrashEntry?> _keep(
    GnTrashKind kind,
    String path,
    List<int> bson,
    Future<List<List<int>>> bytes, {
    int? page,
  }) async {
    final assets = await bytes;
    final root = await _root();
    if (root == null) return null;

    final entry = _create(root, kind, path, page: page);
    final content = entry._content.path;
    File('$content/nota.sbn2').writeAsBytesSync(bson);
    for (var i = 0; i < assets.length; i++) {
      File('$content/nota.sbn2.$i').writeAsBytesSync(assets[i]);
    }
    return entry;
  }

  /// What can be recovered, newest first. What is too old goes for good.
  static Future<List<GnTrashEntry>> list() async {
    final root = await _root();
    if (root == null) return [];

    final kept = <GnTrashEntry>[];
    for (final entry in _entries(root)) {
      if (now().difference(entry.deletedAt) >= keep) {
        await destroy(entry);
      } else if (entry.kind != .note || entry._hasNote) {
        // a picture on its own is nothing to show
        kept.add(entry);
      }
    }
    return kept;
  }

  /// Deletes [entry] for good.
  static Future<void> destroy(GnTrashEntry entry) async {
    if (entry.directory.existsSync()) {
      entry.directory.deleteSync(recursive: true);
    }
  }

  /// Deletes everything for good.
  static Future<void> empty() async {
    final root = await _root();
    if (root == null || !root.existsSync()) return;
    root.deleteSync(recursive: true);
  }

  /// Puts [entry] back. What was made since is never replaced.
  static Future<void> restore(GnTrashEntry entry) async {
    if (!entry.directory.existsSync()) return;
    switch (entry.kind) {
      case .note:
        await _restoreNote(entry, entry.path);
      case .folder:
        await _restoreFolder(entry);
      case .page:
        await _restorePage(entry);
    }
    await destroy(entry);
  }

  /// [path], or if [taken], [path] marked as recovered.
  static String _freePath(String path, bool Function(String) taken) {
    var free = path;
    for (var i = 1; taken(free); i++) {
      free = i == 1 ? '$path (recuperado)' : '$path (recuperado $i)';
    }
    return free;
  }

  static Future<void> _write(String filePath, List<int> bytes) async {
    await FileManager.writeFile(filePath, bytes, awaitWrite: true);
    // sync must see it as a new file, not as the one it saw deleted
    if (stows.fileSyncAlreadyDeleted.value.remove(filePath)) {
      stows.fileSyncAlreadyDeleted.notifyListeners();
    }
  }

  static Future<void> _restoreNote(GnTrashEntry entry, String path) async {
    final free = _freePath(
      path,
      (path) =>
          FileManager.doesFileExist('$path.sbn2') ||
          FileManager.doesFileExist('$path.sbn'),
    );
    final files = entry._content.listSync().whereType<File>().toList()
      // the note last, so its pictures are there when it is seen
      ..sort((a, b) => b.path.length.compareTo(a.path.length));
    for (final file in files) {
      final suffix = p.basename(file.path).substring('nota'.length);
      await _write('$free$suffix', file.readAsBytesSync());
    }
  }

  static Future<void> _restoreFolder(GnTrashEntry entry) async {
    final folder = _freePath(
      entry.path,
      (path) =>
          FileManager.isDirectory(path) || FileManager.doesFileExist(path),
    );
    await FileManager.createFolder(folder);
    final content = entry._content.path;
    for (final entity in entry._content.listSync(recursive: true)) {
      final relative = p
          .relative(entity.path, from: content)
          .replaceAll('\\', '/');
      if (entity is Directory) {
        await FileManager.createFolder('$folder/$relative');
      } else if (entity is File) {
        await _write('$folder/$relative', entity.readAsBytesSync());
      }
    }
  }

  static Future<void> _restorePage(GnTrashEntry entry) async {
    final target = FileManager.getFile('${entry.path}.sbn2');
    if (target.existsSync()) {
      final note = _decode(target);
      // notes of old versions keep their pictures inside, leave them be
      if (note['a'] == null && note['z'] is List) {
        return _insertPage(entry, note);
      }
    }
    await _restoreNote(entry, '${entry.path} (página recuperada)');
  }

  static Map<String, dynamic> _decode(File file) =>
      BsonCodec.deserialize(BsonBinary.from(file.readAsBytesSync()));

  /// The pictures of a saved page, its background among them.
  static Iterable<Map> _pictures(Map page) =>
      [...?page['i'] as List?, ?page['b']].whereType<Map>();

  static void _setPageIndex(Map page, int index) {
    for (final Map stroke in page['s'] as List? ?? const []) {
      stroke['i'] = index;
    }
    for (final picture in _pictures(page)) {
      picture['i'] = index;
    }
  }

  static Future<void> _insertPage(
    GnTrashEntry entry,
    Map<String, dynamic> note,
  ) async {
    final content = entry._content.path;
    final page = (_decode(File('$content/nota.sbn2'))['z'] as List).single;

    var nextImageId = note['ni'] as int? ?? 0;
    for (final picture in _pictures(page as Map)) {
      // another picture may have the number by now
      picture['id'] = nextImageId++;
      final asset = picture['a'] as int?;
      if (asset == null) continue;
      picture['a'] = await _addAsset(
        entry.path,
        File('$content/nota.sbn2.$asset').readAsBytesSync(),
      );
    }
    note['ni'] = nextImageId;

    final pages = List.of(note['z'] as List);
    // the blank page at the end stays at the end
    final last = pages.lastOrNull as Map?;
    final blankEnd =
        last != null && !const ['s', 'i', 'q', 'b'].any(last.containsKey);
    final at = entry.page!.clamp(0, pages.length - (blankEnd ? 1 : 0));
    pages.insert(at, page);
    for (var i = 0; i < pages.length; i++) {
      _setPageIndex(pages[i] as Map, i);
    }
    note['z'] = pages;

    await _write('${entry.path}.sbn2', BsonCodec.serialize(note).byteList);
  }

  /// The number of the asset of the note at [path] with [bytes], added to it
  /// if it has none like that.
  static Future<int> _addAsset(String path, Uint8List bytes) async {
    var i = 0;
    for (; FileManager.doesFileExist('$path.sbn2.$i'); i++) {
      final file = FileManager.getFile('$path.sbn2.$i');
      if (file.lengthSync() == bytes.length &&
          listEquals(file.readAsBytesSync(), bytes)) {
        return i;
      }
    }
    await _write('$path.sbn2.$i', bytes);
    return i;
  }
}
