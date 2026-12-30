import type { Messages } from "@/lib/i18n";
import type { ServiceFeature } from "./workspace";

// The outside services an account can bring besides its AI provider. The
// server reads the same settings keys (`services.rs`) and uses the service in
// every workspace the account owns; without one, those run on the server's own.

/** One settings-document key of a service, and how it is asked for. */
export interface ServiceField {
  readonly key: string;
  readonly label: string;
  readonly placeholder?: string;
  readonly helper?: string;
  /** Hide the value while typing (keys). */
  readonly secret?: boolean;
}

export type ServiceValues = Readonly<Record<string, string>>;

/** Which API a speech service speaks. Empty means OpenAI-compatible. */
export const SPEECH_TYPE_KEY = "transcribe_type";
export const WHISPER_TYPE = "whisper";

export const SERVICE_URL_KEYS: Readonly<Record<ServiceFeature, string>> = {
  search: "embed_url",
  transcription: "transcribe_url",
  imageText: "ocr_url",
};

/** What the connection test calls each service. */
export const SERVICE_WIRE: Readonly<Record<ServiceFeature, string>> = { search: "search", transcription: "transcription", imageText: "image_text" };

export const SERVICE_SETTINGS_KEYS = [
  "embed_url",
  "embed_model",
  "embed_api_key",
  SPEECH_TYPE_KEY,
  "transcribe_url",
  "transcribe_model",
  "transcribe_api_key",
  "ocr_url",
  "ocr_languages",
] as const;

export function serviceTitle(service: ServiceFeature, t: Messages): string {
  return { search: t.serviceSearch, transcription: t.serviceTranscription, imageText: t.serviceImageText }[service];
}

/** What to fill in, given the [values] so far: Whisper needs no model. */
export function serviceFields(service: ServiceFeature, values: ServiceValues, t: Messages): readonly ServiceField[] {
  const url = (placeholder: string, helper: string): ServiceField => ({ key: SERVICE_URL_KEYS[service], label: t.llmServerUrl, placeholder, helper });
  const apiKey = (key: string): ServiceField => ({ key, label: t.llmApiKey, helper: t.serviceApiKeyHint, secret: true });
  switch (service) {
    case "search":
      return [
        url("http://localhost:11434/v1", t.llmServerUrlHint),
        apiKey("embed_api_key"),
        { key: "embed_model", label: t.embedModel, placeholder: "bge-m3", helper: t.serviceSearchModelHint },
      ];
    case "transcription":
      if (values[SPEECH_TYPE_KEY] === WHISPER_TYPE) {
        return [url("http://localhost:9000", t.serviceWhisperUrlHint)];
      }
      return [
        url("https://api.openai.com/v1", t.serviceSpeechUrlHint),
        apiKey("transcribe_api_key"),
        { key: "transcribe_model", label: t.embedModel, placeholder: "whisper-1" },
      ];
    case "imageText":
      return [
        url("http://localhost:8884", t.serviceImageTextUrlHint),
        { key: "ocr_languages", label: t.serviceLanguages, placeholder: "eng", helper: t.serviceLanguagesHint },
      ];
  }
}

/** Whether [values] hold enough to use the service: an address, and a model for an OpenAI-compatible speech API. */
export function serviceConfigured(service: ServiceFeature, values: ServiceValues): boolean {
  const filled = (key: string): boolean => (values[key] ?? "").trim() !== "";
  const needsModel = service === "transcription" && values[SPEECH_TYPE_KEY] !== WHISPER_TYPE;
  return filled(SERVICE_URL_KEYS[service]) && (!needsModel || filled("transcribe_model"));
}
