import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/api_token.dart';
import '../../models/workspace.dart';
import '../../state/notes_store.dart';
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../../util/snack.dart';
import '../animated_reveal.dart';
import '../confirm_dialog.dart';
import '../form_dialog.dart';
import '../state_cross_fade.dart';

const _maxNameLength = 80;

/// Past this many, a reach is counted rather than spelled out.
const _maxNamedWorkspaces = 2;

/// "Home, Work", or "4 workspaces".
String _reachLabel(List<String> ids, List<Workspace> workspaces) {
  if (ids.length > _maxNamedWorkspaces) {
    return L10n.current.tokenWorkspaceCount(ids.length);
  }
  final names = {for (final w in workspaces) w.id: w.name};
  return [
    for (final id in ids) names[id] ?? L10n.current.tokenOneWorkspace,
  ].join(', ');
}

/// The row that opens [AiAccessSection]'s page: how many tokens there are,
/// counted again once that page closes. Offline it says what they are for.
class AiAccessTile extends StatefulWidget {
  final IconData icon;

  /// Opens the page; completes once it closes.
  final Future<void> Function() onOpen;

  const AiAccessTile({super.key, required this.icon, required this.onOpen});

  @override
  State<AiAccessTile> createState() => _AiAccessTileState();
}

class _AiAccessTileState extends State<AiAccessTile> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final tokens = await context.read<SettingsStore>().api.fetchApiTokens();
      if (mounted) {
        setState(() => _count = tokens.length);
      }
    } catch (_) {
      // The page itself reports the failure, with a retry.
    }
  }

  Future<void> _open() async {
    await widget.onOpen();
    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListTile(
      leading: Icon(widget.icon),
      title: Text(l10n.assistantAccess),
      subtitle: StateCrossFade(
        state: _count == 0,
        child: Text(
          _count == 0 ? l10n.assistantAccessHint : l10n.tokensLive(_count),
        ),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: _open,
    );
  }
}

/// Personal access tokens, which let an AI assistant reach these notes over
/// MCP. Each one is created here, shown once, and revocable here.
class AiAccessSection extends StatefulWidget {
  const AiAccessSection({super.key});

  @override
  State<AiAccessSection> createState() => _AiAccessSectionState();
}

class _AiAccessSectionState extends State<AiAccessSection> {
  List<ApiToken>? _tokens;
  String? _error;
  bool _loading = true;

