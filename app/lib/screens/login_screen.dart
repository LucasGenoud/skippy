import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/l10n.dart';
import '../state/auth_store.dart';
import '../state/starter_notes.dart';
import '../theme.dart';
import '../util/motion.dart';
import '../util/network_error.dart';
import '../util/server_address.dart';
import '../widgets/animated_reveal.dart';
import '../widgets/animated_swap.dart';
import '../widgets/auth_page.dart';
import '../widgets/form_dialog.dart';
import '../widgets/form_error_banner.dart';
import '../widgets/login_field.dart';
import '../widgets/login_field_decoration.dart';
import '../widgets/small_spinner.dart';

part 'login_screen_dialogs.dart';
part 'login_screen_server.dart';

/// The check beside the active server, and the blank that keeps the other
/// servers' names lined up with it.
const double _kServerCheckSize = 18;

class LoginScreen extends StatefulWidget {
  /// Prefills the email field. Set when someone has just come back from the
  /// password reset page, so the only thing left to type is the password they
  /// chose there.
  final String? initialEmail;

  const LoginScreen({super.key, this.initialEmail});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  bool _creating = false;
  bool _obscure = true;

  /// Whether a new account also gets the demo workspace.
  StarterContent _starter = StarterContent.welcome;

  /// Local validation errors for the empty-field checks and the confirm field.
  /// Shown inline so pressing the button always gives feedback rather than
  /// silently doing nothing.
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;

  /// Whether this server can email a reset link. It depends on the
  /// deployment's own mail configuration, so it is asked per server and
  /// re-asked whenever the active one changes.
  bool _resetOffered = false;
  String? _capabilitiesFor;

  /// The identity provider's name when this server offers single sign-on.
  String? _ssoName;

  /// False where the server signs in with single sign-on only, which leaves
  /// nothing on this screen but the provider's button.
  bool _passwordLogin = true;

  /// False where the server takes no new accounts, which leaves signing in.
  bool _registration = true;

  _Reachability _reachability = _Reachability.checking;
  _Pane _pane = _Pane.signIn;

  @override
  void initState() {
    super.initState();
    final email = widget.initialEmail;
    if (email != null) _email.text = email;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // `build` watches the AuthStore, so switching servers lands here first.
    final auth = context.read<AuthStore>();
    final url = auth.activeUrl;
    if (url == _capabilitiesFor) return;
    _capabilitiesFor = url;
    _resetOffered = false;
    _ssoName = null;
    _passwordLogin = true;
    _registration = true;
    _reachability = _Reachability.checking;
    _loadCapabilities(auth.api, url);
  }

  Future<void> _loadCapabilities(Api api, String url) async {
    try {
      final capabilities = await api.fetchCapabilities();
      if (!mounted || _capabilitiesFor != url) return;
      setState(() {
        _resetOffered = capabilities.passwordReset;
        _ssoName = capabilities.ssoName;
        _passwordLogin = capabilities.passwordLogin;
        _registration = capabilities.registration;
        if (!_registration) {
          _creating = false;
        }
        _reachability = _Reachability.reachable;
      });
    } catch (_) {
      // Unreachable, or a server too old to answer: no reset link offered.
      if (!mounted || _capabilitiesFor != url) return;
      setState(() => _reachability = _Reachability.unreachable);
    }
  }

  void _retryServer() {
    final auth = context.read<AuthStore>();
    setState(() => _reachability = _Reachability.checking);
    _loadCapabilities(auth.api, auth.activeUrl);
  }

  void _showPane(_Pane pane) {
    context.read<AuthStore>().clearError();
    setState(() => _pane = pane);
  }

