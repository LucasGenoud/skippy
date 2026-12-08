part of 'notes_store.dart';

/// A workspace's labels: the shared taxonomy every member sees and applies.
extension NotesStoreLabels on NotesStore {
  /// Adds a label to the open workspace, offered in [collectionId] only or,
  /// when that is null, in every collection.
  Label createLabel(
    String name, {
    String? color,
    String? icon,
    String? collectionId,
  }) {
    final workspaceId = _activeWorkspaceId ?? '';
    final label = Label(
      id: NotesStore._uuid.v4(),
      workspaceId: workspaceId,
      name: name.trim(),
      color: color,
      icon: icon,
      position: _nextLabelPosition(workspaceId),
      collectionId: collectionId,
    );
    _labels = [..._labels, label]..sort(NotesStore._byLabelPosition);
    notifyListeners();
    _enqueue(
      PendingOp(
        PendingOpKind.labelCreate,
        id: label.id,
        data: {
          'name': label.name,
          'workspaceId': label.workspaceId,
          'collectionId': ?collectionId,
          'color': color,
          'icon': icon,
          'position': label.position,
        },
      ),
    );
    return label;
  }

  /// Where a label created from [collectionId] (the open collection when
  /// null) starts out offered. With one collection there is nothing to limit
  /// it to, and limiting it anyway would hide it from the next collection.
  String? newLabelScope([String? collectionId]) =>
      collections.length > 1 ? collectionId ?? activeCollection?.id : null;

  /// A new label goes to the end of the sidebar list, matching the server.
  double _nextLabelPosition(String workspaceId) {
    var max = 0.0;
    for (final label in _labels) {
      if (label.workspaceId == workspaceId && label.position > max) {
        max = label.position;
      }
    }
    return max + kPositionGap;
  }

  /// Rename and/or restyle a label. Passing null for [color]/[icon] clears it
  /// (resets to the theme default), these are set to exactly what's given, not
  /// merged, so the editor's "no colour"/"no icon" choice sticks. [position]
  /// moves the label in the sidebar; omitting it leaves the order alone.
  void updateLabel(
    String id, {
    String? name,
    String? color,
    String? icon,
    double? position,
  }) {
    final i = _labels.indexWhere((l) => l.id == id);
    if (i == -1) return;
    final newName = (name ?? _labels[i].name).trim();
    _labels[i] = Label(
      id: id,
      workspaceId: _labels[i].workspaceId,
      name: newName,
      color: color,
      icon: icon,
      position: position ?? _labels[i].position,
      collectionId: _labels[i].collectionId,
    );
    _labels.sort(NotesStore._byLabelPosition);
    notifyListeners();
    _enqueue(
      PendingOp(
        PendingOpKind.labelUpdate,
        id: id,
        data: {
          'name': newName,
          'color': color,
          'icon': icon,
          'position': position,
        },
      ),
    );
  }

  /// Offers label [id] in [collectionId] only, or in every collection when
  /// null. Narrowing it takes it off the notes filed elsewhere, as the server
  /// does in the same write.
  void setLabelCollection(String id, String? collectionId) {
    final i = _labels.indexWhere((l) => l.id == id);
    if (i == -1) return;
    final old = _labels[i];
    final label = Label(
      id: id,
      workspaceId: old.workspaceId,
      name: old.name,
      color: old.color,
      icon: old.icon,
      position: old.position,
      collectionId: collectionId,
    );
    _labels[i] = label;
    for (var n = 0; n < _notes.length; n++) {
      final note = _notes[n];
      if (note.labelIds.contains(id) &&
          !label.fits(NotesStore._collectionOf(note))) {
        _notes[n] = note.copyWith(labelIds: {...note.labelIds}..remove(id));
      }
    }
    notifyListeners();
    _enqueue(
      PendingOp(
        PendingOpKind.labelUpdate,
        id: id,
        data: {
          'name': old.name,
          'color': old.color,
          'icon': old.icon,
          'collectionId': collectionId,
        },
      ),
    );
  }

  /// How many notes would lose label [id] if it were limited to
  /// [collectionId]: the ones carrying it from another collection.
  int notesLosingLabel(String id, String collectionId) {
    final label = labelById(id);
    if (label == null) return 0;
    return notesInWorkspace(label.workspaceId)
        .where(
          (n) =>
              n.labelIds.contains(id) &&
              NotesStore._collectionOf(n) != collectionId,
        )
        .length;
  }

  /// [note]'s labels that still apply once it is filed in [collectionId] of
  /// [workspaceId].
  Set<String> _labelsKeptIn(
    Note note,
    String workspaceId,
    String collectionId,
  ) {
    return {
      for (final id in note.labelIds)
        if (labelById(id) case final label?
            when label.workspaceId == workspaceId && label.fits(collectionId))
          id,
    };
  }

  /// Drag-reorder a label. [newIndex] is the final resting index, same
  /// convention as [moveStage].
  void moveLabel(String id, int newIndex) {
    final ordered = labels;
    final label = ordered.where((l) => l.id == id).firstOrNull;
    if (label == null) return;
    final others = [
      for (final l in ordered)
        if (l.id != id) l,
    ];
    final writes = repositionAfterMove(
      others,
      label,
      newIndex,
      (l) => l.position,
    );
    for (final (l, position) in writes) {
      updateLabel(
        l.id,
        name: l.name,
        color: l.color,
        icon: l.icon,
        position: position,
      );
    }
  }

  void deleteLabel(String id) {
    _labels.removeWhere((l) => l.id == id);
    for (var i = 0; i < _notes.length; i++) {
      if (_notes[i].labelIds.contains(id)) {
        _notes[i] = _notes[i].copyWith(
          labelIds: {..._notes[i].labelIds}..remove(id),
        );
      }
    }
    notifyListeners();
    _enqueue(PendingOp(PendingOpKind.labelDelete, id: id));
  }
}
