part of 'notes_store.dart';

/// The calls that wait for the server: sharing, version history and semantic search.
extension NotesStoreSharing on NotesStore {
  /// Await-based (not queued): the dialog wants immediate success/failure.
  /// Throws [ApiException] with a friendly `serverMessage` on rejection.
  Future<void> addCollaborator(String noteId, String email) async {
    await _pushPending(noteId);
    final updated = await api.addCollaborator(noteId, email);
    final local = noteById(noteId);
    if (local != null) {
      _replace(local.copyWith(collaborators: updated.collaborators));
    }
  }

  void removeCollaborator(String noteId, String userId) {
    final note = noteById(noteId);
    if (note == null) return;
    if (userId == currentUserId) {
      // Leaving a shared note removes it from our shelf entirely.
      _notes.removeWhere((n) => n.id == noteId);
      notifyListeners();
    } else {
      final left = note.copyWith(
        collaborators: note.collaborators.where((c) => c.id != userId).toList(),
      );
      _replace(
        note.assignee?.id == userId
            ? left.copyWith(assignee: _assigneeKeptIn(left, note.workspaceId))
            : left,
      );
    }
    _enqueue(
      PendingOp(
        PendingOpKind.removeCollaborator,
        id: noteId,
        data: {'userId': userId},
      ),
    );
  }

  /// Ensure the server has this note and every pending edit to it before an
  /// await-based call that reads or mutates server-side state: history must
  /// reflect edits still sitting in the local queue, and sharing needs the
  /// note to exist there.
  Future<void> _pushPending(String noteId) async {
    final timer = _saveDebounce.remove(noteId);
    timer?.cancel();
    if (_drafts.contains(noteId)) {
      _materializeIfNeeded(noteId);
    } else if (timer != null) {
      _enqueueContentPatch(noteId);
    }
    await _drainQueue();
  }

  /// A note's edit history, newest first. Flushes pending edits first so the
  /// timeline includes what the user just typed. Throws [ApiException] on
  /// server/network failure (the UI surfaces it).
  Future<List<NoteVersion>> noteVersions(String id) async {
    await _pushPending(id);
    return api.fetchNoteVersions(id);
  }

  /// Roll a note back to a past version. The server checkpoints the current
  /// state first (so this is reversible), and returns the updated note, which
  /// replaces the local copy.
  Future<void> restoreNoteVersion(String id, String versionId) async {
    await _pushPending(id);
    final updated = await api.restoreNoteVersion(id, versionId);
    _serverUpdatedAt[id] = updated.updatedAt.toUtc().toIso8601String();
    if (noteById(id) != null) _replace(updated);
  }

  /// Ranked note ids for a meaning-based query, filtered to notes we
  /// actually have locally (never trashed ones). Throws on server errors so
  /// the UI can fall back to keyword search.
  Future<List<Note>> semanticSearch(String query) async {
    final ids = await api.semanticSearch(
      query,
      workspaceId: _activeWorkspaceId,
    );
    return [
      for (final id in ids)
        if (noteById(id) case final Note note)
          if (!note.trashed) note,
    ];
  }
}
