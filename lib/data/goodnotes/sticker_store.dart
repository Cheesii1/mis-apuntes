import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The user's own stickers, kept as files in the app's private folder.
abstract class GnStickerStore {
  static Future<Directory> _folder() async {
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'stickers')).create(recursive: true);
  }

  static Future<List<File>> list() async {
    final folder = await _folder();
    final files = await folder.list().where((e) => e is File).toList();
    return files.cast<File>()..sort((a, b) => a.path.compareTo(b.path));
  }

  static Future<File> add(Uint8List bytes, String extension) async {
    final folder = await _folder();
    final name = '${DateTime.now().microsecondsSinceEpoch}$extension';
    return File(p.join(folder.path, name)).writeAsBytes(bytes);
  }

  static Future<void> remove(File file) => file.delete();
}
