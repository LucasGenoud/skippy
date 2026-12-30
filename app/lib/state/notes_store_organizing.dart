part of 'notes_store.dart';

/// What [NotesStoreOrganizing._addCopy] makes of its source.
enum _CopyAs {
  /// A second note like it, beside it.
  duplicate,

  /// A template holding its content, nothing ticked or counted.
  template,

  /// A fresh note in the open collection, started from a template.
  note,
}

/// Organizing notes: color, reminders, archive, trash, labels and order.
extension NotesStoreOrganizing on NotesStore {
  void togglePin(String id) {
    final note = noteById(id);
    if (note == null) return;
    if (note.archived && !note.pinned) {
      // Pinning an archived note moves it back to Notes.
      _patch(id, note.copyWith(pinned: true, archived: false), {
        'pinned': true,
        'archived': false,
      });
    } else {
      _patch(id, note.copyWith(pinned: !note.pinned), {'pinned': !note.pinned});
    }
  }

  void setColor(String id, String color) {
    final note = noteById(id);
    if (note == null) return;
    _patch(id, note.copyWith(color: color), {'color': color});
  }

  void setPattern(String id, NotePattern pattern) {
    final note = noteById(id);
    if (note == null) {
      return;
    }
    _patch(id, note.copyWith(pattern: pattern), {'pattern': pattern.wire});
  }

  /// Everyone who can open [note], the signed-in user first and the rest by
  /// name: the people it can be assigned to. Assigning never grants access.
  List<UserRef> peopleOn(Note note) =>
      _peopleIn(note, workspaceById(note.workspaceId));

  List<UserRef> _peopleIn(Note note, Workspace? workspace) {
    final byId = <String, UserRef>{
      for (final person in [
        ?(workspace?.owner ?? note.owner),
        ...?workspace?.members,
        ...note.collaborators,
        // Someone in a workspace this user is not in, known only from here.
        if (workspace == null) ?note.assignee,
      ])
        person.id: person,
    };
    final me = byId.remove(currentUserId);
    final others = byId.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return [?me, ...others];
  }

  /// [note]'s assignee once it is filed in [workspaceId]: nobody when they
  /// could no longer open it there, as on the server.
  UserRef? _assigneeKeptIn(Note note, String workspaceId) {
    final kept = _peopleIn(note, workspaceById(workspaceId));
    return kept.any((p) => p.id == note.assignee?.id) ? note.assignee : null;
  }

  /// Gives the note to [person], or to nobody.
  void assignNote(String id, UserRef? person) {
    final note = noteById(id);
    if (note == null || note.assignee?.id == person?.id) {
      return;
    }
    _patch(id, note.copyWith(assignee: person), {'assignee_id': person?.id});
  }

  void setGridSpan(String id, int span) {
    final note = noteById(id);
    if (note == null || span == note.gridSpan || span < 1 || span > 3) return;
    _patch(id, note.copyWith(gridSpan: span), {'grid_span': span});
  }

  void setArchived(String id, bool archived) {
    final note = noteById(id);
    if (note == null) return;
    _patch(id, note.copyWith(archived: archived, pinned: false), {
      'archived': archived,
      'pinned': false,
    });
  }

  void setReminder(String id, DateTime? at, [ReminderRepeat? repeat]) {
    final note = noteById(id);
    if (note == null) return;
    _patch(
      id,
      note.copyWith(reminderAt: at, reminderRepeat: at == null ? null : repeat),
      {
        'reminder_at': at == null ? null : reminderAtToWire(at, repeat),
        'reminder_repeat': at == null ? null : repeat?.wire,
      },
    );
    // A reminder makes even a wordless draft durable. Create it immediately
    // so an app suspension before the editor closes cannot leave a cached
    // note with no corresponding server row.
    if (at != null && _drafts.contains(id)) {
      _materializeIfNeeded(id);
    }
  }

