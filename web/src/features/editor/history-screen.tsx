"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { ArrowLeft, CloudOff, History, RotateCcw } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";
import { Dialog as DialogPrimitive } from "radix-ui";

import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";
import { EmptyState } from "@/components/common/empty-state";
import { IconButton } from "@/components/common/icon-button";
import { useOverlayPresence } from "@/components/common/overlay-presence";
import { CrossFade } from "@/components/common/reveal";
import { Segmented } from "@/components/common/segmented";
import { showAppSnack } from "@/components/common/snack";
import { StaggeredEntrance } from "@/components/common/staggered-entrance";
import { DrawingPreview } from "@/features/notes/card/drawing-preview";
import { useT } from "@/lib/i18n";
import type { ChecklistItem, NoteKind, NoteVersion } from "@/lib/models/note";
import { Drawing } from "@/lib/state/drawing";
import { Tracker } from "@/lib/state/tracker";
import { canDiff, diffVersions, type DiffEntry, type DiffTone, type VersionContent } from "@/lib/state/version-diff";
import { formatClock, formatDate, useNote, useNotesController, useSession, useSettings } from "@/lib/store";
import { TRANSITION, pageVariants, transitionFor } from "@/lib/theme/motion";

// A note's version timeline (`history_screen.dart`): the current state on top,
// then every earlier version newest first, each restorable. Each shows what
// it changed from the version before it, or its full text. The server saves
// the current state before restoring, so a restore can itself be undone here.

const PREVIEW_ROWS = 8;

type Load = { state: "loading" } | { state: "failed" } | { state: "ready"; versions: readonly NoteVersion[] };

function CheckMark({ checked }: { checked: boolean }) {
  return (
    <span
      aria-hidden
      className={
        checked
          ? "mt-[3px] inline-flex size-3.5 shrink-0 items-center justify-center rounded-check bg-primary-container text-[9px] leading-none text-on-primary-container"
          : "mt-[3px] inline-block size-3.5 shrink-0 rounded-check border-2 border-on-surface-variant/70"
      }
    >
      {checked ? "✓" : null}
    </span>
  );
}

function VersionPreview({ kind, title, content, items }: { kind: NoteKind; title: string; content: string; items: readonly ChecklistItem[] }) {
  const t = useT();
  const hasTitle = title.trim() !== "";
  const shown = items.slice(0, PREVIEW_ROWS);
  const empty = !hasTitle && (kind === "checklist" ? items.length === 0 : content.trim() === "");
  if (empty) {
    return <p className="text-sm text-on-surface-variant italic">{t.emptyNote}</p>;
  }
  return (
    <div className="flex flex-col gap-1">
      {hasTitle ? <p className="line-clamp-2 text-sm font-semibold text-on-surface">{title}</p> : null}
      {kind === "checklist" ? (
        <>
          {shown.map((item) => (
            <div key={item.id} className="flex items-start gap-1.5" style={{ paddingLeft: item.depth * 16 }}>
              <CheckMark checked={item.done} />
              <span className={item.done ? "line-clamp-2 text-sm text-on-surface-variant line-through" : "line-clamp-2 text-sm text-on-surface"}>
                {item.text || " "}
              </span>
            </div>
          ))}
          {items.length > shown.length ? <p className="text-2xs text-on-surface-variant">{t.moreCount(items.length - shown.length)}</p> : null}
        </>
      ) : kind === "drawing" ? (
        <DrawingPreview drawing={Drawing.parse(content)} />
      ) : kind === "tracker" ? (
        <p className="text-sm text-on-surface">{Tracker.parse(content).summary(new Date())}</p>
      ) : content.trim() !== "" ? (
        <p className="line-clamp-[8] text-sm whitespace-pre-wrap text-on-surface">{content}</p>
      ) : null}
    </div>
  );
}

type HistoryView = "changes" | "full";

const ROW_TINT: Record<DiffTone, string> = {
  same: "",
  added: "bg-(--diff-added-bg)",
  removed: "bg-(--diff-removed-bg)",
};

/** A version's text with what it added in green and what it dropped in red. */
function VersionChanges({ before, after }: { before: VersionContent; after: VersionContent }) {
  const t = useT();
  const entries = useMemo(() => diffVersions(before, after), [before, after]);
  if (entries.length === 0) {
    return <p className="text-sm text-on-surface-variant italic">{t.historyNoTextChanges}</p>;
  }
  return (
    // The tints run to the card's edges, their text on its content column.
    <div className="-mx-4 flex flex-col">
      {entries.map((entry, i) =>
        entry.type === "gap" ? (
          <p key={i} className="py-1 pr-4 pl-9 text-2xs text-on-surface-variant">
            {t.historyUnchangedLines(entry.count)}
          </p>
        ) : (
          <DiffLine key={i} entry={entry} />
        ),
      )}
    </div>
  );
}

