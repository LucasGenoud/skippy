"use client";

import { AudioLines, Bot, Layers, Mic, ScanSearch, SlidersHorizontal, WandSparkles } from "@/lib/theme/material-icons";
import { useT } from "@/lib/i18n";
import { rewriteTaskLabel } from "@/lib/models/note";
import { navigate } from "@/lib/router";
import { llmConfigured, useActiveWorkspace, useSettings, useSettingsController } from "@/lib/store";
import { Hint, ManagedNote, SettingsRow, SettingsSection, SwitchRow } from "@/components/common/settings-rows";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { useDialog } from "@/hooks/use-dialog";
import { AiAccessSection } from "./ai-access-section";
import { EmbeddingStats } from "./embedding-stats";
import { LlmBehaviorDialog } from "./llm-behavior-dialog";
import { LLM_KEYS, LlmConfigDialog } from "./llm-config-dialog";
import { RewriteTasksDialog } from "./rewrite-tasks-dialog";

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

export function AiPage() {
  const t = useT();
  const settings = useSettingsController();
  const capable = useSettings((s) => s.semanticSearchCapable);
  const enabled = useSettings((s) => s.semanticSearchEnabled);
  const audioCapable = useSettings((s) => s.audioTranscriptionCapable);
  const transcribe = useSettings((s) => s.transcribeAudio);
  const configured = useSettings(llmConfigured);
  const summary = useSettings((s) => providerSummary(s.llmBaseUrl, s.llmModel));
  const locked = useSettings((s) => LLM_KEYS.some((k) => k in s.managed));
  const customPrompt = useSettings((s) => s.llmPrompt !== "");
  const taskCount = useSettings((s) => s.llmRewriteTasks.length);
  const config = useDialog();
  const behavior = useDialog();
  const tasks = useDialog();

  return (
    <>
      <SettingsSection title={t.settingsSearch}>
        <SwitchRow
          icon={ScanSearch}
          title={t.settingsSemanticSearch}
          subtitle={capable ? t.settingsSemanticSearchHint : t.settingsNotAvailableHere}
          checked={capable && enabled}
          onCheckedChange={capable ? (v) => settings.setSemanticSearchEnabled(v) : undefined}
        />
        {capable ? <EmbeddingStats /> : null}
      </SettingsSection>
      <SettingsSection title={t.settingsAudioNotes}>
        {/* Off and inert when the server has no Whisper. */}
        <SwitchRow
          icon={Mic}
          title={t.settingsTranscribeRecordings}
          subtitle={audioCapable ? t.settingsTranscribeRecordingsHint : t.settingsNotAvailableHere}
          checked={audioCapable && transcribe}
          onCheckedChange={audioCapable ? (v) => settings.setTranscribeAudio(v) : undefined}
        />
      </SettingsSection>
      <SettingsSection title={t.settingsYourAiProvider}>
        <Hint>{t.settingsYourAiProviderHint}</Hint>
        <SettingsRow
          icon={Bot}
          title={t.llmProvider}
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
        {audioCapable ? <TranscriptTaskRow /> : null}
        <WorkspaceAiLink />
      </SettingsSection>
      <SettingsSection title={t.settingsAssistants}>
        <AiAccessSection />
        <Hint>{t.settingsAssistantAccessHint}</Hint>
      </SettingsSection>
      <LlmConfigDialog key={`config-${config.key}`} open={config.open} onOpenChange={config.onOpenChange} />
      <LlmBehaviorDialog key={`behavior-${behavior.key}`} open={behavior.open} onOpenChange={behavior.onOpenChange} />
      <RewriteTasksDialog key={`tasks-${tasks.key}`} open={tasks.open} onOpenChange={tasks.onOpenChange} />
    </>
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
      icon={AudioLines}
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

/** Where the open workspace's AI switches live, and what they say. */
function WorkspaceAiLink() {
  const t = useT();
  const workspace = useActiveWorkspace();
  if (!workspace) {
    return null;
  }
  const s = workspace.ai.switches;
  const on = [s.labeling && t.aiFeatureLabeling, s.chat && t.aiFeatureChat, s.writing && t.aiFeatureEditing].filter((x): x is string => typeof x === "string");
  const state = !s.enabled || on.length === 0 ? t.settingsAiOffHere : t.settingsAiOn(on.join(", "));
  return (
    <SettingsRow
      icon={Layers}
      title={t.settingsAiIn(workspace.name)}
      subtitle={state}
      onClick={() => navigate({ name: "workspaceSettings", workspaceId: workspace.id })}
    />
  );
}
