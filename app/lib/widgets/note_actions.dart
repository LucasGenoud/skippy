import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../models/dropped_file.dart';
import '../models/note.dart';
import '../state/note_availability.dart';
import '../state/notes_store.dart';
import '../util/mime.dart';
import '../util/note_export.dart';
import '../theme.dart';
import '../util/snack.dart';
import 'form_dialog.dart';
import 'share_dialog.dart';
import '../l10n/l10n.dart';

// What the note card, the editor and the home screen all do to a note,
// written once so they cannot drift apart: each changes the store and says
// what happened, with an undo where there is one.

/// Archives [note], or brings it back out of the archive, offering an undo.
void toggleArchive(NotesStore store, Note note) {
  final wasArchived = note.archived;
  store.setArchived(note.id, !wasArchived);
  showAppSnack(
    wasArchived ? L10n.current.noteUnarchived : L10n.current.noteArchived,
    icon: wasArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
    actionLabel: L10n.current.undo,
    onAction: () => store.setArchived(note.id, wasArchived),
  );
}

/// Moves the note to Trash, offering an undo.
void trashNote(NotesStore store, String id) {
  store.moveToTrash(id);
  showAppSnack(
    L10n.current.noteMovedToTrash,
    icon: Icons.delete_outline,
    kind: SnackKind.danger,
    actionLabel: L10n.current.undo,
    onAction: () => store.restoreFromTrash(id),
  );
}

/// Puts [note] on the clipboard as plain text.
Future<void> copyNoteText(Note note) => Clipboard.setData(
  // trimRight: the export's block form ends with a blank line to separate
  // notes; a paste shouldn't carry that.
  ClipboardData(text: noteToPlainText(note).trimRight()),
);

/// Puts [notes] on the clipboard as plain text, one after another, and says
/// so: on a phone there is nothing else to show that the copy happened.
Future<void> copyNotesText(List<Note> notes) async {
  final copyable = [
    for (final note in notes)
      if (!note.isEmpty) note,
  ];
  if (copyable.isEmpty) {
    showAppSnack(L10n.current.nothingToCopy);
    return;
  }
  final text = [
    for (final note in copyable) noteToPlainText(note).trimRight(),
  ].join('\n\n');
  await Clipboard.setData(ClipboardData(text: text));
  showAppSnack(
    L10n.current.notesCopied(copyable.length),
    icon: Icons.content_copy_outlined,
  );
}

/// Files [noteId] in [workspaceId]. Labels belong to a workspace, so any the
/// note carried are dropped on the way; say so when that happened.
void moveNoteToWorkspace(NotesStore store, String noteId, String workspaceId) =>
    moveNotesToWorkspace(store, [noteId], workspaceId);

/// [moveNoteToWorkspace] for a selection, with one warning for all of it.
/// Only a note's owner can move it; the others stay where they are.
void moveNotesToWorkspace(
  NotesStore store,
  Iterable<String> noteIds,
  String workspaceId,
) {
  var droppedLabels = 0;
  for (final noteId in noteIds) {
    final note = store.noteById(noteId);
    if (note == null ||
        note.workspaceId == workspaceId ||
        !NoteAvailability(store, note).canMoveToWorkspace) {
      continue;
    }
    droppedLabels += note.labelIds
        .where((id) => store.labelById(id)?.workspaceId != workspaceId)
        .length;
    store.moveNoteToWorkspace(noteId, workspaceId);
  }
  if (droppedLabels > 0) {
    showAppSnack(
      L10n.current.labelsDroppedOnMove(droppedLabels),
      icon: Icons.warning_amber_outlined,
      kind: SnackKind.warning,
    );
  }
}

/// Opens the collaborators dialog for [note], unless there is nothing in it
/// to share yet. Answers whether the user left the note from that dialog.
Future<bool> shareNote(BuildContext context, Note? note) async {
  if (note == null || note.isEmpty) {
    showAppSnack(L10n.current.addContentBeforeSharing);
    return false;
  }
  return ShareDialog.show(context, note.id);
}

/// Has the workspace's AI rewrite the note, and says how that went. Answers
/// whether the note was rewritten.
Future<bool> rewriteWithAi(
  NotesStore store,
  String id,
  NoteRewriteTask task,
) async {
  try {
    await store.rewriteNote(id, task);
  } catch (error) {
    showAppSnack(
      L10n.current.rewriteFailed(_rewriteFailure(error)),
      icon: Icons.error_outline,
      kind: SnackKind.danger,
    );
    return false;
  }
  showAppSnack(
    L10n.current.taskComplete(task.label),
    icon: Icons.auto_fix_high_outlined,
  );
  return true;
}

/// Asks what the AI should do to a note, for a rewrite no saved task covers.
/// Answers null when dismissed or left blank.
Future<NoteRewriteTask?> askRewriteInstruction(BuildContext context) async {
  final text = await showFormDialog<String>(
    context,
    builder: (_) => const _RewriteInstructionDialog(),
  );
  final instruction = text?.trim() ?? '';
  if (instruction.isEmpty) {
    return null;
  }
  return NoteRewriteTask.freeText(instruction);
}

/// The server refuses a longer instruction.
const _maxInstructionChars = 4000;

class _RewriteInstructionDialog extends StatefulWidget {
  const _RewriteInstructionDialog();

  @override
  State<_RewriteInstructionDialog> createState() =>
      _RewriteInstructionDialogState();
}

class _RewriteInstructionDialogState extends State<_RewriteInstructionDialog> {
  final _instruction = TextEditingController();

  @override
  void dispose() {
    _instruction.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_instruction.text);

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: Text(context.l10n.rewriteWithAi),
      width: kDialogWidth,
      content: TextField(
        key: const ValueKey('rewrite-instruction'),
        controller: _instruction,
        autofocus: true,
        minLines: 2,
        maxLines: 6,
        maxLength: _maxInstructionChars,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: context.l10n.rewriteInstruction,
          hintText: context.l10n.rewriteInstructionHint,
          border: kFieldBorder,
          counterText: '',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        ListenableBuilder(
          listenable: _instruction,
          builder: (context, _) => FilledButton(
            key: const ValueKey('rewrite-instruction-submit'),
            onPressed: _instruction.text.trim().isEmpty ? null : _submit,
            child: Text(context.l10n.rewriteAction),
          ),
        ),
      ],
    );
  }
}

/// Why a rewrite failed, as a sentence: the server's own reason when it gave
/// one ("the note changed while the AI was editing it"), else what broke.
String _rewriteFailure(Object error) {
  final reason = switch (error) {
    ApiException() => error.serverMessage,
    TimeoutException() => L10n.current.aiTooSlow,
    _ => L10n.current.serverNotReached,
  };
  final sentence = reason.endsWith('.') ? reason : '$reason.';
  return sentence[0].toUpperCase() + sentence.substring(1);
}

/// [files] without the ones over the upload limit, saying so when any had to
/// be left out.
List<DroppedFile> withinUploadLimit(List<DroppedFile> files) {
  final accepted = [
    for (final file in files)
      if (file.bytes.length <= maxUploadBytes) file,
  ];
  if (accepted.length != files.length) {
    showAppSnack(
      L10n.current.filesLimited(maxUploadBytes ~/ _bytesPerMegabyte),
      icon: Icons.error_outline,
      kind: SnackKind.warning,
    );
  }
  return accepted;
}

const int _bytesPerMegabyte = 1024 * 1024;
