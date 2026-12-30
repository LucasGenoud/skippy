"use client";

import { isLiveNote } from "@/lib/models/note";
import { useId, useState } from "react";
import { motion, useReducedMotion } from "motion/react";
import { Folder, Trash2 } from "@/lib/theme/material-icons";
import { GlyphPicker } from "@/components/common/glyph-picker";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { showAppSnack } from "@/components/common/snack";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { L10n, useT } from "@/lib/i18n";
import type { CollectionLayout, NoteCollection } from "@/lib/models";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { cn } from "cn";
import { useNotesController, useWorkspace } from "@/lib/store";
import { newId } from "@/lib/util/id";
import { Field, FormDialog, FormSectionLabel } from "@/components/common/form-dialog";
import { useOpenKey } from "@/hooks/use-open-key";
import { COLLECTION_POSITION_STEP, LAYOUT_OPTIONS, SORT_OPTIONS } from "./collection-labels";

const MAX_COLLECTION_NAME = 60;

/** Create (no collectionId) or edit one collection of [workspaceId]. */
interface CollectionSettingsDialogProps {
  workspaceId: string;
  collectionId?: string;
  open: boolean;
  onOpenChange(open: boolean): void;
}

/** "3 notes will move to workspace trash…": what deleting a collection does. */
export function deleteCollectionMessage(count: number): string {
  return L10n.current.deleteCollectionBody(count);
}

/** The chosen layout's glyph lifts this much (`AnimatedScale` in `_LayoutTile`). */
const SELECTED_GLYPH_SCALE = 1.1;

/**
 * The layouts side by side, each a tile with its glyph over its name, so four
 * fit a phone's width without truncating. The fill settles onto the chosen
 * tile and its glyph lifts a touch, rather than the choice snapping across.
 */
function LayoutPicker({ value, onChange }: { value: CollectionLayout; onChange: (layout: CollectionLayout) => void }) {
  const t = useT();
  const reduced = useReducedMotion();
  return (
    <div role="radiogroup" aria-label={t.layout} className="grid grid-cols-4 gap-2">
      {LAYOUT_OPTIONS.map(({ value: layout, label, icon: Icon }) => {
        const selected = layout === value;
        return (
          <button
            key={layout}
            type="button"
            role="radio"
            aria-checked={selected}
            onClick={() => onChange(layout)}
            className={cn(
              "flex min-w-0 flex-col items-center gap-1 rounded-md border py-3 transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
              selected
                ? "border-primary-container bg-primary-container text-on-primary-container"
                : "border-outline-variant text-on-surface-variant hover:bg-hover active:bg-pressed",
            )}
          >
            <motion.span
              aria-hidden
              className="inline-flex"
              initial={false}
              animate={{ scale: selected ? SELECTED_GLYPH_SCALE : 1 }}
              transition={transitionFor(TRANSITION.pop, reduced)}
            >
              <Icon className="size-[22px]" />
            </motion.span>
            <span className={cn("max-w-full truncate px-1 text-xs", selected ? "font-semibold" : "font-medium")}>{label(t)}</span>
          </button>
        );
      })}
    </div>
  );
}

/**
 * One collection's shared settings: name, layout, default sort, colour and
 * icon, and deleting it (its notes go to the workspace trash).
 */
export function CollectionSettingsDialog(props: CollectionSettingsDialogProps) {
  const key = useOpenKey(props.open);
  return <CollectionForm key={key} {...props} />;
}

function CollectionForm({ workspaceId, collectionId, open, onOpenChange }: CollectionSettingsDialogProps) {
  const t = useT();
  const notes = useNotesController();
  const workspace = useWorkspace(workspaceId);
  const original = collectionId === undefined ? null : (workspace?.collections.find((c) => c.id === collectionId) ?? null);
  // The collection as the editor opened on it; edits are measured against it.
  const [baseline] = useState(original);
  const ids = useId();
  const [name, setName] = useState(original?.name ?? "");
  const [fields, setFields] = useState<CollectionFieldValues>(() => fieldsOf(original));
  const [nameError, setNameError] = useState<string | null>(null);
  const [confirmOpen, setConfirmOpen] = useState(false);
  const editing = collectionId !== undefined;

  const dirty = baseline !== null && isCollectionDirty(baseline, name, fields);

  function save() {
    const trimmed = name.trim();
    if (!trimmed) {
      setNameError(t.enterCollectionName);
      return;
    }
    if (editing && !dirty) {
      return;
    }
    const collection = collectionFrom({ original: baseline, id: collectionId, workspaceId, count: workspace?.collections.length ?? 0, name: trimmed, fields });
    if (baseline === null) {
      // A new collection opens in the notes view when it is created in the workspace on screen.
      notes.saveCollection(collection);
      if (notes.activeWorkspaceId === workspaceId) {
        notes.selectCollection(collection.id);
      }
    } else if (!notes.editCollection(baseline, collection)) {
      showAppSnack(t.collectionGoneUnsaved, { kind: "warning" });
    }
    onOpenChange(false);
  }

  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={editing ? t.collectionSettings : t.newCollection}
      onSubmit={save}
      footer={
        <>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>
            {t.cancel}
          </Button>
          <Button disabled={editing && !dirty} onClick={save}>
            {t.save}
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-5">
        <Field label={t.paletteName} htmlFor={`${ids}-name`} error={nameError}>
          <Input
            id={`${ids}-name`}
            autoFocus={!editing}
            maxLength={MAX_COLLECTION_NAME}
            value={name}
            aria-invalid={nameError !== null || undefined}
            onChange={(e) => {
              setName(e.target.value);
              setNameError(null);
            }}
          />
        </Field>
        <CollectionFields fields={fields} onChange={setFields} />
        {editing ? (
          <div className="border-t border-hairline pt-4">
            <Button variant="ghost" className="text-error hover:text-error" onClick={() => setConfirmOpen(true)}>
              <Trash2 aria-hidden />
              {t.deleteCollection}
            </Button>
          </div>
        ) : null}
      </div>
      <DeleteCollectionConfirm
        workspaceId={workspaceId}
        collection={original}
        open={confirmOpen}
        onOpenChange={setConfirmOpen}
        onDeleted={() => onOpenChange(false)}
      />
    </FormDialog>
  );
}

