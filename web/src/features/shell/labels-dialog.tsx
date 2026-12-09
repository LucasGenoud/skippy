"use client";

import { useId, useState, type FormEvent } from "react";
import { GripVertical, Plus, Trash2 } from "@/lib/theme/material-icons";
import { GlyphPicker } from "@/components/common/glyph-picker";
import { IconButton } from "@/components/common/icon-button";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Separator } from "@/components/ui/separator";
import { Switch } from "@/components/ui/switch";
import { useT, type Messages } from "@/lib/i18n";
import type { Label } from "@/lib/models/note";
import { useCollections, useLabels, useNotesController, useUi, type NotesStore } from "@/lib/store";
import { GlyphBadge, ManageRow, TextField } from "@/components/common/form-bits";
import { useShellDialogs, type ShellDialog } from "./shell-dialogs";
import { SortableRows } from "./sortable-rows";
import { labelNameProblem } from "./taxonomy-rules";

/** A collection's name, or "this collection" once it is gone. */
function collectionName(collections: readonly { id: string; name: string }[], id: string, t: Messages): string {
  return collections.find((c) => c.id === id)?.name ?? t.thisCollection;
}

/**
 * The question before deleting [label] (`_confirmDelete`): it comes off every
 * note carrying it, for everyone in the workspace, with no undo.
 */
export function deleteLabelConfirm(notes: NotesStore, label: Label, t: Messages): ShellDialog {
  const count = notes.notesInWorkspace(label.workspaceId).filter((n) => n.labelIds.includes(label.id)).length;
  return {
    type: "confirm",
    title: t.deleteThingTitleBare(label.name),
    description: count === 0 ? t.labelUnused : t.labelDeleteBody(count),
    confirmLabel: t.deleteLabel,
    tone: "destructive",
    onConfirm: () => notes.deleteLabel(label.id),
  };
}

/**
 * The labels the open collection offers: create, reorder, edit, delete
 * (`EditLabelsDialog`). A label limited to one collection says where.
 */