  /// Revoked since the last load. Their rows stay mounted long enough to
  /// collapse instead of vanishing from the middle of the list.
  final Set<String> _revoked = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<NotesStore>().api;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tokens = await api.fetchApiTokens();
      if (!mounted) return;
      setState(() {
        _tokens = tokens;
        _revoked.clear();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = context.l10n.serverUnreachableNow;
      });
    }
  }

  Future<void> _create() async {
    final api = context.read<NotesStore>().api;
    final workspaces = context.read<NotesStore>().workspaces;
    final request = await showFormDialog<_TokenRequest>(
      context,
      builder: (_) => _NewTokenDialog(workspaces: workspaces),
    );
    if (request == null || !mounted) return;

    final CreatedApiToken created;
    try {
      created = await api.createApiToken(request.name, request.access);
    } catch (_) {
      showAppSnack(
        L10n.current.tokenCreateFailed,
        icon: Icons.error_outline,
        kind: SnackKind.danger,
      );
      return;
    }
    if (!mounted) return;
    setState(() => _tokens = [...?_tokens, created.token]);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _TokenCreatedDialog(created: created, baseUrl: api.baseUrl),
    );
  }

  Future<void> _changeAccess(ApiToken token) async {
    final api = context.read<NotesStore>().api;
    final workspaces = context.read<NotesStore>().workspaces;
    final access = await showFormDialog<TokenAccess>(
      context,
      builder: (_) => _AccessDialog(token: token, workspaces: workspaces),
    );
    if (access == null || !mounted) return;
    try {
      final updated = await api.updateApiToken(token.id, access);
      if (!mounted) return;
      setState(
        () => _tokens = [
          for (final other in _tokens ?? const <ApiToken>[])
            other.id == updated.id ? updated : other,
        ],
      );
      showAppSnack(L10n.current.tokenUpdated, icon: Icons.key_outlined);
    } catch (_) {
      showAppSnack(
        L10n.current.tokenUpdateFailed,
        icon: Icons.error_outline,
        kind: SnackKind.danger,
      );
    }
  }

  Future<void> _revoke(ApiToken token) async {
    final api = context.read<NotesStore>().api;
    final confirmed = await confirmAction(
      context,
      title: context.l10n.tokenRevokeTitle(token.name),
      body: context.l10n.tokenRevokeBody,
      action: context.l10n.revoke,
    );
    if (!confirmed) return;
    try {
      await api.deleteApiToken(token.id);
      if (!mounted) return;
      setState(() => _revoked.add(token.id));
      showAppSnack(L10n.current.tokenRevoked, icon: Icons.key_off_outlined);
    } catch (_) {
      showAppSnack(
        L10n.current.tokenRevokeFailed,
        icon: Icons.error_outline,
        kind: SnackKind.danger,
      );
    }
  }

  List<ApiToken> get _live => [
    for (final token in _tokens ?? const <ApiToken>[])
      if (!_revoked.contains(token.id)) token,
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: Motion.reduced(context) ? Duration.zero : Motion.base,
      curve: Motion.emphasized,
      alignment: Alignment.topCenter,
      child: StateCrossFade(
        alignment: Alignment.topCenter,
        state: (_loading, _error != null),
        child: _content(context),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_loading) {
      return ListTile(
        leading: Icon(Icons.smart_toy_outlined),
        title: Text(context.l10n.assistantAccess),
        subtitle: Text(context.l10n.loading),
      );
    }
    if (_error != null) {
      return ListTile(
        leading: Icon(Icons.smart_toy_outlined, color: scheme.error),
        title: Text(context.l10n.assistantAccess),
        subtitle: Text(_error!),
        trailing: IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: context.l10n.tryAgain,
          onPressed: _load,
        ),
      );
    }

    final live = _live.length;
    final settings = context.watch<SettingsStore>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.smart_toy_outlined),
          title: Text(context.l10n.assistantAccess),
          subtitle: Text(
            live == 0
                ? context.l10n.assistantAccessHint
                : context.l10n.tokensLive(live),
          ),
          trailing: TextButton.icon(
            key: const Key('new-api-token'),
            icon: const Icon(Icons.add),
            label: Text(context.l10n.tokenNew),
            onPressed: _create,
          ),
        ),
        for (final token in _tokens ?? const <ApiToken>[])
          AnimatedReveal(
            key: ValueKey(token.id),
            child: _revoked.contains(token.id)
                ? null
                : _tokenTile(token, settings),
          ),
      ],
    );
  }

  Widget _tokenTile(ApiToken token, SettingsStore settings) {
    final used = token.lastUsedAt;
    final workspaceIds = token.workspaceIds;
    final reach = workspaceIds == null
        ? ''
        : '${context.l10n.tokenOnly(_reachLabel(workspaceIds, context.read<NotesStore>().workspaces))} · ';
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.only(left: 32, right: 8),
      leading: Icon(token.scope.icon, size: 20),
      title: Text(token.name, overflow: TextOverflow.ellipsis),
      onTap: () => _changeAccess(token),
      subtitle: Text(
        '${token.scope.label} · $reach'
        '${used == null ? context.l10n.tokenNeverUsed : context.l10n.tokenLastUsed(settings.formatDate(used))}',
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        icon: const Icon(Icons.key_off_outlined, size: 18),
        tooltip: context.l10n.tokenRevoke,
        onPressed: () => _revoke(token),
      ),
    );
  }
}

typedef _TokenRequest = ({String name, TokenAccess access});

/// Names a token and picks what it may do, and where.
class _NewTokenDialog extends StatefulWidget {
  final List<Workspace> workspaces;

