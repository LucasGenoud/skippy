import type { Note } from "@/lib/models/note";
import { findUrls } from "@/lib/util/linkify";

// When a note reads as a bookmark. Ported from `state/bookmark.dart`.

/** A note shown as a bookmark: the link it saves and whatever was written under it. */
export interface Bookmark {
  readonly url: string;
  readonly body: string;
}

/**
 * The bookmark a note reads as, or null when it is an ordinary note.
 *
 * A bookmark is not a stored kind but a way of showing a text or markdown note
 * whose first line is a lone link and whose only link that is. Text under the
 * link (a server-written summary) stays the bookmark's body.
 */
export function bookmarkOf(note: Pick<Note, "kind" | "title" | "content" | "attachments">): Bookmark | null {
  if (note.kind !== "text" && note.kind !== "markdown") {
    return null;
  }
  // Pictures make it a photo note with a link, not a bookmark.
  if (note.attachments.length > 0 || findUrls(note.title).length > 0) {
    return null;
  }
  const content = note.content.trim();
  const urls = findUrls(content);
  const link = urls[0];
  if (urls.length !== 1 || !link) {
    return null;
  }
  const lineEnd = content.indexOf("\n");
  const firstLineEnd = lineEnd < 0 ? content.length : lineEnd;
  if (link.start !== 0 || content.slice(0, firstLineEnd).trim().length !== link.end) {
    return null;
  }
  return { url: link.url, body: content.slice(firstLineEnd).trim() };
}
