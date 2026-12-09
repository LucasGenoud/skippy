import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../state/auth_store.dart';
import '../../theme.dart';
import '../../util/avatar_image.dart';
import '../../util/snack.dart';
import '../form_dialog.dart';
import '../form_error_banner.dart';
import '../pick_image.dart';
import '../user_avatar.dart';
import '../../l10n/l10n.dart';

enum _AccountField { name, email, password }

class AccountSection extends StatelessWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthStore?>()?.user;
    if (user == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final name = user.name.trim();
    return Column(
      children: [
        ListTile(
          leading: UserAvatar(
            userId: user.id,
            version: user.avatar,
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            fallback: name.isEmpty
                ? const Icon(Icons.person_outline)
                : Text(name.characters.first.toUpperCase()),
          ),
          title: Text(context.l10n.accountPicture),
          subtitle: Text(
            user.avatar == null
                ? context.l10n.accountAddPicture
                : context.l10n.accountChangePicture,
          ),
          trailing: user.avatar == null
              ? const Icon(Icons.chevron_right)
              : IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: context.l10n.accountRemovePicture,
                  onPressed: () => _removePicture(context),
                ),
          onTap: () => _changePicture(context),
        ),
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: Text(context.l10n.accountName),
          subtitle: Text(user.name),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, _AccountField.name),
        ),
        // An account made by single sign-on has no password to confirm
        // either change with; its address belongs to the identity provider.
        ListTile(
          leading: const Icon(Icons.email_outlined),
          title: Text(context.l10n.accountEmail),
          subtitle: Text(user.email),
          trailing: user.hasPassword ? const Icon(Icons.chevron_right) : null,
          onTap: user.hasPassword
              ? () => _open(context, _AccountField.email)
              : null,
        ),
        if (user.hasPassword)
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(context.l10n.accountPassword),
            subtitle: Text(context.l10n.accountPasswordHint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, _AccountField.password),
          ),
      ],
    );
  }

  Future<void> _changePicture(BuildContext context) async {
    final auth = context.read<AuthStore>();
    final picked = await pickNoteImage(context);
    if (picked == null) {
      return;
    }

    final png = await squareAvatarPng(picked.bytes);
    if (png == null) {
      showAppSnack(
        L10n.current.accountPictureUnreadable,
        kind: SnackKind.warning,
      );
      return;
    }
    try {
      await auth.setAvatar(png);
    } on ApiException catch (e) {
      showAppSnack(e.serverMessage, kind: SnackKind.danger);
    } catch (_) {
      showAppSnack(
        L10n.current.accountPictureSaveFailed,
        kind: SnackKind.danger,
      );
    }
  }

  Future<void> _removePicture(BuildContext context) async {
    try {
      await context.read<AuthStore>().removeAvatar();
    } on ApiException catch (e) {
      showAppSnack(e.serverMessage, kind: SnackKind.danger);
    } catch (_) {
      showAppSnack(
        L10n.current.accountPictureRemoveFailed,
        kind: SnackKind.danger,
      );
    }
  }

  void _open(BuildContext context, _AccountField field) {
    showFormDialog<void>(
      context,
      builder: (_) => _EditAccountDialog(field: field),
    );
  }
}

