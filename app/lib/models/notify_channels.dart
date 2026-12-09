/// Reminder-notification channels (ntfy, Telegram, …), described as data so
/// the Settings UI, persistence and "configured" checks all render from one
/// list. Adding a channel here, with a matching `Connector` on the backend,
/// which reads the same keys out of the settings document, is all the app
/// needs: the config dialog grows its fields, the summary line and the
/// enabled checks pick it up automatically.
library;

import '../l10n/l10n.dart';

/// One fixed choice for a [NotifyField] rendered as a dropdown.
class NotifyChoice {
  /// Stored verbatim in the settings document and read by the connector.
  final String value;
  final String label;

  const NotifyChoice(this.value, this.label);
}

/// One field a channel needs. [key] is the settings-JSON key, shared verbatim
/// with the backend connector.
class NotifyField {
  final String key;
  final String label;
  final String? hint;
  final String? helper;

  /// Hide the value while typing (tokens).
  final bool obscure;

  /// Whether the channel counts as configured without it.
  final bool mandatory;

  /// Another field that satisfies this one when it is blank, mirroring a
  /// connector's own fallback (an empty SMTP sender means "the account you
  /// authenticate as"). Without it the UI would call a working configuration
  /// incomplete and refuse to send a test the server would have accepted.
  final String? filledBy;

  /// Fixed choices, rendered as a dropdown instead of a text field. The first
  /// one is what a blank value means, which is also what the connector
  /// assumes.
  final List<NotifyChoice> options;

  /// Digits only (a port).
  final bool numeric;

  const NotifyField({
    required this.key,
    required this.label,
    this.hint,
    this.helper,
    this.obscure = false,
    this.mandatory = true,
    this.filledBy,
    this.options = const [],
    this.numeric = false,
  });

  bool get isChoice => options.isNotEmpty;

  /// Whether [values] satisfies this field, following [filledBy].
  bool satisfiedBy(Map<String, String> values) {
    if (!mandatory) return true;
    if ((values[key] ?? '').trim().isNotEmpty) return true;
    final fallback = filledBy;
    return fallback != null && (values[fallback] ?? '').trim().isNotEmpty;
  }
}

class NotifyChannelSpec {
  /// Stable key, matching the backend connector's name.
  final String key;

  /// Display name ("ntfy", "Telegram").
  final String label;

  /// One-line setup pointer shown under the channel's header.
  final String blurb;
  final List<NotifyField> fields;

  const NotifyChannelSpec({
    required this.key,
    required this.label,
    required this.blurb,
    required this.fields,
  });

  /// Configured = every mandatory field has a value, or something that
  /// stands in for it.
  bool configuredIn(Map<String, String> values) =>
      fields.every((field) => field.satisfiedBy(values));
}

/// Built on each read, so its labels follow the app's language.
List<NotifyChannelSpec> get kNotifyChannels => [
  NotifyChannelSpec(
    key: 'ntfy',
    label: 'ntfy',
    blurb: L10n.current.ntfyBlurb,
    fields: [
      NotifyField(
        key: 'ntfy_url',
        label: L10n.current.ntfyTopicUrl,
        hint: 'https://ntfy.sh/your-secret-topic',
      ),
      NotifyField(
        key: 'ntfy_token',
        label: L10n.current.ntfyAccessToken,
        helper: L10n.current.ntfyAccessTokenHint,
        obscure: true,
        mandatory: false,
      ),
    ],
  ),
  NotifyChannelSpec(
    key: 'telegram',
    label: 'Telegram',
    blurb: L10n.current.telegramBlurb,
    fields: [
      NotifyField(
        key: 'telegram_bot_token',
        label: L10n.current.telegramBotToken,
        hint: '123456:ABC-DEF…',
        obscure: true,
      ),
      NotifyField(
        key: 'telegram_chat_id',
        label: L10n.current.telegramChatId,
        helper: L10n.current.telegramChatIdHint,
      ),
    ],
  ),
  NotifyChannelSpec(
    key: 'email',
    label: L10n.current.accountEmail,
    blurb: L10n.current.emailBlurb,
    fields: [
      NotifyField(
        key: 'smtp_host',
        label: L10n.current.smtpServer,
        hint: 'smtp.example.com',
      ),
      NotifyField(
        key: 'smtp_security',
        label: L10n.current.smtpSecurity,
        mandatory: false,
        options: [
          NotifyChoice('tls', 'TLS (port 465)'),
          NotifyChoice('starttls', 'STARTTLS (port 587)'),
          NotifyChoice('none', L10n.current.smtpNone),
        ],
      ),
      NotifyField(
        key: 'smtp_port',
        label: L10n.current.smtpPort,
        helper: L10n.current.smtpPortHint,
        mandatory: false,
        numeric: true,
      ),
      NotifyField(
        key: 'smtp_username',
        label: L10n.current.smtpUsername,
        helper: L10n.current.smtpUsernameHint,
        mandatory: false,
      ),
      NotifyField(
        key: 'smtp_password',
        label: L10n.current.accountPassword,
        obscure: true,
        mandatory: false,
      ),
      NotifyField(
        key: 'smtp_from',
        label: L10n.current.smtpFrom,
        hint: 'skippy@example.com',
        helper: L10n.current.smtpFromHint,
        filledBy: 'smtp_username',
      ),
      NotifyField(
        key: 'smtp_to',
        label: L10n.current.smtpTo,
        hint: 'you@example.com',
        helper: L10n.current.smtpToHint,
      ),
    ],
  ),
];

/// Every settings key any channel uses, in declaration order.
List<String> get kNotifyFieldKeys => [
  for (final channel in kNotifyChannels)
    for (final field in channel.fields) field.key,
];
