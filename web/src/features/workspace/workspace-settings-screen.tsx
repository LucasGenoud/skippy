"use client";

import { ArrowLeft, ChartColumn, Copy, Folder, Layers, Pencil, Plus } from "@/lib/theme/material-icons";
import { EmptyState } from "@/components/common/empty-state";
import { IconButton } from "@/components/common/icon-button";
import { useT } from "@/lib/i18n";
import type { NoteCollection } from "@/lib/models";
import { closeTo, navigate } from "@/lib/router";
import { isWorkspaceOwnedBy } from "@/lib/models";
import { useNotesController, useNotesSelector } from "@/lib/store";
import { LabelIcon, labelColor } from "@/lib/theme/label-style";
import { computeWorkspaceStats } from "@/lib/util/workspace-stats";
import { SettingsRow, SettingsSection } from "@/features/settings/kit/rows";
import { useDialog } from "@/features/settings/kit/use-dialog";
import { layoutLabel } from "./collection-labels";
import { CollectionSettingsDialog } from "./collection-settings-dialog";
import { DangerZone } from "./danger-zone";
import { DuplicateWorkspaceDialog } from "./duplicate-workspace-dialog";
import { PeopleSection } from "./people-section";
import { WorkspaceAiSection } from "./workspace-ai-section";
import { RenameWorkspaceDialog } from "./workspace-dialogs";
import { useLeavingWorkspace } from "./use-leaving-workspace";

/** A full page with a back button, shared by the workspace's settings and stats. */
export function WorkspacePage({ title, subtitle, children }: { title: string; subtitle?: string; children: React.ReactNode }) {
  const t = useT();
  return (
    <div className="flex h-dvh flex-col bg-surface text-on-surface">
      <header className="flex h-14 shrink-0 items-center gap-2 border-b border-hairline px-2">
        <IconButton label={t.back} data-page-back icon={<ArrowLeft />} onClick={() => closeTo({ name: "home" })} />
        <div className="flex min-w-0 flex-col">
          <h1 className="truncate text-base leading-5 font-semibold">{title}</h1>
          {subtitle ? <span className="truncate text-xs text-on-surface-variant">{subtitle}</span> : null}
        </div>
      </header>
      <main className="min-h-0 flex-1 overflow-y-auto">
        <div className="mx-auto max-w-[640px] px-4 pt-2 pb-8">{children}</div>
      </main>
    </div>
  );
}

function CollectionIcon({ collection }: { collection: NoteCollection }) {
  const color = labelColor(collection.color);
  const props = { "aria-hidden": true, className: "size-5 shrink-0 text-on-surface-variant", style: color ? { color } : undefined } as const;
  return collection.icon === null ? <Folder {...props} /> : <LabelIcon iconKey={collection.icon} {...props} />;
}

/**
 * One workspace's settings: its name, collections, duplication, statistics,
 * who is in it, what AI it allows, and how to delete or leave it.
 */
export function WorkspaceSettingsScreen({ workspaceId }: { workspaceId: string }) {
  const t = useT();
  const notes = useNotesController();
  const workspace = useLeavingWorkspace(workspaceId);
  const rename = useDialog();
  const duplicate = useDialog();
  const collection = useDialog<{ id?: string }>();

  if (!workspace) {
    // Deleted or left on another device while this page was open.
    return (
      <WorkspacePage title={t.workspace}>
        <EmptyState icon={Layers} message={t.workspaceGone} />
      </WorkspacePage>
    );
  }

  const isOwner = isWorkspaceOwnedBy(workspace, notes.currentUserId);

  return (
    <WorkspacePage title={workspace.name}>
      <SettingsSection title={t.general}>
        <SettingsRow
          icon={Layers}
          title={workspace.name}
          subtitle={isOwner ? t.ownedByYou : t.ownedBy(workspace.owner?.name || t.someoneElse)}
          trailing={isOwner ? <IconButton size="sm" label={t.renameWorkspace} icon={<Pencil />} onClick={() => rename.show(true)} /> : null}
        />
      </SettingsSection>
      <SettingsSection title={t.collections}>
        {workspace.collections.map((c) => (
          <SettingsRow
            key={c.id}
            leading={<CollectionIcon collection={c} />}
            title={c.name}
            subtitle={layoutLabel(c.layout, t)}
            onClick={() => collection.show({ id: c.id })}
          />
        ))}
        <SettingsRow icon={Plus} title={t.newCollection} trailing={null} onClick={() => collection.show({})} />
        <SettingsRow icon={Copy} title={t.duplicateWorkspace} subtitle={t.duplicateWorkspaceHint} trailing={null} onClick={() => duplicate.show(true)} />
      </SettingsSection>
      <SettingsSection title={t.statistics}>
        <StatisticsRow workspaceId={workspace.id} />
      </SettingsSection>
      <SettingsSection title={t.people}>
        <PeopleSection workspace={workspace} isOwner={isOwner} />
      </SettingsSection>
      <SettingsSection title={t.ai}>
        <WorkspaceAiSection workspace={workspace} isOwner={isOwner} />
      </SettingsSection>
      <SettingsSection title={t.settingsDangerZone}>
        <DangerZone workspace={workspace} isOwner={isOwner} />
      </SettingsSection>
      <RenameWorkspaceDialog workspaceId={workspace.id} open={rename.open} onOpenChange={rename.onOpenChange} />
      <DuplicateWorkspaceDialog workspaceId={workspace.id} open={duplicate.open} onOpenChange={duplicate.onOpenChange} />
      <CollectionSettingsDialog workspaceId={workspace.id} collectionId={collection.value?.id} open={collection.open} onOpenChange={collection.onOpenChange} />
    </WorkspacePage>
  );
}

/** Counted the way the stats page counts, so the two never disagree. */
function StatisticsRow({ workspaceId }: { workspaceId: string }) {
  const t = useT();
  const notes = useNotesController();
  const summary = useNotesSelector(
    () => {
      const stats = computeWorkspaceStats({
        notes: notes.notesInWorkspace(workspaceId),
        labels: notes.labelsInWorkspace(workspaceId),
        stages: notes.stagesInWorkspace(workspaceId),
        now: new Date(),
      });
      return `${t.notesCount(stats.activeNotes)} · ${t.labelsCount(stats.labelCount)}`;
    },
    Object.is,
    [workspaceId, t],
  );
  return <SettingsRow icon={ChartColumn} title={t.statistics} subtitle={summary} onClick={() => navigate({ name: "workspaceStats", workspaceId })} />;
}
