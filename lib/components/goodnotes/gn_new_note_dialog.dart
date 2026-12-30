import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_background_preview.dart';
import 'package:saber/data/goodnotes/new_note.dart';
import 'package:saber/data/goodnotes/paper.dart';
import 'package:saber/data/prefs.dart';

/// Shows the "new notebook" dialog and returns what was chosen, or null.
Future<GnNewNote?> showGnNewNoteDialog(BuildContext context) =>
    showDialog<GnNewNote>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const .all(16),
        clipBehavior: .antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900, maxHeight: 700),
          child: const GnNewNoteDialog(),
        ),
      ),
    );

/// Title, cover and paper of a new note, as in Goodnotes.
class GnNewNoteDialog extends StatefulWidget {
  const new({super.key});

  @override
  State<GnNewNoteDialog> createState() => _GnNewNoteDialogState();
}

class _GnNewNoteDialogState extends State<GnNewNoteDialog> {
  final title = TextEditingController();
  late var template = GnNewNote.last().template;
  late var color = GnNewNote.last().color;
  late var size = GnNewNote.last().size;
  late var landscape = GnNewNote.last().landscape;
  late var cover = GnNewNote.last().cover;

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  void _create() => Navigator.of(context).pop(
    GnNewNote(
      title: title.text,
      template: template,
      color: color,
      size: size,
      landscape: landscape,
      cover: cover,
    ),
  );

  Widget _paper(GnTemplate option, {required double width}) {
    return SizedBox(
      width: width,
      child: FittedBox(
        child: CanvasBackgroundPreview(
          selected: option.id == template.id,
          invert: false,
          backgroundColor: color.color,
          backgroundPattern: option.pattern,
          backgroundImage: null,
          pageSize: paperSize(size, landscape: landscape),
          lineHeight: option.lineHeight,
          lineThickness: stows.lastLineThickness.value,
        ),
      ),
    );
  }

  Widget _covers() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final option in GnCover.values)
        Tooltip(
          message: option.label,
          child: InkWell(
            key: Key('gn-cover-${option.name}'),
            onTap: () => setState(() => cover = option),
            child: Container(
              width: 36,
              height: 50,
              decoration: BoxDecoration(
                color: option == .none
                    ? ColorScheme.of(context).surfaceContainerHigh
                    : option.color,
                borderRadius: const .all(.circular(4)),
                border: Border.all(
                  color: option == cover
                      ? ColorScheme.of(context).primary
                      : ColorScheme.of(context).outlineVariant,
                  width: option == cover ? 3 : 1,
                ),
              ),
              child: option == .none
                  ? Icon(
                      Icons.block,
                      size: 18,
                      color: ColorScheme.of(context).onSurfaceVariant,
                    )
                  : null,
            ),
          ),
        ),
    ],
  );

  List<Widget> _details(TextTheme textTheme) => [
    Text('Título', style: textTheme.titleSmall),
    const SizedBox(height: 6),
    TextField(
      key: const Key('gn-note-title'),
      controller: title,
      onSubmitted: (_) => _create(),
      decoration: const InputDecoration(
        hintText: 'Bloc de notas sin título',
        border: OutlineInputBorder(),
        isDense: true,
      ),
    ),
    const SizedBox(height: 16),
    Text('Portada: ${cover.label}', style: textTheme.titleSmall),
    const SizedBox(height: 6),
    _covers(),
    const SizedBox(height: 16),
    Text('Papel: ${template.label}', style: textTheme.titleSmall),
  ];

  List<Widget> _templates(TextTheme textTheme) => [
    Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: .center,
      children: [
        DropdownButton<PaperSize>(
          key: const Key('gn-note-size'),
          value: size,
          onChanged: (value) => setState(() => size = value!),
          items: [
            for (final option in PaperSize.values)
              DropdownMenuItem(value: option, child: Text(option.label)),
          ],
        ),
        DropdownButton<PaperColor>(
          key: const Key('gn-note-color'),
          value: color,
          onChanged: (value) => setState(() => color = value!),
          items: [
            for (final option in PaperColor.values)
              DropdownMenuItem(
                value: option,
                child: Text('Papel ${option.label.toLowerCase()}'),
              ),
          ],
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.crop_portrait),
              tooltip: 'Vertical',
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.crop_landscape),
              tooltip: 'Apaisado',
            ),
          ],
          selected: {landscape},
          onSelectionChanged: (value) =>
              setState(() => landscape = value.first),
        ),
      ],
    ),
    for (final MapEntry(key: group, value: options)
        in GnTemplate.groups.entries) ...[
      Padding(
        padding: const .only(top: 16, bottom: 10),
        child: Text(group, style: textTheme.titleSmall),
      ),
      Wrap(
        spacing: 14,
        runSpacing: 14,
        children: [
          for (final option in options)
            InkWell(
              key: Key('gn-note-template-${option.id}'),
              onTap: () => setState(() => template = option),
              child: SizedBox(
                width: 90,
                child: Column(
                  spacing: 4,
                  children: [
                    _paper(option, width: 90),
                    Text(
                      option.label,
                      textAlign: .center,
                      maxLines: 2,
                      style: textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: .min,
      children: [
        Flexible(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 640) {
                return ListView(
                  shrinkWrap: true,
                  padding: const .all(16),
                  children: [
                    ..._details(textTheme),
                    const SizedBox(height: 8),
                    ..._templates(textTheme),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: .start,
                children: [
                  SizedBox(
                    width: 260,
                    child: ListView(
                      padding: const .all(20),
                      children: [
                        ..._details(textTheme),
                        const SizedBox(height: 8),
                        Center(child: _paper(template, width: 140)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const .all(20),
                      children: _templates(textTheme),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const .all(12),
          child: Row(
            mainAxisAlignment: .end,
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                key: const Key('gn-note-create'),
                onPressed: _create,
                child: const Text('Crear bloc de notas'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
