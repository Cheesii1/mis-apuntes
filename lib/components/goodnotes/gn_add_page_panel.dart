import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_background_preview.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/data/goodnotes/paper.dart';
import 'package:saber/i18n/extensions/canvas_background_pattern_localized.dart';
import 'package:sbn/canvas_background_pattern.dart';

enum GnInsertAt { before, after, last }

/// What was picked in the [GnPaperPanel].
class const GnPaperChoice({
  required final GnInsertAt at,
  required final CanvasBackgroundPattern pattern,

  /// Null means the default (white) paper.
  required final Color? color,
  required final Size size,
  final bool pickImage = false,
  final bool importPdf = false,
});

/// Goodnotes-like panel to choose the paper of a new or existing page.
/// Pops with a [GnPaperChoice], or null if it was closed.
class GnPaperPanel extends StatefulWidget {
  const new({
    super.key,
    required this.adding,
    required this.pattern,
    required this.color,
    required this.pageSize,
    required this.canResize,
    required this.lineHeight,
    required this.lineThickness,
    this.canImportPdf = false,
  });

  /// Whether a new page is being added, as opposed to changing the current one.
  final bool adding;
  final CanvasBackgroundPattern pattern;
  final Color? color;
  final Size pageSize;
  final bool canResize;
  final int lineHeight;
  final int lineThickness;
  final bool canImportPdf;

  @override
  State<GnPaperPanel> createState() => _GnPaperPanelState();
}

class _GnPaperPanelState extends State<GnPaperPanel> {
  var at = GnInsertAt.after;
  late var pattern = widget.pattern;

  /// Null if the current color isn't one of the offered ones.
  late PaperColor? color = PaperColor.values
      .where(
        (c) => c.color == (widget.color ?? InnerCanvas.defaultBackgroundColor),
      )
      .firstOrNull;

  /// Null if the current page has a size of its own (e.g. from a PDF).
  late PaperSize? size = paperOf(widget.pageSize)?.$1;
  late var landscape = widget.pageSize.width > widget.pageSize.height;

  Size get chosenSize {
    if (size case final size?) return paperSize(size, landscape: landscape);
    final page = widget.pageSize;
    return landscape == (page.width > page.height) ? page : page.flipped;
  }

  Color? get chosenColor => switch (color) {
    null => widget.color,
    .white => null,
    final color => color.color,
  };

  void _pop({bool pickImage = false, bool importPdf = false}) =>
      Navigator.of(context).pop(
        GnPaperChoice(
          at: at,
          pattern: pattern,
          color: chosenColor,
          size: chosenSize,
          pickImage: pickImage,
          importPdf: importPdf,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget heading(String text) => Padding(
      padding: const .only(top: 16, bottom: 8),
      child: Text(text, style: textTheme.titleSmall),
    );

    return SingleChildScrollView(
      padding: const .all(20),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          Text(
            widget.adding ? 'Añadir página' : 'Cambiar plantilla',
            style: textTheme.titleLarge,
          ),
          if (widget.adding) ...[
            const SizedBox(height: 12),
            SegmentedButton<GnInsertAt>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: .before,
                  label: Text('Antes', key: Key('gn-insert-before')),
                ),
                ButtonSegment(
                  value: .after,
                  label: Text('Después', key: Key('gn-insert-after')),
                ),
                ButtonSegment(
                  value: .last,
                  label: Text('Última', key: Key('gn-insert-last')),
                ),
              ],
              selected: {at},
              onSelectionChanged: (value) => setState(() => at = value.first),
            ),
          ],
          heading('Plantilla'),
          SingleChildScrollView(
            scrollDirection: .horizontal,
            child: Row(
              crossAxisAlignment: .start,
              children: [
                for (final option in CanvasBackgroundPattern.values)
                  Padding(
                    padding: const .only(right: 10),
                    child: InkWell(
                      key: Key('gn-template-${option.name}'),
                      onTap: () => setState(() => pattern = option),
                      child: SizedBox(
                        width: 84,
                        child: Column(
                          children: [
                            FittedBox(
                              child: CanvasBackgroundPreview(
                                selected: option == pattern,
                                invert: false,
                                backgroundColor: chosenColor,
                                backgroundPattern: option,
                                backgroundImage: null,
                                pageSize: chosenSize,
                                lineHeight: widget.lineHeight,
                                lineThickness: widget.lineThickness,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              option.localizedName,
                              textAlign: .center,
                              maxLines: 2,
                              style: textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          heading('Color del papel'),
          Row(
            children: [
              for (final option in PaperColor.values)
                Padding(
                  padding: const .only(right: 16),
                  child: InkWell(
                    key: Key('gn-paper-${option.name}'),
                    onTap: () => setState(() => color = option),
                    child: Column(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: option.color,
                            shape: .circle,
                            border: Border.all(
                              color: option == color
                                  ? GnColors.accent
                                  : Colors.white38,
                              width: option == color ? 3 : 1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(option.label, style: textTheme.labelSmall),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (widget.canResize) ...[
            heading('Tamaño'),
            SegmentedButton<PaperSize>(
              showSelectedIcon: false,
              emptySelectionAllowed: true,
              segments: [
                for (final option in PaperSize.values)
                  ButtonSegment(
                    value: option,
                    label: Text(
                      option.label,
                      key: Key('gn-paper-size-${option.name}'),
                    ),
                  ),
              ],
              selected: {?size},
              onSelectionChanged: (value) =>
                  setState(() => size = value.firstOrNull ?? size),
            ),
            heading('Orientación'),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Vertical', key: Key('gn-landscape-false')),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Apaisado', key: Key('gn-landscape-true')),
                ),
              ],
              selected: {landscape},
              onSelectionChanged: (value) =>
                  setState(() => landscape = value.first),
            ),
          ] else
            Padding(
              padding: const .only(top: 16),
              child: Text(
                'El tamaño solo se puede cambiar en páginas vacías.',
                style: textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 12),
          Text(
            'La plantilla y el color se aplican a todo el documento.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('gn-paper-apply'),
            onPressed: _pop,
            child: Text(widget.adding ? 'Añadir' : 'Aplicar'),
          ),
          if (widget.adding) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => _pop(pickImage: true),
              icon: const Icon(Icons.image_outlined),
              label: const Text('Imagen'),
            ),
            if (widget.canImportPdf)
              TextButton.icon(
                onPressed: () => _pop(importPdf: true),
                icon: const Icon(Icons.file_download_outlined),
                label: const Text('Importar PDF'),
              ),
          ],
        ],
      ),
    );
  }
}
