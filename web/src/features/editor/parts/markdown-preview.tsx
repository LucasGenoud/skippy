"use client";

import { memo, useMemo, useState } from "react";

import { useT } from "@/lib/i18n";
import type { Attachment } from "@/lib/models/note";
import { INLINE_IMAGE_SCHEME } from "@/lib/state/inline-images";
import { NoteMarkdown } from "@/features/notes/markdown/note-markdown";
import { rowsForOneScreen } from "../lib/deferred";
import { markdownHead } from "../lib/markdown-head";
import { ImageViewer } from "./image-viewer";

// A markdown note rendered (`_markdownPreview`). Its own pictures, written as
// `![alt](attachment:id)`, are drawn where they stand: the renderer is given
// their signed addresses, and a tap on one opens the viewer. While the editor
// opens only the first screen is rendered ("head"); the whole note follows.

/** A rendered line's height (`leading-relaxed` on 16px), to size the first screen. */
const LINE_PX = 26;

const INLINE_IMAGE = new RegExp(`(!\\[[^\\]\\n]*\\]\\()${INLINE_IMAGE_SCHEME}:([0-9A-Za-z-]+)\\)`, "g");

export const MarkdownPreview = memo(function MarkdownPreview({
  source,
  extent,
  attachments,
  urlOf,
  onToggleTask,
}: {
  source: string;
  extent: "head" | "full";
  attachments: readonly Attachment[];
  urlOf(attachment: Attachment): string;
  onToggleTask?(lineIndex: number, done: boolean): void;
}) {
  const t = useT();
  const [lines] = useState(() => rowsForOneScreen(LINE_PX));
  const [viewing, setViewing] = useState<number | null>(null);
  const shown = extent === "full" ? source : markdownHead(source, lines);
  const { text, placed } = useMemo(() => {
    const byId = new Map(attachments.map((a) => [a.id, a]));
    const images: Attachment[] = [];
    const resolved = shown.replace(INLINE_IMAGE, (whole: string, head: string, id: string) => {
      const attachment = byId.get(id);
      if (!attachment) {
        return whole;
      }
      images.push(attachment);
      return `${head}<${urlOf(attachment)}>)`;
    });
    return { text: resolved, placed: images };
  }, [shown, attachments, urlOf]);

  if (source.trim() === "") {
    return <p className="text-base text-on-surface-variant italic">{t.nothingToPreview}</p>;
  }
  return (
    <div
      onClickCapture={(event) => {
        const target = event.target as HTMLElement;
        if (target.tagName !== "IMG") {
          return;
        }
        const src = target.getAttribute("src");
        const index = placed.findIndex((a) => urlOf(a) === src);
        if (index >= 0) {
          event.stopPropagation();
          setViewing(index);
        }
      }}
      className="[&_img]:cursor-zoom-in"
    >
      <NoteMarkdown source={text} variant="editor" onToggleTask={onToggleTask} />
      <ImageViewer images={placed} index={viewing} urlOf={urlOf} onClose={() => setViewing(null)} />
    </div>
  );
});
