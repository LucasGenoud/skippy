"use client";

import { useEffect, useRef, useState, type ReactNode } from "react";
import { ArrowLeft, Check, Pencil, Plus } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";

import { Command, CommandEmpty, CommandGroup, CommandInput, CommandItem, CommandList, CommandSeparator } from "@/components/ui/command";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { IconButton } from "@/components/common/icon-button";
import type { Label, Note } from "@/lib/models/note";
import { useT } from "@/lib/i18n";
import { useLabels, useLabelsForNote, useNotesController, useNotesSelector } from "@/lib/store";
import { LabelIcon, labelStyle } from "@/lib/theme/label-style";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { useOptionalShellDialogs } from "@/features/shell/shell-dialogs";

// Assigning a workspace's labels to notes (`labels_sheet.dart`): search,
// tick, or type a new name to create it. With one note each row toggles; with
// several a row only adds, so applying a label twice is harmless.
//
// Each row has one mark, the label's own tinted icon; a tick on the right says
// it is on. Labels already on the note come first, in the order they had when
// the list opened, so ticking one never makes the rows jump.

function notesEqual(a: readonly Note[], b: readonly Note[]): boolean {
  return a.length === b.length && a.every((n, i) => n === b[i]);
}

/** The small tinted square leading a label row (`LabelGlyph`). */
function LabelGlyph({ label }: { label: Label }) {
  return (
    <span className="inline-flex size-6 shrink-0 items-center justify-center rounded-md border" style={labelStyle(label.color)}>
      <LabelIcon iconKey={label.icon} aria-hidden className="size-3.5 text-(--label-tint)" />
    </span>
  );
}

export function NoteLabelPicker({ noteIds, children }: { noteIds: string[]; children: ReactNode }) {
  const [open, setOpen] = useState(false);
  const dialogs = useOptionalShellDialogs();
  const manage = dialogs
    ? () => {
        setOpen(false);
        dialogs.open({ type: "labels" });
      }
    : null;
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>{children}</PopoverTrigger>
      {/* Focus the search once the popover's focus scope exists: an input
          autoFocus runs first, and an editor dialog's trap pulls it back. */}
      <PopoverContent
        className="w-72 p-0"
        align="start"
        onOpenAutoFocus={(event) => {
          event.preventDefault();
          (event.currentTarget as HTMLElement).querySelector<HTMLInputElement>("[cmdk-input]")?.focus();
        }}
      >
        {open ? <LabelList noteIds={noteIds} focus="byOpener" onManage={manage} /> : null}
      </PopoverContent>
    </Popover>
  );
}

/**
 * The searchable list itself. "byOpener" leaves focus to the popover that opens
 * it; "onMount" focuses the search itself, for a list swapped into a surface
 * that is already open (the note menu's Labels row).
 */
