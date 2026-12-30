import 'dart:convert';
import 'dart:io';

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/file_manager/file_manager.dart';

/// The colors offered for folders.
const gnFolderColors = [
  Color(0xFF46BEDC),
  Color(0xFF2F80ED),
  Color(0xFFA995D1),
  Color(0xFFE887B8),
  Color(0xFFEC544C),
  Color(0xFFFA943C),
  Color(0xFFFCCD18),
  Color(0xFF8BC34A),
  Color(0xFF14C98B),
  Color(0xFFA1887F),
  Color(0xFF928E8D),
  Color(0xFF3F3B3A),
];

/// The icons offered for folders, by the name they are saved with.
const gnFolderIcons = <String, FaIconData>{
  'book': FontAwesomeIcons.bookOpen,
  'atom': FontAwesomeIcons.atom,
  'balance': FontAwesomeIcons.scaleBalanced,
  'briefcase': FontAwesomeIcons.briefcase,
  'gear': FontAwesomeIcons.gear,
  'palette': FontAwesomeIcons.palette,
  'compass': FontAwesomeIcons.compassDrafting,
  'ruler': FontAwesomeIcons.penRuler,
  'flask': FontAwesomeIcons.flask,
  'math': FontAwesomeIcons.squareRootVariable,
  'calculator': FontAwesomeIcons.calculator,
  'chart': FontAwesomeIcons.chartLine,
  'bolt': FontAwesomeIcons.bolt,
  'plug': FontAwesomeIcons.plug,
  'magnet': FontAwesomeIcons.magnet,
  'wave': FontAwesomeIcons.waveSquare,
  'chip': FontAwesomeIcons.microchip,
  'bulb': FontAwesomeIcons.lightbulb,
  'temperature': FontAwesomeIcons.temperatureHalf,
  'industry': FontAwesomeIcons.industry,
  'wrench': FontAwesomeIcons.wrench,
  'car': FontAwesomeIcons.car,
  'robot': FontAwesomeIcons.robot,
  'code': FontAwesomeIcons.code,
  'database': FontAwesomeIcons.database,
  'cube': FontAwesomeIcons.cube,
  'rocket': FontAwesomeIcons.rocket,
  'dna': FontAwesomeIcons.dna,
  'brain': FontAwesomeIcons.brain,
  'leaf': FontAwesomeIcons.leaf,
  'globe': FontAwesomeIcons.globe,
  'language': FontAwesomeIcons.language,
  'graduation': FontAwesomeIcons.graduationCap,
  'music': FontAwesomeIcons.music,
  'heart': FontAwesomeIcons.heart,
  'flag': FontAwesomeIcons.flag,
};

/// How a folder looks. It is kept in a small file inside the folder, so it
/// stays with it when renamed or moved, and it is synced with the notes.
class GnFolderStyle {
  const new({this.color, this.icon, this.favorite = false});

  /// ARGB, or null for the first of [gnFolderColors].
  final int? color;

  /// A key of [gnFolderIcons], or null for a plain folder.
  final String? icon;

  /// Favorite folders are listed first.
  final bool favorite;

  static const fileName = '.carpeta.json';

  static bool isStyleFile(String path) => path.endsWith('/$fileName');

  Color get shownColor => color == null ? gnFolderColors.first : Color(color!);
  FaIconData? get shownIcon => gnFolderIcons[icon];

  GnFolderStyle withColor(Color color) =>
      GnFolderStyle(color: color.toARGB32(), icon: icon, favorite: favorite);

  GnFolderStyle withIcon(String? icon) =>
      GnFolderStyle(color: color, icon: icon, favorite: favorite);

  GnFolderStyle withFavorite(bool favorite) =>
      GnFolderStyle(color: color, icon: icon, favorite: favorite);

  /// The style of [folder], a path like `/a/b` inside the documents.
  static GnFolderStyle read(String folder) {
    try {
      final file = FileManager.getFile('$folder/$fileName');
      if (!file.existsSync()) return const GnFolderStyle();
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      return GnFolderStyle(
        color: json['color'] as int?,
        icon: json['icon'] as String?,
        favorite: json['favorite'] == true,
      );
    } catch (_) {
      // a damaged file only loses the looks
      return const GnFolderStyle();
    }
  }

  Future<void> save(String folder) => FileManager.writeFile(
    '$folder/$fileName',
    utf8.encode(
      jsonEncode({'color': color, 'icon': icon, 'favorite': favorite}),
    ),
    awaitWrite: true,
  );

  /// When something inside [folder] last changed, or null if it is missing.
  static DateTime? modified(String folder) {
    final directory = Directory(FileManager.documentsDirectory + folder);
    try {
      DateTime? latest;
      for (final entity in directory.listSync()) {
        if (entity is! File || entity.path.endsWith(fileName)) continue;
        final changed = entity.statSync().modified;
        if (latest == null || changed.isAfter(latest)) latest = changed;
      }
      return latest ?? directory.statSync().modified;
    } on FileSystemException {
      return null;
    }
  }
}

const _months = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sept',
  'oct',
  'nov',
  'dic',
];

/// Like "12 feb 2026 a las 11:04 a. m.".
String gnDate(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final half = date.hour < 12 ? 'a. m.' : 'p. m.';
  return '${date.day} ${_months[date.month - 1]} ${date.year} '
      'a las $hour:$minute $half';
}
