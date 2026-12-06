import '../widgets/duplicate_workspace_dialog.dart';
import '../widgets/collection_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../models/workspace.dart';
import '../state/notes_store.dart';
import '../util/motion.dart';
import '../util/label_style.dart';
import '../theme.dart';
import '../state/settings_store.dart' show PaletteEntry;
import '../util/snack.dart';
import '../util/workspace_stats.dart';
import '../widgets/empty_state.dart';
import '../widgets/form_dialog.dart';
import '../widgets/workspace_ai_section.dart';
import '../widgets/workspace_menu.dart';
import 'workspace_stats_screen.dart';
import '../widgets/form_error_banner.dart';
import '../widgets/row_aligned_field.dart';
import '../widgets/user_avatar.dart';
import '../l10n/l10n.dart';

/// Settings for one workspace: its name, which views it offers, who is in it,
/// what AI it allows, what it holds, and how to delete or leave it.
///
/// A page rather than a dialog at every width, unlike the short forms that go
/// through [showFormDialog]: these settings belong to the workspace the way the
/// account's belong to the account, and they are read as often as they are
/// changed.
class WorkspaceSettingsScreen extends StatelessWidget {
  final String workspaceId;

  const WorkspaceSettingsScreen({super.key, required this.workspaceId});

  static Route<void> route(String workspaceId) => MaterialPageRoute(
    builder: (_) => WorkspaceSettingsScreen(workspaceId: workspaceId),
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final workspace = store.workspaceById(workspaceId);

    if (workspace == null) {
      // Deleted or left on another device while this page was open.
      return Scaffold(
        appBar: AppBar(title: Text(context.l10n.workspace)),
        body: EmptyState(
          icon: Icons.workspaces_outlined,
          message: context.l10n.workspaceGone,
        ),
      );
    }

    final isOwner = workspace.isOwnedBy(store.currentUserId);

    return Scaffold(
      // A sheet of rows, like the app's own Settings page: it sits on the
      // surface rather than on the canvas, which is reserved for screens whose
      // content is cards.
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(title: Text(workspace.name)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              SectionHeader(context.l10n.general),
              ListTile(
                leading: const Icon(Icons.workspaces_outlined),
                title: Text(workspace.name),
                subtitle: Text(
                  isOwner
                      ? context.l10n.ownedByYou
                      : context.l10n.ownedBy(
                          workspace.owner?.name ?? context.l10n.someoneElse,
                        ),
                ),
                trailing: isOwner
                    ? IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: context.l10n.renameWorkspace,
                        onPressed: () =>
                            WorkspaceNameDialog.rename(context, workspace),
                      )
                    : null,
              ),
              const Divider(height: 32),
              SectionHeader(context.l10n.collections),
              for (final c in workspace.collections)
                ListTile(
                  leading: Icon(
                    c.icon == null
                        ? Icons.folder_outlined
                        : labelIconFor(c.icon),
                    color: PaletteEntry.hexToColor(c.color),
                  ),
                  title: Text(c.name, overflow: TextOverflow.ellipsis),
                  subtitle: Text(switch (c.layout) {
                    'board' => context.l10n.layoutBoard,
                    'calendar' => context.l10n.layoutCalendar,
                    'tasks' => context.l10n.layoutTasks,
                    'list' => context.l10n.layoutList,
                    _ => context.l10n.layoutMasonry,
                  }),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => CollectionSettings.show(context, collection: c),
                ),
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(context.l10n.newCollection),
                onTap: () =>
                    CollectionSettings.show(context, workspaceId: workspace.id),
              ),
              const Divider(height: 32),
              ListTile(
                leading: const Icon(Icons.copy_outlined),
                title: Text(context.l10n.duplicateWorkspace),
                subtitle: Text(context.l10n.duplicateWorkspaceHint),
                onTap: () => DuplicateWorkspaceDialog.show(context, workspace),
              ),
              SectionHeader(context.l10n.statistics),
              _StatisticsTile(workspaceId: workspace.id),
              const Divider(height: 32),
              SectionHeader(context.l10n.people),
              _PeopleSection(workspace: workspace, isOwner: isOwner),
              const Divider(height: 32),
              SectionHeader(context.l10n.ai),
              WorkspaceAiSection(workspace: workspace, isOwner: isOwner),
              const Divider(height: 32),
              SectionHeader(context.l10n.settingsDangerZone),
              _DangerZone(workspace: workspace, isOwner: isOwner),
            ],
          ),
        ),
      ),
    );
  }
}

