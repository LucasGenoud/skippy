import { isImageAttachment, type Attachment, type NoteKind } from "@/lib/models/note";

// Pictures placed inside a markdown note. Ported from `state/inline_images.dart`.
//
// A picture is one of the note's attachments, referenced from the text as
//
//   ![alt](attachment:<attachment id>)
//
// so it renders where it is written instead of in the mosaic above the note.
// The server only reads the syntax: to keep it out of search and the LLM, and
// to remap ids in a workspace copy.

/** The URI scheme an inline picture's target uses. */
export const INLINE_IMAGE_SCHEME = "attachment";

const IMAGE_PATTERN = new RegExp(`!\\[([^\\]\\n]*)\\]\\(${INLINE_IMAGE_SCHEME}:([0-9A-Za-z-]+)\\)`, "g");

/** Characters that would end the alt text early. */
const ALT_UNSAFE = /[[\]\r\n]/g;

const PARAGRAPH_BREAK = 2;

/** The markdown that places [attachmentId] in the text. */
export function inlineImageToken(attachmentId: string, alt = ""): string {
  return `![${alt.replace(ALT_UNSAFE, " ").trim()}](${INLINE_IMAGE_SCHEME}:${attachmentId})`;
}

/** Ids of the attachments [text] places inline. */
export function inlineImageIds(text: string): Set<string> {
  const ids = new Set<string>();
  for (const match of text.matchAll(IMAGE_PATTERN)) {
    ids.add(match[2]!);
  }
  return ids;
}

/** The attachment an image `src` points at (`attachment:<id>`), or null for any other image. */
export function attachmentIdFromSrc(src: string): string | null {
  const prefix = `${INLINE_IMAGE_SCHEME}:`;
  return src.startsWith(prefix) ? src.slice(prefix.length) : null;
}

/** [text] with each inline picture reduced to its alt text, for readable exports. */
export function plainInlineImages(text: string): string {
  return text.replace(IMAGE_PATTERN, (_, alt: string) => alt);
}

/** [text] with pictures pointing at the attachment ids [ids] maps them to (restore). */
export function remapInlineImages(text: string, ids: ReadonlyMap<string, string> | Readonly<Record<string, string>>): string {
  const lookup = (id: string): string | undefined => (ids instanceof Map ? ids.get(id) : (ids as Record<string, string>)[id]);
  return text.replace(IMAGE_PATTERN, (whole: string, alt: string, id: string) => {
    const target = lookup(id);
    return target === undefined ? whole : inlineImageToken(target, alt);
  });
}

/** The attachments shown outside the note text: all but pictures placed in a markdown note's text. */
export function looseAttachments(kind: NoteKind, content: string, attachments: readonly Attachment[]): readonly Attachment[] {
  if (kind !== "markdown") {
    return attachments;
  }
  const placed = inlineImageIds(content);
  return placed.size === 0 ? attachments : attachments.filter((a) => !(isImageAttachment(a) && placed.has(a.id)));
}

/**
 * The pictures a note shows in its mosaic: all of them, less those a markdown
 * note places in its text. A note converted away from markdown shows them all.
 */
export function mosaicImages(kind: NoteKind, content: string, attachments: readonly Attachment[]): Attachment[] {
  return looseAttachments(kind, content, attachments).filter(isImageAttachment);
}

const breaks = (count: number): string => "\n".repeat(Math.min(PARAGRAPH_BREAK, Math.max(0, count)));

function newlinesBefore(text: string, at: number): number {
  let count = 0;
  while (count < PARAGRAPH_BREAK && at - count > 0 && text[at - count - 1] === "\n") {
    count++;
  }
  return count;
}

function newlinesAfter(text: string, at: number): number {
  let count = 0;
  while (count < PARAGRAPH_BREAK && at + count < text.length && text[at + count] === "\n") {
    count++;
  }
  return count;
}

/**
 * [text] with [token] placed at [caret] as a paragraph of its own, and the
 * caret after it. A caret outside the text places it at the end.
 */
export function placeAsParagraph(text: string, caret: number, token: string): { text: string; caret: number } {
  const at = caret < 0 || caret > text.length ? text.length : caret;
  const before = at === 0 ? "" : breaks(PARAGRAPH_BREAK - newlinesBefore(text, at));
  const after = breaks(PARAGRAPH_BREAK - newlinesAfter(text, at));
  return {
    text: `${text.slice(0, at)}${before}${token}${after}${text.slice(at)}`,
    caret: at + before.length + token.length + after.length,
  };
}
