"use client";

import { Bot, Image, Layers, MessagesSquare, Mic, ScanSearch, Sparkles, Tag, WandSparkles } from "@/lib/theme/material-icons";
import { L10n, useT } from "@/lib/i18n";
import { isWorkspaceOwnedBy, type AiSwitches, type Workspace } from "@/lib/models";
import type { ServiceFeature } from "@/lib/models/workspace";
import { navigate } from "@/lib/router";
import { serverHas, serviceRunsIn, useNotesController, useSettings } from "@/lib/store";
import { EmptyState } from "@/components/common/empty-state";
import { Hint, ManagedNote, SettingsRow, StateRow, SwitchRow } from "@/components/common/settings-rows";
import { useLeavingWorkspace } from "./use-leaving-workspace";
import { WorkspacePage } from "./workspace-page";

type Feature = "labeling" | "chat" | "writing";

/** The server pin that overrides each feature switch in every workspace. */
const MANAGED_KEYS: Record<Feature, string> = { labeling: "llm_labeling", chat: "llm_chat", writing: "llm_writing" };

/** The line under "AI in this workspace": whose provider, and whether there is one. */
export function aiStatus(providerReady: boolean, isOwner: boolean, ownerName: string): string {
  const t = L10n.current;
  if (providerReady) {
    return isOwner ? t.aiRunsOnYours : t.aiRunsOnOwners(ownerName);
  }
  return isOwner ? t.aiNeedsYours : t.aiOwnerNoProvider(ownerName);
}

/** How many of a workspace's AI features and services are on. */
export function aiFeatureCount(switches: AiSwitches): { on: number; total: number } {
  const values = [
    switches.enabled && switches.labeling,
    switches.enabled && switches.chat,
    switches.enabled && switches.writing,
    switches.search,
    switches.transcription,
    switches.imageText,
    switches.assistantAccess,
  ];
  return { on: values.filter(Boolean).length, total: values.length };
}

/** The page a workspace's settings open for its AI switches. */
export function WorkspaceAiScreen({ workspaceId }: { workspaceId: string }) {
  const t = useT();
  const notes = useNotesController();
  const workspace = useLeavingWorkspace(workspaceId);
  return (
    <WorkspacePage title={t.aiAndServices} subtitle={workspace?.name} parent={{ name: "workspaceSettings", workspaceId }}>
      {workspace ? (
        <div className="flex flex-col gap-0.5">
          <WorkspaceAiSection workspace={workspace} isOwner={isWorkspaceOwnedBy(workspace, notes.currentUserId)} />
        </div>
      ) : (
        <EmptyState icon={Layers} message={t.workspaceGone} />
      )}
    </WorkspacePage>
  );
}

/**
 * A workspace's AI switches. Everything runs on the owner's provider, so the
 * owner decides and everyone else reads what is in effect:
 *
 *   AI in this workspace            [on]   runs on Ada's AI provider
 *     Automatic labeling            [on]   -+
 *     Notes chat                    [on]    | live only while AI is on
 *     AI note editing               [on]   -+
 *   Semantic search                 [on]   -+
 *   Voice transcription             [on]    | the owner's services
 *   Text in images                  [on]   -+
 *   Assistant access (MCP)          [on]   tokens, not the provider
 */