  const _NewTokenDialog({required this.workspaces});

  @override
  State<_NewTokenDialog> createState() => _NewTokenDialogState();
}

class _NewTokenDialogState extends State<_NewTokenDialog> {
  final _name = TextEditingController();
  TokenAccess _access = (scope: TokenScope.read, workspaceIds: null);

  bool get _ready => _name.text.trim().isNotEmpty && _access.reachesSomething;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_ready) {
      return;
    }
    final _TokenRequest request = (name: _name.text.trim(), access: _access);
    Navigator.pop(context, request);
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: Text(context.l10n.tokenNewTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('api-token-name'),
            controller: _name,
            autofocus: true,
            maxLength: _maxNameLength,
            decoration: InputDecoration(
              labelText: context.l10n.paletteName,
              hintText: context.l10n.tokenNameExample,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: kSpaceSm),
          _AccessFields(
            access: _access,
            workspaces: widget.workspaces,
            onChanged: (access) => setState(() => _access = access),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          key: const Key('create-api-token'),
          onPressed: _ready ? _submit : null,
          child: Text(context.l10n.create),
        ),
      ],
    );
  }
}

/// Changes what an existing token may do and where. Its secret stays.
class _AccessDialog extends StatefulWidget {
  final ApiToken token;
  final List<Workspace> workspaces;

  const _AccessDialog({required this.token, required this.workspaces});

  @override
  State<_AccessDialog> createState() => _AccessDialogState();
}

class _AccessDialogState extends State<_AccessDialog> {
  late TokenAccess _access = (
    scope: widget.token.scope,
    // A workspace the account has since left cannot be granted again.
    workspaceIds: widget.token.workspaceIds
        ?.where((id) => widget.workspaces.any((w) => w.id == id))
        .toList(),
  );

  bool get _changed {
    final now = _access.workspaceIds?.toSet();
    final was = widget.token.workspaceIds?.toSet();
    return _access.scope != widget.token.scope || !setEquals(now, was);
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: Text(widget.token.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AccessFields(
            access: _access,
            workspaces: widget.workspaces,
            onChanged: (access) => setState(() => _access = access),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          key: const Key('save-api-token-access'),
          onPressed: _changed && _access.reachesSomething
              ? () => Navigator.pop(context, _access)
              : null,
          child: Text(context.l10n.save),
        ),
      ],
    );
  }
}

extension on TokenAccess {
  /// A token limited to no workspace at all would be no use.
  bool get reachesSomething => workspaceIds == null || workspaceIds!.isNotEmpty;
}

/// What a token may do, and where.
class _AccessFields extends StatelessWidget {
  final TokenAccess access;
  final List<Workspace> workspaces;
  final ValueChanged<TokenAccess> onChanged;

  const _AccessFields({
    required this.access,
    required this.workspaces,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final (:scope, :workspaceIds) = access;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormSectionLabel(context.l10n.tokenWhatItMayDo),
        _ScopeButtons(
          scope: scope,
          onChanged: (scope) =>
              onChanged((scope: scope, workspaceIds: workspaceIds)),
        ),
        // One workspace leaves nothing to choose, unless the token is already
        // limited.
        if (workspaces.length > 1 || workspaceIds != null) ...[
          const SizedBox(height: kSpaceLg),
          FormSectionLabel(context.l10n.tokenWhere),
          _WorkspaceChecks(
            chosen: workspaceIds,
            workspaces: workspaces,
            onChanged: (ids) => onChanged((scope: scope, workspaceIds: ids)),
          ),
        ],
        const SizedBox(height: kSpaceSm),
        _ScopeHint(
          scope: scope,
          where: workspaceIds == null
              ? context.l10n.tokenEveryWorkspace
              : _reachLabel(workspaceIds, workspaces),
          reachesSomething: access.reachesSomething,
        ),
      ],
    );
  }
}

/// "All workspaces", or any number of them picked one by one.
class _WorkspaceChecks extends StatelessWidget {
  /// Null for every workspace.
  final List<String>? chosen;
  final List<Workspace> workspaces;
  final ValueChanged<List<String>?> onChanged;

