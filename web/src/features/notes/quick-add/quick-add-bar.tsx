"use client";

import { useEffect, useRef, useState } from "react";
import {
  Archive,
  CheckSquare,
  CircleAlert,
  EllipsisVertical,
  FileText,
  ImagePlus,
  MarkdownMark,
  Palette,
  Paperclip,
  Pencil,
  Tag,
  Trash2,
  UserPlus,
} from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";
import { AppLogo } from "@/components/common/app-logo";
import { BackgroundPicker } from "@/components/common/color-picker";
import { IconButton } from "@/components/common/icon-button";
import { MenuLabel } from "@/components/common/menu-label";
import { showLocationReminderCap } from "@/features/reminders/reminder-editing";
import { showAppSnack } from "@/components/common/snack";
import { Button } from "@/components/ui/button";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { TooltipProvider } from "@/components/ui/tooltip";
import { useT, type Messages } from "@/lib/i18n";
import { makeNote, type NoteKind } from "@/lib/models/note";
import { convertNoteKind } from "@/lib/state/note-conversion";
import { useHasTemplates, useNotesController, useSettings, useSettingsController } from "@/lib/store";
import { LayoutTemplate } from "@/lib/theme/material-icons";
import { TRANSITION } from "@/lib/theme/motion";
import { noteColor } from "@/lib/theme/palette";
import { newId } from "@/lib/util/id";
import { FadingPattern, StateCrossFade, useFollowHeight } from "@/components/common/motion-kit";
import { droppedFile, filesWithinLimit, toggleArchive, uploadFiles } from "../note-actions";
import { PinIcon } from "../pin-icon";
import { pickFiles } from "@/lib/browser/files";
import { useBrightness } from "@/lib/theme/use-brightness";
import { QuickAddChecklist } from "./quick-add-checklist";
import { Spinner } from "../link-summary-indicator";
import { useOptionalShellDialogs } from "@/features/shell/shell-dialogs";
import { ShareDialog } from "@/features/editor/share-dialog";
import { applyMarkdownAction, changedSpan, type TextSelectionEdit } from "@/features/editor/lib/markdown-format";
import { MarkdownToolbar } from "@/features/editor/parts/markdown-toolbar";
import { Reveal } from "@/components/common/reveal";
import { tintSelection } from "@/lib/state/text-color";
import { draftHasContent, emptyDraft, type Draft } from "./draft";
import { AutoGrowArea, DraftLabelPicker, MetaChips, PendingFiles, ReminderButton } from "./quick-add-parts";

/**
 * The kinds the bar writes in place (`_kBarKinds`). Audio, trackers and
 * drawings need the full editor; the corner button beside the bar offers them.
 */
const BAR_KINDS: readonly { kind: NoteKind; icon: typeof FileText; label: (t: Messages) => string }[] = [
  { kind: "text", icon: Pencil, label: (t) => t.newNote },
  { kind: "checklist", icon: CheckSquare, label: (t) => t.newChecklist },
  { kind: "markdown", icon: MarkdownMark, label: (t) => t.newMarkdownNote },
];

const CONVERT: readonly { kind: NoteKind; label: (t: Messages) => string; icon: typeof FileText }[] = [
  { kind: "text", label: (t) => t.convertToText, icon: FileText },
  { kind: "checklist", label: (t) => t.convertToChecklist, icon: CheckSquare },
  { kind: "markdown", label: (t) => t.convertToMarkdown, icon: MarkdownMark },
];

/**
 * Inline quick add above the grid (`quick_add_bar.dart`): pick a kind and
 * compose the whole note in place. Close, a click outside and Escape all save
 * (an empty composer just collapses). Everything a note can carry is held
 * locally until the note is created, so an abandoned composer leaves nothing
 * behind and the properties ride along on the create request.
 */
