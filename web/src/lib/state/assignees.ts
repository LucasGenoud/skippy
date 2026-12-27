import type { Note, UserRef } from "@/lib/models/note";
import type { Workspace } from "@/lib/models/workspace";

// Who a note can be assigned to. Ported from `notes_store_organizing.dart`.

/**
 * Everyone who can open [note], the signed-in user first and the rest by
 * name. Assigning never grants access. [workspace] is the one holding the
 * note, or null when the user is not in it.
 */
export function peopleOn(note: Note, workspace: Workspace | null, currentUserId: string | null): UserRef[] {
  const known = [
    workspace?.owner ?? note.owner,
    ...(workspace?.members ?? []),
    ...note.collaborators,
    // Someone in a workspace this user is not in, known only from here.
    workspace === null ? note.assignee : null,
  ];
  const byId = new Map(known.filter((p): p is UserRef => p !== null && p !== undefined).map((p) => [p.id, p]));
  const me = currentUserId === null ? undefined : byId.get(currentUserId);
  const others = [...byId.values()].filter((p) => p.id !== currentUserId).sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
  return me ? [me, ...others] : others;
}

/** The people every one of [notes] can be given to. */
export function peopleOnAll(notes: readonly Note[], workspaceOf: (note: Note) => Workspace | null, currentUserId: string | null): UserRef[] {
  const [first, ...rest] = notes.map((note) => peopleOn(note, workspaceOf(note), currentUserId));
  return (first ?? []).filter((person) => rest.every((people) => people.some((p) => p.id === person.id)));
}

/** [note]'s assignee while they can open it in [workspace], else nobody, as on the server. */
export function assigneeKeptIn(note: Note, workspace: Workspace | null, currentUserId: string | null): UserRef | null {
  const kept = peopleOn(note, workspace, currentUserId).some((p) => p.id === note.assignee?.id);
  return kept ? note.assignee : null;
}