/// The same small caps header the account settings use, so the two settings
/// pages read as one family.
class SectionHeader extends StatelessWidget {
  final String title;
  const SectionHeader(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(title, style: sectionLabelStyle(Theme.of(context))),
    );
  }
}

class _StatisticsTile extends StatelessWidget {
  final String workspaceId;

  const _StatisticsTile({required this.workspaceId});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    // Counted the same way the page itself counts, so the summary can never
    // disagree with the headline the tap leads to.
    final stats = computeWorkspaceStats(
      notes: store.notesInWorkspace(workspaceId),
      labels: store.labelsInWorkspace(workspaceId),
      stages: store.stagesInWorkspace(workspaceId),
      now: DateTime.now(),
    );
    return ListTile(
      leading: const Icon(Icons.insights_outlined),
      title: Text(context.l10n.statistics),
      subtitle: Text(
        '${context.l10n.notesCount(stats.activeNotes)} · '
        '${context.l10n.labelsCount(stats.labelCount)}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          Navigator.of(context).push(WorkspaceStatsScreen.route(workspaceId)),
    );
  }
}

class _PeopleSection extends StatefulWidget {
  final Workspace workspace;
  final bool isOwner;

  const _PeopleSection({required this.workspace, required this.isOwner});

  @override
  State<_PeopleSection> createState() => _PeopleSectionState();
}

/// People's avatars on the roster.
const double _avatarRadius = 16;

/// A Material 3 [ListTile]'s default end padding, where its trailing
/// button sits.
const double _kListTileEndInset = 24;

class _PeopleSectionState extends State<_PeopleSection> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    final email = _controller.text.trim();
    if (email.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<NotesStore>().addWorkspaceMember(
        widget.workspace.id,
        email,
      );
      _controller.clear();
    } on ApiException catch (e) {
      _error = e.serverMessage;
    } catch (_) {
      _error = L10n.current.serverUnreachableNow;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _remove(String? userId) {
    if (userId == null) return;
    final store = context.read<NotesStore>();
    final leaving = userId == store.currentUserId;
    store.removeWorkspaceMember(widget.workspace.id, userId);
    // Leaving takes the workspace away, and with it this page.
    if (leaving) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final workspace = widget.workspace;
    final me = store.currentUserId;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          horizontalTitleGap: avatarTitleGap(_avatarRadius),
          leading: UserAvatar(
            userId: workspace.owner?.id,
            version: workspace.owner?.avatar,
            radius: _avatarRadius,
            fallback: Text(workspaceInitial(workspace.owner?.name ?? '?')),
          ),
          title: Text(
            widget.isOwner
                ? context.l10n.you
                : (workspace.owner?.name ?? context.l10n.owner),
          ),
          subtitle: Text(context.l10n.owner),
        ),
        for (final member in workspace.members)
          ListTile(
            horizontalTitleGap: avatarTitleGap(_avatarRadius),
            leading: UserAvatar(
              userId: member.id,
              version: member.avatar,
              radius: _avatarRadius,
              backgroundColor: scheme.secondaryContainer,
              fallback: Text(workspaceInitial(member.name)),
            ),
            title: Text(
              member.id == me ? context.l10n.nameYou(member.name) : member.name,
            ),
            subtitle: Text(context.l10n.member),
            trailing: (widget.isOwner || member.id == me)
                ? IconButton(
                    icon: Icon(member.id == me ? Icons.logout : Icons.close),
                    tooltip: member.id == me
                        ? context.l10n.leaveWorkspace
                        : context.l10n.remove,
                    onPressed: () => _remove(member.id),
                  )
                : null,
          ),
        if (widget.isOwner) ...[
          const SizedBox(height: kSpaceSm),
          Padding(
            // Inset like the roster rows above, so Send sits in the same
            // column as their remove buttons.
            padding: const EdgeInsetsDirectional.only(
              start: kSpaceLg,
              end: _kListTileEndInset,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    keyboardType: TextInputType.emailAddress,
                    decoration: rowAlignedFieldDecoration(
                      hint: context.l10n.inviteByEmail,
                      icon: Icons.person_add_alt,
                    ),
                    onSubmitted: (_) => _invite(),
                  ),
                ),
                const SizedBox(width: kSpaceSm),
                _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        icon: const Icon(Icons.send),
                        tooltip: context.l10n.invite,
                        onPressed: _invite,
                      ),
              ],
            ),
          ),
          AnimatedFormError(
            message: _error,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(
            widget.isOwner
                ? context.l10n.membersHint
                : context.l10n.membersHintNotOwner,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _DangerZone extends StatelessWidget {
  final Workspace workspace;
  final bool isOwner;

  const _DangerZone({required this.workspace, required this.isOwner});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final scheme = Theme.of(context).colorScheme;

    if (store.canDeleteWorkspace(workspace.id)) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l10n.deleteWorkspaceHint,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: kSpaceMd),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.delete_outline),
              label: Text(context.l10n.deleteWorkspace),
              onPressed: () => _confirmDelete(context, store),
            ),
          ],
        ),
      );
    }
    if (!isOwner) {
      return ListTile(
        leading: const Icon(Icons.logout),
        title: Text(context.l10n.leaveWorkspace),
        subtitle: Text(context.l10n.leaveWorkspaceHint),
        onTap: () {
          final me = store.currentUserId;
          if (me == null) return;
          store.removeWorkspaceMember(workspace.id, me);
          Navigator.of(context).pop();
        },
      );
    }
    // The workspace created with the account: it has nowhere to hand its notes
    // over to, so it can be neither deleted nor left.
    return ListTile(
      leading: Icon(Icons.lock_outline, color: scheme.onSurfaceVariant),
      title: Text(context.l10n.defaultWorkspace),
      subtitle: Text(context.l10n.defaultWorkspaceHint),
      enabled: false,
    );
  }

  Future<void> _confirmDelete(BuildContext context, NotesStore store) async {
    final noteCount = store
        .notesInWorkspace(workspace.id)
        .where((note) => !note.trashed)
        .length;
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _DeleteWorkspaceDialog(workspace: workspace, noteCount: noteCount),
    );
    if (confirmed != true || !navigator.mounted) return;
    await Motion.waitForOverlayDismissal(navigator.context);
    if (!navigator.mounted) return;
    store.deleteWorkspace(workspace.id);
    navigator.pop();
    showAppSnack(
      L10n.current.deletedThing(workspace.name),
      icon: Icons.delete_outline,
      kind: SnackKind.danger,
    );
  }
}

