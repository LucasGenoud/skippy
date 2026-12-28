"use client";

import { saveNoteAsTemplate } from "@/features/notes/note-actions";
import { useCallback, useEffect, useImperativeHandle, useMemo, useRef, useState, type ReactNode, type Ref } from "react";
import { cn } from "cn";
import { Reveal } from "@/components/common/reveal";
import { showAppSnack } from "@/components/common/snack";
import type { PlaceOptions, ReminderValue } from "@/components/common/reminder-picker";
import { repeatLabel } from "@/lib/models/reminder-repeat";
import { useT } from "@/lib/i18n";
import {
  audioClip,
  holdsData,
  isTranscribing,
  transcriptFailed,
  type Attachment,
  type Label,
  type Note,
  type NoteKind,
  type NotePattern,
} from "@/lib/models/note";
import {
  editedLabel,
  reminderLabel,
  useBacklinkIds,
  useIsDraft,
  useIsRewriting,
  useNote,
  useNoteAvailability,
  useNotesController,
  useNotesSelector,
  usePlaceReminder,
  useSettings,
  useSettingsController,
} from "@/lib/store";
import { navigate } from "@/lib/router";
import { Drawing } from "@/lib/state/drawing";
import { inlineImageToken, looseAttachments, placeAsParagraph } from "@/lib/state/inline-images";
import { Tracker } from "@/lib/state/tracker";
import { linkPreviewUrls, noteLinkText } from "@/lib/state/note-preview-links";
import { findNoteLinks, noteLinkTitle } from "@/lib/state/note-links";
import { tintSelection, type TextTint, type TintTarget } from "@/lib/state/text-color";
import { setNotePlaceReminder, setNoteTimeReminder } from "@/features/reminders/reminder-editing";
import { DURATION } from "@/lib/theme/motion";
import { LinkSummaryIndicator } from "@/features/notes/link-summary-indicator";
import { StateCrossFade } from "@/components/common/motion-kit";
import { useBrightness } from "@/lib/theme/use-brightness";
import { dragHasFiles } from "@/lib/browser/data-transfer";
import { ChecklistEditor } from "./checklist/checklist-editor";
import { DrawingCanvas } from "./drawing/drawing-canvas";
import { TrackerEditor } from "./tracker/tracker-editor";
import { useChecklistEditing } from "./hooks/use-checklist-editing";
import { readyToShare, useEditorActions } from "./hooks/use-editor-actions";
import { useEditorHistory } from "./hooks/use-editor-history";
import { useEditorUploads } from "./hooks/use-editor-uploads";
import { useFindInNote } from "./hooks/use-find-in-note";
import { useLinkSummaries } from "./hooks/use-link-summaries";
import { useNoteLinkPicker } from "./hooks/use-note-link-picker";
import { applyMarkdownAction, changedSpan, setTaskLine, type MarkdownAction, type TextSelectionEdit } from "./lib/markdown-format";
import { AudioContent } from "./parts/audio-content";
import { AttachmentTiles } from "./parts/attachments";
import { BodyField, type BodyFieldHandle } from "./parts/body-field";
import { BottomBar } from "./parts/bottom-bar";
import { TemplateBanner } from "./parts/template-banner";
import { EditorDropZone, UploadProgress } from "./parts/editor-overlays";
import { GrowingTextarea, syncGrow } from "./parts/growing-textarea";
import { MarkdownPreview } from "./parts/markdown-preview";
import { MarkdownToolbar } from "./parts/markdown-toolbar";
import { AssigneeButton } from "./parts/assignee-button";
import { AssigneeSurface } from "@/features/notes/assignee";
import { MoveNoteDialog, type NoteMoveTarget } from "./parts/move-note-dialog";
import { NO_NOTE_ACTIONS, NoteActionsButton } from "./parts/note-actions-button";
import { useNoteHints } from "@/features/notes/menu/note-hints";
import { useOptionalShellDialogs } from "@/features/shell/shell-dialogs";
import { LinkPreviews, MetaChips } from "./parts/note-extras";
import { NoteLinkPicker, NoteLinksSection, type LinkedNoteRef } from "./parts/note-links";
import { RewriteInstructionDialog } from "./parts/rewrite-instruction-dialog";
import { TopBar } from "./parts/top-bar";
import { ShareDialog } from "./share-dialog";