function DiffLine({ entry: { tone, line, spans } }: { entry: Extract<DiffEntry, { type: "row" }> }) {
  const t = useT();
  const mark = tone === "added" ? "bg-(--diff-added-mark)" : "bg-(--diff-removed-mark)";
  return (
    <div className={cn("flex items-start gap-2 py-0.5 pr-4 pl-4 text-sm", ROW_TINT[tone], tone === "same" ? "text-on-surface-variant" : "text-on-surface")}>
      <span
        aria-hidden
        className={cn("w-3 shrink-0 text-center font-mono select-none", tone === "added" ? "text-(--diff-added-sign)" : "text-(--diff-removed-sign)")}
      >
        {tone === "added" ? "+" : tone === "removed" ? "−" : null}
      </span>
      {tone === "same" ? null : <span className="sr-only">{tone === "added" ? t.historyLineAdded : t.historyLineRemoved}</span>}
      <span className="flex min-w-0 flex-1 items-start gap-1.5" style={{ paddingLeft: line.depth * 16 }}>
        {line.type === "item" ? <CheckMark checked={line.done} /> : null}
        <span className={cn("min-h-5 min-w-0 flex-1 break-words whitespace-pre-wrap", line.type === "title" && "font-semibold")}>
          {spans.map((span, i) => (
            <span key={i} className={cn(span.changed && "rounded-xs", span.changed && mark)}>
              {span.text}
            </span>
          ))}
        </span>
      </span>
    </div>
  );
}

function VersionCard({
  stamp,
  author,
  current,
  children,
  onRestore,
  restoring,
}: {
  stamp: string;
  author: string | null;
  current: boolean;
  children: React.ReactNode;
  onRestore: (() => void) | null;
  restoring: boolean;
}) {
  const t = useT();
  return (
    <article className="flex flex-col gap-2 rounded-lg bg-surface p-4 shadow-card">
      <header className="flex items-center gap-2">
        <p className="min-w-0 flex-1 truncate text-sm font-medium text-on-surface">
          {stamp}
          {author ? <span className="font-normal text-on-surface-variant">{`  ·  ${author}`}</span> : null}
        </p>
        {current ? (
          <span className="rounded-md bg-secondary-container px-2 py-0.5 text-2xs font-medium text-on-secondary-container">{t.historyCurrent}</span>
        ) : null}
      </header>
      {children}
      {onRestore || restoring ? (
        <div className="flex justify-end">
          <CrossFade stateKey={restoring}>
            {restoring ? (
              <span aria-label={t.restore} className="m-2 size-[18px] animate-spin rounded-full border-2 border-on-surface-variant/30 border-t-primary" />
            ) : (
              <Button variant="ghost" size="sm" onClick={() => onRestore?.()}>
                <RotateCcw />
                {t.restore}
              </Button>
            )}
          </CrossFade>
        </div>
      ) : null}
    </article>
  );
}

