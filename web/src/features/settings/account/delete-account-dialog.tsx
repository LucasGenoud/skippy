"use client";

import { useState } from "react";
import { LoaderCircle } from "@/lib/theme/material-icons";
import { AnimatedFormError } from "@/components/common/form-error-banner";
import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import { navigate } from "@/lib/router";
import { useAuth, useAuthController } from "@/lib/store";
import { Field, FormDialog } from "@/components/common/form-dialog";
import { PasswordInput } from "../kit/password-input";
import { accountErrorText } from "./account-errors";

/**
 * Deletes the account once the current password confirms it. An account made
 * by single sign-on has none, and deletes on the session alone.
 */
export function DeleteAccountDialog({ open, onOpenChange }: { open: boolean; onOpenChange: (open: boolean) => void }) {
  const t = useT();
  const auth = useAuthController();
  const asksPassword = useAuth((s) => s.user?.hasPassword ?? true);
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function remove() {
    if (asksPassword && password === "") {
      setError(t.accountEnterCurrentPassword);
      return;
    }
    setBusy(true);
    setError(null);
    try {
      // Leave settings before the session goes, so sign-in opens on `/`.
      await auth.deleteAccount(asksPassword ? password : "", () => navigate({ name: "home" }, { replace: true }));
    } catch (e) {
      setError(accountErrorText(e, t.accountDeleteFailed));
      setBusy(false);
    }
  }

  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={t.accountDeleteTitle}
      width="compact"
      busy={busy}
      onSubmit={() => void remove()}
      footer={
        <>
          <Button variant="ghost" onClick={() => onOpenChange(false)} disabled={busy}>
            {t.cancel}
          </Button>
          <Button variant="destructive" onClick={() => void remove()} disabled={busy}>
            {busy ? <LoaderCircle aria-hidden className="animate-spin" /> : null}
            {t.accountDelete}
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        <p className="text-sm text-on-surface">{t.accountDeleteBody}</p>
        {asksPassword ? (
          <Field label={t.accountCurrentPassword} htmlFor="delete-password">
            <PasswordInput id="delete-password" autoFocus value={password} onChange={(e) => setPassword(e.target.value)} />
          </Field>
        ) : null}
        <AnimatedFormError message={error} className="pt-0" />
      </div>
    </FormDialog>
  );
}