export function WorkspaceAiSection({ workspace, isOwner }: { workspace: Workspace; isOwner: boolean }) {
  const t = useT();
  const notes = useNotesController();
  const managed = useSettings((s) => s.managed);
  const searchCapable = useSettings((s) => serviceRunsIn(s, workspace.ai, "search"));
  const provided = useSettings(
    (s) => ({ search: serverHas(s, "search"), transcription: serverHas(s, "transcription"), imageText: serverHas(s, "imageText") }),
    (a, b) => a.search === b.search && a.transcription === b.transcription && a.imageText === b.imageText,
  );
  const { switches, providerReady, services } = workspace.ai;
  const ownerName = workspace.owner?.name || t.theOwner;

  const set = (next: AiSwitches) => notes.updateWorkspaceAi(workspace.id, next);

  const features: readonly { key: Feature; icon: typeof Tag; title: string; subtitle: string }[] = [
    { key: "labeling", icon: Tag, title: t.aiAutoLabeling, subtitle: t.aiAutoLabelingHint },
    { key: "chat", icon: MessagesSquare, title: t.aiNotesChat, subtitle: searchCapable ? t.aiNotesChatHint : t.aiNeedsSemantic },
    { key: "writing", icon: WandSparkles, title: t.aiNoteEditing, subtitle: t.aiNoteEditingHint },
  ];

  const serviceRows: readonly { key: ServiceFeature; icon: typeof Tag; title: string; hint: string }[] = [
    { key: "search", icon: ScanSearch, title: t.settingsSemanticSearch, hint: t.settingsFindsByMeaning },
    { key: "transcription", icon: Mic, title: t.settingsVoiceTranscription, hint: t.settingsWhisperTranscribes },
    { key: "imageText", icon: Image, title: t.settingsTextInImages, hint: t.settingsTextInImagesHint },
  ];
  const noService = isOwner ? t.workspaceNoServiceYours : t.workspaceNoService(ownerName);

  return (
    <>
      {isOwner ? (
        <SwitchRow
          icon={Sparkles}
          title={t.aiInThisWorkspace}
          subtitle={aiStatus(providerReady, true, ownerName)}
          checked={switches.enabled}
          onCheckedChange={(v) => set({ ...switches, enabled: v })}
        />
      ) : (
        <StateRow icon={Sparkles} title={t.aiInThisWorkspace} subtitle={aiStatus(providerReady, false, ownerName)} on={switches.enabled} />
      )}
      {isOwner && !providerReady ? (
        <SettingsRow title={t.aiSetUpProvider} inset="nested" onClick={() => navigate({ name: "settings", page: "ai-provider" })} />
      ) : null}
      {features.map((f) => {
        const pinned = MANAGED_KEYS[f.key] in managed;
        const subtitle = (
          <>
            {f.subtitle}
            {pinned ? <ManagedNote /> : null}
          </>
        );
        if (!isOwner) {
          // A member reads what is in effect: a feature under a switched-off AI is off.
          return <StateRow key={f.key} icon={f.icon} title={f.title} subtitle={subtitle} inset="nested" on={switches.enabled && switches[f.key]} />;
        }
        return (
          <SwitchRow
            key={f.key}
            icon={f.icon}
            title={f.title}
            subtitle={subtitle}
            inset="nested"
            checked={switches[f.key]}
            onCheckedChange={!switches.enabled || pinned ? undefined : (v) => set({ ...switches, [f.key]: v })}
          />
        );
      })}
      {serviceRows.map(({ key, icon, title, hint }) => {
        const subtitle = services[key] || provided[key] ? hint : noService;
        return isOwner ? (
          <SwitchRow key={key} icon={icon} title={title} subtitle={subtitle} checked={switches[key]} onCheckedChange={(v) => set({ ...switches, [key]: v })} />
        ) : (
          <StateRow key={key} icon={icon} title={title} subtitle={subtitle} on={switches[key]} />
        );
      })}
      {isOwner ? (
        <SwitchRow
          icon={Bot}
          title={t.assistantAccess}
          subtitle={t.aiAssistantHint}
          checked={switches.assistantAccess}
          onCheckedChange={(v) => set({ ...switches, assistantAccess: v })}
        />
      ) : (
        <StateRow icon={Bot} title={t.assistantAccess} subtitle={t.aiAssistantHint} on={switches.assistantAccess} />
      )}
      <Hint>{isOwner ? t.aiAppliesToEveryone : t.aiOnlyOwnerChanges(ownerName)}</Hint>
    </>
  );
}
