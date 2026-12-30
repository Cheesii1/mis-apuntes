import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/goodnotes/paper.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/canvas_background_pattern.dart';

/// A paper to start a note with.
class const GnTemplate(
  final String id,
  final String label,
  final CanvasBackgroundPattern pattern, [
  final int lineHeight = 40,
]) {
  static const basic = [
    GnTemplate('blank', 'Blanco', .none),
    GnTemplate('dots', 'Puntos', .dots),
    GnTemplate('narrow', 'Pautado estrecho', .lined, 34),
    GnTemplate('wide', 'Pautado ancho', .lined, 54),
    GnTemplate('grid', 'Cuadriculado', .grid),
  ];
  static const writing = [
    GnTemplate('cornell', 'Cornell', .cornell),
    GnTemplate('margin', 'Con margen', .collegeLtr),
    GnTemplate('legal', 'Legal', .legal),
    GnTemplate('columns2', 'Dos columnas', .twoColumns),
    GnTemplate('columns3', 'Tres columnas', .threeColumns),
  ];
  static const music = [
    GnTemplate('staffs', 'Pentagrama', .staffs),
    GnTemplate('tablature', 'Tablatura', .tablature),
  ];
  static const all = [...basic, ...writing, ...music];

  /// The groups, as shown.
  static const groups = {
    'Básicos': basic,
    'Para escribir': writing,
    'Música': music,
  };
}

/// The first page of a note, or none.
enum GnCover {
  none('Sin portada', Colors.transparent),
  brown('Marrón', Color(0xFFB19E86)),
  blue('Azul', Color(0xFF2A4D80)),
  red('Granate', Color(0xFF8E2F3A)),
  black('Negra', Color(0xFF2B2B2B));

  const GnCover(this.label, this.color);

  final String label;
  final Color color;
}

/// The choices made in the "new notebook" dialog.
class const GnNewNote({
  final String title = '',
  final GnTemplate template = const GnTemplate('grid', 'Cuadriculado', .grid),
  final PaperColor color = PaperColor.white,
  final PaperSize size = PaperSize.a4,
  final bool landscape = false,
  final GnCover cover = GnCover.none,
}) {
  /// The choices of the last note, without its title.
  factory last() {
    final saved = stows.gnLastNote.value;
    if (saved.length != 5) return const GnNewNote();
    T named<T extends Enum>(List<T> values, String name, T fallback) =>
        values.asNameMap()[name] ?? fallback;
    return GnNewNote(
      template: GnTemplate.all.firstWhere(
        (template) => template.id == saved[0],
        orElse: () => const GnNewNote().template,
      ),
      color: named(PaperColor.values, saved[1], .white),
      size: named(PaperSize.values, saved[2], .a4),
      landscape: saved[3] == 'true',
      cover: named(GnCover.values, saved[4], .none),
    );
  }

  Size get pageSize => paperSize(size, landscape: landscape);

  /// Writes the new note in [folder] ('' for the root) and returns its path.
  Future<String> create([String folder = '']) async {
    stows.gnLastNote.value = [
      template.id,
      color.name,
      size.name,
      '$landscape',
      cover.name,
    ];

    final name = title.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '-').trim();
    final path = name.isEmpty
        ? await FileManager.newFilePath('$folder/')
        : await FileManager.suffixFilePathToMakeItUnique('$folder/$name');

    final note = await EditorCoreInfo.loadFromFilePath(path);
    note
      ..backgroundColor = color == .white ? null : color.color
      ..backgroundPattern = template.pattern
      ..lineHeight = template.lineHeight;
    final first = EditorPage(size: pageSize);
    note.pages.add(first);

    Uint8List? coverBytes;
    if (cover != .none) {
      coverBytes = await drawCover(cover, pageSize, name);
      final rect = Offset.zero & pageSize;
      first.backgroundImage = PngEditorImage(
        id: note.nextImageId++,
        assetCache: note.assetCache,
        extension: '.png',
        imageProvider: MemoryImage(coverBytes),
        pageIndex: 0,
        pageSize: pageSize,
        invertible: false,
        backgroundFit: .fill,
        newImage: false,
        naturalSize: pageSize,
        srcRect: rect,
        dstRect: rect,
        onMoveImage: null,
        onDeleteImage: null,
        onMiscChange: null,
      );
      // the page to write on
      note.pages.add(EditorPage(size: pageSize));
    }

    final filePath = path + Editor.extension;
    final (bson, assets) = note.saveToBinary(currentPageIndex: 0);
    for (var i = 0; i < assets.length; i++) {
      await FileManager.writeFile(
        '$filePath.$i',
        await assets.getBytes(i),
        awaitWrite: true,
      );
    }
    await FileManager.writeFile(filePath, bson, awaitWrite: true);
    // the cover is what the list of notes shows
    if (coverBytes != null) {
      await FileManager.writeFile('$filePath.p', coverBytes, awaitWrite: true);
    }
    return path;
  }

  /// A plain cover with a spine and a label for the title.
  static Future<Uint8List> drawCover(
    GnCover cover,
    Size size,
    String title,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = cover.color);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w * 0.07, h),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    final label = Rect.fromLTWH(w * 0.17, h * 0.18, w * 0.73, h * 0.16);
    canvas.drawRRect(
      RRect.fromRectAndRadius(label, Radius.circular(w * 0.02)),
      Paint()..color = const Color(0xFFF7F4EC),
    );
    if (title.isNotEmpty) {
      final painter = TextPainter(
        text: TextSpan(
          text: title,
          style: TextStyle(
            color: const Color(0xFF222222),
            fontSize: w * 0.06,
            fontWeight: .bold,
          ),
        ),
        textAlign: .center,
        textDirection: .ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: label.width * 0.9);
      painter.paint(
        canvas,
        label.center - Offset(painter.width / 2, painter.height / 2),
      );
      painter.dispose();
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(w.round(), h.round());
    final data = await image.toByteData(format: .png);
    image.dispose();
    return data!.buffer.asUint8List();
  }
}