/** A collection's shared settings besides its name. */
export interface CollectionFieldValues {
  readonly layout: string;
  readonly sort: string;
  readonly color: string | null;
  readonly icon: string | null;
}

/** Whether the name or fields differ from the collection the editor opened on. */
export function isCollectionDirty(baseline: NoteCollection, name: string, fields: CollectionFieldValues): boolean {
  return (
    name.trim() !== baseline.name ||
    fields.layout !== baseline.layout ||
    fields.sort !== baseline.sort ||
    fields.icon !== baseline.icon ||
    fields.color !== baseline.color
  );
}

export function fieldsOf(collection: NoteCollection | null): CollectionFieldValues {
  return { layout: collection?.layout ?? "masonry", sort: collection?.sort ?? "custom", color: collection?.color ?? null, icon: collection?.icon ?? null };
}

/** The collection [fields] describe: [original] edited, or a new one placed last. */
export function collectionFrom(input: {
  original: NoteCollection | null;
  id?: string;
  workspaceId: string;
  count: number;
  name: string;
  fields: CollectionFieldValues;
}): NoteCollection {
  const { original, fields } = input;
  return {
    id: original?.id ?? input.id ?? newId(),
    workspaceId: input.workspaceId,
    name: input.name,
    layout: fields.layout,
    sort: fields.sort,
    icon: fields.icon,
    color: fields.color,
    position: original?.position ?? input.count * COLLECTION_POSITION_STEP,
  };
}

/** Layout, default sort, colour and icon: what both the dialog and the wide manager's pane edit. */
export function CollectionFields({ fields, onChange }: { fields: CollectionFieldValues; onChange(fields: CollectionFieldValues): void }) {
  const t = useT();
  const ids = useId();
  const layout = (LAYOUT_OPTIONS.some((o) => o.value === fields.layout) ? fields.layout : "masonry") as CollectionLayout;
  return (
    <>
      <div className="flex flex-col gap-2">
        <FormSectionLabel>{t.layout}</FormSectionLabel>
        <p className="text-xs text-on-surface-variant">{t.sharedWithWorkspace}</p>
        <LayoutPicker value={layout} onChange={(v) => onChange({ ...fields, layout: v })} />
        <div className="flex items-center gap-3 pt-2">
          <label htmlFor={`${ids}-sort`} className="flex-1 text-sm text-on-surface">
            {t.sortNotesBy}
          </label>
          <Select value={fields.sort} onValueChange={(v) => onChange({ ...fields, sort: v })}>
            <SelectTrigger id={`${ids}-sort`} className="w-[200px]">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              {SORT_OPTIONS.map((o) => (
                <SelectItem key={o.value} value={o.value}>
                  {o.label(t)}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>
      </div>
      <div className="border-t border-hairline pt-5">
        <GlyphPicker
          color={fields.color}
          onColorChange={(color) => onChange({ ...fields, color })}
          icon={fields.icon}
          onIconChange={(icon) => onChange({ ...fields, icon })}
          defaultIcon={Folder}
        />
      </div>
    </>
  );
}

/** Asks before deleting [collection]; its notes go to the workspace trash. */
export function DeleteCollectionConfirm({
  workspaceId,
  collection,
  open,
  onOpenChange,
  onDeleted,
}: {
  workspaceId: string;
  collection: NoteCollection | null;
  open: boolean;
  onOpenChange(open: boolean): void;
  onDeleted(): void;
}) {
  const t = useT();
  const notes = useNotesController();
  const noteCount = () => notes.notesInWorkspace(workspaceId).filter((n) => n.collectionId === collection?.id && isLiveNote(n)).length;

  function remove() {
    if (!collection) {
      return;
    }
    notes.deleteCollection(collection.id);
    onDeleted();
  }

  return (
    <AlertDialog open={open} onOpenChange={onOpenChange}>
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>{t.deleteThingTitleBare(collection?.name ?? t.collection)}</AlertDialogTitle>
          <AlertDialogDescription>{open ? deleteCollectionMessage(noteCount()) : ""}</AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel>{t.cancel}</AlertDialogCancel>
          <AlertDialogAction variant="destructive" onClick={remove}>
            {t.deleteCollection}
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
