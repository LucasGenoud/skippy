"use client";

import { useId, useRef, useState } from "react";
import { Check, Folder, TriangleAlert, UserPlus } from "@/lib/theme/material-icons";
import { cn } from "cn";
import { ApiError } from "@/lib/api/errors";
import { BackgroundPicker } from "@/components/common/color-picker";
import { AnimatedFormError } from "@/components/common/form-error-banner";
import { showAppSnack } from "@/components/common/snack";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Field, FormDialog } from "@/components/common/form-dialog";
import { useT } from "@/lib/i18n";
import { isNoteOwnedBy, type Note } from "@/lib/models/note";
import { isWorkspaceShared, type NoteCollection } from "@/lib/models/workspace";
import { noteAvailability } from "@/lib/state/note-availability";
import { useNotesController, useNotesSelector, useSession, useSettings, useWorkspace, useWorkspaces } from "@/lib/store";
import { labelIconFor } from "@/lib/theme/label-style";
import type { NotePatternId } from "@/lib/theme/patterns";
import { AdaptiveSurface } from "./adaptive-surface";
import { layoutLabel } from "@/features/workspace/collection-labels";
import { GlyphBadge } from "@/components/common/form-bits";
import { useBrightness } from "@/lib/theme/use-brightness";
import { commonValue, labelsDroppedByMove } from "./selection-rules";

// Pickers the selection bar opens for several notes at once.

interface SurfaceProps {
  readonly open: boolean;
  onOpenChange(open: boolean): void;
}

function notesEqual(a: readonly Note[], b: readonly Note[]): boolean {
  return a.length === b.length && a.every((n, i) => n === b[i]);
}

/** The selected notes as stored now; ids that vanished are skipped. */
function useNotes(ids: readonly string[]): Note[] {
  return useNotesSelector((s) => ids.map((id) => s.notes[id]).filter((n): n is Note => n !== undefined), notesEqual, [ids.join("|")]);
}

/** Add one collaborator to the owned notes in the selection. */
export function BulkShareSurface({ open, onOpenChange, noteIds }: SurfaceProps & { noteIds: readonly string[] }) {
  const t = useT();
  const share = useBulkShare(noteIds, () => onOpenChange(false));
  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={share.title}
      description={t.everyoneAddedCanEdit}
      busy={share.busy}
      onSubmit={share.submit}
      footer={<BulkShareActions share={share} onCancel={() => onOpenChange(false)} />}
    >
      {share.fields}
    </FormDialog>
  );
}

/** [BulkShareSurface] as a plain form, for a popover over the pill's button. */
export function BulkShareForm({ noteIds, onDone }: { noteIds: readonly string[]; onDone(): void }) {
  const t = useT();
  const share = useBulkShare(noteIds, onDone);
  return (
    <form
      noValidate
      onSubmit={(event) => {
        event.preventDefault();
        share.submit();
      }}
    >
      <p className="mb-3 text-sm text-on-surface-variant">{t.everyoneAddedCanEdit}</p>
      {share.fields}
      <div className="flex justify-end gap-2 pt-3">
        <BulkShareActions share={share} onCancel={onDone} />
      </div>
    </form>
  );
}

/** "Share 2 notes": how many of [noteIds] the user owns, and so can share. */
export function useShareTitle(noteIds: readonly string[]): string {
  const t = useT();
  const { userId } = useSession();
  const owned = useNotes(noteIds).filter((note) => isNoteOwnedBy(note, userId));
  return t.shareNotesTitle(owned.length);
}

interface BulkShare {
  readonly title: string;
  readonly busy: boolean;
  readonly ready: boolean;
  readonly fields: React.ReactNode;
  submit(): void;
}

function BulkShareActions({ share, onCancel }: { share: BulkShare; onCancel(): void }) {
  const t = useT();
  return (
    <>
      {/* Plain buttons: inside a form, a submit button would share twice. */}
      <Button type="button" variant="ghost" disabled={share.busy} onClick={onCancel}>
        {t.cancel}
      </Button>
      <Button type="button" disabled={share.busy || !share.ready} onClick={share.submit}>
        <UserPlus />
        {t.share}
      </Button>
    </>
  );
}

