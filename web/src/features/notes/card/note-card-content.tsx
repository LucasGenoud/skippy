"use client";

import { memo, useEffect, useRef, useState } from "react";
import { AudioLines, MapPin, Paperclip, Users } from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";
import { cn } from "cn";

import { AllDoneBurst } from "@/components/common/all-done-burst";
import { LabelChip } from "@/components/common/label-chip";
import { ProgressRing } from "@/components/common/progress-ring";
import { ReminderChip } from "@/components/common/reminder-chip";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useMinWidth } from "@/hooks/use-media-query";
import { useT } from "@/lib/i18n";
import { locationReminderLabel } from "@/lib/models/saved-location";
import { isAudioAttachment, isImageAttachment, isNoteEmpty, isNoteShared, type ChecklistItem, type Note } from "@/lib/models/note";
import { bookmarkOf } from "@/lib/state/bookmark";
import { Drawing } from "@/lib/state/drawing";
import { mosaicImages } from "@/lib/state/inline-images";
import { Tracker } from "@/lib/state/tracker";
import { reminderLabel, useNotesController, usePlaceReminder, useSettings } from "@/lib/store";
import { TRANSITION } from "@/lib/theme/motion";
import { highlightSegments } from "@/lib/util/highlight";

import { linkPreviewUrls, noteLinkText } from "@/lib/state/note-preview-links";
import { checklistPreview, sharedByLabel, sharedTooltip, titleHasMarkdown } from "./card-rules";
import { CardMosaic } from "./card-mosaic";
import type { CardTag } from "./card-tags";
import { DrawingPreview } from "./drawing-preview";
import { AssigneeAvatar } from "../assignee";
import { BookmarkCard, LinkPreviewCard } from "../link-preview-card";
import { LinkSummaryIndicator } from "../link-summary-indicator";
import { LinkedText } from "../markdown/linked-text";
import { NoteMarkdown } from "../markdown/note-markdown";
import { TrackerCard } from "./tracker-card";
import { TranscribingIndicator, TranscriptFailed } from "../transcribing-indicator";

// What a card shows of its note: title, body preview, checklist rows, a
// drawing or tracker, pictures, files and the chips under them
// (`note_card/content.dart`). A note that is only a link shows as the page
// it saves.

const MAX_MARKDOWN_PREVIEW_HEIGHT = 440;
/** The hover row's reserved slot under the content. */
const ACTIONS_SLOT_HEIGHT = 48;
/** A tick shows on the box for this long before the row files itself away. */
const CHECK_SETTLE_MS = 160;
/**
 * Narrow windows are read at a glance: the card keeps the most useful
 * metadata (reminder, then one file and two labels) and counts the rest.
 */
const WIDE_METADATA_FROM = 840;
const FILES_SHOWN = { compact: 1, wide: 2 } as const;
const LABELS_SHOWN = { compact: 2, wide: 3 } as const;

interface CardContentProps {
  note: Note;
  query: string;
  /** Leave room for the desktop hover row (labels show there instead). */
  reserveActions: boolean;
  labels: readonly CardTag[];
}

/** The link strips under a card. A bookmark leads with its link instead, so it has none. */
export function cardPreviewUrls(note: Note): string[] {
  return bookmarkOf(note) !== null ? [] : linkPreviewUrls(noteLinkText(note));
}