export function QuickAddBar({ labelIds }: { labelIds: readonly string[] }) {
  const t = useT();
  const notes = useNotesController();
  const settings = useSettingsController();
  const defaultKind = useSettings((s) => s.defaultNoteKind);
  const hiddenKinds = useSettings((s) => s.hiddenNoteKinds);
  // The bar starts as the default kind when that kind is written in place;
  // a drawing or tracker needs the whole editor, from the corner button.
  const barKind: NoteKind = BAR_KINDS.some((k) => k.kind === defaultKind) ? defaultKind : "text";
  const palette = useSettings((s) => s.palette);
  const use24h = useSettings((s) => s.use24hTime);
  const brightness = useBrightness();
  const hasTemplates = useHasTemplates();
  const shell = useOptionalShellDialogs();
  const [draft, setDraft] = useState<Draft | null>(null);
  const [checklistFocus, setChecklistFocus] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [shareId, setShareId] = useState<string | null>(null);
  const root = useRef<HTMLDivElement | null>(null);
  const inner = useRef<HTMLDivElement | null>(null);
  useFollowHeight(root, inner);
  const titleRef = useRef<HTMLInputElement | null>(null);
  const bodyRef = useRef<HTMLTextAreaElement | null>(null);
  // A picker, menu or file dialog of ours is open: a click on it is not a click outside.
  const modalOpen = useRef(0);
  const draftRef = useRef(draft);
  useEffect(() => {
    draftRef.current = draft;
  }, [draft]);

  const addFiles = (picked: readonly File[]): void => {
    const kept = filesWithinLimit(picked);
    if (kept.length > 0) {
      setDraft((d) => (d ? { ...d, files: [...d.files, ...kept] } : d));
    }
  };

  const patch = (change: Partial<Draft>): void => setDraft((d) => (d ? { ...d, ...change } : d));

  const expand = (kind: NoteKind): void => {
    setDraft(emptyDraft(kind, labelIds));
    setChecklistFocus(false);
    requestAnimationFrame(() => titleRef.current?.focus());
  };

  /** Creates the note from the draft; null when there was nothing to keep. */
  const commit = (current: Draft): string | null => {
    if (!draftHasContent(current)) {
      return null;
    }
    const note = notes.createDraft({ kind: current.kind, labelIds: current.labelIds });
    // Properties first, while the note is still a draft: they ride on the create request.
    if (current.color !== "default") {
      notes.setColor(note.id, current.color);
    }
    if (current.pattern !== "none") {
      notes.setPattern(note.id, current.pattern);
    }
    if (current.reminder) {
      notes.setReminder(note.id, current.reminder.at, current.reminder.repeat ?? null);
    }
    if (current.pinned) {
      notes.togglePin(note.id);
    }
    if (current.kind === "checklist") {
      notes.updateNoteContent(note.id, { title: current.title, items: current.items.filter((i) => i.text.trim() !== "") });
    } else {
      notes.updateNoteContent(note.id, { title: current.title, content: current.content });
    }
    // Personal, so it goes to settings against the id the note was just given.
    if (current.place) {
      const { locationId, trigger, repeats } = current.place;
      if (settings.setLocationReminder(note.id, locationId, trigger, repeats)) {
        // A place reminder keeps even a wordless note.
        notes.finalizeNote(note.id, "keepEmpty");
      } else {
        showLocationReminderCap();
      }
    }
    if (current.files.length > 0) {
      void uploadFiles(notes, note.id, current.files);
    }
    return note.id;
  };

  const saveAndCollapse = (): void => {
    const current = draftRef.current;
    if (!current || modalOpen.current > 0) {
      return;
    }
    commit(current);
    setDraft(null);
  };

  // A click anywhere outside saves and collapses.
  useEffect(() => {
    if (!draft) {
      return;
    }
    const onDown = (event: PointerEvent): void => {
      const target = event.target as Node | null;
      if (!target || root.current?.contains(target) || modalOpen.current > 0) {
        return;
      }
      // Portalled popovers of ours count as inside.
      if (target instanceof Element && target.closest("[data-radix-popper-content-wrapper],[role=dialog]")) {
        return;
      }
      saveAndCollapse();
    };
    document.addEventListener("pointerdown", onDown, true);
    return () => document.removeEventListener("pointerdown", onDown, true);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [draft !== null]);

  // A paste of files lands on the note being composed, like a pick.
  useEffect(() => {
    if (!draft) {
      return;
    }
    const onPaste = (event: ClipboardEvent): void => {
      const files = Array.from(event.clipboardData?.files ?? []);
      if (files.length === 0 || !root.current?.contains(document.activeElement)) {
        return;
      }
      event.preventDefault();
      addFiles(files);
    };
    document.addEventListener("paste", onPaste);
    return () => document.removeEventListener("paste", onPaste);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [draft !== null]);

  const withModal = async (action: () => Promise<void>): Promise<void> => {
    modalOpen.current++;
    try {
      await action();
    } finally {
      modalOpen.current--;
    }
  };

  const tracked = (open: boolean): void => {
    modalOpen.current = Math.max(0, modalOpen.current + (open ? 1 : -1));
  };

  const pick = (accept?: string) => withModal(async () => addFiles(await pickFiles({ accept, multiple: !accept })));

  const quickImageNote = async (): Promise<void> => {
    const picked = filesWithinLimit(await pickFiles({ accept: "image/*" }));
    if (picked.length === 0) {
      return;
    }
    setUploading(true);
    try {
      const id = await notes.createNoteWithFiles(picked.map(droppedFile), labelIds);
      if (id === null) {
        showAppSnack(t.uploadImageFailed, { icon: CircleAlert, kind: "danger" });
      }
    } finally {
      setUploading(false);
    }
  };

  const share = (): void => {
    const current = draftRef.current;
    if (!current || !draftHasContent(current)) {
      showAppSnack(t.addContentBeforeSharing);
      return;
    }
    const id = commit(current);
    setDraft(null);
    setShareId(id);
  };

  const archive = (): void => {
    const current = draftRef.current;
    const id = current ? commit(current) : null;
    setDraft(null);
    const note = id ? notes.noteById(id) : null;
    if (note) {
      toggleArchive(notes, note);
    }
  };

  const convert = (target: NoteKind): void => {
    const current = draftRef.current;
    if (!current || target === current.kind) {
      return;
    }
    const converted = convertNoteKind(
      makeNote({ id: "", kind: current.kind, title: current.title, content: current.content, items: current.items }),
      target,
      newId,
    );
    patch({ kind: target, content: converted.content, items: converted.items });
    setChecklistFocus(true);
    if (target !== "checklist") {
      requestAnimationFrame(() => bodyRef.current?.focus());
    }
  };

  /** Formats the body's selection in place, keeping the caret there. */
  const editBody = (change: (edit: TextSelectionEdit) => TextSelectionEdit): void => {
    const body = bodyRef.current;
    if (!body) {
      return;
    }
    const edit = change({ text: body.value, start: body.selectionStart, end: body.selectionEnd });
    const span = changedSpan(body.value, edit.text);
    body.focus();
    body.setRangeText(span.insert, span.start, span.end, "end");
    body.setSelectionRange(edit.start, edit.end);
    patch({ content: body.value });
  };

  const fill = draft ? noteColor(draft.color, brightness, palette) : null;

  return (
    <TooltipProvider>
      <div
        ref={root}
        className="relative overflow-hidden rounded-md border border-outline-variant bg-surface shadow-raised transition-[background-color] duration-240 ease-standard"
        style={fill ? { background: fill } : undefined}
        onKeyDown={(event) => {
          if (event.key === "Escape" && draft) {
            event.stopPropagation();
            saveAndCollapse();
          }
        }}
      >
        <FadingPattern pattern={draft?.pattern ?? "none"} />
        {/* The bar unfurls into the composer: the box's height follows its content. */}
        <div ref={inner} className="relative">
          <AnimatePresence initial={false} mode="popLayout">
            {draft ? (
              <motion.div
                key="composer"
                className="relative"
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0, transition: { duration: 0 } }}
                transition={TRANSITION.base}
              >
                <div className="px-4 pt-2">
                  <div className="flex items-start gap-1">
                    <input
                      ref={titleRef}
                      value={draft.title}
                      placeholder={t.title}
                      aria-label={t.title}
                      onChange={(event) => patch({ title: event.target.value })}
                      onKeyDown={(event) => {
                        if (event.key === "Enter" || (event.key === "Tab" && !event.shiftKey && draft.kind !== "checklist")) {
                          if (draft.kind !== "checklist") {
                            event.preventDefault();
                            bodyRef.current?.focus();
                          }
                        }
                      }}
                      className="min-w-0 flex-1 bg-transparent py-2 text-base font-semibold outline-none placeholder:text-on-surface-variant"
                    />
                    <IconButton
                      label={draft.pinned ? t.unpin : t.pin}
                      size="sm"
                      icon={<PinIcon pinned={draft.pinned} />}
                      onClick={() => patch({ pinned: !draft.pinned })}
                    />
                  </div>
                  {/* Turning the draft into a checklist (or back) cross-fades the body in place. */}
                  <StateCrossFade stateKey={draft.kind === "checklist"}>
                    {draft.kind === "checklist" ? (
                      <QuickAddChecklist items={draft.items} onChange={(items) => patch({ items })} autoFocus={checklistFocus} />
                    ) : (
                      <AutoGrowArea
                        ref={bodyRef}
                        value={draft.content}
                        placeholder={draft.kind === "markdown" ? t.markdownEllipsis : t.takeANote}
                        monospace={draft.kind === "markdown"}
                        onChange={(content) => patch({ content })}
                      />
                    )}
                  </StateCrossFade>
                  <PendingFiles files={draft.files} onRemove={(file) => patch({ files: draft.files.filter((f) => f !== file) })} />
                  <AnimatePresence initial={false}>
                    {draft.reminder || draft.place || draft.labelIds.length > 0 ? (
                      <motion.div
                        key="meta"
                        initial={{ opacity: 0 }}
                        animate={{ opacity: 1 }}
                        exit={{ opacity: 0, transition: TRANSITION.fast }}
                        transition={TRANSITION.base}
                      >
                        <MetaChips
                          draft={draft}
                          use24h={use24h}
                          onClearReminder={() => patch({ reminder: null })}
                          onClearPlace={() => patch({ place: null })}
                          onRemoveLabel={(id) => patch({ labelIds: draft.labelIds.filter((l) => l !== id) })}
                        />
                      </motion.div>
                    ) : null}
                  </AnimatePresence>
                </div>
                <Reveal>
                  {draft.kind === "markdown" ? (
                    <MarkdownToolbar
                      span="fill"
                      onAction={(action) => editBody((edit) => applyMarkdownAction(edit, action))}
                      onTint={(target, tint) => editBody((edit) => tintSelection(edit, target, tint))}
                    />
                  ) : null}
                </Reveal>
                <div className="flex items-center gap-0.5 px-2 py-1">
                  <Popover onOpenChange={tracked}>
                    <PopoverTrigger asChild>
                      <IconButton label={t.noteColor} size="sm" icon={<Palette />} />
                    </PopoverTrigger>
                    <PopoverContent className="w-[332px]">
                      <BackgroundPicker
                        color={draft.color}
                        onColorChange={(color) => patch({ color })}
                        pattern={draft.pattern}
                        onPatternChange={(pattern) => patch({ pattern })}
                        brightness={brightness}
                        palette={palette}
                        title={t.noteBackground}
                      />
                    </PopoverContent>
                  </Popover>
                  <DraftLabelPicker selected={draft.labelIds} onChange={(ids) => patch({ labelIds: ids })} onOpenChange={tracked}>
                    <IconButton label={t.labels} size="sm" icon={<Tag />} />
                  </DraftLabelPicker>
                  <ReminderButton
                    value={draft.reminder}
                    place={draft.place}
                    use24h={use24h}
                    onChange={(reminder) => patch({ reminder, place: null })}
                    onPlace={(place) => patch({ place, reminder: null })}
                    onOpenChange={tracked}
                  />
                  <IconButton label={t.addImage} size="sm" icon={<ImagePlus />} onClick={() => void pick("image/*")} />
                  <IconButton label={t.attachFile} size="sm" icon={<Paperclip />} onClick={() => void pick()} />
                  <IconButton label={t.collaborators} size="sm" icon={<UserPlus />} onClick={share} />
                  <IconButton label={t.archive} size="sm" icon={<Archive />} onClick={archive} />
                  <DropdownMenu modal={false} onOpenChange={tracked}>
                    <DropdownMenuTrigger asChild>
                      <IconButton label={t.more} size="sm" icon={<EllipsisVertical />} />
                    </DropdownMenuTrigger>
                    <DropdownMenuContent align="start" className="w-60">
                      {CONVERT.filter((c) => c.kind !== draft.kind).map(({ kind, label, icon: Icon }) => (
                        <DropdownMenuItem key={kind} onSelect={() => convert(kind)}>
                          <Icon />
                          <MenuLabel label={label(t)} />
                        </DropdownMenuItem>
                      ))}
                      <DropdownMenuSeparator />
                      <DropdownMenuItem variant="destructive" onSelect={() => setDraft(null)}>
                        <Trash2 />
                        <MenuLabel label={t.discardNote} tone="destructive" />
                      </DropdownMenuItem>
                    </DropdownMenuContent>
                  </DropdownMenu>
                  <span className="flex-1" />
                  <Button variant="ghost" size="sm" onClick={saveAndCollapse}>
                    Close
                  </Button>
                </div>
              </motion.div>
            ) : (
              <motion.div
                key="bar"
                className="relative flex cursor-text items-center gap-2 py-1 pr-1 pl-3"
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0, transition: { duration: 0 } }}
                transition={TRANSITION.base}
                onClick={() => expand(barKind)}
              >
                <AppLogo size={22} />
                <span className="flex-1 text-base text-on-surface-variant">{t.takeANote}</span>
                <span className="flex items-center" onClick={(event) => event.stopPropagation()}>
                  {/* The kinds written in place the bar does not start as; the corner button holds the rest. */}
                  {BAR_KINDS.filter((k) => k.kind !== barKind && !hiddenKinds.includes(k.kind)).map(({ kind, icon: Icon, label }) => (
                    <IconButton key={kind} label={label(t)} icon={<Icon />} onClick={() => expand(kind)} />
                  ))}
                  {hasTemplates && shell ? (
                    <IconButton label={t.newFromTemplate} icon={<LayoutTemplate />} onClick={() => shell.open({ type: "templates" })} />
                  ) : null}
                  <AnimatePresence initial={false} mode="popLayout">
                    {uploading ? (
                      <motion.span
                        key="spin"
                        className="inline-flex size-9 items-center justify-center"
                        initial={{ opacity: 0, scale: 0.6 }}
                        animate={{ opacity: 1, scale: 1 }}
                        exit={{ opacity: 0, scale: 0.6 }}
                        transition={TRANSITION.fast}
                      >
                        <Spinner className="size-[18px]" />
                      </motion.span>
                    ) : (
                      <motion.span
                        key="image"
                        className="inline-flex"
                        initial={{ opacity: 0, scale: 0.6 }}
                        animate={{ opacity: 1, scale: 1 }}
                        exit={{ opacity: 0, scale: 0.6 }}
                        transition={TRANSITION.fast}
                      >
                        <IconButton label={t.newNoteWithImage} icon={<ImagePlus />} onClick={() => void quickImageNote()} />
                      </motion.span>
                    )}
                  </AnimatePresence>
                </span>
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </div>
      {shareId ? <ShareDialog noteId={shareId} open onOpenChange={(open) => !open && setShareId(null)} /> : null}
    </TooltipProvider>
  );
}
