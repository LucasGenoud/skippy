import { labelFits, type Label, type Note } from "@/lib/models/note";
import { filedCollectionId } from "@/lib/models/workspace";

// How removing or narrowing a label, a column or a collection reaches the
// notes that carry it, mirroring what the server does in the same write.

type Notes = Readonly<Record<string, Note>>;

/** [notes] with [update] applied; untouched notes keep their instance. */
function mapNotes(notes: Notes, update: (note: Note) => Note): Notes {
  let out: Record<string, Note> | null = null;
  for (const [id, note] of Object.entries(notes)) {
    const next = update(note);
    if (next !== note) {
      out ??= { ...notes };
      out[id] = next;
    }
  }
  return out ?? notes;
}

const withoutLabels = (note: Note, gone: (labelId: string) => boolean): Note =>
  note.labelIds.some(gone) ? { ...note, labelIds: note.labelIds.filter((l) => !gone(l)) } : note;

/** A deleted label comes off every note. */
export function notesWithoutLabel(notes: Notes, labelId: string): Notes {
  return mapNotes(notes, (note) => withoutLabels(note, (l) => l === labelId));
}

/** A label narrowed to one collection comes off the notes filed elsewhere. */
export function notesFittingLabel(notes: Notes, label: Label): Notes {
  return mapNotes(notes, (note) => (labelFits(label, filedCollectionId(note)) ? note : withoutLabels(note, (l) => l === label.id)));
}

/** A deleted column sends its cards back to unassigned. */
export function notesWithoutStage(notes: Notes, stageId: string): Notes {
  return mapNotes(notes, (note) => (note.stageId === stageId ? { ...note, stageId: null } : note));
}

/**
 * A deleted collection sends its notes to trash, off their column and its own
 * labels. Templates serve the whole workspace, so they move to [heirId],
 * another collection, while there is one.
 */
export function notesOfDeletedCollection(notes: Notes, collectionId: string, goneLabelIds: ReadonlySet<string>, heirId: string | null): Notes {
  return mapNotes(notes, (note) => {
    if (note.collectionId !== collectionId) {
      return note;
    }
    const labelIds = note.labelIds.filter((l) => !goneLabelIds.has(l));
    if (note.isTemplate && !note.trashed && heirId !== null) {
      return { ...note, collectionId: heirId, labelIds };
    }
    return { ...note, trashed: true, stageId: null, labelIds };
  });
}
