import '../l10n/l10n.dart';

/// One settings-document key of an [AccountService], and how it is asked for.
class ServiceField {
  final String key;
  final String label;
  final String? hint;
  final String? helper;

  /// Hide the value while typing (keys).
  final bool obscure;

  /// Whether the service works with this left empty.
  final bool optional;

  const ServiceField({
    required this.key,
    required this.label,
    this.hint,
    this.helper,
    this.obscure = false,
    this.optional = false,
  });
}

/// The outside services an account can bring besides its AI provider. The
/// server reads the same keys (`services.rs`) and uses the service in every
/// workspace the account owns; without one, those run on the server's own.
enum AccountService {
  search('search', 'embed_url'),
  transcription('transcription', 'transcribe_url'),
  imageText('image_text', 'ocr_url');

  /// What the connection test calls it.
  final String wire;
  final String urlKey;

  const AccountService(this.wire, this.urlKey);

  /// Which API a speech service speaks. Empty means OpenAI-compatible.
  static const typeKey = 'transcribe_type';
  static const whisperType = 'whisper';

  static const settingsKeys = [
    'embed_url',
    'embed_model',
    'embed_api_key',
    typeKey,
    'transcribe_url',
    'transcribe_model',
    'transcribe_api_key',
    'ocr_url',
    'ocr_languages',
  ];

  String get title {
    final l10n = L10n.current;
    return switch (this) {
      AccountService.search => l10n.serviceSearch,
      AccountService.transcription => l10n.serviceTranscription,
      AccountService.imageText => l10n.serviceImageText,
    };
  }

  /// What to fill in, given the [values] so far: Whisper needs no model.
  List<ServiceField> fieldsFor(Map<String, String> values) {
    final l10n = L10n.current;
    ServiceField url(String hint, String helper) => ServiceField(
      key: urlKey,
      label: l10n.llmServerUrl,
      hint: hint,
      helper: helper,
    );
    ServiceField apiKey(String key) => ServiceField(
      key: key,
      label: l10n.llmApiKey,
      helper: l10n.serviceApiKeyHint,
      obscure: true,
      optional: true,
    );
    return switch (this) {
      AccountService.search => [
        url('http://localhost:11434/v1', l10n.llmServerUrlHint),
        apiKey('embed_api_key'),
        ServiceField(
          key: 'embed_model',
          label: l10n.embedModel,
          hint: 'bge-m3',
          helper: l10n.serviceSearchModelHint,
          optional: true,
        ),
      ],
      AccountService.transcription when values[typeKey] == whisperType => [
        url('http://localhost:9000', l10n.serviceWhisperUrlHint),
      ],
      AccountService.transcription => [
        url('https://api.openai.com/v1', l10n.serviceSpeechUrlHint),
        apiKey('transcribe_api_key'),
        ServiceField(
          key: 'transcribe_model',
          label: l10n.embedModel,
          hint: 'whisper-1',
        ),
      ],
      AccountService.imageText => [
        url('http://localhost:8884', l10n.serviceImageTextUrlHint),
        ServiceField(
          key: 'ocr_languages',
          label: l10n.serviceLanguages,
          hint: 'eng',
          helper: l10n.serviceLanguagesHint,
          optional: true,
        ),
      ],
    };
  }

  bool configuredIn(Map<String, String> values) => fieldsFor(
    values,
  ).every((f) => f.optional || (values[f.key] ?? '').trim().isNotEmpty);
}
