"use client";

import { useEffect, useRef, useState } from "react";
import { Check, CircleCheck, LoaderCircle, Mail } from "@/lib/theme/material-icons";
import { AnimatedFormError } from "@/components/common/form-error-banner";
import { Field } from "@/components/common/form-dialog";
import { Reveal } from "@/components/common/reveal";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { ApiError } from "@/lib/api/errors";
import { useT } from "@/lib/i18n";
import { useApi } from "@/lib/store";
import { TRANSITION } from "@/lib/theme/motion";

/** Enough to tell an address from half of one; the server has the last word. */
const ADDRESS = /^[^@\s]+@[^@\s]+$/;
const CODE_LENGTH = 6;
const HTTP_FORBIDDEN = 403;

/**
 * Proves that the reader of `address` agrees to get reminders there, with a
 * code sent to it (`EmailConfirmation`). Shown where the server lends its own
 * mail server, which sends nothing to an address nobody confirmed.
 */
export function EmailConfirmation({ address }: { address: string }) {
  const t = useT();
  const api = useApi();
  const current = address.trim().toLowerCase();
  // Null until the server has answered, and for good when it is too old to.
  const [confirmed, setConfirmed] = useState<readonly string[] | null>(null);
  const [sentTo, setSentTo] = useState<string | null>(null);
  const [code, setCode] = useState("");
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<{ address: string; message: string } | null>(null);

  useEffect(() => {
    let live = true;
    api.confirmedEmails().then(
      (list) => live && setConfirmed(list.map((e) => e.toLowerCase())),
      // Offline, or a server that asks for no confirmation.
      () => {},
    );
    return () => {
      live = false;
    };
  }, [api]);

  const shown = confirmed !== null && ADDRESS.test(current);
  const done = shown && confirmed.includes(current);
  const sent = shown && !done && sentTo === current;
  const stage = done ? "done" : sent ? "sent" : shown ? "needed" : "hidden";
  const message = shown && failure?.address === current ? failure.message : null;
  const root = useRef<HTMLDivElement>(null);

  // The address is the dialog's last field, so this opens below the fold. A
  // keystroke would cancel the scroll, so it waits for a pause in the typing.
  useEffect(() => {
    if (stage === "hidden") {
      return;
    }
    const timer = setTimeout(() => root.current?.scrollIntoView?.({ block: "nearest", behavior: "smooth" }), TRANSITION.base.duration * 1000);
    return () => clearTimeout(timer);
  }, [stage, message, current]);

  const canConfirm = !busy && code.length === CODE_LENGTH;

  async function run(request: () => Promise<void>) {
    setBusy(true);
    setFailure(null);
    try {
      await request();
    } catch (error) {
      setFailure({ address: current, message: failureText(error) });
    } finally {
      setBusy(false);
    }
  }

  function failureText(error: unknown): string {
    if (!(error instanceof ApiError)) {
      return t.probeUnreachable;
    }
    return error.statusCode === HTTP_FORBIDDEN ? t.emailCodeWrong : error.serverMessage;
  }

  const send = () =>
    run(async () => {
      await api.sendEmailCode(current);
      setCode("");
      setSentTo(current);
    });

  const confirm = () =>
    run(async () => {
      await api.confirmEmail(current, code);
      setConfirmed((list) => [...(list ?? []), current]);
    });

  return (
    <div ref={root}>
      <Reveal>
        {done ? (
          <p className="flex items-center gap-1.5 text-xs text-on-surface-variant">
            <CircleCheck aria-hidden className="size-4 shrink-0 text-primary" />
            {t.emailConfirmed}
          </p>
        ) : null}
      </Reveal>
      <Reveal>
        {stage === "needed" ? (
          <div className="flex flex-col items-start gap-2 pb-0.5">
            <p className="text-xs text-on-surface-variant">{t.emailConfirmNeeded}</p>
            <Button type="button" variant="outline" size="sm" disabled={busy} onClick={() => void send()}>
              {busy ? <LoaderCircle aria-hidden className="animate-spin" /> : <Mail aria-hidden />}
              {t.emailSendCode}
            </Button>
          </div>
        ) : null}
      </Reveal>
      <Reveal>
        {sent ? (
          <div className="flex flex-col gap-2 p-0.5">
            <Field label={t.emailCode} htmlFor="email-code" helper={t.emailCodeSent(current)}>
              <Input
                id="email-code"
                autoFocus
                value={code}
                inputMode="numeric"
                autoComplete="one-time-code"
                maxLength={CODE_LENGTH}
                onChange={(e) => setCode(e.target.value.replace(/\D/g, ""))}
                onKeyDown={(e) => {
                  if (e.key !== "Enter") {
                    return;
                  }
                  // Enter would otherwise save the whole dialog.
                  e.preventDefault();
                  if (canConfirm) {
                    void confirm();
                  }
                }}
              />
            </Field>
            <div className="flex gap-2">
              <Button type="button" variant="outline" size="sm" disabled={!canConfirm} onClick={() => void confirm()}>
                {busy ? <LoaderCircle aria-hidden className="animate-spin" /> : <Check aria-hidden />}
                {t.emailConfirm}
              </Button>
              <Button type="button" variant="ghost" size="sm" disabled={busy} onClick={() => void send()}>
                {t.emailResendCode}
              </Button>
            </div>
          </div>
        ) : null}
      </Reveal>
      <AnimatedFormError message={message} className="pt-3" />
    </div>
  );
}
