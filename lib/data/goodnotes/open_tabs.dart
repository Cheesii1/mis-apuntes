import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/pages/editor/editor.dart';

/// The documents shown as tabs above the editor, oldest first.
abstract class GnOpenTabs {
  static const max = 6;

  static List<String> get paths => stows.gnOpenTabs.value;

  /// Notes opened and never written on, so without a file yet.
  static final blank = <String>{};

  /// Whether the document of a tab has been deleted.
  static bool isGone(String path) =>
      !blank.contains(path) &&
      !FileManager.doesFileExist(path + Editor.extension);

  static void open(String path) {
    if (paths.contains(path)) return;
    final all = [...paths, path];
    stows.gnOpenTabs.value = all.sublist(
      all.length > max ? all.length - max : 0,
    );
  }

  static void rename(String from, String to) {
    if (blank.remove(from)) blank.add(to);
    stows.gnOpenTabs.value = [
      for (final path in paths) path == from ? to : path,
    ];
  }

  /// Keeps the tabs of the documents inside a folder that moved.
  static void moveFolder(String from, String to) {
    String moved(String path) =>
        path.startsWith('$from/') ? to + path.substring(from.length) : path;
    final unwritten = blank.map(moved).toList();
    blank
      ..clear()
      ..addAll(unwritten);
    stows.gnOpenTabs.value = paths.map(moved).toList();
  }

  /// Returns the tab to show instead, if any is left.
  static String? close(String path) {
    final index = paths.indexOf(path);
    final rest = [...paths]..remove(path);
    blank.remove(path);
    stows.gnOpenTabs.value = rest;
    if (rest.isEmpty) return null;
    return rest[index.clamp(0, rest.length - 1)];
  }
}
