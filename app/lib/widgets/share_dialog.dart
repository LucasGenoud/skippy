import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../state/notes_store.dart';
import '../theme.dart';
import '../util/motion.dart';
import '../util/snack.dart';
import 'form_dialog.dart';
import 'public_link_dialog.dart';
import 'form_error_banner.dart';
import 'row_aligned_field.dart';
import 'user_avatar.dart';
import '../l10n/l10n.dart';

/// Collaborator management for a note. Owners add/remove people by email;
/// collaborators can see the roster and leave.
/// Collaborators' avatars in the dialog.
const double _avatarRadius = 16;

/// The send button, and the spinner that takes its place without moving
/// anything.
const double _kSendButtonSize = 40;
const double _kSpinnerSize = 20;

class ShareDialog extends StatefulWidget {
  final String noteId;
  const ShareDialog({super.key, required this.noteId});

  /// Returns true if the current user left the note (caller should close the
  /// editor too).
  static Future<bool> show(BuildContext context, String noteId) async {
    final left = await showFormDialog<bool>(
      context,
      builder: (_) => ShareDialog(noteId: noteId),
    );
    return left ?? false;
  }

  @override
  State<ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<ShareDialog> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final email = _controller.text.trim();
    if (email.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<NotesStore>().addCollaborator(widget.noteId, email);
      _controller.clear();
    } on ApiException catch (e) {
      _error = e.serverMessage;
    } catch (_) {
      _error = L10n.current.serverUnreachableNow;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final note = store.noteById(widget.noteId);
    if (note == null) {
      return FormDialog(
        title: Text(context.l10n.collaborators),
        content: Text(context.l10n.noteGone),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.close),
          ),
        ],
      );
    }
    final me = store.currentUserId;
    final isOwner = note.isOwnedBy(me);
    final scheme = Theme.of(context).colorScheme;

    return FormDialog(
      title: Text(context.l10n.collaborators),
      width: kDialogWidth,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: kModalRowPadding,
            shape: kRoundedShape,
            horizontalTitleGap: avatarTitleGap(_avatarRadius),
            leading: UserAvatar(
              userId: note.owner?.id,
              version: note.owner?.avatar,
              radius: _avatarRadius,
              fallback: Text(
                (note.owner?.name ?? '?').substring(0, 1).toUpperCase(),
              ),
            ),
            title: Text(note.owner?.name ?? context.l10n.you),
            subtitle: Text(context.l10n.owner),
            dense: true,
          ),
          for (final collaborator in note.collaborators)
            ListTile(
              contentPadding: kModalRowPadding,
              shape: kRoundedShape,
              dense: true,
              horizontalTitleGap: avatarTitleGap(_avatarRadius),
              leading: UserAvatar(
                userId: collaborator.id,
                version: collaborator.avatar,
                radius: _avatarRadius,
                backgroundColor: scheme.secondaryContainer,
                fallback: Text(collaborator.name.substring(0, 1).toUpperCase()),
              ),
              title: Text(
                collaborator.id == me
                    ? context.l10n.nameYou(collaborator.name)
                    : collaborator.name,
              ),
              trailing: (isOwner || collaborator.id == me)
                  ? IconButton(
                      icon: Icon(
                        collaborator.id == me ? Icons.logout : Icons.close,
                      ),
                      tooltip: collaborator.id == me
                          ? context.l10n.leaveNote
                          : context.l10n.remove,
                      onPressed: () {
                        final leaving = collaborator.id == me;
                        store.removeCollaborator(
                          widget.noteId,
                          collaborator.id,
                        );
                        if (leaving) {
                          Navigator.of(context).pop(true);
                        }
                      },
                    )
                  : null,
            ),
          if (isOwner) ...[
            const SizedBox(height: kSpaceSm),
            // Inset like the rows above, so Share sits in the same column as
            // their remove buttons.
            Padding(
              padding: EdgeInsetsDirectional.only(end: kModalRowPadding.right),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: rowAlignedFieldDecoration(
                        hint: context.l10n.addPeopleByEmail,
                        icon: Icons.person_add_alt,
                        indent: kModalRowPadding.left,
                      ),
                      onSubmitted: (_) => _add(),
                    ),
                  ),
                  const SizedBox(width: kSpaceSm),
                  AnimatedSwitcher(
                    duration: Motion.fast,
                    switchInCurve: Motion.standard,
                    switchOutCurve: Motion.standard,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(scale: animation, child: child),
                    ),
                    child: _busy
                        ? const Padding(
                            key: ValueKey('busy'),
                            padding: EdgeInsets.all(
                              (_kSendButtonSize - _kSpinnerSize) / 2,
                            ),
                            child: SizedBox(
                              width: _kSpinnerSize,
                              height: _kSpinnerSize,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : IconButton(
                            key: const ValueKey('send'),
                            icon: const Icon(Icons.send),
                            tooltip: context.l10n.share,
                            onPressed: _add,
                          ),
                  ),
                ],
              ),
            ),
            AnimatedFormError(
              message: _error,
              padding: const EdgeInsets.only(top: kSpaceSm),
            ),
            const SizedBox(height: kSpaceSm),
            const Divider(height: 24),
            // Sharing with an account and sharing with the world are different
            // enough to keep apart: one grants editing, the other grants
            // reading to anyone holding a URL.
            ListTile(
              contentPadding: kModalRowPadding,
              shape: kRoundedShape,
              leading: const Icon(Icons.link),
              title: Text(context.l10n.publicLink),
              subtitle: Text(context.l10n.publicLinkHint),
              onTap: () => PublicLinkDialog.show(
                context,
                target: PublicLinkTarget.note(widget.noteId, note.title),
                api: store.api,
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: kSpaceLg),
              child: Text(
                context.l10n.everyoneCanEdit,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.done),
        ),
      ],
    );
  }
}