export default function HistoryScreen({ noteId, onClose }: { noteId: string; onClose(): void }) {
  const t = useT();
  const notes = useNotesController();
  const { userId } = useSession();
  const note = useNote(noteId);
  const dateFormat = useSettings((s) => s.dateFormat);
  const use24h = useSettings((s) => s.use24hTime);
  const reduced = useReducedMotion();
  const [load, setLoad] = useState<Load>({ state: "loading" });
  const [restoringId, setRestoringId] = useState<string | null>(null);
  const [view, setView] = useState<HistoryView>("changes");
  const [confirm, setConfirm] = useState<NoteVersion | null>(null);
  const presence = useOverlayPresence();
  const closed = useRef(false);

  // Back, Escape and a restore all leave through here, once: the route then
  // leaving is what plays the exit, so browser back looks the same.
  const close = useCallback(() => {
    if (closed.current || !presence.present) {
      return;
    }
    closed.current = true;
    onClose();
  }, [onClose, presence.present]);

  useEffect(() => {
    if (!presence.present && reduced) {
      presence.safeToRemove();
    }
  }, [presence, reduced]);

  const stamp = useCallback(
    (t: Date) => `${formatDate(t, dateFormat, t.getFullYear() !== new Date().getFullYear())} · ${formatClock(t, use24h)}`,
    [dateFormat, use24h],
  );

  const fetchVersions = useCallback(() => {
    setLoad({ state: "loading" });
    notes.noteVersions(noteId).then(
      (versions) => setLoad({ state: "ready", versions }),
      () => setLoad({ state: "failed" }),
    );
  }, [notes, noteId]);

  useEffect(() => {
    let live = true;
    notes.noteVersions(noteId).then(
      (versions) => live && setLoad({ state: "ready", versions }),
      () => live && setLoad({ state: "failed" }),
    );
    return () => {
      live = false;
    };
  }, [notes, noteId]);

  const restore = async (version: NoteVersion): Promise<void> => {
    setRestoringId(version.id);
    try {
      await notes.restoreNoteVersion(noteId, version.id);
      close();
      showAppSnack(t.historyRestored(stamp(version.createdAt)), { icon: History });
    } catch {
      setRestoringId(null);
      showAppSnack(t.historyRestoreFailed);
    }
  };

  const canRestore = note !== null && !note.trashed;
  const authorOf = (version: NoteVersion): string | null => (version.editedBy === null || version.editedBy.id === userId ? null : version.editedBy.name);

  /** [after] as the chosen view shows it; the oldest version has nothing to compare with. */
  const preview = (after: VersionContent, before: VersionContent | undefined) =>
    view === "changes" && before && canDiff(before, after) ? (
      <VersionChanges before={before} after={after} />
    ) : (
      <VersionPreview kind={after.kind} title={after.title} content={after.content} items={after.items} />
    );

  let body;
  if (load.state === "loading") {
    body = (
      <div key="loading" className="flex flex-col gap-3">
        {[0, 1, 2].map((i) => (
          <Skeleton key={i} className="h-28 w-full" />
        ))}
      </div>
    );
  } else if (load.state === "failed") {
    body = (
      <div key="failed" className="pt-16">
        <EmptyState icon={CloudOff} message={t.historyLoadFailed} actionLabel={t.tryAgain} onAction={fetchVersions} />
      </div>
    );
  } else {
    body = (
      <div key="ready" className="flex flex-col gap-3">
        {load.versions.length > 0 ? (
          <Segmented
            label={t.versionHistory}
            value={view}
            onChange={setView}
            options={[
              { value: "changes", label: t.historyChanges },
              { value: "full", label: t.historyFullVersion },
            ]}
            className="self-start"
          />
        ) : null}
        {note ? (
          <VersionCard stamp={stamp(note.updatedAt)} author={null} current onRestore={null} restoring={false}>
            {preview(note, load.versions[0])}
          </VersionCard>
        ) : null}
        {load.versions.length === 0 ? <p className="py-8 text-center text-sm whitespace-pre-line text-on-surface-variant">{t.historyEmpty}</p> : null}
        {load.versions.map((version, index) => (
          <StaggeredEntrance key={version.id} index={index + 1}>
            <VersionCard
              stamp={stamp(version.createdAt)}
              author={authorOf(version)}
              current={false}
              onRestore={canRestore && restoringId === null ? () => setConfirm(version) : null}
              restoring={restoringId === version.id}
            >
              {preview(version, load.versions[index + 1])}
            </VersionCard>
          </StaggeredEntrance>
        ))}
      </div>
    );
  }

  return (
    <DialogPrimitive.Root open onOpenChange={(open) => !open && close()}>
      <DialogPrimitive.Portal>
        <DialogPrimitive.Content asChild aria-describedby={undefined} onPointerDownOutside={(event) => event.preventDefault()}>
          <motion.div
            // A page pushed over the note, leaving the way it came (also on browser back).
            variants={pageVariants(reduced)}
            initial="enter"
            animate={presence.present ? "shown" : "leave"}
            onAnimationComplete={(definition) => {
              if (definition === "leave") {
                presence.safeToRemove();
              }
            }}
            className={cn("fixed inset-0 z-50 flex flex-col bg-canvas", !presence.present && "pointer-events-none")}
          >
            <header className="flex h-14 shrink-0 items-center gap-2 border-b border-hairline bg-surface px-2">
              <IconButton label={t.back} icon={<ArrowLeft />} onClick={close} />
              <DialogPrimitive.Title asChild>
                <h1 className="text-base font-semibold text-on-surface">{t.versionHistory}</h1>
              </DialogPrimitive.Title>
            </header>
            <div className="min-h-0 flex-1 overflow-y-auto">
              <div className="mx-auto w-full max-w-[680px] px-4 pt-3 pb-6">
                <AnimatePresence mode="wait" initial={false}>
                  <motion.div
                    key={load.state}
                    initial={{ opacity: 0 }}
                    animate={{ opacity: 1 }}
                    exit={{ opacity: 0 }}
                    transition={transitionFor(TRANSITION.base, reduced)}
                  >
                    {body}
                  </motion.div>
                </AnimatePresence>
              </div>
            </div>
            <AlertDialog open={confirm !== null} onOpenChange={(open) => !open && setConfirm(null)}>
              <AlertDialogContent>
                <AlertDialogHeader>
                  <AlertDialogTitle>{t.historyRestoreTitle}</AlertDialogTitle>
                  <AlertDialogDescription>{confirm ? t.historyRestoreBody(stamp(confirm.createdAt)) : null}</AlertDialogDescription>
                </AlertDialogHeader>
                <AlertDialogFooter>
                  <AlertDialogCancel>{t.cancel}</AlertDialogCancel>
                  <AlertDialogAction
                    onClick={() => {
                      const version = confirm;
                      setConfirm(null);
                      if (version) {
                        void restore(version);
                      }
                    }}
                  >
                    {t.restore}
                  </AlertDialogAction>
                </AlertDialogFooter>
              </AlertDialogContent>
            </AlertDialog>
          </motion.div>
        </DialogPrimitive.Content>
      </DialogPrimitive.Portal>
    </DialogPrimitive.Root>
  );
}