export const NoteCardContent = memo(function NoteCardContent({ note, query, reserveActions, labels }: CardContentProps) {
  const t = useT();
  const notes = useNotesController();
  const wide = useMinWidth(WIDE_METADATA_FROM);
  const use24hTime = useSettings((s) => s.use24hTime);
  const dateFormat = useSettings((s) => s.dateFormat);
  const showLabelsInBody = !reserveActions;
  const checklist = note.kind === "checklist" ? checklistPreview(note.items) : null;
  const images = mosaicImages(note.kind, note.content, note.attachments);
  // Audio clips are the audio note's own player, not a chip.
  const files = note.attachments.filter((a) => !isImageAttachment(a) && !isAudioAttachment(a));
  const bookmark = bookmarkOf(note);
  const previews = cardPreviewUrls(note);
  const hasPreviews = previews.length > 0;
  const sharedBy = sharedByLabel(note, notes.currentUserId);
  const empty = isNoteEmpty(note);
  const filesShown = wide ? FILES_SHOWN.wide : FILES_SHOWN.compact;
  const labelsShown = wide ? LABELS_SHOWN.wide : LABELS_SHOWN.compact;

  const hasTextBlock =
    note.title !== "" ||
    note.kind === "audio" ||
    note.kind === "tracker" ||
    (note.kind !== "checklist" && note.content !== "") ||
    (checklist !== null && checklist.visible.length > 0) ||
    empty;
  const hasProgress = checklist !== null && checklist.visible.length > 0;
  const placeReminder = usePlaceReminder(note.id);
  const placeLabel =
    placeReminder.reminder && placeReminder.location ? `${locationReminderLabel(placeReminder.reminder)} · ${placeReminder.location.name}` : null;
  // On a desktop card the face sits in the slot its actions use (NoteCard).
  const showAssignee = !reserveActions && note.assignee !== null;
  const hasFooter =
    showAssignee ||
    hasProgress ||
    note.reminderAt !== null ||
    placeLabel !== null ||
    (showLabelsInBody && labels.length > 0) ||
    files.length > 0 ||
    isNoteShared(note);
  const tailPad = hasPreviews ? "pb-3" : reserveActions ? "pb-1" : "pb-4";
  const hasBody = note.content !== "" || (checklist?.rows.length ?? 0) > 0;
  // The face the card was built with shows at once; only a change fades in.
  const [face, setFace] = useState({ bookmark: bookmark !== null, changed: false });
  if (!face.changed && face.bookmark !== (bookmark !== null)) {
    setFace({ bookmark: bookmark !== null, changed: true });
  }

  const summarizing = (
    <AnimatePresence initial={false}>
      {note.summarizingLinks ? (
        <motion.div key="summary" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} transition={TRANSITION.fast} className="pt-2">
          <LinkSummaryIndicator compact onCancel={() => void notes.cancelLinkSummaries(note.id)} />
        </motion.div>
      ) : null}
    </AnimatePresence>
  );

  return (
    <div className="flex flex-col">
      {hasTextBlock ? (
        // A note turning into a bookmark, or back, fades its new face in while the card's height follows.
        <div
          key={bookmark ? "bookmark" : "note"}
          className={cn(face.changed && "transition-opacity duration-150 ease-standard starting:opacity-0 motion-reduce:transition-none")}
        >
          {bookmark ? (
            <div className={cn(hasFooter ? "pb-0" : reserveActions ? "pb-1" : "pb-4")}>
              <BookmarkCard url={bookmark.url} noteTitle={bookmark.title} body={bookmark.body} />
              {note.summarizingLinks ? <div className="px-4">{summarizing}</div> : null}
            </div>
          ) : (
            <div className={cn("px-4 pt-4", images.length > 0 || hasFooter ? "pb-0" : tailPad)}>
              {note.title !== "" ? (
                // Room for the pin, always: tying it to hover made titles reflow under the cursor.
                <div className={cn(note.trashed ? "" : "pr-7")}>
                  <CardTitle title={note.title} query={query} />
                </div>
              ) : null}
              {note.title !== "" && hasBody ? <div className="h-2" /> : null}
              {note.kind === "drawing" ? (
                note.content !== "" ? (
                  <DrawingPreview drawing={Drawing.parse(note.content)} />
                ) : null
              ) : note.kind === "tracker" ? (
                <TrackerCard
                  tracker={Tracker.parse(note.content)}
                  today={new Date()}
                  onChange={note.trashed ? null : (tracker) => notes.updateNoteContent(note.id, { content: tracker.encode() })}
                />
              ) : note.kind === "audio" ? (
                <AudioBody note={note} />
              ) : note.kind === "markdown" && note.content !== "" ? (
                <div className="pointer-events-none overflow-hidden" style={{ maxHeight: MAX_MARKDOWN_PREVIEW_HEIGHT }}>
                  <NoteMarkdown source={note.content} variant="card" attachments={note.attachments} />
                </div>
              ) : note.kind !== "checklist" && note.content !== "" ? (
                <p className="line-clamp-[20] text-sm leading-[1.45]">
                  <LinkedText text={note.content} highlight={query} variant="card" />
                </p>
              ) : null}
              {checklist ? <ChecklistRows note={note} rows={checklist.rows} hidden={checklist.hidden} /> : null}
              {empty ? <p className="text-sm text-on-surface-variant">{t.emptyNote}</p> : null}
              {summarizing}
            </div>
          )}
        </div>
      ) : null}

      {/* Pictures sit under the text, full bleed; chips under the pictures. */}
      {images.length > 0 ? <CardMosaic images={images} urlFor={(image) => notes.fileUrl(image)} className={cn(hasTextBlock && "mt-3")} /> : null}

      {hasFooter ? (
        <div className={cn("flex flex-wrap items-center gap-1.5 px-4", hasTextBlock || images.length > 0 ? "pt-3" : "pt-4", tailPad)}>
          {hasProgress && checklist ? <ProgressRing done={checklist.checkedCount} total={checklist.visible.length} /> : null}
          {note.reminderAt ? (
            <ReminderChip at={note.reminderAt} repeat={note.reminderRepeat} label={reminderLabel(note.reminderAt, { use24hTime, dateFormat })} />
          ) : null}
          {placeLabel ? (
            <span className="inline-flex max-w-full min-w-0 items-center gap-1 rounded-md bg-on-surface/8 px-2 py-chip text-2xs font-medium text-on-surface-variant">
              <MapPin aria-hidden className="size-[13px] shrink-0" />
              <span className="truncate">{placeLabel}</span>
            </span>
          ) : null}
          {files.slice(0, filesShown).map((file) => (
            <span
              key={file.id}
              className="inline-flex h-6 max-w-[140px] items-center gap-1 rounded-md bg-on-surface/8 px-2 text-2xs font-medium text-on-surface-variant"
            >
              <Paperclip aria-hidden className="size-[13px] shrink-0" />
              <span className="truncate">{file.filename || t.fileWord}</span>
            </span>
          ))}
          {files.length > filesShown ? <LabelChip name={t.plusFiles(files.length - filesShown)} /> : null}
          {showLabelsInBody ? (
            <>
              {labels.slice(0, labelsShown).map((tag) => (
                <LabelChip key={tag.id} name={tag.name} color={tag.color} icon={tag.icon} />
              ))}
              {labels.length > labelsShown ? <LabelChip name={`+${labels.length - labelsShown}`} /> : null}
            </>
          ) : null}
          {isNoteShared(note) ? (
            <Tooltip>
              <TooltipTrigger asChild>
                <span className="inline-flex max-w-40 items-center gap-1 text-xs text-on-surface-variant">
                  <Users aria-label={sharedTooltip(note, sharedBy)} className="size-4 shrink-0" />
                  {sharedBy ? <span className="truncate">{sharedBy}</span> : null}
                </span>
              </TooltipTrigger>
              <TooltipContent>{sharedTooltip(note, sharedBy)}</TooltipContent>
            </Tooltip>
          ) : null}
          {showAssignee ? (
            <span className="ml-auto">
              <AssigneeAvatar person={note.assignee} />
            </span>
          ) : null}
        </div>
      ) : null}

      {reserveActions ? <div aria-hidden style={{ height: ACTIONS_SLOT_HEIGHT }} /> : null}

      {previews.map((url) => (
        <LinkPreviewCard key={url} noteId={note.id} url={url} variant="card" />
      ))}
    </div>
  );
});

