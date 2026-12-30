"use client";

import type { ReactNode } from "react";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";
import { UserAvatar } from "@/components/common/user-avatar";
import { AdaptiveSurface } from "@/features/shell/adaptive-surface";
import { useT } from "@/lib/i18n";
import type { Note, UserRef } from "@/lib/models/note";
import { peopleOnAll } from "@/lib/state/assignees";
import { useAvatarUrl, useNotesController, useNotesSelector } from "@/lib/store";
import { Check, UserOff } from "@/lib/theme/material-icons";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";

// Who a note is assigned to: the face on the card and in the editor, and the
// list it is picked from (`widgets/assignee.dart`).

/** A face on the card or in the editor's bar. */
export const ASSIGNEE_PX = 24;
const ROW_AVATAR_PX = 28;

/** Someone's picture, or their initial. */
export function PersonAvatar({ person, size }: { person: UserRef; size: number }) {
  const src = useAvatarUrl(person.id, person.avatar);
  return <UserAvatar name={person.name} src={src} size={size} tone="wash" />;
}

/** The assignee's face, or [empty] for nobody. One pops into the next in place. */
export function AssigneeAvatar({ person, empty = null }: { person: UserRef | null; empty?: ReactNode }) {
  const t = useT();
  const reduced = useReducedMotion();
  return (
    <span className="grid shrink-0 place-items-center" style={{ minWidth: ASSIGNEE_PX, minHeight: ASSIGNEE_PX }}>
      <AnimatePresence initial={false}>
        {person || empty ? (
          <motion.span
            key={person?.id ?? "nobody"}
            className="col-start-1 row-start-1 inline-flex"
            role={person ? "img" : undefined}
            aria-label={person ? t.assignedTo(person.name) : undefined}
            initial={{ opacity: 0, scale: 0.5 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.5 }}
            transition={transitionFor(TRANSITION.base, reduced)}
          >
            {person ? <PersonAvatar person={person} size={ASSIGNEE_PX} /> : empty}
          </motion.span>
        ) : null}
      </AnimatePresence>
    </span>
  );
}

const listEqual = <T,>(a: readonly T[], b: readonly T[]): boolean => a.length === b.length && a.every((v, i) => v === b[i]);

function useNotesById(ids: readonly string[]): Note[] {
  return useNotesSelector((s) => ids.map((id) => s.notes[id]).filter((n): n is Note => n !== undefined), listEqual, [ids.join("|")]);
}

/** The people all of [noteIds] can be given to; more than one means assigning makes sense. */
export function useAssignablePeople(noteIds: readonly string[]): UserRef[] {
  const store = useNotesController();
  const notes = useNotesById(noteIds);
  // Rosters change with the workspaces, not with the notes.
  useNotesSelector((s) => s.workspaces);
  return peopleOnAll(notes, (note) => store.workspaceById(note.workspaceId), store.currentUserId);
}

/** The people to give [noteIds] to, "No one" last; [onDone] runs once one is picked. */
export function AssigneeChoices({ noteIds, onDone }: { noteIds: readonly string[]; onDone(): void }) {
  const t = useT();
  const store = useNotesController();
  const people = useAssignablePeople(noteIds);
  const holders = new Set(useNotesById(noteIds).map((n) => n.assignee?.id ?? null));
  const holds = (id: string | null): boolean => holders.size === 1 && holders.has(id);

  // Closes first: under an `assignee:` filter the note can leave the view behind it.
  const assign = (person: UserRef | null): void => {
    onDone();
    for (const id of noteIds) {
      store.assignNote(id, person);
    }
  };

  return (
    <div role="listbox" aria-label={t.assignTo} className="flex flex-col gap-0.5 pb-1">
      {people.map((person) => (
        <PersonRow
          key={person.id}
          selected={holds(person.id)}
          name={person.id === store.currentUserId ? t.nameYou(person.name) : person.name}
          leading={<PersonAvatar person={person} size={ROW_AVATAR_PX} />}
          onPick={() => assign(person)}
        />
      ))}
      <PersonRow
        selected={holds(null)}
        name={t.noAssignee}
        leading={
          <span className="inline-flex size-7 items-center justify-center text-on-surface-variant">
            <UserOff aria-hidden className="size-5" />
          </span>
        }
        onPick={() => assign(null)}
      />
    </div>
  );
}

function PersonRow({ selected, name, leading, onPick }: { selected: boolean; name: string; leading: ReactNode; onPick(): void }) {
  return (
    <button
      type="button"
      role="option"
      aria-selected={selected}
      onClick={onPick}
      className={cn(
        "flex min-h-11 items-center gap-3 rounded-md px-2 text-left text-sm text-on-surface outline-none transition-colors duration-150 ease-standard hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50",
        selected && "bg-secondary-container",
      )}
    >
      {leading}
      <span className="min-w-0 flex-1 truncate">{name}</span>
      {selected ? <Check aria-hidden className="size-4 shrink-0 text-primary" /> : null}
    </button>
  );
}

export function AssigneeSurface({ noteIds, open, onOpenChange }: { noteIds: readonly string[]; open: boolean; onOpenChange(open: boolean): void }) {
  const t = useT();
  return (
    <AdaptiveSurface open={open} onOpenChange={onOpenChange} title={t.assignTo} className="sm:max-w-[360px]">
      <AssigneeChoices noteIds={noteIds} onDone={() => onOpenChange(false)} />
    </AdaptiveSurface>
  );
}
