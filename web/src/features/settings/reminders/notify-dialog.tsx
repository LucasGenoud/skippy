"use client";

import { Fragment, useState } from "react";
import { BellRing, Lock } from "@/lib/theme/material-icons";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import type { ProbeResult } from "@/lib/api/client";
import { useT } from "@/lib/i18n";
import { NOTIFY_CHANNELS, channelConfiguredIn, isChoiceField, type NotifyField } from "@/lib/models";
import { useApi, useSettings, useSettingsController } from "@/lib/store";
import { Field, FormDialog } from "@/components/common/form-dialog";
import { ProbeRow, runSettingsProbe } from "../kit/probe-row";
import { EmailConfirmation } from "./email-confirmation";
import { notifyFormValues, trimmedValues } from "./notify-form";

/**
 * Every channel in the registry, field by field, with a delivery probe that
 * tests the values as typed (before Save). Fields the server pins are locked;
 * a pinned secret is never sent to the client, so it shows a masked hint.
 */
export function NotifyDialog({ open, onOpenChange }: { open: boolean; onOpenChange: (open: boolean) => void }) {
  const t = useT();
  const api = useApi();
  const settings = useSettingsController();
  const stored = useSettings((s) => s.notifyValues);
  const managed = useSettings((s) => s.managed);
  const [values, setValues] = useState(() => notifyFormValues(stored));
  const [testing, setTesting] = useState(false);
  const [result, setResult] = useState<ProbeResult | null>(null);
  const anyConfigured = NOTIFY_CHANNELS.some((c) => channelConfiguredIn(c, trimmedValues(values)));

  const set = (key: string, value: string) => setValues((v) => ({ ...v, [key]: value }));

  async function test() {
    setTesting(true);
    setResult(null);
    const outcome = await runSettingsProbe(() => api.testNotify(trimmedValues(values)));
    setTesting(false);
    setResult(outcome);
  }

  function save() {
    settings.setNotifyValues(trimmedValues(values));
    onOpenChange(false);
  }

  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={t.notifyChannels}
      onSubmit={save}
      footer={
        <div className="flex w-full flex-col gap-3">
          <ProbeRow
            testing={testing}
            result={result}
            onTest={anyConfigured ? () => void test() : undefined}
            icon={BellRing}
            label={t.notifySendTest}
            successText={t.notifyTestSent}
          />
          <div className="flex justify-end gap-2">
            <Button variant="ghost" onClick={() => onOpenChange(false)}>
              {t.cancel}
            </Button>
            <Button onClick={save}>{t.save}</Button>
          </div>
        </div>
      }
    >
      <div className="flex flex-col gap-6">
        {NOTIFY_CHANNELS.map((channel) => (
          <section key={channel.key} className="flex flex-col gap-3">
            <div>
              <h3 className="text-sm font-semibold text-on-surface">{channel.label}</h3>
              <p className="text-xs text-on-surface-variant">{channel.blurb}</p>
            </div>
            {channel.fields.map((field) => (
              <Fragment key={field.key}>
                <NotifyFieldControl
                  field={field}
                  value={values[field.key] ?? ""}
                  locked={field.key in managed}
                  onChange={(v) => set(field.key, v)}
                />
                {/* The server sends the mail then, and only to addresses that agreed to it. */}
                {field.key === "smtp_to" && "smtp_host" in managed ? <EmailConfirmation address={values[field.key] ?? ""} /> : null}
              </Fragment>
            ))}
          </section>
        ))}
      </div>
    </FormDialog>
  );
}

function NotifyFieldControl({ field, value, locked, onChange }: { field: NotifyField; value: string; locked: boolean; onChange: (value: string) => void }) {
  const t = useT();
  const id = `notify-field-${field.key}`;
  const helper = locked ? t.setByServer : field.helper;
  const lock = locked ? <Lock aria-label={t.setByServer} className="size-3.5 text-on-surface-variant" /> : null;
  if (isChoiceField(field)) {
    return (
      <Field label={field.label} htmlFor={id} helper={helper} trailing={lock}>
        <Select value={value} onValueChange={onChange} disabled={locked}>
          <SelectTrigger id={id} className="w-full">
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            {(field.options ?? []).map((o) => (
              <SelectItem key={o.value} value={o.value}>
                {o.label}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </Field>
    );
  }
  const label = field.mandatory === false ? t.optionalField(field.label) : field.label;
  return (
    <Field label={label} htmlFor={id} helper={helper} trailing={lock}>
      <Input
        id={id}
        value={value}
        disabled={locked}
        type={field.obscure && !locked ? "password" : "text"}
        autoComplete="off"
        inputMode={field.numeric ? "numeric" : undefined}
        placeholder={locked && field.obscure ? t.llmApiKeyManaged : field.hint}
        onChange={(e) => onChange(field.numeric ? e.target.value.replace(/\D/g, "") : e.target.value)}
      />
    </Field>
  );
}
