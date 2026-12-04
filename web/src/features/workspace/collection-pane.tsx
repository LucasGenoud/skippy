"use client";

import { useEffect, useRef, useState } from "react";
import { Folder, Trash2 } from "@/lib/theme/material-icons";
import { Reveal } from "@/components/common/reveal";
import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import type { NoteCollection } from "@/lib/models";
import { useNotesController, useWorkspace } from "@/lib/store";
import { GlyphBadge } from "@/components/common/form-bits";
import { CollectionFields, collectionFrom, DeleteCollectionConfirm, fieldsOf, type CollectionFieldValues } from "./collection-settings-dialog";

// The right half of the wide collections manager (`_CollectionPane`): the open
// collection, edited in place. An existing collection saves as it is edited,
// a beat after the last change; a new one waits for Create.

/** Typing saves once it pauses, not on every keystroke. */
const SAVE_DELAY_MS = 500;
const MAX_COLLECTION_NAME = 60;

export function CollectionPane({
  workspaceId,
  collection,
  onCreated,
  onCancelDraft,
  onDeleted,
  onDone,
}: {
  workspaceId: string;
  /** Null while a new collection is drafted. */
  collection: NoteCollection | null;
  onCreated(id: string): void;
  /** Absent when there is nothing to go back to. */
  onCancelDraft?: () => void;
  onDeleted(): void;
  onDone(): void;
}) {
  const t = useT();
  const notes = useNotesController();
  const workspace = useWorkspace(workspaceId);
  const [name, setName] = useState(collection?.name ?? "");
  const [fields, setFields] = useState<CollectionFieldValues>(() => fieldsOf(collection));
  const [nameError, setNameError] = useState<string | null>(null);
  const [confirmOpen, setConfirmOpen] = useState(false);
  const isNew = collection === null;
  const pending = useRef<{ timer: ReturnType<typeof setTimeout>; save: () => void } | null>(null);

  const build = (n: string, f: CollectionFieldValues): NoteCollection =>
    collectionFrom({ original: collection, workspaceId, count: workspace?.collections.length ?? 0, name: n.trim(), fields: f });

  // Leaving the collection, or closing the manager, keeps what was typed.
  useEffect(
    () => () => {
      const last = pending.current;
      if (last) {
        clearTimeout(last.timer);
        last.save();
      }
    },
    [],
  );

  function edited(nextName: string, nextFields: CollectionFieldValues) {
    if (isNew) {
      return;
    }
    if (pending.current) {
      clearTimeout(pending.current.timer);
    }
    const save = () => {
      pending.current = null;
      // An emptied name keeps the last one; edits can land after a delete elsewhere.
      if (nextName.trim() === "" || !notes.workspaceById(workspaceId)?.collections.some((c) => c.id === collection?.id)) {
        return;
      }
      notes.saveCollection(build(nextName, nextFields));
    };
    pending.current = { timer: setTimeout(save, SAVE_DELAY_MS), save };
  }

  function create() {
    if (name.trim() === "") {
      setNameError(t.enterCollectionName);
      return;
    }
    const created = build(name, fields);
    notes.saveCollection(created);
    notes.selectCollection(created.id);
    onCreated(created.id);
  }

  return (
    <div className="flex h-full min-h-0 flex-col">
      {/* The collection as the sidebar will show it, following every edit. */}
      <div className="flex items-start gap-2 px-6 pt-6 pb-2">
        <span className="pt-1">
          <GlyphBadge icon={fields.icon} color={fields.color} fallback={Folder} />
        </span>
        <div className="flex min-w-0 flex-1 flex-col">
          {/* No box until hovered or focused: it reads as the name, and still shows it can be edited. */}
          <input
            aria-label={t.paletteName}
            autoFocus={isNew}
            maxLength={MAX_COLLECTION_NAME}
            value={name}
            placeholder={t.nameTheCollection}
            aria-invalid={nameError !== null || undefined}
            className="w-full rounded-md border border-transparent bg-transparent px-2 py-1 text-lg font-semibold text-on-surface outline-none transition-colors duration-150 ease-standard placeholder:text-on-surface-variant/70 hover:bg-hover focus-visible:border-primary aria-invalid:border-error"
            onChange={(e) => {
              setName(e.target.value);
              setNameError(null);
              edited(e.target.value, fields);
            }}
            onKeyDown={(e) => {
              if (e.key === "Enter" && isNew) {
                e.preventDefault();
                create();
              }
            }}
          />
          <Reveal>
            {nameError ? (
              <p role="alert" className="px-2 pt-1 text-xs text-error">
                {nameError}
              </p>
            ) : null}
          </Reveal>
        </div>
      </div>
      <div className="flex min-h-0 flex-1 flex-col gap-5 overflow-y-auto px-6 pt-3 pb-5">
        <CollectionFields
          fields={fields}
          onChange={(next) => {
            setFields(next);
            edited(name, next);
          }}
        />
      </div>
      <div className="flex items-center gap-2 border-t border-hairline px-4 py-3">
        {isNew ? (
          <>
            <span className="flex-1" />
            {onCancelDraft ? (
              <Button variant="ghost" onClick={onCancelDraft}>
                {t.cancel}
              </Button>
            ) : null}
            <Button onClick={create}>{t.create}</Button>
          </>
        ) : (
          <>
            <Button variant="ghost" className="text-error hover:text-error" onClick={() => setConfirmOpen(true)}>
              <Trash2 aria-hidden />
              {t.deleteCollection}
            </Button>
            <span className="flex-1" />
            <Button variant="ghost" onClick={onDone}>
              {t.done}
            </Button>
          </>
        )}
      </div>
      <DeleteCollectionConfirm
        workspaceId={workspaceId}
        collection={collection}
        open={confirmOpen}
        onOpenChange={setConfirmOpen}
        onDeleted={() => {
          if (pending.current) {
            clearTimeout(pending.current.timer);
            pending.current = null;
          }
          onDeleted();
        }}
      />
    </div>
  );
}