// Everything inside the editor's surface (`_EditorScreenState`): the fields,
// the session's undo history, and every action on the note. Keystrokes stay
// here: the fields are uncontrolled, and each edit goes to the store at the
// typing pace, which throttles notifications so the grid never re-renders per
// key (the open card is frozen anyway).
//
// The first frame is kept light: what is off screen or not needed yet (the
// rest of a long checklist or markdown note, links, dialogs)
// is built once the open morph has settled.

/** Settles the editor if the shell never reports the morph finished. */
const SETTLE_FALLBACK_MS = DURATION.slow * 2;

/** Imperative hooks the surrounding shell needs. */
export interface EditorBodyHandle {
  /** Escape was pressed: true when something inside took it. */
  escape(): boolean;
  /** Ctrl/Cmd shortcuts: true when handled. */
  shortcut(event: globalThis.KeyboardEvent): boolean;
  /** The open animation has finished. */
  opened(): void;
}

function labelsEqual(a: readonly Label[], b: readonly Label[]): boolean {
  return a.length === b.length && a.every((l, i) => l === b[i]);
}

/** The notes [note] links to, each once, with its live title where it is reachable. */
function outgoingLinks(note: Note, liveTitle: (id: string) => string | null): LinkedNoteRef[] {
  const out: LinkedNoteRef[] = [];
  const seen = new Set<string>([note.id]);
  for (const link of findNoteLinks(note.content)) {
    if (seen.has(link.noteId)) {
      continue;
    }
    seen.add(link.noteId);
    const live = liveTitle(link.noteId);
    out.push({ id: link.noteId, title: live ?? link.title, reachable: live !== null });
  }
  return out;
}

/** Labels on note [noteId], by name. */
function useNoteLabels(noteId: string): readonly Label[] {
  return useNotesSelector(
    (s) => {
      const n = s.notes[noteId];
      if (!n) {
        return [];
      }
      return s.labels.filter((l) => n.labelIds.includes(l.id)).sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
    },
    labelsEqual,
    [noteId],
  );
}

/** False until the open morph has settled (or a fallback timer says it must have). */
function useSettled(): [boolean, () => void] {
  const [settled, setSettled] = useState(false);
  useEffect(() => {
    if (settled) {
      return;
    }
    const timer = setTimeout(() => setSettled(true), SETTLE_FALLBACK_MS);
    return () => clearTimeout(timer);
  }, [settled]);
  return [settled, () => setSettled(true)];
}