  const _WorkspaceChecks({
    required this.chosen,
    required this.workspaces,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final chosen = this.chosen;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          key: const Key('api-token-all-workspaces'),
          contentPadding: kModalRowPadding,
          shape: kRoundedShape,
          title: Text(context.l10n.allWorkspaces),
          subtitle: Text(context.l10n.tokenAllWorkspacesHint),
          value: chosen == null,
          onChanged: (all) => onChanged(all ?? false ? null : const []),
        ),
        AnimatedReveal(
          child: chosen == null
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final workspace in workspaces)
                      CheckboxListTile(
                        contentPadding: kModalRowPadding,
                        shape: kRoundedShape,
                        title: Text(workspace.name),
                        value: chosen.contains(workspace.id),
                        onChanged: (on) => onChanged([
                          for (final id in chosen)
                            if (id != workspace.id) id,
                          if (on ?? false) workspace.id,
                        ]),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _ScopeButtons extends StatelessWidget {
  final TokenScope scope;
  final ValueChanged<TokenScope> onChanged;

  const _ScopeButtons({required this.scope, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<TokenScope>(
      showSelectedIcon: false,
      segments: [
        for (final scope in TokenScope.values)
          ButtonSegment(value: scope, label: Text(scope.label)),
      ],
      selected: {scope},
      onSelectionChanged: (selection) => onChanged(selection.single),
    );
  }
}

/// What [scope] lets a token do, in [where] for a read-only one.
class _ScopeHint extends StatelessWidget {
  final TokenScope scope;
  final String where;

  /// Without a workspace, the hint asks for one instead.
  final bool reachesSomething;

  const _ScopeHint({
    required this.scope,
    required this.where,
    required this.reachesSomething,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      switch (scope) {
        _ when !reachesSomething => context.l10n.tokenPickWorkspace,
        TokenScope.read => context.l10n.tokenReadHint(where),
        TokenScope.write => context.l10n.tokenWriteHint,
        TokenScope.manage => context.l10n.tokenManageHint,
      },
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

extension on TokenScope {
  IconData get icon => switch (this) {
    TokenScope.read => Icons.visibility_outlined,
    TokenScope.write => Icons.edit_note_outlined,
    TokenScope.manage => Icons.shield_outlined,
  };
}

/// The token's secret, shown this once, with what to paste where.
class _TokenCreatedDialog extends StatelessWidget {
  final CreatedApiToken created;
  final String baseUrl;

  const _TokenCreatedDialog({required this.created, required this.baseUrl});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppDialog(
      title: Text(context.l10n.tokenCreated),
      scrollable: true,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l10n.tokenCopyNow,
              style: TextStyle(color: theme.colorScheme.error),
            ),
            const SizedBox(height: kSpaceLg),
            _CopyField(label: context.l10n.token, value: created.secret),
            _CopyField(
              label: context.l10n.llmServerUrl,
              value: mcpUrl(baseUrl),
            ),
            _CopyField(
              label: 'Claude Code',
              value: claudeCodeCommand(baseUrl, created.secret),
            ),
            const SizedBox(height: kSpaceXs),
            Text(
              context.l10n.tokenOtherClients,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('api-token-done'),
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.done),
        ),
      ],
    );
  }
}

class _CopyField extends StatelessWidget {
  final String label;
  final String value;

  const _CopyField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormSectionLabel(label),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  value,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.content_copy, size: 18),
                tooltip: context.l10n.copyThing(label.toLowerCase()),
                onPressed: () async {
                  try {
                    await Clipboard.setData(ClipboardData(text: value));
                  } catch (_) {
                    showAppSnack(
                      L10n.current.copyFailed,
                      icon: Icons.error_outline,
                      kind: SnackKind.danger,
                    );
                    return;
                  }
                  showAppSnack(
                    L10n.current.thingCopied(label),
                    icon: Icons.content_copy,
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