/** The state and fields behind sharing a selection; [onDone] runs once everyone eligible is added. */
function useBulkShare(noteIds: readonly string[], onDone: () => void): BulkShare {
  const t = useT();
  const store = useNotesController();
  const { userId } = useSession();
  const selected = useNotes(noteIds);
  const owned = selected.filter((note) => isNoteOwnedBy(note, userId));
  const skipped = noteIds.length - owned.length;
  const inputId = useId();
  const input = useRef<HTMLInputElement>(null);
  const [email, setEmail] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [progress, setProgress] = useState<{ email: string; shared: ReadonlySet<string> } | null>(null);
  const address = email.trim().toLowerCase();
  const shared = progress?.email === address ? progress.shared : null;

  const share = async (): Promise<void> => {
    if (busy || owned.length === 0 || !address || !input.current?.reportValidity()) {
      return;
    }
    setBusy(true);
    setError(null);
    const completed = new Set(shared);
    try {
      for (const note of owned) {
        if (!completed.has(note.id)) {
          await store.addCollaborator(note.id, address);
          completed.add(note.id);
        }
      }
      showAppSnack(t.notesShared(completed.size), { icon: UserPlus });
      onDone();
    } catch (cause) {
      setProgress({ email: address, shared: completed });
      setError(cause instanceof ApiError ? cause.serverMessage : t.serverUnreachableNow);
    } finally {
      setBusy(false);
    }
  };

  return {
    title: t.shareNotesTitle(owned.length),
    busy,
    ready: owned.length > 0 && address !== "",
    submit: () => void share(),
    fields: (
      <>
        {skipped > 0 && <p className="mb-3 text-sm text-on-surface-variant">{t.sharedNotesExcluded(skipped)}</p>}
        <Field label={t.addPersonByEmail} htmlFor={inputId}>
          <Input
            ref={input}
            id={inputId}
            type="email"
            required
            value={email}
            disabled={busy || owned.length === 0}
            onChange={(event) => {
              setEmail(event.target.value);
              setError(null);
            }}
          />
        </Field>
        {error && shared && shared.size > 0 && <p className="pt-2 text-sm text-on-surface-variant">{t.notesShared(shared.size)}</p>}
        <AnimatedFormError message={error} />
      </>
    ),
  };
}

/** Colour and pattern for every selected note; the check sits where they all agree. */
export function BulkColorSurface({ open, onOpenChange, noteIds }: SurfaceProps & { noteIds: readonly string[] }) {
  const t = useT();
  return (
    <AdaptiveSurface open={open} onOpenChange={onOpenChange} title={t.noteBackground}>
      <BulkColorChoices noteIds={noteIds} />
    </AdaptiveSurface>
  );
}

/** What [BulkColorSurface] shows, for a popover over the pill's button too. */
export function BulkColorChoices({ noteIds }: { noteIds: readonly string[] }) {
  const notes = useNotesController();
  const selected = useNotes(noteIds);
  const palette = useSettings((s) => s.palette);
  const brightness = useBrightness();
  const color = commonValue(
    selected.map((n) => n.color),
    "default",
  );
  const pattern = commonValue<NotePatternId>(
    selected.map((n) => n.pattern as NotePatternId),
    "none" as NotePatternId,
  );

  return (
    <div className="py-1">
      <BackgroundPicker
        color={color}
        onColorChange={(key) => selected.forEach((n) => notes.setColor(n.id, key))}
        pattern={pattern}
        onPatternChange={(p) => selected.forEach((n) => notes.setPattern(n.id, p))}
        brightness={brightness}
        palette={palette}
      />
    </div>
  );
}

function CollectionChoices({
  collections,
  selectedId,
  onPick,
}: {
  collections: readonly NoteCollection[];
  selectedId: string | null;
  onPick(id: string): void;
}) {
  const t = useT();
  if (collections.length === 0) {
    return <p className="py-6 text-center text-sm text-on-surface-variant">{t.createCollectionFirst}</p>;
  }
  return (
    <div role="listbox" className="flex flex-col gap-0.5 pb-1">
      {collections.map((c) => (
        <PickRow
          key={c.id}
          selected={c.id === selectedId}
          onPick={() => onPick(c.id)}
          leading={<GlyphBadge icon={c.icon} color={c.color} fallback={c.icon === null ? Folder : labelIconFor(c.icon)} />}
          title={c.name}
          subtitle={layoutLabel(c.layout, t)}
        />
      ))}
    </div>
  );
}

function PickRow({
  selected,
  onPick,
  leading,
  title,
  subtitle,
}: {
  selected: boolean;
  onPick(): void;
  leading: React.ReactNode;
  title: string;
  subtitle?: string;
}) {
  return (
    <button
      type="button"
      role="option"
      aria-selected={selected}
      onClick={onPick}
      className={cn(
        "flex min-h-11 items-center gap-3 rounded-md px-2 text-left outline-none transition-colors duration-150 ease-standard hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50",
        selected && "bg-secondary-container",
      )}
    >
      {leading}
      <span className="flex min-w-0 flex-1 flex-col">
        <span className="truncate text-sm text-on-surface">{title}</span>
        {subtitle ? <span className="truncate text-xs text-on-surface-variant">{subtitle}</span> : null}
      </span>
      {/* The check pops in rather than appearing in one frame. */}
      <Check
        aria-hidden
        className={cn(
          "size-4 shrink-0 text-primary transition-[opacity,scale] duration-150",
          selected ? "scale-100 opacity-100 ease-back" : "scale-50 opacity-0 ease-standard",
        )}
      />
    </button>
  );
}

