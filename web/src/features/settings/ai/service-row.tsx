"use client";

import { useState } from "react";
import { FormDialog, Field } from "@/components/common/form-dialog";
import { Segmented } from "@/components/common/segmented";
import { SettingsRow } from "@/components/common/settings-rows";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { useDialog } from "@/hooks/use-dialog";
import type { ProbeResult } from "@/lib/api/client";
import { useT } from "@/lib/i18n";
import {
  SERVICE_URL_KEYS,
  SPEECH_TYPE_KEY,
  WHISPER_TYPE,
  serviceConfigured,
  serviceFields,
  serviceTitle,
  type ServiceValues,
} from "@/lib/models/account-service";
import type { ServiceFeature } from "@/lib/models/workspace";
import { serverHas, useApi, useSettings, useSettingsController, useWorkspaces } from "@/lib/store";
import { Zap, type LucideIcon } from "@/lib/theme/material-icons";
import { ProbeRow, runSettingsProbe } from "../kit/probe-row";

function hostOf(url: string): string {
  try {
    return new URL(url).hostname || url;
  } catch {
    return url;
  }
}

/** Whose service this account uses: its own, the server's, or none. */
export function useServiceSummary(service: ServiceFeature): string {
  const t = useT();
  const values = useSettings((s) => s.serviceValues);
  const provided = useSettings((s) => serverHas(s, service));
  return serviceConfigured(service, values)
    ? t.serviceYours(hostOf(values[SERVICE_URL_KEYS[service]] ?? ""))
    : provided
      ? t.serviceFromServer
      : t.serviceNotSetUp;
}

/**
 * Whether any workspace this person is in can use the service: someone else's
 * may have what this account does not.
 */
export function useServiceReach(service: ServiceFeature): boolean {
  const own = useSettings((s) => serverHas(s, service) || serviceConfigured(service, s.serviceValues));
  const workspaces = useWorkspaces();
  return own || workspaces.some((w) => w.ai.services[service]);
}

/** Summary row for one of the account's services; opens its dialog. */
export function ServiceRow({ service, icon, title }: { service: ServiceFeature; icon: LucideIcon; title?: string }) {
  const t = useT();
  const summary = useServiceSummary(service);
  const dialog = useDialog();
  return (
    <>
      <SettingsRow icon={icon} title={title ?? serviceTitle(service, t)} subtitle={summary} onClick={() => dialog.show(true)} />
      <ServiceDialog key={dialog.key} service={service} open={dialog.open} onOpenChange={dialog.onOpenChange} />
    </>
  );
}

/**
 * Address, key and model of one service, with a connection test over what is
 * typed. An empty address goes back to the server's service, or to none.
 */
function ServiceDialog({ service, open, onOpenChange }: { service: ServiceFeature; open: boolean; onOpenChange: (open: boolean) => void }) {
  const t = useT();
  const api = useApi();
  const settings = useSettingsController();
  const provided = useSettings((s) => serverHas(s, service));
  // The whole set, so switching speech types back and forth loses nothing.
  const [values, setValues] = useState<ServiceValues>(() => settings.state.serviceValues);
  const [testing, setTesting] = useState(false);
  const [result, setResult] = useState<ProbeResult | null>(null);
  const fields = serviceFields(service, values, t);
  const complete = serviceConfigured(service, values);
  const savable = complete || (values[SERVICE_URL_KEYS[service]] ?? "").trim() === "";

  /** This service's own keys: the others may have changed since it opened. */
  function own(): Record<string, string> {
    const keys = fields.map((f) => f.key);
    if (service === "transcription") {
      keys.push(SPEECH_TYPE_KEY);
    }
    return Object.fromEntries(keys.map((key) => [key, (values[key] ?? "").trim()]));
  }

  async function test() {
    setTesting(true);
    setResult(null);
    const outcome = await runSettingsProbe(() => api.testService(service, own()));
    setTesting(false);
    setResult(outcome);
  }

  function save() {
    if (!savable) {
      return;
    }
    settings.setServiceValues(own());
    onOpenChange(false);
  }

  const intro = provided ? t.serviceIntroServer : t.serviceIntro;
  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={serviceTitle(service, t)}
      // No page of its own says what text recognition is for.
      description={service === "imageText" ? `${t.settingsTextInImagesHint}. ${intro}` : intro}
      onSubmit={save}
      footer={
        <>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>
            {t.cancel}
          </Button>
          <Button onClick={save} disabled={!savable}>
            {t.save}
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        {service === "transcription" ? (
          <Segmented
            label={serviceTitle(service, t)}
            className="self-start"
            value={values[SPEECH_TYPE_KEY] === WHISPER_TYPE ? WHISPER_TYPE : "openai"}
            onChange={(type) => {
              setValues({ ...values, [SPEECH_TYPE_KEY]: type === WHISPER_TYPE ? WHISPER_TYPE : "" });
              setResult(null);
            }}
            options={[
              { value: "openai", label: t.serviceOpenAi },
              { value: WHISPER_TYPE, label: "Whisper" },
            ]}
          />
        ) : null}
        {fields.map((field) => (
          <Field key={field.key} label={field.label} htmlFor={field.key} helper={field.helper}>
            <Input
              id={field.key}
              type={field.secret ? "password" : "text"}
              autoComplete="off"
              value={values[field.key] ?? ""}
              placeholder={field.placeholder}
              onChange={(e) => setValues({ ...values, [field.key]: e.target.value })}
            />
          </Field>
        ))}
        <ProbeRow
          testing={testing}
          result={result}
          onTest={complete ? () => void test() : undefined}
          icon={Zap}
          label={t.testConnection}
          successText={t.connected}
        />
      </div>
    </FormDialog>
  );
}