export function LabelsDialog({ open, onOpenChange }: { open: boolean; onOpenChange(open: boolean): void }) {
  const t = useT();
  const labels = useLabels();
  const collections = useCollections();
  const notes = useNotesController();
  const dialogs = useShellDialogs();

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="flex max-h-[min(640px,calc(100dvh-2rem))] flex-col">
        <DialogHeader>
          <DialogTitle>{t.editLabels}</DialogTitle>
          <DialogDescription className="sr-only">{t.labels}</DialogDescription>
        </DialogHeader>
        <div className="-mx-2 flex min-h-0 flex-1 flex-col overflow-y-auto px-2">
          <Button variant="ghost" className="justify-start" onClick={() => dialogs.open({ type: "labelEditor", labelId: null })}>
            <Plus />
            {t.createNewLabel}
          </Button>
          <Separator className="my-1.5" />
          <SortableRows items={labels} idOf={(l) => l.id} onMove={(id, index) => notes.moveLabel(id, index)} entrance="staggered">
            {(label, handle) => (
              <ManageRow
                dragging={handle.dragging}
                grip={<Grip handleProps={handle.handleProps} />}
                leading={<GlyphBadge icon={label.icon} color={label.color} />}
                title={label.name}
                subtitle={label.collectionId == null ? undefined : t.onlyIn(collectionName(collections, label.collectionId, t))}
                subtitleFont="sans"
                onOpen={() => dialogs.open({ type: "labelEditor", labelId: label.id })}
                trailing={<IconButton size="sm" label={t.deleteLabel} icon={<Trash2 />} onClick={() => dialogs.open(deleteLabelConfirm(notes, label, t))} />}
              />
            )}
          </SortableRows>
        </div>
        <DialogFooter>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>
            {t.done}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

/** The drag grip at a management row's start. */
export function Grip({ handleProps }: { handleProps: Record<string, unknown> }) {
  const t = useT();
  return (
    <span
      {...handleProps}
      aria-label={t.dragToReorder}
      className="inline-flex size-7 shrink-0 cursor-grab touch-none items-center justify-center rounded-md text-on-surface-variant/70 outline-none hover:text-on-surface-variant focus-visible:ring-[3px] focus-visible:ring-ring/50 active:cursor-grabbing"
    >
      <GripVertical className="size-4" />
    </span>
  );
}

/**
 * Create (null id) or edit one label: name, colour, icon, and whether it is
 * limited to one collection (`LabelEditorDialog`). Limiting a label that notes
 * elsewhere carry asks first, since it comes off them.
 */
export function LabelEditorDialog({ open, onOpenChange, labelId }: { open: boolean; onOpenChange(open: boolean): void; labelId: string | null }) {
  const t = useT();
  const notes = useNotesController();
  const dialogs = useShellDialogs();
  const workspaceId = useUi((s) => s.activeWorkspaceId);
  const everyLabel = useLabels(workspaceId ?? undefined);
  const collections = useCollections();
  const [initial] = useState(() => (labelId === null ? null : notes.labelById(labelId)));
  const [name, setName] = useState(initial?.name ?? "");
  const [color, setColor] = useState<string | null>(initial?.color ?? null);
  const [icon, setIcon] = useState<string | null>(initial?.icon ?? null);
  const [error, setError] = useState<string | null>(null);
  const [scope, setScope] = useState<string | null>(() => (initial ? (initial.collectionId ?? null) : notes.newLabelScope()));
  // The collection the switch limits the label to.
  const [scopeTarget] = useState<string | null>(() => scope ?? notes.activeCollection?.id ?? null);
  const switchId = useId();
  const creating = labelId === null;
  // With one collection there is nothing to limit a label to.
  const offersScope = scopeTarget !== null && (collections.length > 1 || scope !== null);

  const save = (event: FormEvent): void => {
    event.preventDefault();
    const trimmed = name.trim();
    // Names are unique across the workspace, whatever collection a label is limited to.
    const problem = labelNameProblem(trimmed, everyLabel, labelId, t);
    if (problem) {
      setError(problem);
      return;
    }
    if (creating) {
      notes.createLabel(trimmed, { color, icon, collectionId: scope });
      onOpenChange(false);
      return;
    }
    const label = notes.labelById(labelId);
    if (!label) {
      onOpenChange(false);
      return;
    }
    const rescoped = (label.collectionId ?? null) !== scope;
    const apply = (): void => {
      notes.updateLabel(label.id, { name: trimmed, color, icon });
      if (rescoped) {
        notes.setLabelCollection(label.id, scope);
      }
      onOpenChange(false);
    };
    const losing = rescoped && scope !== null ? notes.notesLosingLabel(label.id, scope) : 0;
    if (losing === 0 || scope === null) {
      apply();
      return;
    }
    dialogs.open({
      type: "confirm",
      title: t.labelLimitTitle(label.name, collectionName(collections, scope, t)),
      description: t.labelLimitBody(losing),
      confirmLabel: t.limitLabel,
      tone: "default",
      onConfirm: apply,
    });
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-h-[min(720px,calc(100dvh-2rem))] overflow-y-auto">
        <form onSubmit={save} className="flex flex-col gap-5">
          <DialogHeader>
            <DialogTitle>{creating ? t.newLabel : t.editLabel}</DialogTitle>
            <DialogDescription className="sr-only">{t.paletteName}</DialogDescription>
          </DialogHeader>
          <TextField
            label={t.paletteName}
            autoFocus={creating}
            value={name}
            error={error}
            onChange={(e) => {
              setName(e.target.value);
              setError(null);
            }}
          />
          <GlyphPicker color={color} onColorChange={setColor} icon={icon} onIconChange={setIcon} />
          {offersScope && scopeTarget !== null ? (
            // The row's highlight keeps an inset around the switch, never touching it (6d50f06).
            <label
              htmlFor={switchId}
              className="-mx-3 flex cursor-pointer items-center gap-4 rounded-md px-3 py-2 transition-colors duration-150 ease-standard hover:bg-hover"
            >
              <span className="flex min-w-0 flex-1 flex-col">
                <span className="truncate text-sm text-on-surface">{t.onlyIn(collectionName(collections, scopeTarget, t))}</span>
                <span className="text-xs text-on-surface-variant">{t.onlyInHint}</span>
              </span>
              <Switch id={switchId} checked={scope !== null} onCheckedChange={(limited) => setScope(limited ? scopeTarget : null)} />
            </label>
          ) : null}
          <DialogFooter>
            <Button type="button" variant="ghost" onClick={() => onOpenChange(false)}>
              {t.cancel}
            </Button>
            <Button type="submit">{creating ? t.create : t.save}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