/** A title: plain with matches tinted, or rendered when it carries markdown. */
function CardTitle({ title, query }: { title: string; query: string }) {
  if (titleHasMarkdown(title)) {
    return (
      <div className="pointer-events-none max-h-[3.9em] overflow-hidden text-base leading-[1.3] font-semibold [&_*]:!m-0 [&_*]:!text-base [&_*]:!leading-[1.3] [&_*]:!font-semibold">
        <NoteMarkdown source={title} variant="card" />
      </div>
    );
  }
  return (
    <h3 className="line-clamp-3 text-base leading-[1.3] font-semibold">
      {highlightSegments(title, query).map((segment, i) =>
        segment.match ? (
          <mark key={i} className="rounded-xs bg-primary/30 text-inherit">
            {segment.text}
          </mark>
        ) : (
          segment.text
        ),
      )}
    </h3>
  );
}

/** "This is an audio note" and its transcript; the player lives in the editor the card opens. */
function AudioBody({ note }: { note: Note }) {
  const t = useT();
  return (
    <div className="flex flex-col gap-2">
      <span className="inline-flex w-fit items-center gap-1.5 rounded-md bg-on-surface/6 px-2 py-1 text-xs font-medium text-on-surface-variant">
        <AudioLines aria-hidden className="size-[15px] text-primary" />
        {t.kindAudio}
      </span>
      {note.transcriptStatus === "pending" ? (
        <TranscribingIndicator compact />
      ) : note.transcriptStatus === "failed" ? (
        <TranscriptFailed compact />
      ) : note.content !== "" ? (
        <p className="line-clamp-[12] text-sm leading-[1.45]">
          <LinkedText text={note.content} variant="card" />
        </p>
      ) : null}
    </div>
  );
}

