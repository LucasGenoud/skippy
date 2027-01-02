import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../api/api_client.dart';
import '../../l10n/l10n.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../animated_swap.dart';
import '../form_error_banner.dart';
import '../small_spinner.dart';

/// Enough to tell an address from half of one; the server has the last word.
final _address = RegExp(r'^[^@\s]+@[^@\s]+$');

const _codeLength = 6;
const _httpForbidden = 403;

enum _Stage { hidden, needed, sent, confirmed }

/// Proves that the reader of [address] agrees to get reminders there, with a
/// code sent to it. Shown where the server lends its own mail server, which
/// sends nothing to an address nobody confirmed.
class EmailConfirmation extends StatefulWidget {
  final Api api;
  final String address;

  const EmailConfirmation({
    super.key,
    required this.api,
    required this.address,
  });

  @override
  State<EmailConfirmation> createState() => _EmailConfirmationState();
}

class _EmailConfirmationState extends State<EmailConfirmation> {
  final _code = TextEditingController();

  /// Null until the server has answered, and for good when it is too old to.
  Set<String>? _confirmed;
  String? _sentTo;
  bool _busy = false;
  Timer? _revealTimer;
  String? _error;

  String get _current => widget.address.trim().toLowerCase();

  _Stage get _stage {
    final confirmed = _confirmed;
    if (confirmed == null || !_address.hasMatch(_current)) {
      return _Stage.hidden;
    }
    if (confirmed.contains(_current)) return _Stage.confirmed;
    return _sentTo == _current ? _Stage.sent : _Stage.needed;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(EmailConfirmation old) {
    super.didUpdateWidget(old);
    if (old.address != widget.address) {
      _error = null;
      _scheduleReveal();
    }
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    _code.dispose();
    super.dispose();
  }

  /// The address is the dialog's last field, so this opens below the fold. A
  /// keystroke scrolls back to the caret, so it waits for a pause in the
  /// typing, and for the slot to grow.
  void _scheduleReveal() {
    _revealTimer?.cancel();
    _revealTimer = Timer(Motion.base, _reveal);
  }

  Future<void> _reveal() async {
    if (_stage == _Stage.hidden) return;
    final reduced = Motion.reduced(context);
    // Measured once the slot has grown, or only part of it would show.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await Scrollable.ensureVisible(
      context,
      duration: reduced ? Duration.zero : Motion.base,
      curve: Motion.standard,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  Future<void> _load() async {
    try {
      final confirmed = await widget.api.confirmedEmails();
      if (!mounted) return;
      setState(() => _confirmed = {for (final e in confirmed) e.toLowerCase()});
    } catch (_) {
      // Offline, or a server that asks for no confirmation.
    }
  }

  Future<void> _run(Future<void> Function() request) async {
    final wrongCode = context.l10n.emailCodeWrong;
    final unreachable = context.l10n.probeUnreachable;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await request();
    } on ApiException catch (e) {
      error = e.statusCode == _httpForbidden ? wrongCode : e.serverMessage;
    } catch (_) {
      error = unreachable;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    _scheduleReveal();
  }

  Future<void> _send() => _run(() async {
    final address = _current;
    await widget.api.sendEmailCode(address);
    if (!mounted) return;
    _code.clear();
    setState(() => _sentTo = address);
  });

  Future<void> _confirm() => _run(() async {
    final address = _current;
    await widget.api.confirmEmail(address, _code.text);
    if (!mounted) return;
    setState(() => _confirmed = {...?_confirmed, address});
  });

  @override
  Widget build(BuildContext context) {
    final stage = _stage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwap(
          state: stage,
          child: switch (stage) {
            _Stage.hidden => const SizedBox(width: double.infinity),
            _Stage.needed => _needed(context),
            _Stage.sent => _sent(context),
            _Stage.confirmed => _done(context),
          },
        ),
        AnimatedFormError(
          message: stage == _Stage.hidden ? null : _error,
          padding: const EdgeInsets.only(top: kSpaceMd),
        ),
      ],
    );
  }

  Widget _stack(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(top: kSpaceMd),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );

  Widget _hint(BuildContext context, String text) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );

  Widget _needed(BuildContext context) => _stack([
    _hint(context, context.l10n.emailConfirmNeeded),
    const SizedBox(height: kSpaceSm),
    OutlinedButton.icon(
      onPressed: _busy ? null : _send,
      icon: _busy
          ? const SmallSpinner(size: 16)
          : const Icon(Icons.email_outlined, size: 18),
      label: Text(context.l10n.emailSendCode),
    ),
  ]);

  Widget _sent(BuildContext context) => _stack([
    _hint(context, context.l10n.emailCodeSent(_current)),
    const SizedBox(height: kSpaceMd),
    TextField(
      key: const ValueKey('email-code'),
      controller: _code,
      autofocus: true,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(_codeLength),
      ],
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _canConfirm ? _confirm() : null,
      decoration: InputDecoration(labelText: context.l10n.emailCode),
    ),
    const SizedBox(height: kSpaceSm),
    Wrap(
      spacing: kSpaceSm,
      children: [
        OutlinedButton.icon(
          onPressed: _canConfirm ? _confirm : null,
          icon: _busy
              ? const SmallSpinner(size: 16)
              : const Icon(Icons.check, size: 18),
          label: Text(context.l10n.emailConfirm),
        ),
        TextButton(
          onPressed: _busy ? null : _send,
          child: Text(context.l10n.emailResendCode),
        ),
      ],
    ),
  ]);

  bool get _canConfirm => !_busy && _code.text.length == _codeLength;

  Widget _done(BuildContext context) => _stack([
    Row(
      children: [
        Icon(
          Icons.check_circle,
          size: 18,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: kSpaceInline),
        Expanded(child: _hint(context, context.l10n.emailConfirmed)),
      ],
    ),
  ]);
}