  /// Set (or, with a null [at], clear) the reminder on one checklist item.
  ///
  /// Optimistic like every other mutation, and queued as its own operation
  /// rather than folded into the note's content patch: the server keeps item
  /// reminders in a sub-resource so two devices editing two rows of the same
  /// list cannot overwrite each other.
  void setItemReminder(
    String noteId,
    String itemId,
    DateTime? at, [
    ReminderRepeat? repeat,
  ]) {
    final note = noteById(noteId);
    if (note == null) return;
    final item = _itemById(noteId, itemId);
    // The rule the server enforces: only an item that is there and unchecked
    // can carry one. Clearing stays allowed either way, so a row that just
    // went away can still be tidied up.
    if (at != null && (item == null || item.done)) return;
    final reminders = Map<String, ItemReminder>.from(note.itemReminders);
    if (at == null) {
      if (reminders.remove(itemId) == null) return;
    } else {
      reminders[itemId] = ItemReminder(itemId: itemId, at: at, repeat: repeat);
    }
    // Deliberately no updatedAt bump: an alarm moving is not an edit, and the
    // note should not start reading as "Edited just now" because of it.
    _replace(note.copyWith(itemReminders: reminders));
    // A draft has no server row yet; its reminders ride along in the create,
    // which reads the note fresh when it runs.
    if (_drafts.contains(noteId)) {
      _materializeIfNeeded(noteId);
      return;
    }
    // The server judges the reminder against the saved row, so an edit still
    // waiting out its debounce (a row just reopened by Undo) is queued first.
    final pendingSave = _saveDebounce.remove(noteId);
    if (pendingSave != null) {
      pendingSave.cancel();
      _enqueueContentPatch(noteId);
    }
    _enqueue(
      PendingOp(
        PendingOpKind.itemReminder,
        id: noteId,
        data: {
          'itemId': itemId,
          'at': at?.toUtc().toIso8601String(),
          'repeat': at == null ? null : repeat?.wire,
        },
      ),
    );
  }

  bool canTrash(String id) => noteById(id)?.isOwnedBy(currentUserId) ?? false;

  void moveToTrash(String id) {
    final note = noteById(id);
    if (note == null) return;
    _patch(id, note.copyWith(trashed: true, pinned: false), {
      'trashed': true,
      'pinned': false,
    });
  }

  void restoreFromTrash(String id, {String? collectionId}) {
    final note = noteById(id);
    if (note == null) return;
    _patch(id, note.copyWith(trashed: false, collectionId: collectionId), {
      'trashed': false,
      'collection_id': ?collectionId,
    });
  }

  void deleteForever(String id) => _deleteNotes({id});

  void emptyTrash() => _deleteNotes({
    for (final n in _notes)
      if (n.trashed && n.isOwnedBy(currentUserId)) n.id,
  });

  void _deleteNotes(Set<String> ids) {
    _notes.removeWhere((n) => ids.contains(n.id));
    final saved = <String>[];
    for (final id in ids) {
      _saveDebounce.remove(id)?.cancel();
      if (!_drafts.remove(id)) {
        saved.add(id);
      }
    }
    notifyListeners();
    for (final id in saved) {
      _enqueue(PendingOp(PendingOpKind.delete, id: id));
    }
  }

  void toggleLabelOnNote(String noteId, String labelId) {
    final note = noteById(noteId);
    if (note == null) return;
    final ids = Set<String>.from(note.labelIds);
    ids.contains(labelId) ? ids.remove(labelId) : ids.add(labelId);
    _replace(note.copyWith(labelIds: ids));
    if (_drafts.contains(noteId)) return;
    _enqueue(
      PendingOp(
        PendingOpKind.patch,
        id: noteId,
        data: {'label_ids': ids.toList()},
      ),
    );
  }

  /// Add [labelId] to a note (used by drag-and-drop onto a sidebar label).
  /// Idempotent: a no-op when the note is already labelled, so dropping twice
  /// never removes the label the way [toggleLabelOnNote] would.
  bool addLabelToNote(String noteId, String labelId) {
    final note = noteById(noteId);
    if (note == null || note.labelIds.contains(labelId)) return false;
    toggleLabelOnNote(noteId, labelId);
    return true;
  }