/// Shares a set of owned notes with one person. A single-note dialog exposes
/// its full collaborator roster; this focused form intentionally only adds a
/// person to every eligible note in the current selection.
class BulkShareDialog extends StatefulWidget {
  final List<String> noteIds;
  const BulkShareDialog({super.key, required this.noteIds});

  /// [anchor] is the control that opened it ([showFormDialog]).
  static Future<void> show(
    BuildContext context,
    Iterable<String> noteIds, {
    Rect? anchor,
  }) {
    final ids = noteIds.toList(growable: false);
    if (ids.isEmpty) return Future.value();
    return showFormDialog<void>(
      context,
      anchor: anchor,
      builder: (_) => BulkShareDialog(noteIds: ids),
    );
  }

  @override
  State<BulkShareDialog> createState() => _BulkShareDialogState();
}

class _BulkShareDialogState extends State<BulkShareDialog> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _share(List<String> noteIds) async {
    final email = _controller.text.trim();
    if (email.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    var shared = 0;
    try {
      final store = context.read<NotesStore>();
      for (final id in noteIds) {
        await store.addCollaborator(id, email);
        shared++;
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      showAppSnack(
        L10n.current.notesShared(shared),
        icon: Icons.person_add_alt_outlined,
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.serverMessage);
    } catch (_) {
      if (mounted) setState(() => _error = L10n.current.serverUnreachableNow);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final ownedIds = [
      for (final id in widget.noteIds)
        if (store.noteById(id)?.isOwnedBy(store.currentUserId) == true) id,
    ];
    final skipped = widget.noteIds.length - ownedIds.length;
    final scheme = Theme.of(context).colorScheme;
    return FormDialog(
      title: Text(context.l10n.shareNotesTitle(ownedIds.length)),
      width: kDialogWidth,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.everyoneAddedCanEdit,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (skipped > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.l10n.sharedNotesExcluded(skipped),
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: kSpaceLg),
          TextField(
            controller: _controller,
            autofocus: true,
            enabled: ownedIds.isNotEmpty && !_busy,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              hintText: context.l10n.addPersonByEmail,
              prefixIcon: const Icon(Icons.person_add_alt_outlined),
              errorText: _error,
            ),
            onSubmitted: (_) => _share(ownedIds),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton.icon(
          onPressed: ownedIds.isEmpty || _busy ? null : () => _share(ownedIds),
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.person_add_alt_outlined),
          label: Text(context.l10n.share),
        ),
      ],
    );
  }
}
