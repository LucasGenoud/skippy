"use client";

import { AudioLines, Mic, ScanSearch, Server, SlidersHorizontal, WandSparkles } from "@/lib/theme/material-icons";
import { useT } from "@/lib/i18n";
import { rewriteTaskLabel } from "@/lib/models/note";
import { serviceConfigured } from "@/lib/models/account-service";
import { llmConfigured, serverHas, useSettings, useSettingsController } from "@/lib/store";
import { Hint, ManagedNote, SettingsRow, SwitchRow } from "@/components/common/settings-rows";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { useDialog } from "@/hooks/use-dialog";
import { AiAccessSection } from "./ai-access-section";
import { providerSummary } from "./ai-page";
import { EmbeddingStats } from "./embedding-stats";
import { LlmBehaviorDialog } from "./llm-behavior-dialog";
import { LLM_KEYS, LlmConfigDialog } from "./llm-config-dialog";
import { RewriteTasksDialog } from "./rewrite-tasks-dialog";
import { ServiceRow, useServiceReach } from "./service-row";

// The pages the AI & search rows open, one per feature.

/** The rows of a page that needs no group headings. */
function Rows({ children }: { children: React.ReactNode }) {
  return <div className="flex flex-col gap-0.5 pt-2">{children}</div>;
}

/** The AI provider, and how the AI it runs behaves. */
export function AiProviderPage() {
  const t = useT();
  const configured = useSettings(llmConfigured);
  const summary = useSettings((s) => providerSummary(s.llmBaseUrl, s.llmModel));
  const locked = useSettings((s) => LLM_KEYS.some((k) => k in s.managed));
  const customPrompt = useSettings((s) => s.llmPrompt !== "");
  const taskCount = useSettings((s) => s.llmRewriteTasks.length);
  const config = useDialog();
  const behavior = useDialog();
  const tasks = useDialog();
  return (
    <Rows>
      <Hint>{t.settingsYourAiProviderHint}</Hint>
      <SettingsRow
        icon={Server}
        title={t.llmConnection}
        subtitle={
          <>
            {configured ? summary : t.llmNotConfigured}
            {locked ? <ManagedNote /> : null}
          </>
        }
        onClick={() => config.show(true)}
      />
      <SettingsRow
        icon={SlidersHorizontal}
        title={t.llmBehavior}
        subtitle={customPrompt ? t.llmBehaviorCustom : t.llmBehaviorDefault}
        onClick={() => behavior.show(true)}
      />
      <SettingsRow icon={WandSparkles} title={t.llmRewriteTasks} subtitle={t.llmTaskCount(taskCount)} onClick={() => tasks.show(true)} />
      <LlmConfigDialog key={`config-${config.key}`} open={config.open} onOpenChange={config.onOpenChange} />
      <LlmBehaviorDialog key={`behavior-${behavior.key}`} open={behavior.open} onOpenChange={behavior.onOpenChange} />
      <RewriteTasksDialog key={`tasks-${tasks.key}`} open={tasks.open} onOpenChange={tasks.onOpenChange} />
    </Rows>
  );
}

/** Search by meaning: whether this person uses it, its service and its index. */
export function AiSearchPage() {
  const t = useT();
  const settings = useSettingsController();
  const capable = useServiceReach("search");
  const enabled = useSettings((s) => s.semanticSearchEnabled);
  const own = useSettings((s) => serverHas(s, "search") || serviceConfigured("search", s.serviceValues));
  // A new service has its own index to describe.
  const index = useSettings((s) => `${s.serviceValues.embed_url} ${s.serviceValues.embed_model}`);
  return (
    <Rows>
      <SwitchRow
        icon={ScanSearch}
        title={t.settingsSemanticSearch}
        subtitle={capable ? t.settingsSemanticSearchHint : t.serviceNeeded}
        checked={capable && enabled}
        onCheckedChange={capable ? (v) => settings.setSemanticSearchEnabled(v) : undefined}
      />
      <ServiceRow service="search" icon={Server} />
      {own ? <EmbeddingStats key={index} /> : null}
    </Rows>
  );
}

/** Speech to text: whether recordings are sent, to what, and what tidies them. */
export function AiTranscriptionPage() {
  const t = useT();
  const settings = useSettingsController();
  const capable = useServiceReach("transcription");
  const transcribe = useSettings((s) => s.transcribeAudio);
  return (
    <Rows>
      {/* Off and inert with nothing to transcribe. */}
      <SwitchRow
        icon={Mic}
        title={t.settingsTranscribeRecordings}
        subtitle={capable ? t.settingsTranscribeRecordingsHint : t.serviceNeeded}
        checked={capable && transcribe}
        onCheckedChange={capable ? (v) => settings.setTranscribeAudio(v) : undefined}
      />
      <ServiceRow service="transcription" icon={AudioLines} />
      {capable ? <TranscriptTaskRow /> : null}
    </Rows>
  );
}

/** The tokens AI assistants reach these notes with. */
export function AiAssistantsPage() {
  const t = useT();
  return (
    <Rows>
      <AiAccessSection />
      <Hint>{t.settingsAssistantAccessHint}</Hint>
    </Rows>
  );
}

/** A select item cannot carry an empty value, so "off" stands in for it. */
const TRANSCRIPT_TASK_OFF = "off";

/** Which rewrite task the server runs on each new transcript in the
 *  workspaces this person owns. A task deleted since reads as off. */
function TranscriptTaskRow() {
  const t = useT();
  const settings = useSettingsController();
  const tasks = useSettings((s) => s.llmRewriteTasks);
  const saved = useSettings((s) => s.llmTranscriptTask);
  const chosen = tasks.some((task) => task.id === saved) ? saved : TRANSCRIPT_TASK_OFF;
  return (
    <SettingsRow
      icon={WandSparkles}
      title={<label htmlFor="settings-transcript-task">{t.llmTranscriptTask}</label>}
      subtitle={t.llmTranscriptTaskHint}
      trailing={
        <Select value={chosen} onValueChange={(v) => settings.setLlmTranscriptTask(v === TRANSCRIPT_TASK_OFF ? "" : v)}>
          <SelectTrigger id="settings-transcript-task" className="w-44">
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value={TRANSCRIPT_TASK_OFF}>{t.llmTranscriptTaskOff}</SelectItem>
            {tasks.map((task) => (
              <SelectItem key={task.id} value={task.id}>
                {rewriteTaskLabel(task)}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      }
    />
  );
}
