import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:saber/components/goodnotes/gn_save_to_dialog.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/goodnotes/open_tabs.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/routes.dart';
import 'package:saber/pages/editor/editor.dart';

/// The note to show for an opened file, with the PDF to import into it if it
/// is new.
typedef GnDocument = ({String path, String? pdfPath});

/// Opens the files that Android or Windows hand to the app.
abstract class GnOpenDocument {
  static final _log = Logger('GnOpenDocument');

  static String routeOf(GnDocument document) => switch (document.pdfPath) {
    null => RoutePaths.editFilePath(document.path),
    final pdf => RoutePaths.editImportPdf(document.path, pdf),
  };

  static final _ready = Completer<void>();

  /// Call once the app can show screens. Files opened before wait for this.
  static void ready() {
    if (!_ready.isCompleted) _ready.complete();
  }

  static GoRouter? router;
  static Future<void> _queue = Future.value();

  /// Shows [filePath], in place of the document on screen if there is one.
  /// Several files are opened one after another.
  static Future<void> open(String filePath) => _queue = _queue
      .then((_) => _show(filePath))
      .catchError((Object e, StackTrace st) {
        _log.severe('Failed to open $filePath: $e', e, st);
      });

  static Future<void> _show(String filePath) async {
    await _ready.future;
    final document = await resolve(filePath, chooseFolder: _askFolder);
    if (document == null) return;

    final editor = EditorState.onScreen;
    if (editor != null) {
      await editor.showDocument(document);
    } else {
      // completes when the editor is closed, so don't wait for it
      unawaited(router?.push(routeOf(document)));
      await SchedulerBinding.instance.endOfFrame;
    }
  }

  static Future<String?> _askFolder(String name) async {
    final context = router?.routerDelegate.navigatorKey.currentContext;
    // with no screen to ask on, it goes to the top of the library
    if (context == null || !context.mounted) return '/';
    return showGnSaveToDialog(context, name: name);
  }

  /// Which note shows [filePath]: the file itself if it is in the library,
  /// else the note made from it the first time it was opened.
  ///
  /// A document that is new is kept in the folder, ending in `/`, that
  /// [chooseFolder] gives for its name. Null if it gives none, or if the file
  /// can't be opened.
  static Future<GnDocument?> resolve(
    String filePath, {
    Future<String?> Function(String name)? chooseFolder,
  }) async {
    final file = File(filePath);
    if (!file.existsSync()) return null;

    var extension = p.extension(filePath).toLowerCase();
    var isNote =
        extension == Editor.extension || extension == Editor.extensionOldJson;
    // some apps hand over a PDF under a name without .pdf
    final isPdf = !isNote && (extension == '.pdf' || await _looksLikePdf(file));
    if (extension.isEmpty && !isPdf) {
      extension = Editor.extension;
      isNote = true;
    }
    if (!isNote && !isPdf && extension != '.sba') {
      _log.warning('Unsupported file type: $extension');
      return null;
    }

    if (isNote) {
      final inside = _inLibrary(filePath);
      if (inside != null) return (path: inside, pdfPath: null);
    }

    await stows.gnOpenedDocuments.waitUntilRead();
    final key = await _fingerprint(file);
    final known = _noteOf(key);
    if (known != null && _exists(known)) return (path: known, pdfPath: null);

    if (isPdf && !Editor.canRasterPdf) return null;
    // some apps hand over a PDF under a name without .pdf
    final name = isPdf && extension != '.pdf'
        ? p.basename(filePath)
        : p.basenameWithoutExtension(filePath);
    final folder = chooseFolder == null ? '/' : await chooseFolder(name);
    if (folder == null) return null;

    if (isPdf) {
      final path = await _freeName('$folder$name');
      _remember(key, path);
      return (path: path, pdfPath: filePath);
    }

    final path = await FileManager.importFile(
      filePath,
      folder,
      extension: extension,
    );
    if (path == null) return null;
    _remember(key, path);
    return (path: path, pdfPath: null);
  }

  static bool _exists(String path) =>
      FileManager.doesFileExist(path + Editor.extension) ||
      FileManager.doesFileExist(path + Editor.extensionOldJson) ||
      GnOpenTabs.blank.contains(path);

  /// A path for a new note that no other has, saved or not.
  static Future<String> _freeName(String wanted) async {
    bool taken(String path) =>
        GnOpenTabs.paths.contains(path) ||
        _entries.any(
          (entry) => entry.substring(entry.indexOf(' ') + 1) == path,
        );
    var path = await FileManager.suffixFilePathToMakeItUnique(wanted);
    for (var i = 2; taken(path); i++) {
      path = await FileManager.suffixFilePathToMakeItUnique('$wanted ($i)');
    }
    return path;
  }

  static Future<bool> _looksLikePdf(File file) async {
    final start = await file
        .openRead(0, 4)
        .fold(<int>[], (all, bytes) => all..addAll(bytes));
    return String.fromCharCodes(start) == '%PDF';
  }

  /// The path of a note of the library, or null if [filePath] is outside it.
  static String? _inLibrary(String filePath) {
    // the library or the file may be reached through links
    String real(String path) {
      try {
        return File(path).resolveSymbolicLinksSync();
      } on FileSystemException {
        return p.absolute(path);
      }
    }

    final root = real(FileManager.documentsDirectory);
    final file = real(filePath);
    if (!p.isWithin(root, file)) return null;
    final relative = p.withoutExtension(p.relative(file, from: root));
    return '/${p.split(relative).join('/')}';
  }

  /// Tells files apart by their content, as each app hands over its own copy.
  static Future<String> _fingerprint(File file) async {
    const chunk = 64 * 1024;
    final length = await file.length();
    final handle = await file.open();
    try {
      final bytes = BytesBuilder()..add(await handle.read(chunk));
      if (length > chunk) {
        await handle.setPosition(length - chunk);
        bytes.add(await handle.read(chunk));
      }
      return '$length-${md5.convert(bytes.takeBytes())}';
    } finally {
      await handle.close();
    }
  }

  // each entry of the list is "fingerprint path"

  static List<String> get _entries => stows.gnOpenedDocuments.value;

  static String? _noteOf(String key) {
    for (final entry in _entries) {
      if (entry.startsWith('$key ')) return entry.substring(key.length + 1);
    }
    return null;
  }

  static const _maxRemembered = 500;

  static void _remember(String key, String path) {
    final entries = [
      for (final entry in _entries)
        if (!entry.startsWith('$key ')) entry,
      '$key $path',
    ];
    stows.gnOpenedDocuments.value = entries.length > _maxRemembered
        ? entries.sublist(entries.length - _maxRemembered)
        : entries;
  }

  static void rename(String from, String to) =>
      _update((path) => path == from ? to : path);

  /// Keeps track of the notes inside a folder that moved.
  static void moveFolder(String from, String to) => _update(
    (path) =>
        path.startsWith('$from/') ? to + path.substring(from.length) : path,
  );

  /// Forgets a deleted note, so another with its name isn't mistaken for it.
  static void forget(String path) =>
      _update((other) => other == path ? null : other);

  static void _update(String? Function(String path) change) {
    var changed = false;
    final entries = <String>[];
    for (final entry in _entries) {
      final space = entry.indexOf(' ');
      final path = entry.substring(space + 1);
      final next = change(path);
      changed |= next != path;
      if (next != null) entries.add('${entry.substring(0, space)} $next');
    }
    if (changed) stows.gnOpenedDocuments.value = entries;
  }
}
