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
          decoration: loginFieldDecoration(
            context,
            label: context.l10n.accountEmail,
            placeholder: context.l10n.placeholderEmail,
            icon: Icons.email_outlined,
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
