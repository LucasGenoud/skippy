part of 'home_screen.dart';

/// Bulk actions on the notes picked in selection mode: label, colour, pin,
/// share, archive, move to a column, restore and trash.
extension _HomeSelection on _HomeScreenState {
  void _cancelSelection() {
    _rebuild(() {
      _selectionMode = false;
      _selectedNoteIds.clear();
    });
    _selectionModeNotifier.value = false;
  }

  void _toggleNoteSelection(String id, bool selected) {
    _rebuild(() {
      if (selected) {
        _selectionMode = true;
        _selectedNoteIds.add(id);
      } else {
        _selectedNoteIds.remove(id);
      }
      // An empty selection has nothing to act on: deselecting the last note
      // leaves the mode instead of stranding the user in an inert action bar.
      _selectionMode = _selectedNoteIds.isNotEmpty;
    });
    _selectionModeNotifier.value = _selectionMode;
  }

  void _toggleSelectAll(Iterable<Note> visibleNotes) {
    final ids = {for (final note in visibleNotes) note.id};
    _rebuild(() {
      if (ids.isNotEmpty && ids.every(_selectedNoteIds.contains)) {
        _selectedNoteIds.removeAll(ids);
      } else {
        _selectedNoteIds.addAll(ids);
      }
      _selectionMode = _selectedNoteIds.isNotEmpty;
    });
    _selectionModeNotifier.value = _selectionMode;
  }

  List<Note> _selectedNotes(NotesStore store) => [
    for (final id in _selectedNoteIds)
      if (store.noteById(id) case final Note note) note,
  ];

  Future<void> _addLabelToSelected(NotesStore store, Rect? anchor) =>
      LabelsSheet.showForNotes(
        context,
        _selectedNotes(store).map((note) => note.id),
        anchor: anchor,
      );

  /// Bulk-file the selection into a column, then leave selection mode, the
  /// selection was a means to the move, not a state to stay in.
  Future<void> _moveSelectedToStage(NotesStore store, Rect? anchor) async {
    await MoveToStageSheet.showForNotes(
      context,
      _selectedNotes(store).map((note) => note.id),
      anchor: anchor,
    );
    if (mounted) _cancelSelection();
  }

  /// Refile the selection in another collection or workspace, then leave
  /// selection mode as [_moveSelectedToStage] does.
  Future<void> _moveSelected(
    NotesStore store,
    NoteMoveTarget target,
    Rect? anchor,
  ) async {
    await MoveNoteSheet.showForNotes(
      context,
      _selectedNotes(store).map((note) => note.id),
      targets: [target],
      anchor: anchor,
    );
    if (mounted) _cancelSelection();
  }

  Future<void> _assignSelected(NotesStore store, Rect? anchor) =>
      AssigneeSheet.show(
        context,
        _selectedNotes(store).map((note) => note.id),
        anchor: anchor,
      );

  Future<void> _setColorForSelected(NotesStore store, Rect? anchor) =>
      ColorPickerSheet.show(
        context,
        anchor: anchor,
        selected: () {
          final colors = {for (final note in _selectedNotes(store)) note.color};
          return colors.length == 1 ? colors.single : 'default';
        },
        onSelect: (color) {
          for (final note in _selectedNotes(store)) {
            store.setColor(note.id, color);
          }
        },
        selectedPattern: () {
          final patterns = {
            for (final note in _selectedNotes(store)) note.pattern,
          };
          return patterns.length == 1 ? patterns.single : NotePattern.none;
        },
        onSelectPattern: (pattern) {
          for (final note in _selectedNotes(store)) {
            store.setPattern(note.id, pattern);
          }
        },
      );

  void _setPinnedForSelected(NotesStore store, bool pinned) {
    final notes = _selectedNotes(store);
    for (final note in notes) {
      if (note.pinned != pinned) store.togglePin(note.id);
    }
  }

  Future<void> _shareSelected(NotesStore store, Rect? anchor) =>
      BulkShareDialog.show(
        context,
        _selectedNotes(store).map((note) => note.id),
        anchor: anchor,
      );

  void _setArchivedForSelected(NotesStore store, bool archived) {
    final notes = _selectedNotes(
      store,
    ).where((note) => note.archived != archived).toList();
    for (final note in notes) {
      store.setArchived(note.id, archived);
    }
    _cancelSelection();
  }

  Future<void> _restoreSelected(NotesStore store) async {
    final notes = _selectedNotes(store).where((note) => note.trashed).toList();
    for (final note in notes) {
      if (!mounted) {
        return;
      }
      await CollectionPicker.restore(context, note.id);
    }
    _cancelSelection();
  }

  void _trashSelected(NotesStore store) {
    final notes = _selectedNotes(
      store,
    ).where((note) => store.canTrash(note.id)).toList();
    final skipped = _selectedNoteIds.length - notes.length;
    for (final note in notes) {
      store.moveToTrash(note.id);
    }
    _cancelSelection();
    if (notes.isNotEmpty) {
      showAppSnack(
        skipped > 0
            ? L10n.current.movedToTrashSkipped(notes.length)
            : L10n.current.movedToTrash(notes.length),
        icon: Icons.delete_outline,
        kind: SnackKind.danger,
        actionLabel: L10n.current.undo,
        onAction: () {
          for (final note in notes) {
            store.restoreFromTrash(note.id);
          }
        },
      );
    } else if (skipped > 0) {
      showAppSnack(
        L10n.current.trashOwnersOnly,
        icon: Icons.error_outline,
        kind: SnackKind.warning,
      );
    }
  }
}
