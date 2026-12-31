import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/data/goodnotes/trash.dart';

/// Opens the trash, from the home pages.
class GnTrashButton extends StatelessWidget {
  const new({super.key, this.onClosed});

  /// Something may be back.
  final VoidCallback? onClosed;

  @override
  Widget build(BuildContext context) => GnButton(
    key: const Key('gn-trash'),
    tooltip: 'Papelera',
    icon: const Icon(Symbols.delete_rounded),
    onPressed: () async {
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const GnTrashPage()));
      onClosed?.call();
    },
  );
}

/// What was deleted in the last thirty days.
class GnTrashPage extends StatefulWidget {
  const new({super.key});

  @override
  State<GnTrashPage> createState() => _GnTrashPageState();
}

class _GnTrashPageState extends State<GnTrashPage> {
  List<GnTrashEntry>? _entries;

  /// One thing at a time.
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await GnTrash.list();
    if (mounted) setState(() => _entries = entries);
  }

  Future<void> _do(Future<void> Function() change) async {
    if (_busy) return;
    _busy = true;
    try {
      await change();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se ha podido. Sigue guardado.')),
        );
      }
      rethrow;
    } finally {
      _busy = false;
      await _load();
    }
  }

  Future<bool> _sure(String question) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(question),
          content: const Text('Ya no se podrá recuperar.'),
          actions: [
            TextButton(
              key: const Key('gn-trash-cancel'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('gn-trash-confirm'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Borrar del todo'),
            ),
          ],
        ),
      ) ??
      false;

  static String _title(GnTrashEntry entry) => switch (entry.kind) {
    .page => 'Página ${entry.page! + 1} de ${entry.name}',
    _ => entry.name,
  };

  static IconData _icon(GnTrashKind kind) => switch (kind) {
    .note => Symbols.description_rounded,
    .folder => Symbols.folder_rounded,
    .page => Symbols.insert_drive_file_rounded,
  };

  static String _left(GnTrashEntry entry) {
    final days = entry.daysLeft(GnTrash.now());
    final kind = switch (entry.kind) {
      .note => 'Documento',
      .folder => 'Carpeta',
      .page => 'Página',
    };
    return days <= 0
        ? '$kind · Se borra hoy'
        : '$kind · Se borra en $days ${days == 1 ? 'día' : 'días'}';
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Papelera'),
        actions: [
          if (entries != null && entries.isNotEmpty)
            TextButton(
              key: const Key('gn-trash-empty'),
              onPressed: () async {
                if (await _sure('¿Vaciar la papelera?')) {
                  await _do(GnTrash.empty);
                }
              },
              child: const Text('Vaciar'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: entries == null
          ? const SizedBox.shrink()
          : entries.isEmpty
          ? const Center(
              child: Padding(
                padding: .all(32),
                child: Column(
                  mainAxisSize: .min,
                  spacing: 12,
                  children: [
                    Icon(Symbols.delete_rounded, size: 48),
                    Text('La papelera está vacía'),
                    Text(
                      'Lo que borres se guarda aquí 30 días.',
                      textAlign: .center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const .only(bottom: 24),
              itemCount: entries.length,
              itemBuilder: (context, i) {
                final entry = entries[i];
                return ListTile(
                  key: ValueKey(entry.directory.path),
                  leading: Icon(_icon(entry.kind)),
                  title: Text(_title(entry)),
                  subtitle: Text(_left(entry)),
                  trailing: Row(
                    mainAxisSize: .min,
                    children: [
                      GnButton(
                        key: Key('gn-trash-restore-$i'),
                        tooltip: 'Recuperar',
                        icon: const Icon(Symbols.restore_from_trash_rounded),
                        onPressed: () => _do(() => GnTrash.restore(entry)),
                      ),
                      GnButton(
                        key: Key('gn-trash-destroy-$i'),
                        tooltip: 'Borrar del todo',
                        icon: const Icon(Symbols.delete_forever_rounded),
                        onPressed: () async {
                          if (await _sure('¿Borrar «${_title(entry)}»?')) {
                            await _do(() => GnTrash.destroy(entry));
                          }
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
