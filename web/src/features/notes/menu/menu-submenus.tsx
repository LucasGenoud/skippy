"use client";

import type { ReactNode } from "react";
import {
  Columns3,
  Folder,
  FolderInput,
  Kanban,
  ListChecks,
  MarkdownMark,
  NotebookPen,
  Repeat,
  RotateCcw,
  Text,
  WandSparkles,
} from "@/lib/theme/material-icons";
import { MenuLabel } from "@/components/common/menu-label";
import type { NoteKind, NoteRewriteTask, Stage } from "@/lib/models/note";
import type { NoteCollection, Workspace } from "@/lib/models/workspace";
import { useT, type Messages } from "@/lib/i18n";
import { LabelIcon } from "@/lib/theme/label-style";
import type { MenuKit } from "./menu-kit";

// The note menu's submenus: each family of near-identical rows (AI rewrites,
// conversions, card width, destinations) is one submenu.

const KIND_TARGETS: readonly { kind: NoteKind; label: (t: Messages) => string; icon: typeof Text }[] = [
  { kind: "text", label: (t) => t.settingsKindText, icon: Text },
  { kind: "checklist", label: (t) => t.kindChecklist, icon: ListChecks },
  { kind: "markdown", label: (t) => t.kindMarkdown, icon: MarkdownMark },
];

const GRID_SPANS = [1, 2, 3] as const;

/** The kinds a note of [kind] can turn into. */
export function convertTargetsFor(kind: NoteKind): typeof KIND_TARGETS {
  return KIND_TARGETS.filter((target) => target.kind !== kind);
}

/** A submenu: an icon and label opening [children]. */
function Submenu({
  M,
  icon,
  label,
  hint,
  disabled,
  children,
}: {
  M: MenuKit;
  icon: ReactNode;
  label: string;
  hint?: string;
  disabled?: boolean;
  children: ReactNode;
}) {
  return (
    <M.Sub>
      <M.SubTrigger disabled={disabled}>
        {icon}
        <MenuLabel label={label} hint={hint} />
      </M.SubTrigger>
      <M.SubContent>{children}</M.SubContent>
    </M.Sub>
  );
}

/** A radio list of named destinations, the current one ticked. */
function Destinations({
  M,
  value,
  options,
  onPick,
}: {
  M: MenuKit;
  value: string;
  options: readonly { id: string; name: string }[];
  onPick(id: string): void;
}) {
  return (
    <M.RadioGroup value={value} onValueChange={onPick}>
      {options.map((option) => (
        <M.RadioItem key={option.id} value={option.id}>
          <span className="truncate">{option.name}</span>
        </M.RadioItem>
      ))}
    </M.RadioGroup>
  );
}

export function RestoreToSubmenu({ M, collections, onRestore }: { M: MenuKit; collections: readonly NoteCollection[]; onRestore(collectionId: string): void }) {
  const t = useT();
  return (
    <Submenu M={M} icon={<RotateCcw />} label={t.restoreTo} hint={t.restoreToHint}>
      {collections.map((c) => (
        <M.Item key={c.id} onSelect={() => onRestore(c.id)}>
          {c.icon ? <LabelIcon iconKey={c.icon} /> : <Folder />}
          <span className="truncate">{c.name}</span>
        </M.Item>
      ))}
    </Submenu>
  );
}

export function RewriteSubmenu({
  M,
  label,
  tasks,
  rewriting,
  onRewrite,
  onCustom,
}: {
  M: MenuKit;
  label: string;
  tasks: readonly NoteRewriteTask[];
  rewriting: boolean;
  onRewrite(task: NoteRewriteTask): void;
  /** Opens the free-form instruction dialog; null where the menu offers none. */
  onCustom: (() => void) | null;
}) {
  const t = useT();
  return (
    <Submenu M={M} icon={<WandSparkles />} label={label} hint={rewriting ? t.working : undefined} disabled={rewriting}>
      {tasks.map((task) => (
        <M.Item key={task.id} disabled={rewriting} onSelect={() => onRewrite(task)}>
          <WandSparkles />
          <span className="truncate">{task.name}</span>
        </M.Item>
      ))}
      {onCustom ? (
        <M.Item disabled={rewriting} onSelect={onCustom}>
          <NotebookPen />
          <span className="truncate">{t.rewriteCustom}</span>
        </M.Item>
      ) : null}
    </Submenu>
  );
}

export function ConvertSubmenu({ M, kind, onConvert }: { M: MenuKit; kind: NoteKind; onConvert(kind: NoteKind): void }) {
  const t = useT();
  return (
    <Submenu M={M} icon={<Repeat />} label={t.turnInto}>
      {convertTargetsFor(kind).map(({ kind: target, label, icon: Icon }) => (
        <M.Item key={target} onSelect={() => onConvert(target)}>
          <Icon />
          {label(t)}
        </M.Item>
      ))}
    </Submenu>
  );
}

export function CardWidthSubmenu({ M, span, onSpan }: { M: MenuKit; span: number; onSpan(span: number): void }) {
  const t = useT();
  const name = (n: number): string => (n === 1 ? t.cardWidthStandard : t.columnsCount(n));
  return (
    <Submenu M={M} icon={<Columns3 />} label={t.cardWidth} hint={name(span)}>
      <M.RadioGroup value={String(span)} onValueChange={(value) => onSpan(Number(value))}>
        {GRID_SPANS.map((n) => (
          <M.RadioItem key={n} value={String(n)}>
            {name(n)}
          </M.RadioItem>
        ))}
      </M.RadioGroup>
    </Submenu>
  );
}

export function StageSubmenu({
  M,
  hint,
  stageId,
  stages,
  onStage,
}: {
  M: MenuKit;
  hint?: string;
  stageId: string | null;
  stages: readonly Stage[];
  onStage(stageId: string | null): void;
}) {
  const t = useT();
  return (
    <Submenu M={M} icon={<Kanban />} label={t.moveToColumn} hint={hint}>
      <M.RadioGroup value={stageId ?? ""} onValueChange={(value) => onStage(value === "" ? null : value)}>
        {stages.map((stage) => (
          <M.RadioItem key={stage.id} value={stage.id}>
            <span className="truncate">{stage.name}</span>
          </M.RadioItem>
        ))}
        <M.RadioItem value="">{t.unassigned}</M.RadioItem>
      </M.RadioGroup>
    </Submenu>
  );
}

export function CollectionSubmenu({
  M,
  hint,
  collectionId,
  collections,
  onMove,
  children,
}: {
  M: MenuKit;
  hint?: string;
  collectionId: string | null;
  collections: readonly NoteCollection[];
  onMove(collectionId: string): void;
  /** Rows after the collections (the column picker, off the board). */
  children?: ReactNode;
}) {
  const t = useT();
  const pick = (id: string): void => {
    if (id !== collectionId) {
      onMove(id);
    }
  };
  return (
    <Submenu M={M} icon={<Folder />} label={t.moveToCollection} hint={hint}>
      <Destinations M={M} value={collectionId ?? ""} options={collections} onPick={pick} />
      {children}
    </Submenu>
  );
}

export function WorkspaceSubmenu({
  M,
  hint,
  workspaceId,
  workspaces,
  onMove,
}: {
  M: MenuKit;
  hint?: string;
  workspaceId: string;
  workspaces: readonly Workspace[];
  onMove(workspaceId: string): void;
}) {
  const t = useT();
  return (
    <Submenu M={M} icon={<FolderInput />} label={t.moveToWorkspace} hint={hint}>
      <Destinations M={M} value={workspaceId} options={workspaces} onPick={onMove} />
    </Submenu>
  );
}
