import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:saber/data/goodnotes/sticker_store.dart';

/// A sticker drawn for this app ([asset]) or added by the user ([file]).
class const GnSticker({
  final String? asset,
  final File? file,

  /// The size it takes on the page. Null for own stickers until measured.
  final Size? size,
}) {
  static const _icons = [
    'estrella',
    'hecho',
    'mal',
    'importante',
    'duda',
    'idea',
    'chincheta',
    'aviso',
    'corazon',
    'flecha',
    'bandera',
  ];
  static const _labels = ['importante', 'examen', 'repasar', 'ojo', 'hecho'];

  static final builtIn = [
    for (final name in _icons)
      GnSticker(asset: 'assets/stickers/$name.png', size: const Size(200, 200)),
    for (final name in _labels)
      GnSticker(
        asset: 'assets/stickers/etiqueta-$name.png',
        size: const Size(300, 110),
      ),
  ];

  String get name => p.basenameWithoutExtension(asset ?? file!.path);
  String get extension => p.extension(asset ?? file!.path);
}

/// What the [GnStickerPanel] pops with.
class const GnPickedSticker(
  final Uint8List bytes,
  final String extension,
  final Size size,
);

/// Grid of stickers, with the user's own ones first.
class GnStickerPanel extends StatefulWidget {
  const new({super.key});

  /// Own stickers are shown on the page at most this wide or tall.
  static const maxOwnSize = 300.0;

  @override
  State<GnStickerPanel> createState() => _GnStickerPanelState();
}

class _GnStickerPanelState extends State<GnStickerPanel> {
  var own = <File>[];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final files = await GnStickerStore.list();
    if (mounted) setState(() => own = files);
  }

  Future<void> _addOwn() async {
    final picked = await FilePicker.pickFiles(
      type: .custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'gif'],
    );
    for (final file in picked) {
      final extension = p.extension(file.path ?? file.name).toLowerCase();
      if (extension.isEmpty) continue;
      await GnStickerStore.add(await file.readAsBytes(), extension);
    }
    await _reload();
  }

  Future<void> _removeOwn(File file) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Borrar esta pegatina?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (remove != true) return;
    await GnStickerStore.remove(file);
    await _reload();
  }

  Future<void> _pick(GnSticker sticker) async {
    final Uint8List bytes;
    var size = sticker.size;
    if (sticker.asset case final asset?) {
      bytes = Uint8List.sublistView(await rootBundle.load(asset));
    } else {
      bytes = await sticker.file!.readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final image = await ui.ImageDescriptor.encoded(buffer);
      final longest = max(image.width, image.height);
      final scale = min(1, GnStickerPanel.maxOwnSize / longest);
      size = Size(
        image.width * scale.toDouble(),
        image.height * scale.toDouble(),
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop(GnPickedSticker(bytes, sticker.extension, size!));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget grid(List<GnSticker> stickers) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final sticker in stickers)
          InkWell(
            key: Key('gn-sticker-${sticker.name}'),
            borderRadius: const .all(.circular(8)),
            onTap: () => _pick(sticker),
            onLongPress: sticker.file == null
                ? null
                : () => _removeOwn(sticker.file!),
            child: SizedBox(
              width: sticker.size?.width == 300 ? 120 : 72,
              height: sticker.size?.width == 300 ? 44 : 72,
              child: sticker.asset != null
                  ? Image.asset(sticker.asset!)
                  : Image.file(sticker.file!, fit: .contain),
            ),
          ),
      ],
    );

    return SingleChildScrollView(
      padding: const .all(20),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          Text('Pegatinas', style: textTheme.titleLarge),
          const SizedBox(height: 12),
          if (own.isNotEmpty) ...[
            Text('Mías', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            grid([for (final file in own) GnSticker(file: file)]),
            const SizedBox(height: 4),
            Text(
              'Mantén pulsada una para borrarla.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
          ],
          grid(GnSticker.builtIn),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            key: const Key('gn-sticker-add'),
            onPressed: _addOwn,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Añadir la mía'),
          ),
        ],
      ),
    );
  }
}