/** File the selection in another collection of its workspace; labels stay, the column clears. */
export function MoveToCollectionSurface({ open, onOpenChange, noteIds }: SurfaceProps & { noteIds: readonly string[] }) {
  const t = useT();
  return (
    <AdaptiveSurface open={open} onOpenChange={onOpenChange} title={t.moveToCollection}>
      <MoveToCollectionChoices noteIds={noteIds} onDone={() => onOpenChange(false)} />
    </AdaptiveSurface>
  );
}

/** What [MoveToCollectionSurface] lists; [onDone] runs once a collection is picked. */
export function MoveToCollectionChoices({ noteIds, onDone }: { noteIds: readonly string[]; onDone(): void }) {
  const notes = useNotesController();
  const selected = useNotes(noteIds);
  const workspace = useWorkspace(notes.activeWorkspaceId);
  const collections = workspace?.collections ?? [];
  const current = commonValue<string | null>(
    selected.map((n) => n.collectionId),
    null,
  );

  const pick = (collectionId: string): void => {
    for (const note of selected) {
      if (note.workspaceId === workspace?.id && note.collectionId !== collectionId) {
        notes.moveToCollection(note.id, collectionId);
      }
    }
    onDone();
  };

  return <CollectionChoices collections={collections} selectedId={current} onPick={pick} />;
}

/** Restore notes whose collection is gone into one the user picks (`CollectionPicker.restore`). */
export function RestorePickerSurface({ open, onOpenChange, noteIds, workspaceId }: SurfaceProps & { noteIds: readonly string[]; workspaceId: string }) {
  const t = useT();
  const notes = useNotesController();
  const workspace = useWorkspace(workspaceId);
  const pick = (collectionId: string): void => {
    for (const id of noteIds) {
      notes.restoreFromTrash(id, collectionId);
    }
    onOpenChange(false);
  };
  return (
    <AdaptiveSurface open={open} onOpenChange={onOpenChange} title={t.chooseCollection}>
      <CollectionChoices collections={workspace?.collections ?? []} selectedId={null} onPick={pick} />
    </AdaptiveSurface>
  );
}

/**
 * File the selection in another workspace. Only a note's owner can move it,
 * and labels that do not exist there are dropped, which the user is told.
 */
export function MoveToWorkspaceSurface({ open, onOpenChange, noteIds }: SurfaceProps & { noteIds: readonly string[] }) {
  const t = useT();
  return (
    <AdaptiveSurface open={open} onOpenChange={onOpenChange} title={t.moveToWorkspace}>
      <MoveToWorkspaceChoices noteIds={noteIds} onDone={() => onOpenChange(false)} />
    </AdaptiveSurface>
  );
}

/** What [MoveToWorkspaceSurface] lists; [onDone] runs once a workspace is picked. */
export function MoveToWorkspaceChoices({ noteIds, onDone }: { noteIds: readonly string[]; onDone(): void }) {
  const t = useT();
  const notes = useNotesController();
  const selected = useNotes(noteIds);
  const workspaces = useWorkspaces();
  const current = commonValue<string | null>(
    selected.map((n) => n.workspaceId),
    null,
  );

  const pick = (workspaceId: string): void => {
    let dropped = 0;
    for (const note of selected) {
      if (note.workspaceId === workspaceId) {
        continue;
      }
      // Only a note's owner may move it; the others stay where they are.
      if (!noteAvailability(notes, note).canMoveToWorkspace) {
        continue;
      }
      dropped += labelsDroppedByMove(note, workspaceId, (id) => notes.labelById(id));
      notes.moveNoteToWorkspace(note.id, workspaceId);
    }
    onDone();
    if (dropped > 0) {
      showAppSnack(t.labelsDroppedOnMove(dropped), { icon: TriangleAlert, kind: "warning" });
    }
  };

  return (
    <div role="listbox" className="flex flex-col gap-0.5 pb-1">
      {workspaces.map((w) => (
        <PickRow
          key={w.id}
          selected={w.id === current}
          onPick={() => pick(w.id)}
          leading={
            <span className="inline-flex size-7 shrink-0 items-center justify-center rounded-md bg-secondary-container text-sm font-semibold text-on-secondary-container">
              {Array.from(w.name.trim())[0]?.toUpperCase() ?? "?"}
            </span>
          }
          title={w.name}
          subtitle={isWorkspaceShared(w) ? t.peopleCount(w.members.length + 1) : undefined}
        />
      ))}
    </div>
  );
}