/// Deleting a workspace permanently removes its notes, attachments, shared
/// taxonomy, and roster, so the name confirmation makes the destructive scope
/// explicit.
class _DeleteWorkspaceDialog extends StatefulWidget {
  final Workspace workspace;
  final int noteCount;

  const _DeleteWorkspaceDialog({
    required this.workspace,
    required this.noteCount,
  });

  @override
  State<_DeleteWorkspaceDialog> createState() => _DeleteWorkspaceDialogState();
}

class _DeleteWorkspaceDialogState extends State<_DeleteWorkspaceDialog> {
  final _controller = TextEditingController();
  String _typed = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _matches => _typed == widget.workspace.name;

  void _submit() {
    if (_matches) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final noteCount = widget.noteCount;
    final deletionMessage = context.l10n.deleteWorkspaceBody(noteCount);
    return AppDialog(
      title: Text(context.l10n.deleteThingTitle(widget.workspace.name)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(deletionMessage),
          const SizedBox(height: kSpaceLg),
          Wrap(
            spacing: kSpaceInline,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.l10n.typeToConfirmBefore,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              ActionChip(
                avatar: const Icon(Icons.copy_outlined, size: 16),
                label: Text(widget.workspace.name),
                tooltip: context.l10n.copyWorkspaceName,
                onPressed: () => Clipboard.setData(
                  ClipboardData(text: widget.workspace.name),
                ),
              ),
              Text(
                context.l10n.typeToConfirmAfter,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: kSpaceSm),
          TextField(
            controller: _controller,
            autofocus: true,
            decoration: const InputDecoration(
              isDense: true,
              border: kFieldBorder,
            ),
            onChanged: (v) => setState(() => _typed = v),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: scheme.error),
          onPressed: _matches ? _submit : null,
          child: Text(context.l10n.delete),
        ),
      ],
    );
  }
}
