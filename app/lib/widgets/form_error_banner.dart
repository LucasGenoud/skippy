import 'package:flutter/material.dart';

import '../theme.dart';
import 'animated_reveal.dart';
import '../l10n/l10n.dart';

/// A soft error banner shown above a form's submit button. Used by the sign-in
/// form and the password reset form, which are the two places someone meets a
/// failure with no app around it to put the message in.
class FormErrorBanner extends StatelessWidget {
  final String message;
  const FormErrorBanner({super.key, required this.message});

  /// Last line of defence against a message-less banner. Callers upstream
  /// (`ApiException.serverMessage`, `describeConnectionFailure`) already
  /// guarantee text, but a red box with nothing in it tells someone their
  /// sign-in failed and then refuses to say how, so the fallback stays.
  static String get _fallback => L10n.current.somethingWentWrong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final message = this.message.trim().isEmpty ? _fallback : this.message;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpaceMd,
        vertical: kSpaceSm,
      ),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: kBorderRadius,
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: scheme.onErrorContainer),
          const SizedBox(width: kSpaceSm),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onErrorContainer, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// A [FormErrorBanner] that grows in when [message] arrives and collapses when
/// it clears, so a failed submit doesn't shove the form's buttons in one frame.
/// [padding] is the gap to the field above, collapsed with the banner.
class AnimatedFormError extends StatelessWidget {
  final String? message;
  final EdgeInsetsGeometry padding;

  const AnimatedFormError({
    super.key,
    required this.message,
    this.padding = const EdgeInsets.only(top: 16),
  });

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return AnimatedReveal(
      child: message == null
          ? null
          : Padding(
              padding: padding,
              child: FormErrorBanner(message: message),
            ),
    );
  }
}
