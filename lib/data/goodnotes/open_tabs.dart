import 'package:saber/data/prefs.dart';

/// The documents shown as tabs above the editor, oldest first.
abstract class GnOpenTabs {
  static const max = 6;

  static List<String> get paths => stows.gnOpenTabs.value;

  static void open(String path) {
    if (paths.contains(path)) return;
    final all = [...paths, path];
    stows.gnOpenTabs.value = all.sublist(
      all.length > max ? all.length - max : 0,
    );
  }

  static void rename(String from, String to) {
    stows.gnOpenTabs.value = [
      for (final path in paths) path == from ? to : path,
    ];
  }

  /// Keeps the tabs of the documents inside a folder that moved.
  static void moveFolder(String from, String to) {
    stows.gnOpenTabs.value = [
      for (final path in paths)
        path.startsWith('$from/') ? to + path.substring(from.length) : path,
    ];
  }

  /// Returns the tab to show instead, if any is left.
  static String? close(String path) {
    final index = paths.indexOf(path);
    final rest = [...paths]..remove(path);
    stows.gnOpenTabs.value = rest;
    if (rest.isEmpty) return null;
    return rest[index.clamp(0, rest.length - 1)];
  }
}
