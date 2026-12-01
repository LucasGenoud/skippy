import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/api_token.dart';
import '../../models/workspace.dart';
import '../../state/notes_store.dart';
import '../../state/settings_store.dart';
import '../../util/motion.dart';
import '../../util/snack.dart';
import '../animated_reveal.dart';
import '../form_dialog.dart';
import '../state_cross_fade.dart';
import '../../theme.dart';
import '../../l10n/l10n.dart';

const _maxNameLength = 80;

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
      created = await api.createApiToken(
        request.name,
        request.scope,
        workspaceId: request.workspaceId,
      );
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

  Future<void> _revoke(ApiToken token) async {
    final api = context.read<NotesStore>().api;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: Text(context.l10n.tokenRevokeTitle(token.name)),
        content: Text(context.l10n.tokenRevokeBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.revoke),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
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
    final workspaceId = token.workspaceId;
    final reach = workspaceId == null
        ? ''
        : '${context.l10n.tokenOnly(context.read<NotesStore>().workspaceById(workspaceId)?.name ?? context.l10n.tokenOneWorkspace)} · ';
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.only(left: 32, right: 8),
      leading: Icon(
        token.scope == TokenScope.write
            ? Icons.edit_note_outlined
            : Icons.visibility_outlined,
        size: 20,
      ),
      title: Text(token.name, overflow: TextOverflow.ellipsis),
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

typedef _TokenRequest = ({String name, TokenScope scope, String? workspaceId});

/// Names a token and picks what it may do, and where.
class _NewTokenDialog extends StatefulWidget {
  final List<Workspace> workspaces;

  const _NewTokenDialog({required this.workspaces});

  @override
  State<_NewTokenDialog> createState() => _NewTokenDialogState();
}

class _NewTokenDialogState extends State<_NewTokenDialog> {
  final _name = TextEditingController();
  TokenScope _scope = TokenScope.read;

  /// The one workspace it reaches; null for all of them.
  String? _workspaceId;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      return;
    }
    final _TokenRequest request = (
      name: name,
      scope: _scope,
      workspaceId: _workspaceId,
    );
    Navigator.pop(context, request);
  }

  String _where() {
    for (final workspace in widget.workspaces) {
      if (workspace.id == _workspaceId) {
        return workspace.name;
      }
    }
    return context.l10n.tokenEveryWorkspace;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          FormSectionLabel(context.l10n.tokenWhatItMayDo),
          SegmentedButton<TokenScope>(
            showSelectedIcon: false,
            segments: [
              for (final scope in TokenScope.values)
                ButtonSegment(value: scope, label: Text(scope.label)),
            ],
            selected: {_scope},
            onSelectionChanged: (selection) =>
                setState(() => _scope = selection.single),
          ),
          // One workspace leaves nothing to choose.
          if (widget.workspaces.length > 1) ...[
            const SizedBox(height: kSpaceLg),
            DropdownButtonFormField<String?>(
              key: const Key('api-token-workspace'),
              initialValue: _workspaceId,
              decoration: InputDecoration(
                labelText: context.l10n.tokenWhere,
                isDense: true,
                border: kFieldBorder,
              ),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(context.l10n.allWorkspaces),
                ),
                for (final workspace in widget.workspaces)
                  DropdownMenuItem(
                    value: workspace.id,
                    child: Text(workspace.name),
                  ),
              ],
              onChanged: (value) => setState(() => _workspaceId = value),
            ),
          ],
          const SizedBox(height: kSpaceSm),
          Text(
            _scope == TokenScope.read
                ? context.l10n.tokenReadHint(_where())
                : context.l10n.tokenWriteHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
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
          onPressed: _name.text.trim().isEmpty ? null : _submit,
          child: Text(context.l10n.create),
        ),
      ],
    );
  }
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
                  await Clipboard.setData(ClipboardData(text: value));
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
