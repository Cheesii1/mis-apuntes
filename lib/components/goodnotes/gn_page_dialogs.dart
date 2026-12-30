import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for the heading of a page in the outline.
///
/// Returns the new heading, an empty string to take the page out of the
/// outline, or null if nothing was chosen.
Future<String?> showGnOutlineDialog(
  BuildContext context, {
  required String? title,
  required int pageNumber,
}) => showDialog<String>(
  context: context,
  builder: (context) => _OutlineDialog(title: title, pageNumber: pageNumber),
);

class const _OutlineDialog({
  required final String? title,
  required final int pageNumber,
}) extends StatefulWidget {
  @override
  State<_OutlineDialog> createState() => _OutlineDialogState();
}

class _OutlineDialogState extends State<_OutlineDialog> {
  late final controller = TextEditingController(text: widget.title ?? '')
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.title?.length ?? 0,
    );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _save() {
    final name = controller.text.trim();
    Navigator.of(context)
        .pop(name.isEmpty ? 'Página ${widget.pageNumber}' : name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title == null ? 'Añadir al esquema' : 'Esquema'),
    content: TextField(
      key: const Key('gn-outline-name'),
      controller: controller,
      autofocus: true,
      textCapitalization: .sentences,
      decoration: InputDecoration(
        labelText: 'Nombre del apartado',
        hintText: 'Página ${widget.pageNumber}',
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      if (widget.title != null)
        TextButton(
          key: const Key('gn-outline-remove'),
          onPressed: () => Navigator.of(context).pop(''),
          child: const Text('Quitar del esquema'),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('gn-outline-save'),
        onPressed: _save,
        child: const Text('Guardar'),
      ),
    ],
  );
}

/// Asks which page to go to, counting from 1.
Future<int?> showGnGoToPageDialog(
  BuildContext context, {
  required int pageCount,
}) => showDialog<int>(
  context: context,
  builder: (context) => _GoToDialog(pageCount: pageCount),
);

class const _GoToDialog({required final int pageCount}) extends StatefulWidget {
  @override
  State<_GoToDialog> createState() => _GoToDialogState();
}

class _GoToDialogState extends State<_GoToDialog> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _go() {
    final number = int.tryParse(controller.text);
    if (number == null) return;
    Navigator.of(context).pop(number.clamp(1, widget.pageCount));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ir a la página'),
    content: TextField(
      key: const Key('gn-goto-number'),
      controller: controller,
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: 'Número, de 1 a ${widget.pageCount}',
      ),
      onSubmitted: (_) => _go(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('gn-goto-ok'),
        onPressed: _go,
        child: const Text('Ir'),
      ),
    ],
  );
}

/// The kinds of things that can be deleted from a page on their own.
enum GnItemKind {
  ink('Escritura a mano y figuras'),
  highlighter('Resaltador'),
  images('Imágenes y pegatinas'),
  text('Texto escrito con teclado');

  const new(this.label);

  final String label;
}

/// Asks what to delete from the page. Only the kinds in [present] are offered.
Future<Set<GnItemKind>?> showGnDeleteItemsDialog(
  BuildContext context, {
  required Set<GnItemKind> present,
}) => showDialog<Set<GnItemKind>>(
  context: context,
  builder: (context) => _DeleteItemsDialog(present: present),
);

class const _DeleteItemsDialog({required final Set<GnItemKind> present})
    extends StatefulWidget {
  @override
  State<_DeleteItemsDialog> createState() => _DeleteItemsDialogState();
}

class _DeleteItemsDialogState extends State<_DeleteItemsDialog> {
  final chosen = <GnItemKind>{};

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Eliminar de esta página'),
    contentPadding: const .symmetric(vertical: 12),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: .min,
        children: [
          for (final kind in GnItemKind.values)
            CheckboxListTile(
              key: Key('gn-delete-${kind.name}'),
              title: Text(kind.label),
              value: chosen.contains(kind),
              onChanged: widget.present.contains(kind)
                  ? (value) => setState(
                      () => value! ? chosen.add(kind) : chosen.remove(kind),
                    )
                  : null,
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('gn-delete-apply'),
        onPressed: chosen.isEmpty
            ? null
            : () => Navigator.of(context).pop(chosen),
        child: const Text('Eliminar'),
      ),
    ],
  );
}
