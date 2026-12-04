import type { Note } from "@/lib/models/note";
import { findUrls } from "@/lib/util/linkify";

/** At most this many link previews hang under a card or editor. */
const MAX_LINK_PREVIEWS = 5;

/** Title, body and checklist rows: everywhere a link may be written. */
export function noteLinkText(note: Note): string {
  return [note.title, note.content, ...note.items.map((i) => i.text)].join("\n");
}

/** The distinct URLs that get a preview strip, in order of appearance. */
export function linkPreviewUrls(text: string): string[] {
  const seen: string[] = [];
  for (const match of findUrls(text)) {
    if (!seen.includes(match.url)) {
      seen.push(match.url);
    }
    if (seen.length === MAX_LINK_PREVIEWS) {
      break;
    }
  }
  return seen;
}