  /// Switches to [url] from the server list and returns to the form.
  Future<void> _useServer(Future<void> Function(String) apply, String url) {
    setState(() => _pane = _Pane.signIn);
    return apply(url);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  void _setMode(bool creating) {
    if (creating == _creating) return;
    setState(() {
      _creating = creating;
      _nameError = null;
      _emailError = null;
      _passwordError = null;
      _confirmError = null;
    });
    context.read<AuthStore>().clearError();
  }

  void _setDemo(bool? on) {
    setState(() {
      _starter = on == true ? StarterContent.demo : StarterContent.welcome;
    });
  }

  Future<void> _submit() async {
    final auth = context.read<AuthStore>();
    final name = _name.text.trim();
    final email = _email.text.trim();
    final password = _password.text;

    // Presence check, show an inline error and focus the first empty field
    // instead of returning silently (the old behaviour gave no feedback).
    final nameError = _creating && name.isEmpty
        ? context.l10n.loginEnterName
        : null;
    final emailError = email.isEmpty ? context.l10n.loginEnterEmail : null;
    final passwordError = password.isEmpty
        ? context.l10n.loginEnterPassword
        : null;
    if (nameError != null || emailError != null || passwordError != null) {
      setState(() {
        _nameError = nameError;
        _emailError = emailError;
        _passwordError = passwordError;
      });
      (nameError != null
              ? _nameFocus
              : emailError != null
              ? _emailFocus
              : _passwordFocus)
          .requestFocus();
      return;
    }

    if (_creating && password != _confirm.text) {
      setState(() => _confirmError = context.l10n.passwordsDontMatch);
      _confirmFocus.requestFocus();
      return;
    }
    setState(() {
      _nameError = null;
      _emailError = null;
      _passwordError = null;
      _confirmError = null;
    });
    // Let the platform password manager offer to save these credentials.
    TextInput.finishAutofillContext();
    if (_creating) {
      await auth.registerAccount(name, email, password, starter: _starter);
    } else {
      await auth.signIn(email, password);
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final auth = context.read<AuthStore>();
    await _ForgotPasswordDialog.show(
      context,
      api: auth.api,
      initialEmail: _email.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final creating = _creating;
    // Flag the relevant fields red on a rejected submit: 401 = both credentials
    // are wrong, 409 = the email is taken. A red outline (no extra text,
    // the banner carries the message) so the inputs themselves signal the error.
    final emailRejected = auth.errorStatus == 401 || auth.errorStatus == 409;
    final passwordRejected = auth.errorStatus == 401;
    final signIn = AutofillGroup(
      key: const ValueKey(_Pane.signIn),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ServerStatusRow(
            url: auth.activeUrl,
            reachability: _reachability,
            busy: auth.busy,
            onChange: () => _showPane(_Pane.servers),
            onRetry: _retryServer,
          ),
          const SizedBox(height: 20),
          if (_passwordLogin) ...[
            // Mode switch, makes Sign in vs Create explicit.
            AnimatedReveal(
              child: !_registration
                  ? null
                  : Container(
                      width: double.infinity,
                      padding: const EdgeInsets.only(bottom: 20),
                      child: SegmentedButton<bool>(
                        // No leading icons: on narrow phone widths the icon
                        // stole enough room that "Create account" wrapped to
                        // two lines. The labels alone read clearly.
                        segments: [
                          ButtonSegment(
                            value: false,
                            label: Text(context.l10n.signIn),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text(
                              context.l10n.createAccount,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                            ),
                          ),
                        ],
                        selected: {creating},
                        onSelectionChanged: auth.busy
                            ? null
                            : (s) => _setMode(s.first),
                        showSelectedIcon: false,
                        style: ButtonStyle(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
            ),
            AnimatedSize(
              duration: Motion.base,
              curve: Motion.emphasized,
              alignment: Alignment.topCenter,
              child: creating
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: LoginField(
                        controller: _name,
                        focusNode: _nameFocus,
                        label: context.l10n.accountFullName,
                        placeholder: context.l10n.placeholderName,
                        icon: Icons.person_outline,
                        autofillHint: AutofillHints.name,
                        autofocus: true,
                        textCapitalization: TextCapitalization.words,
                        errorText: _nameError,
                        onChanged: (_) {
                          if (_nameError != null) {
                            setState(() => _nameError = null);
                          }
                          if (auth.errorStatus != null) {
                            auth.clearError();
                          }
                        },
                        onSubmitted: (_) => _emailFocus.requestFocus(),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            LoginField(
              controller: _email,
              focusNode: _emailFocus,
              label: context.l10n.accountEmail,
              placeholder: context.l10n.placeholderEmail,
              icon: Icons.email_outlined,
              // Desktop password managers pair a
              // `username` field with `current-password`.
              // Our username happens to be an email address,
              // but marking sign-in as email alone makes many
              // browser managers treat it as a contact field
              // instead of a saved-login identifier.
              autofillHint: creating
                  ? AutofillHints.email
                  : AutofillHints.username,
              autofocus: !creating,
              keyboardType: TextInputType.emailAddress,
              errorText: _emailError,
              rejected: emailRejected,
              onChanged: (_) {
                if (_emailError != null) {
                  setState(() => _emailError = null);
                }
                if (auth.errorStatus != null) auth.clearError();
              },
              onSubmitted: (_) => _passwordFocus.requestFocus(),
            ),
            const SizedBox(height: kSpaceLg),
            LoginField(
              controller: _password,
              focusNode: _passwordFocus,
              label: context.l10n.accountPassword,
              placeholder: creating
                  ? context.l10n.placeholderNewPassword
                  : context.l10n.placeholderPassword,
              icon: Icons.lock_outline,
              autofillHint: creating
                  ? AutofillHints.newPassword
                  : AutofillHints.password,
              obscureText: _obscure,
              textInputAction: creating
                  ? TextInputAction.next
                  : TextInputAction.done,
              errorText: _passwordError,
              rejected: passwordRejected,
              suffixIcon: IconButton(
                tooltip: _obscure ? context.l10n.show : context.l10n.hide,
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              onChanged: (_) {
                if (_passwordError != null) {
                  setState(() => _passwordError = null);
                }
                if (auth.errorStatus != null) auth.clearError();
              },
              onSubmitted: (_) =>
                  creating ? _confirmFocus.requestFocus() : _submit(),
            ),
            // Forgot password, only while signing in and only
            // where the server can actually send the mail.
            AnimatedSize(
              duration: Motion.fast,
              curve: Motion.standard,
              alignment: Alignment.topCenter,
              child: !creating && _resetOffered
                  ? Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: auth.busy ? null : _showForgotPasswordDialog,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text(context.l10n.forgotPassword),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            // Confirm password, only when creating an account.
            AnimatedSize(
              duration: Motion.base,
              curve: Motion.emphasized,
              alignment: Alignment.topCenter,
              child: creating
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: LoginField(
                        controller: _confirm,
                        focusNode: _confirmFocus,
                        label: context.l10n.confirmPassword,
                        placeholder: context.l10n.placeholderConfirmPassword,
                        icon: Icons.lock_outline,
                        autofillHint: AutofillHints.newPassword,
                        obscureText: _obscure,
                        textInputAction: TextInputAction.done,
                        errorText: _confirmError,
                        onSubmitted: (_) => _submit(),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            // Demo workspace, only when creating an account.
            AnimatedSize(
              duration: Motion.base,
              curve: Motion.emphasized,
              alignment: Alignment.topCenter,
              child: creating
                  ? Padding(
                      padding: const EdgeInsets.only(top: kSpaceMd),
                      // The card is painted, so the tile's ink needs its own Material.
                      child: Material(
                        type: MaterialType.transparency,
                        // A ListTile around its own Checkbox: CheckboxListTile
                        // can't lift the box onto the title's first line.
                        child: MergeSemantics(
                          child: ListTile(
                            // Keeps the checkbox's hover ring
                            // off the tile's edge.
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: kSpaceXs,
                            ),
                            shape: kRoundedShape,
                            // Box on the fields' icon column and level with
                            // the title, text on the fields' text column.
                            titleAlignment: ListTileTitleAlignment.top,
                            horizontalTitleGap: kSpaceSm,
                            leading: Checkbox(
                              value: _starter == StarterContent.demo,
                              onChanged: _setDemo,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: const VisualDensity(
                                vertical: VisualDensity.minimumDensity,
                              ),
                            ),
                            onTap: () =>
                                _setDemo(_starter != StarterContent.demo),
                            title: Text(context.l10n.loginDemoItems),
                            subtitle: Text(context.l10n.loginDemoItemsHint),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            AnimatedFormError(message: auth.error),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: auth.busy ? null : _submit,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              icon: auth.busy
                  ? const SmallSpinner()
                  : Icon(
                      creating
                          ? Icons.person_add_alt_1_outlined
                          : Icons.login_outlined,
                    ),
              label: Text(
                creating ? context.l10n.createAccount : context.l10n.signIn,
              ),
            ),
          ],
          if (_ssoName case final String name) ...[
            if (_passwordLogin)
              const _OrDivider()
            else ...[
              Text(
                context.l10n.ssoHint(name),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              AnimatedFormError(message: auth.error),
              const SizedBox(height: 24),
            ],
            OutlinedButton.icon(
              onPressed: auth.busy ? null : auth.signInWithSso,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              icon: !_passwordLogin && auth.busy
                  ? const SmallSpinner()
                  : const Icon(Icons.key_outlined),
              label: Text(context.l10n.ssoContinue(name)),
            ),
          ],
        ],
      ),
    );
    return AuthPage(
      form: AnimatedSwap(
        state: _pane,
        alignment: Alignment.topCenter,
        child: switch (_pane) {
          _Pane.signIn => signIn,
          _Pane.servers => _ServerStep(
            key: const ValueKey(_Pane.servers),
            activeUrl: auth.activeUrl,
            savedUrls: auth.savedUrls,
            findServer: auth.findServer,
            onSelect: (url) => _useServer(auth.setActiveUrl, url),
            onAdd: (url) => _useServer(auth.addUrl, url),
            onRemove: auth.removeUrl,
            onBack: () => _showPane(_Pane.signIn),
          ),
        },
      ),
    );
  }
}

/// The rule between the password form and the single sign-on button.
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.outlineVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kSpaceLg),
      child: Row(
        children: [
          Expanded(child: Divider(color: color)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpaceMd),
            child: Text(
              context.l10n.or,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Divider(color: color)),
        ],
      ),
    );
  }
}