export function LabelList({
  noteIds,
  focus,
  onBack,
  onManage,
}: {
  noteIds: string[];
  focus: "byOpener" | "onMount";
  /** Shows a back arrow beside the title, for a list opened from a menu. */
  onBack?: () => void;
  /** Opens the workspace's label manager; null where there is none to open. */
  onManage: (() => void) | null;
}) {
  const t = useT();
  const store = useNotesController();
  const collectionLabels = useLabels();
  // One note picks from what it may carry where it is filed; several from the open collection's.
  const noteLabels = useLabelsForNote(noteIds[0] ?? "");
  const labels = noteIds.length === 1 ? noteLabels : collectionLabels;
  const reduced = useReducedMotion();
  const [query, setQuery] = useState("");
  const search = useRef<HTMLInputElement>(null);
  const notes = useNotesSelector((s) => noteIds.map((id) => s.notes[id]).filter((n): n is Note => n !== undefined), notesEqual, [noteIds.join("|")]);
  // What was on when the list opened leads it, and stays put while ticking.
  const [ledBy] = useState(() => new Set(notes.length > 0 ? labels.filter((l) => notes.every((n) => n.labelIds.includes(l.id))).map((l) => l.id) : []));
  // Names are unique across the workspace, so a label limited to another
  // collection still blocks creating its namesake here.
  const workspaceLabels = useLabels(notes[0]?.workspaceId ?? null);

  useEffect(() => {
    if (focus === "onMount") {
      search.current?.focus();
    }
  }, [focus]);

  if (notes.length === 0) {
    return null;
  }
  const multiple = notes.length > 1;
  const q = query.trim().toLowerCase();
  const matching = labels.filter((l) => q === "" || l.name.toLowerCase().includes(q));
  const leading = matching.filter((l) => ledBy.has(l.id));
  const rest = matching.filter((l) => !ledBy.has(l.id));
  const exactExists = workspaceLabels.some((l) => l.name.toLowerCase() === q);
  const assigned = (label: Label): boolean => notes.every((n) => n.labelIds.includes(label.id));
  const title = multiple ? t.labelNotesCount(notes.length) : t.labelNote;

  const toggle = (label: Label): void => {
    if (multiple) {
      for (const note of notes) {
        store.addLabelToNote(note.id, label.id);
      }
      return;
    }
    const only = notes[0];
    if (only) {
      store.toggleLabelOnNote(only.id, label.id);
    }
  };

  const create = (): void => {
    const name = query.trim();
    if (!name) {
      return;
    }
    // Created where the note is filed, so it is offered to the note it is made for.
    const only = noteIds.length === 1 ? store.noteById(noteIds[0] ?? "") : null;
    const label = store.createLabel(name, { collectionId: store.newLabelScope(only?.collectionId ?? undefined) });
    for (const note of notes) {
      store.addLabelToNote(note.id, label.id);
    }
    setQuery("");
  };

  const row = (label: Label) => {
    const on = assigned(label);
    // Several notes: "+" until every one carries it. One note: a tick or nothing.
    const mark = on ? <Check className="size-4 text-primary" /> : multiple ? <Plus className="size-4" /> : null;
    return (
      <CommandItem key={label.id} value={label.id} onSelect={() => toggle(label)}>
        <LabelGlyph label={label} />
        <span className="min-w-0 flex-1 truncate">{label.name}</span>
        <span className="inline-grid size-4">
          <AnimatePresence initial={false}>
            {mark ? (
              <motion.span
                key={on ? "on" : "off"}
                initial={{ scale: 0, opacity: 0 }}
                animate={{ scale: 1, opacity: 1 }}
                exit={{ scale: 0, opacity: 0 }}
                transition={transitionFor(TRANSITION.pop, reduced)}
                style={{ gridArea: "1 / 1" }}
              >
                {mark}
              </motion.span>
            ) : null}
          </AnimatePresence>
        </span>
      </CommandItem>
    );
  };

  return (
    <Command shouldFilter={false} label={title}>
      <div className="flex items-center gap-1 px-3 pt-3 pb-1">
        {onBack ? <IconButton label={t.back} size="sm" icon={<ArrowLeft />} onClick={onBack} className="-ml-1.5" /> : null}
        <p className="truncate text-base font-semibold text-on-surface">{title}</p>
      </div>
      <CommandInput ref={search} value={query} onValueChange={setQuery} placeholder={t.enterLabelName} />
      <CommandList>
        {labels.length === 0 && q === "" ? <CommandEmpty>{t.noLabelsYet}</CommandEmpty> : null}
        {q !== "" && !exactExists ? (
          <CommandGroup>
            <CommandItem value="__create__" onSelect={create}>
              <Plus />
              <span className="truncate">{t.createQuoted(query.trim())}</span>
            </CommandItem>
          </CommandGroup>
        ) : null}
        {leading.length > 0 ? <CommandGroup>{leading.map(row)}</CommandGroup> : null}
        {leading.length > 0 && rest.length > 0 ? <CommandSeparator /> : null}
        {rest.length > 0 ? <CommandGroup>{rest.map(row)}</CommandGroup> : null}
        {onManage ? (
          <>
            <CommandSeparator />
            <CommandGroup>
              <CommandItem value="__manage__" onSelect={onManage} className="text-on-surface-variant">
                <Pencil />
                <span className="truncate">{t.manageLabels}</span>
              </CommandItem>
            </CommandGroup>
          </>
        ) : null}
      </CommandList>
    </Command>
  );
}