class DeleteAccountTile extends StatelessWidget {
  const DeleteAccountTile({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(Icons.delete_forever_outlined, color: scheme.error),
      title: Text(
        context.l10n.accountDelete,
        style: TextStyle(color: scheme.error),
      ),
      subtitle: Text(context.l10n.accountDeleteHint),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => showFormDialog<void>(
        context,
        builder: (_) => const _DeleteAccountDialog(),
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  /// False for an account made by single sign-on, which deletes on the
  /// session alone.
  bool get _asksPassword => context.read<AuthStore>().user?.hasPassword ?? true;

  Future<void> _delete() async {
    if (_asksPassword && _password.text.isEmpty) {
      setState(() => _error = context.l10n.accountEnterCurrentPassword);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final navigator = Navigator.of(context);
      await context.read<AuthStore>().deleteAccount(
        _password.text,
        beforeSignOut: () => navigator.popUntil((route) => route.isFirst),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.statusCode == 403
            ? context.l10n.accountCurrentPasswordWrong
            : e.serverMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = context.l10n.accountDeleteFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FormDialog(
      title: Text(context.l10n.accountDeleteTitle),
      width: kDialogWidth,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.accountDeleteBody),
          if (_asksPassword) ...[
            const SizedBox(height: kSpaceLg),
            TextField(
              controller: _password,
              autofocus: true,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _delete(),
              decoration: InputDecoration(
                labelText: context.l10n.accountCurrentPassword,
                border: kFieldBorder,
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _obscure
                      ? context.l10n.showPassword
                      : context.l10n.hidePassword,
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
          ],
          AnimatedFormError(
            message: _error,
            padding: const EdgeInsets.only(top: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: _busy ? null : _delete,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.l10n.accountDelete),
        ),
      ],
    );
  }
}

class _EditAccountDialog extends StatefulWidget {
  final _AccountField field;
  const _EditAccountDialog({required this.field});

  @override
  State<_EditAccountDialog> createState() => _EditAccountDialogState();
}

class _EditAccountDialogState extends State<_EditAccountDialog> {
  late final TextEditingController _value;
  final _currentPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthStore>().user!;
    _value = TextEditingController(
      text: switch (widget.field) {
        _AccountField.name => user.name,
        _AccountField.email => user.email,
        _AccountField.password => '',
      },
    );
  }

  @override
  void dispose() {
    _value.dispose();
    _currentPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  String get _title => switch (widget.field) {
    _AccountField.name => context.l10n.accountChangeName,
    _AccountField.email => context.l10n.accountChangeEmail,
    _AccountField.password => context.l10n.accountChangePassword,
  };

  Future<void> _save() async {
    final value = _value.text.trim();
    String? validation;
    switch (widget.field) {
      case _AccountField.name:
        if (value.length < 2) validation = context.l10n.accountEnterFullName;
        break;
      case _AccountField.email:
        if (!value.contains('@')) validation = context.l10n.enterValidEmail;
        if (_currentPassword.text.isEmpty) {
          validation ??= context.l10n.accountEnterCurrentPassword;
        }
        break;
      case _AccountField.password:
        if (_currentPassword.text.isEmpty) {
          validation = context.l10n.accountEnterCurrentPassword;
        } else if (value.length < 6) {
          validation = context.l10n.passwordTooShort;
        } else if (value != _confirmPassword.text) {
          validation = context.l10n.passwordsDontMatch;
        }
        break;
    }
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthStore>();
      await switch (widget.field) {
        _AccountField.name => auth.updateAccount(name: value),
        _AccountField.email => auth.updateAccount(
          email: value,
          currentPassword: _currentPassword.text,
        ),
        _AccountField.password => auth.updateAccount(
          currentPassword: _currentPassword.text,
          newPassword: value,
        ),
      };
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.statusCode == 403
            ? context.l10n.accountCurrentPasswordWrong
            : e.serverMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = context.l10n.accountUpdateFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final changingPassword = widget.field == _AccountField.password;
    final needsCurrentPassword = widget.field != _AccountField.name;
    return FormDialog(
      title: Text(_title),
      width: kDialogWidth,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (needsCurrentPassword) ...[
            TextField(
              controller: _currentPassword,
              autofocus: true,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: context.l10n.accountCurrentPassword,
                border: kFieldBorder,
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
            const SizedBox(height: kSpaceLg),
          ],
          TextField(
            controller: _value,
            autofocus: !needsCurrentPassword,
            obscureText: changingPassword && _obscure,
            keyboardType: widget.field == _AccountField.email
                ? TextInputType.emailAddress
                : null,
            textCapitalization: widget.field == _AccountField.name
                ? TextCapitalization.words
                : TextCapitalization.none,
            autofillHints: switch (widget.field) {
              _AccountField.name => const [AutofillHints.name],
              _AccountField.email => const [AutofillHints.email],
              _AccountField.password => const [AutofillHints.newPassword],
            },
            textInputAction: changingPassword
                ? TextInputAction.next
                : TextInputAction.done,
            onSubmitted: (_) {
              if (!changingPassword) _save();
            },
            decoration: InputDecoration(
              labelText: switch (widget.field) {
                _AccountField.name => context.l10n.accountFullName,
                _AccountField.email => context.l10n.accountNewEmail,
                _AccountField.password => context.l10n.accountNewPassword,
              },
              border: kFieldBorder,
              prefixIcon: Icon(switch (widget.field) {
                _AccountField.name => Icons.badge_outlined,
                _AccountField.email => Icons.email_outlined,
                _AccountField.password => Icons.password_outlined,
              }),
            ),
          ),
          if (changingPassword) ...[
            const SizedBox(height: kSpaceLg),
            TextField(
              controller: _confirmPassword,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: context.l10n.accountConfirmNewPassword,
                border: kFieldBorder,
                prefixIcon: const Icon(Icons.password_outlined),
                suffixIcon: IconButton(
                  tooltip: _obscure
                      ? context.l10n.showPasswords
                      : context.l10n.hidePasswords,
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
          ],
          AnimatedFormError(
            message: _error,
            padding: const EdgeInsets.only(top: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.l10n.save),
        ),
      ],
    );
  }
}
