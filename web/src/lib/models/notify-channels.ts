// Reminder-notification channels described as data, so the settings UI,
// persistence and "configured" checks render from one list. Every `key` is a
// settings-document key shared verbatim with the backend connector. Ported
// from `models/notify_channels.dart`.

import { L10n, type Messages } from "@/lib/i18n";

export interface NotifyChoice {
  /** Stored verbatim and read by the connector. */
  readonly value: string;
  readonly label: string;
}

export interface NotifyField {
  readonly key: string;
  readonly label: string;
  readonly hint?: string;
  readonly helper?: string;
  /** Hide the value while typing (tokens). */
  readonly obscure?: boolean;
  /** Whether the channel counts as configured without it. Default true. */
  readonly mandatory?: boolean;
  /** Another field that satisfies this one when it is blank. */
  readonly filledBy?: string;
  /** Fixed choices; the first is what a blank value means. */
  readonly options?: readonly NotifyChoice[];
  /** Digits only (a port). */
  readonly numeric?: boolean;
}

export interface NotifyChannelSpec {
  /** Stable key, matching the backend connector's name. */
  readonly key: string;
  readonly label: string;
  readonly blurb: string;
  readonly fields: readonly NotifyField[];
}

export const isChoiceField = (field: NotifyField): boolean => (field.options?.length ?? 0) > 0;

/** Whether [values] satisfies [field], following `filledBy`. */
export function fieldSatisfiedBy(field: NotifyField, values: Readonly<Record<string, string>>): boolean {
  if (field.mandatory === false) {
    return true;
  }
  if ((values[field.key] ?? "").trim() !== "") {
    return true;
  }
  const fallback = field.filledBy;
  return fallback !== undefined && (values[fallback] ?? "").trim() !== "";
}

export function channelConfiguredIn(channel: NotifyChannelSpec, values: Readonly<Record<string, string>>): boolean {
  return channel.fields.every((field) => fieldSatisfiedBy(field, values));
}

type Words = string | ((l10n: Messages) => string);

/** Gives [spec] a getter for every worded field, so it reads in the shown language. */
function localized<T extends object>(spec: { readonly [K in keyof T]: NonNullable<T[K]> extends string ? Words : T[K] }): T {
  const out = {} as Record<string, unknown>;
  for (const [key, value] of Object.entries(spec)) {
    if (typeof value === "function") {
      Object.defineProperty(out, key, { enumerable: true, get: () => (value as (l10n: Messages) => string)(L10n.current) });
    } else {
      out[key] = value;
    }
  }
  return out as T;
}

/** Labels, blurbs and helpers read in the shown language (getters over `L10n.current`). */
export const NOTIFY_CHANNELS: readonly NotifyChannelSpec[] = [
  localized<NotifyChannelSpec>({
    key: "ntfy",
    label: "ntfy",
    blurb: (l) => l.ntfyBlurb,
    fields: [
      localized<NotifyField>({ key: "ntfy_url", label: (l) => l.ntfyTopicUrl, hint: "https://ntfy.sh/your-secret-topic" }),
      localized<NotifyField>({
        key: "ntfy_token",
        label: (l) => l.ntfyAccessToken,
        helper: (l) => l.ntfyAccessTokenHint,
        obscure: true,
        mandatory: false,
      }),
    ],
  }),
  localized<NotifyChannelSpec>({
    key: "telegram",
    label: "Telegram",
    blurb: (l) => l.telegramBlurb,
    fields: [
      localized<NotifyField>({ key: "telegram_bot_token", label: (l) => l.telegramBotToken, hint: "123456:ABC-DEF…", obscure: true }),
      localized<NotifyField>({ key: "telegram_chat_id", label: (l) => l.telegramChatId, helper: (l) => l.telegramChatIdHint }),
    ],
  }),
  localized<NotifyChannelSpec>({
    key: "email",
    label: (l) => l.accountEmail,
    blurb: (l) => l.emailBlurb,
    fields: [
      localized<NotifyField>({ key: "smtp_host", label: (l) => l.smtpServer, hint: "smtp.example.com" }),
      localized<NotifyField>({
        key: "smtp_security",
        label: (l) => l.smtpSecurity,
        mandatory: false,
        options: [
          { value: "tls", label: "TLS (port 465)" },
          { value: "starttls", label: "STARTTLS (port 587)" },
          localized<NotifyChoice>({ value: "none", label: (l) => l.smtpNone }),
        ],
      }),
      localized<NotifyField>({
        key: "smtp_port",
        label: (l) => l.smtpPort,
        helper: (l) => l.smtpPortHint,
        mandatory: false,
        numeric: true,
      }),
      localized<NotifyField>({ key: "smtp_username", label: (l) => l.smtpUsername, helper: (l) => l.smtpUsernameHint, mandatory: false }),
      localized<NotifyField>({ key: "smtp_password", label: (l) => l.accountPassword, obscure: true, mandatory: false }),
      localized<NotifyField>({
        key: "smtp_from",
        label: (l) => l.smtpFrom,
        hint: "skippy@example.com",
        helper: (l) => l.smtpFromHint,
        filledBy: "smtp_username",
      }),
      localized<NotifyField>({ key: "smtp_to", label: (l) => l.smtpTo, hint: "you@example.com", helper: (l) => l.smtpToHint }),
    ],
  }),
];

/** Every settings key any channel uses, in declaration order. */
export const NOTIFY_FIELD_KEYS: readonly string[] = NOTIFY_CHANNELS.flatMap((c) => c.fields.map((f) => f.key));
