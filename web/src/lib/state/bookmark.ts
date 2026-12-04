import type { Note } from "@/lib/models/note";
import { findUrls } from "@/lib/util/linkify";

// When a note reads as a bookmark. Ported from `state/bookmark.dart`.

/** A note shown as a bookmark: the link it saves, the title it leads with, and whatever was written under it. */
export interface Bookmark {
  readonly url: string;
  /** The note's own title, or empty when the title is the link itself. */
  readonly title: string;
  readonly body: string;
}

/**
 * The bookmark a note reads as, or null when it is an ordinary note.
 *
 * A bookmark is not a stored kind but a way of showing a text or markdown note
 * whose only link stands alone: as the whole title, or as the first line of
 * its text. Text under the link (a server-written summary) stays the
 * bookmark's body.
 */
export function bookmarkOf(note: Pick<Note, "kind" | "title" | "content" | "attachments">): Bookmark | null {
  if (note.kind !== "text" && note.kind !== "markdown") {
    return null;
  }

  // Pictures make it a photo note with a link, not a bookmark.
  if (note.attachments.length > 0) {
    return null;
  }

  const title = note.title.trim();
  const content = note.content.trim();
  const titleUrls = findUrls(title);
  const contentUrls = findUrls(content);
  if (titleUrls.length + contentUrls.length !== 1) {
    return null;
  }

  // https://example.com  <- the title
  // What it is about.    <- the body
  const titleLink = titleUrls[0];
  if (titleLink) {
    return titleLink.start === 0 && titleLink.end === title.length ? { url: titleLink.url, title: "", body: content } : null;
  }

  // Title (optional)
  // https://example.com  <- first line of the text
  // What it is about.    <- the body
  const link = contentUrls[0]!;
  const lineEnd = content.indexOf("\n");
  const firstLineEnd = lineEnd < 0 ? content.length : lineEnd;
  if (link.start !== 0 || content.slice(0, firstLineEnd).trim().length !== link.end) {
    return null;
  }
  return { url: link.url, title: note.title, body: content.slice(firstLineEnd).trim() };
}