export function EditorBody({
  noteId,
  wide,
  fullScreen,
  onToggleFullScreen,
  onClose,
  handleRef,
  edgeGesture,
}: {
  noteId: string;
  wide: boolean;
  /** Whether the wide editor fills the window; null where it always does. */
  fullScreen: boolean | null;
  onToggleFullScreen(): void;
  onClose(): void;
  handleRef: Ref<EditorBodyHandle>;
  edgeGesture: ReactNode;
}) {
  const t = useT();
  const notes = useNotesController();
  const settingsStore = useSettingsController();
  const note = useNote(noteId);
  const can = useNoteAvailability(noteId);
  const rewriting = useIsRewriting(noteId);
  const isDraft = useIsDraft(noteId);
  const use24h = useSettings((s) => s.use24hTime);
  const showCheckedItems = useSettings((s) => s.showCheckedItems);
  const palette = useSettings((s) => s.palette);
  const places = useSettings((s) => s.savedLocations);
  const { reminder: place, location: placeLocation } = usePlaceReminder(noteId);
  const brightness = useBrightness();
  const backlinkIds = useBacklinkIds(noteId);
  const transcriptionCapable = useSettings((s) => s.audioTranscriptionCapable);
  const labels = useNoteLabels(noteId);

  const title = useRef<HTMLTextAreaElement>(null);
  const body = useRef<BodyFieldHandle>(null);
  // Two body fields overlap while one cross-fades into the other; the one
  // leaving must not clear the handle of the one that replaced it.
  const bindBody = useCallback((handle: BodyFieldHandle | null) => {
    if (!handle) {
      return;
    }
    body.current = handle;
    return () => {
      if (body.current === handle) {
        body.current = null;
      }
    };
  }, []);
  const imageInput = useRef<HTMLInputElement>(null);
  const fileInput = useRef<HTMLInputElement>(null);
  const startedNew = useRef(isDraft);
  // Existing markdown opens rendered; a new markdown draft opens as source.
  const [preview, setPreview] = useState(() => note?.kind === "markdown" && !isDraft);
  const [bodyFocused, setBodyFocused] = useState(false);
  const [composerFocus, setComposerFocus] = useState(0);
  const [shareOpen, setShareOpen] = useState(false);
  // Dialogs mount when first opened and stay, so their exit still animates.
  const [shareMounted, setShareMounted] = useState(false);
  const [moveTab, setMoveTab] = useState<NoteMoveTarget | null>(null);
  const [customRewrite, setCustomRewrite] = useState(false);
  const [assigning, setAssigning] = useState(false);
  const [dropping, setDropping] = useState(false);
  // The open morph has finished: what the first frame left out is built now.
  const [settled, settle] = useSettled();

  const kind: NoteKind = note?.kind ?? "text";
  const trashed = note?.trashed ?? false;
  const readOnly = trashed || rewriting;
  const latestNote = (): Note | null => notes.noteById(noteId);

  const history = useEditorHistory(noteId, { title, body });
  const { record } = history;
  const find = useFindInNote(note);
  const links = useNoteLinkPicker(noteId, body, !readOnly);
  const checklist = useChecklistEditing(noteId, record);
  const actions = useEditorActions(noteId, { onClose, history, onConverted: () => setPreview(false) });
  const hints = useNoteHints(noteId, actions.moveTargets);
  const dialogs = useOptionalShellDialogs();

  /** Writes [content] as the note's text and the field's, recorded as one edit. */
  const writeBody = (content: string, caret?: number | "end"): void => {
    body.current?.setText(content, caret);
    notes.updateNoteContent(noteId, { content });
    record("discrete");
  };

  const summaries = useLinkSummaries(noteId, (summary) => {
    const current = (body.current?.getText() ?? latestNote()?.content ?? "").trimEnd();
    writeBody(current === "" ? summary : `${current}\n\n${summary}`, "end");
  });

  const uploads = useEditorUploads(noteId, {
    acceptsPaste: can.canUseAsNote,
    // Writes the picture into the markdown at the caret, on its own line.
    placeInline: (attachment) => {
      const field = body.current;
      const focused = field !== null && document.activeElement === field.element();
      const text = field?.getText() ?? latestNote()?.content ?? "";
      const placed = placeAsParagraph(text, focused ? field.selection().start : -1, inlineImageToken(attachment.id));
      writeBody(placed.text, placed.caret);
    },
  });

  // -- text fields ----------------------------------------------------------------

  const onTitleInput = (value: string): void => {
    const current = latestNote();
    if (history.isRestoring() || !current || current.title === value) {
      return;
    }
    notes.updateNoteContent(noteId, { title: value, pace: "typing" });
    record("typing");
  };

  const onBodyText = (value: string): void => {
    const current = latestNote();
    if (history.isRestoring() || !current || current.kind === "checklist" || current.content === value) {
      return;
    }
    notes.updateNoteContent(noteId, { content: value, pace: "typing" });
    record("typing");
  };

  // Edits from elsewhere (another device, a version restore, a rewrite) reach
  // a field only while the caret is away from it.
  const noteTitle = note?.title;
  const noteContent = note?.content;
  useEffect(() => {
    const el = title.current;
    if (el && noteTitle !== undefined && document.activeElement !== el && el.value !== noteTitle) {
      el.value = noteTitle;
      syncGrow(el);
    }
  }, [noteTitle]);
  useEffect(() => {
    const field = body.current;
    if (!field || noteContent === undefined || document.activeElement === field.element()) {
      return;
    }
    if (field.getText() !== noteContent) {
      field.setText(noteContent);
    }
  }, [noteContent]);

  // Drawings and trackers are their content, read back as it changes.
  const drawing = useMemo(() => (kind === "drawing" ? Drawing.parse(noteContent ?? "") : Drawing.empty), [kind, noteContent]);
  const tracker = useMemo(() => (kind === "tracker" ? Tracker.parse(noteContent ?? "") : Tracker.empty), [kind, noteContent]);

  // -- markdown ---------------------------------------------------------------------

  const editSelection = (change: (edit: TextSelectionEdit) => TextSelectionEdit): void => {
    const field = body.current;
    if (!field) {
      return;
    }
    const sel = field.selection();
    const text = field.getText();
    const edit = change({ text, start: sel.start, end: sel.end });
    const span = changedSpan(text, edit.text);
    field.replaceRange(span.start, span.end, span.insert, { start: edit.start, end: edit.end });
  };

  const formatMarkdown = (action: MarkdownAction): void => editSelection((edit) => applyMarkdownAction(edit, action));
  const tintText = (target: TintTarget, tint: TextTint | null): void => editSelection((edit) => tintSelection(edit, target, tint));

  const setMarkdownPreview = (next: boolean): void => {
    setPreview(next);
    if (!next) {
      requestAnimationFrame(() => body.current?.focus());
    }
  };

  const toggleTask = (lineIndex: number, done: boolean): void => {
    const current = latestNote();
    if (current && !trashed) {
      writeBody(setTaskLine(current.content, lineIndex, done));
    }
  };

  // -- reminders and sharing ------------------------------------------------------------

  const setReminder = (value: ReminderValue | null): void => setNoteTimeReminder(notes, settingsStore, noteId, value);
  const placeOptions: PlaceOptions = {
    places,
    place,
    onPlace: (choice) => void setNotePlaceReminder(notes, settingsStore, noteId, choice),
  };

  const share = (): void => {
    if (readyToShare(latestNote(), t.addContentBeforeSharing)) {
      setShareMounted(true);
      setShareOpen(true);
    }
  };

  // -- the shell's hooks ----------------------------------------------------------------

  useImperativeHandle(handleRef, () => ({
    escape() {
      if (links.query !== null) {
        links.dismiss();
        return true;
      }
      if (find.finding) {
        find.close();
        return true;
      }
      return false;
    },
    shortcut(event) {
      const mod = event.metaKey || event.ctrlKey;
      if (!mod || event.altKey) {
        return false;
      }
      const key = event.key.toLowerCase();
      if (key === "f") {
        find.open();
        return true;
      }
      const inFind = event.target instanceof HTMLElement && event.target.hasAttribute("data-find-field");
      if (inFind || trashed) {
        return false;
      }
      if (key === "z" && !event.shiftKey) {
        history.undo();
        return true;
      }
      if ((key === "z" && event.shiftKey) || (key === "y" && event.ctrlKey)) {
        history.redo();
        return true;
      }
      return false;
    },
    opened() {
      settle();
      // A brand-new note opens on its title, once the morph has settled.
      if (startedNew.current && !trashed) {
        title.current?.focus();
      }
    },
  }));

  if (!note) {
    return null;
  }

  const outgoing = outgoingLinks(note, (id) => notes.linkTitleFor(id));
  const incoming: LinkedNoteRef[] = backlinkIds
    .map((id) => notes.noteById(id))
    .filter((n): n is Note => n !== null)
    .map((n) => ({ id: n.id, title: noteLinkTitle(n), reachable: true }));
  const clip = audioClip(note);
  const transcribe = !trashed && can.canEdit && clip !== null && !isTranscribing(note) && transcriptionCapable ? () => notes.retranscribe(noteId) : undefined;
  // In the first frame, as on the card it opens from: arriving after the morph reads as a second step.
  const urls = linkPreviewUrls(noteLinkText(note));
  const reminder: ReminderValue | null = note.reminderAt ? { at: note.reminderAt, repeat: note.reminderRepeat ?? undefined } : null;
  const reminderText = note.reminderAt
    ? `${reminderLabel(note.reminderAt, settingsStore.state)}${note.reminderRepeat ? ` · ${repeatLabel(note.reminderRepeat)}` : ""}`
    : "";
  const formatBar = kind === "markdown" && bodyFocused && !preview && !find.finding && !trashed;
  const findQueryLive = find.finding ? find.query : "";
  const dataKind = holdsData(kind);
  const urlOf = (a: Attachment): string => notes.fileUrl(a);
  const editable = !readOnly && can.canEdit;

  const tapBelow = (): void => {
    if (readOnly) {
      return;
    }
    if (kind === "checklist") {
      setComposerFocus((n) => n + 1);
    } else if (kind === "text" || (kind === "markdown" && !preview)) {
      body.current?.focus("end");
    }
  };

  const bodyField = (markdown: boolean) => (
    <BodyField
      key={markdown ? "markdown" : "text"}
      ref={bindBody}
      initialText={note.content}
      markdown={markdown}
      readOnly={readOnly}
      placeholder={t.shareTargetNote}
      findQuery={findQueryLive}
      currentMatch={find.finding ? find.index : -1}
      onTextChange={onBodyText}
      onLinkQuery={links.onQuery}
      onFocusChange={setBodyFocused}
      onKeyDown={links.onKeyDown}
      onReadOnlyTap={() => trashed && showAppSnack(t.cantEditInTrash)}
    />
  );

  const writeContent = (encoded: string): void => {
    notes.updateNoteContent(noteId, { content: encoded });
    record("discrete");
  };

  let content;
  if (kind === "audio") {
    content = (
      <AudioContent noteId={noteId} attachmentId={clip?.id ?? null} transcribing={isTranscribing(note)} failed={transcriptFailed(note)} onRetry={transcribe}>
        {bodyField(false)}
      </AudioContent>
    );
  } else if (kind === "checklist") {
    content = (
      <ChecklistEditor
        items={note.items}
        reminders={note.itemReminders}
        readOnly={readOnly}
        findQuery={findQueryLive}
        currentMatchId={find.currentRowId}
        use24h={use24h}
        composerFocus={composerFocus}
        extent={settled ? "full" : "windowed"}
        suggestionsFor={(q, exclude) => notes.suggestionsFor(noteId, q, exclude)}
        latestText={(id) => latestNote()?.items.find((i) => i.id === id)?.text ?? null}
        onToggle={checklist.toggle}
        onItemText={checklist.text}
        onRemove={checklist.remove}
        onClearChecked={checklist.clearChecked}
        onAdd={checklist.add}
        onInsertAfter={checklist.insertAfter}
        onReplace={checklist.replace}
        onIndent={checklist.indent}
        onSetReminder={(itemId, value) => notes.setItemReminder(noteId, itemId, value?.at ?? null, value?.repeat ?? null)}
        showChecked={showCheckedItems}
        onShowCheckedChange={(shown) => settingsStore.setShowCheckedItems(shown)}
      />
    );
  } else if (kind === "drawing") {
    content = (
      <div className="py-3">
        <DrawingCanvas drawing={drawing} onChange={editable ? (next) => writeContent(next.encode()) : null} />
      </div>
    );
  } else if (kind === "tracker") {
    content = (
      <div className="py-3">
        <TrackerEditor tracker={tracker} today={new Date()} onChange={editable ? (next) => writeContent(next.encode()) : null} />
      </div>
    );
  } else if (kind === "markdown" && preview) {
    content = (
      <div
        className="min-h-32 cursor-text py-3"
        onClick={(event) => {
          // A tap on the rendered text goes back to its source; links, boxes and pictures keep theirs.
          const target = event.target as HTMLElement;
          if (!trashed && !target.closest("a, button, input, pre, code, img") && !window.getSelection()?.toString()) {
            setMarkdownPreview(false);
          }
        }}
      >
        <MarkdownPreview
          source={note.content}
          extent={settled ? "full" : "head"}
          attachments={note.attachments}
          urlOf={urlOf}
          onToggleTask={trashed ? undefined : toggleTask}
        />
      </div>
    );
  } else {
    content = bodyField(kind === "markdown");
  }

  const onFiles = (list: FileList | null, failure: string): void => {
    if (list && list.length > 0) {
      void uploads.upload(Array.from(list), failure);
    }
  };

  const actionsMenu = (
    <NoteActionsButton
      {...NO_NOTE_ACTIONS}
      kind={kind}
      title={note.title}
      isOwner={can.isOwner}
      archived={note.archived}
      rewriting={rewriting}
      gridSpan={note.gridSpan}
      rewriteTasks={can.rewriteTasks}
      moveTargets={actions.moveTargets}
      labelsHint={hints.labels}
      placeHint={hints.place}
      labelsNoteIds={can.canEdit ? [noteId] : null}
      assigneeHint={note.assignee?.name ?? null}
      onAssign={can.canAssign ? () => setAssigning(true) : null}
      onManageLabels={dialogs ? () => dialogs.open({ type: "labels" }) : null}
      onFind={dataKind ? null : find.open}
      onCopy={can.canCopy ? actions.copyText : null}
      onShare={can.canUseAsNote ? share : null}
      onArchive={!trashed && can.canArchive ? actions.archive : null}
      onDelete={can.canTrash ? actions.moveToTrash : null}
      onTranscribe={transcribe ?? null}
      onMove={actions.moveTargets.length > 0 ? setMoveTab : null}
      onHistory={can.canShowHistory ? () => navigate({ name: "history", noteId }) : null}
      onDuplicate={can.canDuplicate ? actions.duplicate : null}
      onSaveAsTemplate={can.canSaveAsTemplate ? () => saveNoteAsTemplate(notes, noteId) : null}
      onConvert={can.canEdit ? actions.convert : null}
      onRewrite={can.canRewrite ? actions.rewrite : null}
      onCustomRewrite={can.canRewrite ? () => setCustomRewrite(true) : null}
      onGridSpan={can.canSetGridSpan ? (span) => notes.setGridSpan(noteId, span) : null}
    />
  );

  return (
    <div
      className="relative flex min-h-0 flex-1 flex-col"
      onDragOver={(event) => {
        if (!can.canUseAsNote || !dragHasFiles(event.dataTransfer)) {
          return;
        }
        event.preventDefault();
        event.stopPropagation();
        setDropping(true);
      }}
      onDragLeave={(event) => {
        if (!event.currentTarget.contains(event.relatedTarget as Node | null)) {
          setDropping(false);
        }
      }}
      onDrop={(event) => {
        if (!can.canUseAsNote || event.dataTransfer.files.length === 0) {
          return;
        }
        event.preventDefault();
        event.stopPropagation();
        event.nativeEvent.stopImmediatePropagation();
        setDropping(false);
        onFiles(event.dataTransfer.files, t.dropUploadFailed);
      }}
    >
      <div className="[opacity:var(--editor-chrome-opacity,1)]">
        <TopBar
          wide={wide}
          onClose={onClose}
          trashed={trashed}
          pinned={note.pinned}
          finding={find.finding}
          findQuery={find.query}
          matchCount={find.count}
          onFindQuery={find.setQuery}
          onFindStep={find.step}
          onCloseFind={find.close}
          preview={kind === "markdown" ? preview : null}
          onTogglePreview={() => setMarkdownPreview(!preview)}
          onTogglePin={() => notes.togglePin(noteId)}
          onRestore={actions.restore}
          onDeleteForever={actions.deleteForever}
          fullScreen={fullScreen}
          onToggleFullScreen={onToggleFullScreen}
          assignee={can.canAssign ? <AssigneeButton noteId={noteId} person={note.assignee} /> : null}
          actions={actionsMenu}
        />
      </div>

      <div className="relative flex min-h-0 flex-1 flex-col">
        <div className="flex min-h-0 flex-1 flex-col overflow-y-auto overscroll-contain">
          <div className="mx-auto flex w-full max-w-[680px] flex-col px-6 pt-2">
            {note.isTemplate ? <TemplateBanner onUse={can.canStartNote ? actions.startNote : null} /> : null}
            <GrowingTextarea
              ref={title}
              defaultValue={note.title}
              readOnly={readOnly}
              placeholder={t.title}
              aria-label={t.title}
              autoCapitalize="sentences"
              enterKeyHint="next"
              boxClassName="py-2 text-2xl leading-8 font-semibold"
              className="text-on-surface placeholder:text-on-surface-variant/70"
              onInput={(e) => onTitleInput(e.currentTarget.value)}
              onPointerDown={() => trashed && showAppSnack(t.cantEditInTrash)}
              onKeyDown={(e) => {
                if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing) {
                  // Enter moves on to the body.
                  e.preventDefault();
                  tapBelow();
                }
              }}
            />
            {/* A new kind, or markdown's source and preview, cross-fade in place. */}
            <StateCrossFade stateKey={kind === "markdown" ? `markdown-${preview}` : kind}>{content}</StateCrossFade>
            <Reveal>
              {note.summarizingLinks ? (
                <div className="pt-3">
                  <LinkSummaryIndicator onCancel={() => void notes.cancelLinkSummaries(noteId)} />
                </div>
              ) : null}
            </Reveal>
            <div className="pt-2">
              <AttachmentTiles
                attachments={looseAttachments(kind, note.content, note.attachments)}
                uploading={uploads.pending}
                urlOf={urlOf}
                onRemove={trashed ? null : (a) => notes.removeAttachment(noteId, a.id)}
              />
            </div>
            <Reveal>
              {reminder || (place && placeLocation) || labels.length > 0 ? (
                <MetaChips
                  noteId={noteId}
                  reminder={reminder}
                  reminderText={reminderText}
                  labels={labels}
                  readOnly={trashed}
                  use24h={use24h}
                  onReminder={setReminder}
                  placeOptions={placeOptions}
                  placeLocation={placeLocation}
                  onRemovePlace={() => settingsStore.removeLocationReminder(noteId)}
                  onRemoveLabel={(labelId) => notes.toggleLabelOnNote(noteId, labelId)}
                />
              ) : null}
            </Reveal>
            <Reveal>
              {settled && (outgoing.length > 0 || incoming.length > 0) ? (
                <NoteLinksSection outgoing={outgoing} incoming={incoming} onOpen={(id) => navigate({ name: "note", noteId: id })} />
              ) : null}
            </Reveal>
            <Reveal>
              {urls.length > 0 ? (
                <LinkPreviews
                  noteId={noteId}
                  urls={urls}
                  summarizing={summaries.running}
                  onSummarize={can.canSummarizeLinks ? summaries.start : null}
                  onStopSummarize={summaries.stop}
                />
              ) : null}
            </Reveal>
            {/* A tap under the note carries on writing at its end, like a sheet of paper. */}
            <div aria-hidden className={cn("min-h-12 flex-1", !readOnly && !dataKind && "cursor-text")} onClick={tapBelow} />
          </div>
        </div>
        {edgeGesture}
      </div>

      <Reveal>
        {links.query !== null && !trashed ? (
          <NoteLinkPicker notes={links.candidates} query={links.query} active={links.active} onPick={links.pick} onHover={links.setActive} />
        ) : null}
      </Reveal>
      {/* The formatting tray rises out of the bottom bar while markdown source has the caret. */}
      <Reveal>{formatBar ? <MarkdownToolbar span={fullScreen === true ? "hug" : "fill"} onAction={formatMarkdown} onTint={tintText} /> : null}</Reveal>
      <UploadProgress visible={uploads.busy} />
      <div className={cn("[opacity:var(--editor-chrome-opacity,1)]", !wide && "border-t border-hairline")}>
        <BottomBar
          noteId={noteId}
          trashed={trashed}
          purpose={note.isTemplate ? "template" : "note"}
          wide={wide}
          editedStamp={t.editedStamp(editedLabel(note.updatedAt, settingsStore.state))}
          color={note.color}
          pattern={note.pattern}
          brightness={brightness}
          palette={palette}
          onColor={(key) => notes.setColor(noteId, key)}
          onPattern={(pattern: NotePattern) => notes.setPattern(noteId, pattern)}
          reminder={reminder}
          use24h={use24h}
          onReminder={setReminder}
          placeOptions={placeOptions}
          onImage={trashed ? null : () => imageInput.current?.click()}
          onAttach={trashed ? null : () => fileInput.current?.click()}
          onUndo={!trashed && history.canUndo ? history.undo : null}
          onRedo={!trashed && history.canRedo ? history.redo : null}
        />
      </div>
      <input
        ref={imageInput}
        type="file"
        accept="image/*"
        hidden
        onChange={(e) => {
          onFiles(e.currentTarget.files, t.uploadImageFailed);
          e.currentTarget.value = "";
        }}
      />
      <input
        ref={fileInput}
        type="file"
        multiple
        hidden
        onChange={(e) => {
          onFiles(e.currentTarget.files, t.uploadFileFailed);
          e.currentTarget.value = "";
        }}
      />

      <EditorDropZone visible={dropping} />

      {shareMounted ? <ShareDialog noteId={noteId} open={shareOpen} onOpenChange={setShareOpen} /> : null}
      <MoveNoteDialog noteId={noteId} targets={actions.moveTargets} initial={moveTab} onOpenChange={(open) => !open && setMoveTab(null)} />
      <AssigneeSurface noteIds={[noteId]} open={assigning} onOpenChange={setAssigning} />
      <RewriteInstructionDialog open={customRewrite} onOpenChange={setCustomRewrite} onRewrite={actions.rewrite} />
    </div>
  );
}
