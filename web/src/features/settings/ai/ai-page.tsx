"use client";

import { Image } from "@/lib/theme/material-icons";
import { useT } from "@/lib/i18n";
import { useRoute, type SettingsPageId } from "@/lib/router";
import { llmConfigured, useApi, useSettings } from "@/lib/store";
import { ManagedNote, SettingsRow } from "@/components/common/settings-rows";
import { useRemote } from "../kit/use-remote";
import { openSettingsPage, PAGE_ICONS, pageTitle } from "../pages";
import { LLM_KEYS } from "./llm-config-dialog";
import { ServiceRow, useServiceReach, useServiceSummary } from "./service-row";

/** "model @ host", the provider as the row names it. */
export function providerSummary(baseUrl: string, model: string): string {
  let host = "";
  try {
    host = new URL(baseUrl).host;
  } catch {
    host = "";
  }
  return `${model} @ ${host || baseUrl}`;
}

/**
 * One row per feature, saying where it stands; each opens a page with all of
 * that feature's settings. Text recognition has only its service to set up,
 * so its row opens that form directly.
 */
export function AiPage() {
  const t = useT();
  const configured = useSettings(llmConfigured);
  const provider = useSettings((s) => providerSummary(s.llmBaseUrl, s.llmModel));
  const locked = useSettings((s) => LLM_KEYS.some((k) => k in s.managed));
  const search = useServiceSummary("search");
  const searchOff = useSettings((s) => !s.semanticSearchEnabled);
  const searchable = useServiceReach("search");
  const transcription = useServiceSummary("transcription");
  const route = useRoute();
  // On a phone this page stays under the one it opened: count again after.
  const tokensOpen = route.name === "settings" && route.page === "ai-assistants";

  return (
    <div className="flex flex-col gap-0.5 pt-2">
      <FeatureRow
        page="ai-provider"
        status={
          <>
            {configured ? provider : t.serviceNotSetUp}
            {locked ? <ManagedNote /> : null}
          </>
        }
      />
      <FeatureRow page="ai-search" status={searchable && searchOff ? t.off : search} />
      <FeatureRow page="ai-transcription" status={transcription} />
      <ServiceRow service="imageText" icon={Image} title={t.settingsTextInImages} />
      <AssistantsRow key={tokensOpen ? "covered" : "shown"} />
    </div>
  );
}

function FeatureRow({ page, status }: { page: SettingsPageId; status: React.ReactNode }) {
  useT(); // the page names follow the language
  return <SettingsRow icon={PAGE_ICONS[page]} title={pageTitle(page)} subtitle={status} onClick={() => openSettingsPage(page)} />;
}

function AssistantsRow() {
  const t = useT();
  const api = useApi();
  const { remote } = useRemote(() => api.fetchApiTokens());
  const count = remote.state === "ready" ? remote.value.length : 0;
  return <FeatureRow page="ai-assistants" status={count === 0 ? t.assistantAccessHint : t.tokensLive(count)} />;
}
