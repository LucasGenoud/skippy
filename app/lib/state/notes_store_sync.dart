part of 'notes_store.dart';

/// The durable queue of writes: one in flight at a time, retried until it lands.
extension NotesStoreSync on NotesStore {
  void _enqueue(PendingOp op) {
    if (_disposed) return;
    _localWriteRevision++;
    _queue.add(op);
    _persistNow();
    _flush();
  }

  void dismissSyncIssue(SyncIssue issue) {
    if (_syncIssues.remove(issue)) {
      _persistNow();
      notifyListeners();
      if (_queue.isEmpty) load();
    }
  }

  void retrySyncIssue(SyncIssue issue) {
    if (!_syncIssues.remove(issue)) return;
    if (issue.note case final snapshot?) {
      final restored = Note.fromJson(snapshot);
      if (noteById(restored.id) == null) {
        _notes.add(restored);
      } else {
        _replace(restored);
      }
    }
    _persistNow();
    notifyListeners();
    _enqueue(issue.operation);
  }

  /// The other side of a conflict, as the server holds it now.
  Future<Note?> conflictingNote(SyncIssue issue) async =>
      _pendingOperations.savedNote(issue.operation.id!);

  /// Settles a conflict against [theirs], the version the user compared with.
  void resolveConflict(SyncIssue issue, Note theirs, ConflictChoice choice) {
    final mine = issue.mine;
    if (mine == null || !_syncIssues.contains(issue)) {
      return;
    }
    // From here on the user has seen this version: writing over it is no
    // longer a conflict, while anything newer still is.
    _serverUpdatedAt[theirs.id] = theirs.updatedAt.toUtc().toIso8601String();
    if (choice == ConflictChoice.mine) {
      _keepMine(issue, mine);
      return;
    }
    _syncIssues.remove(issue);
    if (noteById(theirs.id) == null) {
      _notes.add(theirs);
    } else {
      _replace(theirs);
    }
    if (choice == ConflictChoice.both) {
      _addCopy(mine, L10n.current.conflictCopyTitle(mine.title).trim());
      return;
    }
    _persistNow();
    notifyListeners();
  }

  /// Sends all of [mine], not only the refused fields, so the note ends up as
  /// the version the user picked.
  void _keepMine(SyncIssue issue, Note mine) {
    final whole = SyncIssue(
      PendingOp(
        issue.operation.kind,
        id: mine.id,
        data: {
          ...issue.operation.data,
          'kind': mine.kind.wire,
          'title': mine.title,
          'content': mine.content,
          'items': Note.itemsToJson(mine.items),
        },
      ),
      issue.message,
      issue.statusCode,
      issue.note,
    );
    _syncIssues[_syncIssues.indexOf(issue)] = whole;
    retrySyncIssue(whole);
  }

  /// Wait for the serial queue to empty (used before await-based calls that
  /// depend on queued writes, like sharing right after creating).
  Future<void> _drainQueue() async {
    while (!_disposed && _queue.isNotEmpty && !_connectionDown) {
      if (_retryTimer?.isActive == true) return;
      await _flush();
      if (_queue.isNotEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  }

  Future<void> _flush() async {
    if (_disposed || _flushing) return;
    _flushing = true;
    try {
      while (!_disposed && _queue.isNotEmpty) {
        final op = _queue.first;
        try {
          // Keep exactly one mutation in flight. `Future.timeout` does not
          // cancel its underlying HTTP request; retrying after such a timeout
          // could let the original finish last and overwrite a newer queued
          // operation. ApiClient owns the real transport timeout instead.
          await _pendingOperations.run(op);
          if (_disposed) break;
          _queue.removeAt(0);
          _persistNow();
          final connectionChanged = _markConnectionUp();
          if (connectionChanged || _queue.isEmpty) notifyListeners();
        } on ApiException catch (e) {
          if (_disposed) break;
          // Authentication expiry and explicit throttling are recoverable.
          // Keep the operation durable so signing in again or waiting for the
          // server cannot silently discard an offline edit. Other 4xx
          // responses are permanent contract/permission failures.
          final decision = syncFailureDecision(e);
          if (decision.shouldDrop) {
            _syncIssues.removeWhere(
              (issue) =>
                  issue.operation.id == op.id &&
                  issue.operation.kind == op.kind &&
                  issue.statusCode == e.statusCode,
            );
            _syncIssues.add(
              SyncIssue(
                op,
                e.serverMessage,
                e.statusCode,
                op.id == null ? null : noteById(op.id!)?.toJson(),
              ),
            );
            _queue.removeAt(0);
            _persistNow();
            notifyListeners();
            continue;
          }
          _scheduleRetry(
            markConnectionDown: decision.markConnectionDown,
            delay: decision.retryDelay,
          );
          break;
        } catch (_) {
          if (!_disposed) _scheduleRetry();
          break;
        }
      }
    } finally {
      _flushing = false;
    }
    if (!_disposed &&
        _queue.isEmpty &&
        _reloadPending &&
        !_hasLocalChangesInFlight) {
      _reloadPending = false;
      load();
    }
  }

  void _scheduleRetry({
    bool markConnectionDown = true,
    Duration delay = const Duration(seconds: 5),
  }) {
    if (_disposed) return;
    if (markConnectionDown) _markConnectionDown();
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, _flush);
  }

  Future<void> retryNow() async {
    if (_disposed) return;
    _retryTimer?.cancel();
    if (_queue.isEmpty) {
      await load();
    } else {
      await _flush();
    }
  }
}
