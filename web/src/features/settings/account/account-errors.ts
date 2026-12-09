import { ApiError } from "@/lib/api/errors";
import { L10n } from "@/lib/i18n";

const FORBIDDEN = 403;

/** Words for a failed account change: a wrong password reads as one. */
export function accountErrorText(error: unknown, fallback: string): string {
  if (error instanceof ApiError) {
    return error.statusCode === FORBIDDEN ? L10n.current.accountCurrentPasswordWrong : error.serverMessage;
  }
  return fallback;
}

export type AccountField = "name" | "email" | "password";

const MIN_NAME = 2;
const MIN_PASSWORD = 6;

/** The first thing wrong with the form, or null when it can be sent. */
export function validateAccountForm(field: AccountField, value: string, currentPassword: string, confirm: string): string | null {
  const trimmed = value.trim();
  switch (field) {
    case "name":
      return trimmed.length < MIN_NAME ? L10n.current.accountEnterFullName : null;
    case "email":
      if (!trimmed.includes("@")) {
        return L10n.current.enterValidEmail;
      }
      return currentPassword === "" ? L10n.current.accountEnterCurrentPassword : null;
    case "password":
      if (currentPassword === "") {
        return L10n.current.accountEnterCurrentPassword;
      }
      if (trimmed.length < MIN_PASSWORD) {
        return L10n.current.passwordTooShort;
      }
      return value.trim() !== confirm ? L10n.current.passwordsDontMatch : null;
  }
}
