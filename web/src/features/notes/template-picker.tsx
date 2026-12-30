"use client";

import { AdaptiveSurface } from "@/features/shell/adaptive-surface";
import { FadingPattern } from "@/components/common/motion-kit";
import { useT } from "@/lib/i18n";
import type { Note } from "@/lib/models/note";
import { Drawing } from "@/lib/state/drawing";
import { plainInlineImages } from "@/lib/state/inline-images";
import { plainNoteLinks } from "@/lib/state/note-links";
import { plainTints } from "@/lib/state/text-color";
import { useComposeLabelIds, useNotesController, useSettings, useTemplates } from "@/lib/store";
import { Square, Target } from "@/lib/theme/material-icons";
import { noteColor } from "@/lib/theme/palette";
import type { NotePatternId } from "@/lib/theme/patterns";
import { useBrightness } from "@/lib/theme/use-brightness";

import { DrawingPreview } from "./card/drawing-preview";
import { openFromTemplate } from "./note-actions";

// The open workspace's templates, two to a row, each showing how a note
// started from it begins (`widgets/template_picker.dart`).

const MAX_ROWS = 4;
const MARKDOWN_MARKS = /^#{1,6} |\*\*|~~|`/gm;

export function TemplatePicker({ open, onOpenChange }: { open: boolean; onOpenChange(open: boolean): void }) {
  const t = useT();
  const notes = useNotesController();
  const templates = useTemplates();
  const labelIds = useComposeLabelIds();
  return (
    <AdaptiveSurface open={open} onOpenChange={onOpenChange} title={t.newFromTemplate} className="sm:max-w-[480px]">
      <div className="grid grid-cols-2 gap-2 py-1">
        {templates.map((template) => (
          <TemplateTile
            key={template.id}
            template={template}
            onPick={() => {
              onOpenChange(false);
              openFromTemplate(notes, template.id, labelIds);
            }}
          />
        ))}
      </div>
    </AdaptiveSurface>
  );
}

/** One template in miniature: its colour, its title, and its first lines. */
function TemplateTile({ template, onPick }: { template: Note; onPick(): void }) {
  const t = useT();
  const palette = useSettings((s) => s.palette);
  const fill = noteColor(template.color, useBrightness(), palette);
  const title = template.title.trim();
  return (
    <button
      type="button"
      onClick={onPick}
      aria-label={title || t.template}
      style={{ backgroundColor: fill ?? "var(--surface)" }}
      className="relative flex h-[132px] flex-col gap-1 overflow-hidden rounded-lg border border-outline-variant p-3 text-left text-on-surface outline-none transition-shadow duration-150 ease-standard hover:shadow-raised focus-visible:ring-[3px] focus-visible:ring-ring/50"
    >
      <FadingPattern pattern={template.pattern as NotePatternId} />
      {title ? <span className="relative w-full shrink-0 truncate text-sm font-semibold">{title}</span> : null}
      <span className="relative min-h-0 w-full flex-1 overflow-hidden text-xs leading-[18px] text-on-surface-variant">
        <TileBody template={template} />
      </span>
    </button>
  );
}

function TileBody({ template }: { template: Note }) {
  switch (template.kind) {
    case "drawing":
      return <DrawingPreview drawing={Drawing.parse(template.content)} />;
    case "tracker":
      return <Target aria-hidden className="size-5" />;
    case "checklist":
      return (
        <>
          {template.items
            .filter((item) => item.text.trim() !== "")
            .slice(0, MAX_ROWS)
            .map((item) => (
              <span key={item.id} className="flex items-center gap-1">
                <Square aria-hidden className="size-3 shrink-0" />
                <span className="truncate">{item.text}</span>
              </span>
            ))}
        </>
      );
    default:
      return <span className="line-clamp-4 whitespace-pre-line">{plainText(template.content)}</span>;
  }
}

/** Markdown read as words: its own syntax, and what Skippy adds to it. */
function plainText(content: string): string {
  return plainTints(plainInlineImages(plainNoteLinks(content)))
    .replace(MARKDOWN_MARKS, "")
    .trim();
}
