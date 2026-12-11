part of 'collection_settings.dart';

/// A collection as a list row: its icon in its colour, its name, its layout.
class CollectionTile extends StatelessWidget {
  final NoteCollection collection;
  final bool selected;
  final Widget? trailing;
  final VoidCallback? onTap;

  const CollectionTile({
    super.key,
    required this.collection,
    this.selected = false,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final icon = collection.icon;
    return ListTile(
      leading: Icon(
        icon == null ? Icons.folder_outlined : labelIconFor(icon),
        color: PaletteEntry.hexToColor(collection.color),
      ),
      title: Text(collection.name, overflow: TextOverflow.ellipsis),
      subtitle: Text(switch (collection.layout) {
        'board' => context.l10n.layoutBoard,
        'calendar' => context.l10n.layoutCalendar,
        'list' => context.l10n.layoutList,
        _ => context.l10n.layoutMasonry,
      }),
      selected: selected,
      trailing: trailing,
      onTap: onTap,
    );
  }
}

/// Uses the same destination chooser for moving and restoring notes.
class CollectionPicker {
  static Future<String?> show(
    BuildContext context,
    String workspaceId, {
    String? selectedId,
  }) {
    final collections =
        context.read<NotesStore>().workspaceById(workspaceId)?.collections ??
        [];
    return showAdaptiveSelectionSurface<String>(
      context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ModalHeader(title: context.l10n.chooseCollection),
              const SizedBox(height: kSpaceSm),
              for (final c in collections)
                CollectionTile(
                  collection: c,
                  selected: c.id == selectedId,
                  trailing: c.id == selectedId ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, c.id),
                ),
              const SizedBox(height: kSpaceSm),
              if (collections.isEmpty)
                Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(context.l10n.createCollectionFirst),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> restore(BuildContext context, String noteId) async {
    final store = context.read<NotesStore>();
    final note = store.noteById(noteId);
    if (note == null) {
      return;
    }
    final exists =
        store
            .workspaceById(note.workspaceId)
            ?.collections
            .any((c) => c.id == note.collectionId) ??
        false;
    if (exists) {
      store.restoreFromTrash(noteId);
      return;
    }
    final id = await show(context, note.workspaceId);
    if (id != null) {
      store.restoreFromTrash(noteId, collectionId: id);
    }
  }
}