  /// Persist a drag reorder: renumber the given section locally exactly the
  /// way the server will, so both stay in sync.
  void reorder(List<String> orderedIds) {
    for (var i = 0; i < orderedIds.length; i++) {
      final note = noteById(orderedIds[i]);
      if (note != null) {
        _replace(note.copyWith(position: (i + 1) * kPositionGap));
      }
    }
    _notes.sort((a, b) => a.position.compareTo(b.position));
    notifyListeners();
    _enqueue(
      PendingOp(
        PendingOpKind.reorder,
        data: {'ids': List<String>.from(orderedIds)},
      ),
    );
  }

  /// "Duplicate": clone content into a fresh note at the front of the grid,
  /// and return it so the caller can switch to what it just made.
  /// Attachments and collaborators intentionally stay behind.
  ///
  /// The copy is titled "Copy …" so the two are never confused in the grid;
  /// an untitled note's copy is simply "Copy".
  Note? duplicate(String id) {
    final source = noteById(id);
    if (source == null) return null;
    return _addCopy(source, copyTitle(source.title));
  }

  /// The open workspace's templates, pinned ones first, as their page has them.
  List<Note> get templates {
    final scope = workspaceScope;
    final all = [
      for (final note in _notes)
        if (note.isTemplate && !note.trashed && scope.contains(note)) note,
    ];
    return [
      ...all.where((note) => note.pinned),
      ...all.where((note) => !note.pinned),
    ];
  }

  /// Keeps a copy of note [id] as a template; the note itself stays.
  Note? saveAsTemplate(String id) {
    final source = noteById(id);
    if (source == null) {
      return null;
    }
    return _addCopy(source, source.title, as: _CopyAs.template);
  }

  /// Starts a note from template [id] in the open collection, with
  /// [labelIds] on top of the template's own.
  Note? startFromTemplate(String id, {Set<String> labelIds = const {}}) {
    final source = noteById(id);
    if (source == null) {
      return null;
    }
    return _addCopy(
      source.copyWith(labelIds: {...source.labelIds, ...labelIds}),
      source.title,
      as: _CopyAs.note,
    );
  }

  /// Files [source]'s content as a new note called [title].
  Note _addCopy(Note source, String title, {_CopyAs as = _CopyAs.duplicate}) {
    final now = DateTime.now();
    final fresh = as != _CopyAs.duplicate;
    // A template is used where the user is, not where it was made.
    final collectionId = as == _CopyAs.note
        ? activeCollection?.id ?? source.collectionId
        : source.collectionId;
    final copy = Note(
      id: NotesStore._uuid.v4(),
      workspaceId: source.workspaceId,
      collectionId: collectionId,
      kind: source.kind,
      isTemplate:
          as == _CopyAs.template ||
          (as == _CopyAs.duplicate && source.isTemplate),
      title: title,
      content: fresh && source.isTracker
          ? Tracker(style: Tracker.parse(source.content).style).encode()
          : source.content,
      items: [
        for (final item in source.items)
          ChecklistItem(
            id: NotesStore._uuid.v4(),
            text: item.text,
            done: !fresh && item.done,
            depth: item.depth,
          ),
      ],
      color: source.color,
      pattern: source.pattern,
      position: _frontPosition(),
      gridSpan: source.gridSpan,
      createdAt: now,
      updatedAt: now,
      labelIds: collectionId == null
          ? Set<String>.from(source.labelIds)
          : _labelsKeptIn(source, source.workspaceId, collectionId),
      owner: source.owner,
    );
    _notes.insert(0, copy);
    _notes.sort((a, b) => a.position.compareTo(b.position));
    notifyListeners();
    _enqueue(_createOp(copy));
    if (copy.labelIds.isNotEmpty) {
      _enqueue(
        PendingOp(
          PendingOpKind.patch,
          id: copy.id,
          data: {'label_ids': copy.labelIds.toList()},
        ),
      );
    }
    return copy;
  }
}
