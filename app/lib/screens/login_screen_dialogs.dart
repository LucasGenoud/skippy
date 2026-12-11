part of 'login_screen.dart';

/// Asks the server to email a reset link.
///
/// It reports the same thing whether or not the address has an account here,
/// because the server does: telling someone which addresses are registered is
/// exactly what the endpoint refuses to do.
class _ForgotPasswordDialog extends StatefulWidget {
  final Api api;
  final String initialEmail;

  const _ForgotPasswordDialog({required this.api, required this.initialEmail});

  static Future<void> show(
    BuildContext context, {
    required Api api,
    required String initialEmail,
  }) => showFormDialog<void>(
    context,
    builder: (_) => _ForgotPasswordDialog(api: api, initialEmail: initialEmail),
  );

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );
  bool _busy = false;
  String? _error;

  /// The address the request went out for, once it has. Switches the dialog
  /// to its confirmation.
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = context.l10n.loginEnterEmail);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _sentTo = email;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.serverMessage;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = describeConnectionFailure(e, widget.api.baseUrl);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sentTo = _sentTo;
    return FormDialog(
      title: Text(
        sentTo == null
            ? context.l10n.resetPassword
            : context.l10n.resetCheckEmail,
      ),
      width: kDialogWidth,
      content: AnimatedSize(
        duration: Motion.fast,
        curve: Motion.standard,
        alignment: Alignment.topCenter,
        child: sentTo == null ? _form(theme) : _sent(theme, sentTo),
      ),
      actions: sentTo == null
          ? [
              TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: _busy ? null : _send,
                child: _busy
                    ? const SmallSpinner()
                    : Text(context.l10n.resetSendLink),
              ),
            ]
          : [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(context.l10n.done),
              ),
            ],
    );
  }

  Widget _form(ThemeData theme) {
    final error = _error;
    return Column(
      key: const ValueKey('form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.resetIntro,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: kSpaceLg),
        TextField(
          controller: _email,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.username],
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(
            labelText: context.l10n.accountEmail,
            border: kFieldBorder,
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),
        AnimatedFormError(message: error),
      ],
    );
  }

  Widget _sent(ThemeData theme, String email) {
    final scheme = theme.colorScheme;
    return Row(
      key: const ValueKey('sent'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.mark_email_read_outlined, size: 20, color: scheme.primary),
        const SizedBox(width: kSpaceMd),
        Expanded(
          child: Text(
            context.l10n.resetSent(email),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// Adds a new backend URL, or edits a saved one when [initial] is given.
/// Returns the entered URL, or null when dismissed.
class _ServerUrlDialog extends StatefulWidget {
  final String? initial;

  const _ServerUrlDialog({this.initial});

  static Future<String?> show(BuildContext context, {String? initial}) =>
      showFormDialog<String>(
        context,
        builder: (_) => _ServerUrlDialog(initial: initial),
      );

  @override
  State<_ServerUrlDialog> createState() => _ServerUrlDialogState();
}

class _ServerUrlDialogState extends State<_ServerUrlDialog> {
  late final TextEditingController _url;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: Text(_editing ? context.l10n.serverEdit : context.l10n.serverAdd),
      width: kDialogWidth,
      content: TextField(
        controller: _url,
        autofocus: true,
        keyboardType: TextInputType.url,
        decoration: InputDecoration(
          labelText: context.l10n.llmServerUrl,
          hintText: 'http://example.com:8787',
          border: kFieldBorder,
          prefixIcon: Icon(Icons.dns_outlined),
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_url.text.trim()),
          child: Text(_editing ? context.l10n.save : context.l10n.add),
        ),
      ],
    );
  }
}

// ── Backend URL selector widget ──────────────────────────────────────────────

class _BackendUrlSelector extends StatelessWidget {
  final String activeUrl;
  final List<String> savedUrls;
  final ValueChanged<String> onSelected;
  final VoidCallback onAdd;
  final ValueChanged<String> onEdit;
  final ValueChanged<String> onRemove;

  const _BackendUrlSelector({
    required this.activeUrl,
    required this.savedUrls,
    required this.onSelected,
    required this.onAdd,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: MenuAnchor(
        builder: (context, controller, child) {
          return ActionChip(
            avatar: Icon(
              Icons.dns_outlined,
              size: 16,
              color: scheme.onSurfaceVariant,
            ),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _displayUrl(activeUrl),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: kSpaceXs),
                Icon(
                  Icons.arrow_drop_down,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
            onPressed: () {
              if (controller.isOpen) {
                controller.close();
              } else {
                controller.open();
              }
            },
          );
        },
        menuChildren: [
          ...savedUrls.map(
            (url) => MenuItemButton(
              leadingIcon: url == activeUrl
                  ? Icon(
                      Icons.check,
                      size: _kServerCheckSize,
                      color: scheme.primary,
                    )
                  : const SizedBox(width: _kServerCheckSize),
              trailingIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    onPressed: () => onEdit(url),
                    tooltip: context.l10n.edit,
                    visualDensity: VisualDensity.compact,
                  ),
                  if (savedUrls.length > 1 && url != activeUrl)
                    IconButton(
                      icon: Icon(
                        Icons.close,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      onPressed: () => onRemove(url),
                      tooltip: context.l10n.remove,
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              onPressed: () => onSelected(url),
              child: Text(
                _displayUrl(url),
                style: TextStyle(
                  fontWeight: url == activeUrl
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          MenuItemButton(
            leadingIcon: Icon(Icons.add, size: 18, color: scheme.primary),
            onPressed: onAdd,
            child: Text(
              context.l10n.serverAddEllipsis,
              style: TextStyle(color: scheme.primary),
            ),
          ),
        ],
      ),
    );
  }

  /// Strip the protocol prefix for a cleaner display.
  String _displayUrl(String url) {
    return url
        .replaceFirst(RegExp('^https?://'), '')
        .replaceFirst(RegExp(r'/+$'), '');
  }
}