/**
 * The card's open checklist rows. Only the box is pressable, so checking from
 * the grid never opens the editor; the rest of the row still does. A checked
 * row folds away; the rows below close the gap as it does.
 */
function ChecklistRows({ note, rows, hidden }: { note: Note; rows: readonly ChecklistItem[]; hidden: number }) {
  const t = useT();
  const notes = useNotesController();
  const [burst, setBurst] = useState(0);
  const canToggle = !note.trashed;

  const check = (item: ChecklistItem): void => {
    const remaining = note.items.filter((i) => !i.done && i.text.trim() !== "" && i.id !== item.id);
    notes.setChecklistItemDone(note.id, item.id, true);
    if (remaining.length === 0) {
      setBurst((b) => b + 1);
    }
  };

  return (
    <div className="relative">
      <AnimatePresence initial={false}>
        {rows.map((item) => (
          // No layout animation: it measures every row on every render. The
          // leaving row's own height collapsing moves the ones below.
          <motion.div
            key={item.id}
            initial={{ opacity: 0, height: 0 }}
            animate={{ opacity: 1, height: "auto" }}
            exit={{ opacity: 0, height: 0 }}
            transition={TRANSITION.base}
            className="overflow-hidden"
          >
            <CardChecklistRow item={item} canToggle={canToggle} onCheck={check} />
          </motion.div>
        ))}
      </AnimatePresence>
      {hidden > 0 ? <p className="pt-0.5 pl-7 text-xs text-on-surface-variant">{t.plusMore(hidden)}</p> : null}
      {burst > 0 ? <AllDoneBurst key={burst} onDone={() => setBurst(0)} /> : null}
    </div>
  );
}

function CardChecklistRow({ item, canToggle, onCheck }: { item: ChecklistItem; canToggle: boolean; onCheck: (item: ChecklistItem) => void }) {
  // The tick lands on the box first; the row files itself away a moment later.
  const [ticked, setTicked] = useState(false);
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);
  useEffect(
    () => () => {
      if (timer.current) {
        clearTimeout(timer.current);
      }
    },
    [],
  );
  const done = item.done || ticked;
  return (
    <div className="flex items-start gap-2 py-0.5" style={{ paddingLeft: item.depth * 12 }} data-testid={`checklist-card-row-${item.id}`}>
      <button
        type="button"
        role="checkbox"
        aria-checked={done}
        aria-label={item.text}
        disabled={!canToggle || ticked}
        onClick={(event) => {
          event.stopPropagation();
          setTicked(true);
          timer.current = setTimeout(() => onCheck(item), CHECK_SETTLE_MS);
        }}
        onPointerDown={(event) => event.stopPropagation()}
        className={cn(
          "mt-[1px] inline-flex size-[18px] shrink-0 items-center justify-center rounded-check border-2 transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:cursor-default",
          done ? "border-primary-container bg-primary-container text-on-primary-container" : "border-outline hover:bg-hover active:bg-pressed",
        )}
      >
        {/* The tick pops in on the box and falls away on the accelerate curve. */}
        <svg
          viewBox="0 0 16 16"
          aria-hidden
          className={cn("size-3 transition-transform duration-150", done ? "scale-100 ease-pop" : "scale-0 ease-accelerate")}
        >
          <path d="M3.5 8.5l3 3 6-7" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" />
        </svg>
      </button>
      <span
        className={cn(
          "line-clamp-2 min-w-0 flex-1 text-sm leading-[1.35] transition-colors duration-150 ease-standard",
          done && "text-on-surface-variant line-through",
        )}
      >
        {item.text}
      </span>
    </div>
  );
}
