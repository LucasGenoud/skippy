"use client";

import { useRef, useState, type ReactNode } from "react";
import {
  Archive,
  ArchiveRestore,
  Braces,
  Columns3,
  Copy,
  CopyPlus,
  EllipsisVertical,
  Folder,
  FolderInput,
  History,
  Kanban,
  ListChecks,
  NotebookPen,
  Repeat,
  RotateCcw,
  Search,
  Text,
  Trash2,
  UserPlus,
  WandSparkles,
  X,
} from "@/lib/theme/material-icons";

import { IconButton } from "@/components/common/icon-button";
import { MenuLabel } from "@/components/common/menu-label";
import { showAppSnack } from "@/components/common/snack";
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
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuSeparator,
  DropdownMenuSub,
  DropdownMenuSubContent,
  DropdownMenuSubTrigger,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import {
  ContextMenu,
  ContextMenuContent,
  ContextMenuItem,
  ContextMenuRadioGroup,
  ContextMenuRadioItem,
  ContextMenuSeparator,
  ContextMenuSub,
  ContextMenuSubContent,
  ContextMenuSubTrigger,
  ContextMenuTrigger,
} from "@/components/ui/context-menu";
import { isNoteEmpty, type NoteKind, type NoteRewriteTask } from "@/lib/models/note";
import { closeTo, navigate } from "@/lib/router";
import { useIsRewriting, useNote, useNoteAvailability, useNotesController, useStagesForNote, useWorkspace, useWorkspaces } from "@/lib/store";
import { useT, type Messages } from "@/lib/i18n";
import { LabelIcon } from "@/lib/theme/label-style";

import { copyNoteText, duplicateNote, rewriteWithAi, trashNote } from "./note-actions";
import { ShareDialog } from "@/features/editor/share-dialog";
import { RewriteInstructionDialog } from "@/features/editor/parts/rewrite-instruction-dialog";

// Everything you do *to* a note, flat and split by intent (`note_card/actions.dart`
// menu, `editor/note_actions_button.dart`, `note_actions.dart`, gated by
// `note_availability`). Families that would add several near-identical rows
// (AI rewrites, conversions, card width, destinations) are one submenu each.

const KIND_TARGETS: readonly { kind: NoteKind; label: (t: Messages) => string; icon: typeof Text }[] = [
  { kind: "text", label: (t) => t.settingsKindText, icon: Text },
  { kind: "checklist", label: (t) => t.kindChecklist, icon: ListChecks },
  { kind: "markdown", label: (t) => t.kindMarkdown, icon: Braces },
];

const GRID_SPANS = [1, 2, 3] as const;

type Dialog = "share" | "deleteForever" | "rewrite" | null;
type Placement = "board" | "collection";

/**
 * The menu's rows are the same whether they drop down from the "more" button
 * or open at the pointer on a right-click; only the primitives differ.
 */
interface MenuKit {
  readonly Item: typeof DropdownMenuItem;
  readonly Sub: typeof DropdownMenuSub;
  readonly SubTrigger: typeof DropdownMenuSubTrigger;
  readonly SubContent: typeof DropdownMenuSubContent;
  readonly RadioGroup: typeof DropdownMenuRadioGroup;
  readonly RadioItem: typeof DropdownMenuRadioItem;
  readonly Separator: typeof DropdownMenuSeparator;
}

const DROPDOWN_KIT: MenuKit = {
  Item: DropdownMenuItem,
  Sub: DropdownMenuSub,
  SubTrigger: DropdownMenuSubTrigger,
  SubContent: DropdownMenuSubContent,
  RadioGroup: DropdownMenuRadioGroup,
  RadioItem: DropdownMenuRadioItem,
  Separator: DropdownMenuSeparator,
};

// The context-menu primitives take the same props as their dropdown twins.
const CONTEXT_KIT: MenuKit = {
  Item: ContextMenuItem as unknown as typeof DropdownMenuItem,
  Sub: ContextMenuSub as unknown as typeof DropdownMenuSub,
  SubTrigger: ContextMenuSubTrigger as unknown as typeof DropdownMenuSubTrigger,
  SubContent: ContextMenuSubContent as unknown as typeof DropdownMenuSubContent,
  RadioGroup: ContextMenuRadioGroup as unknown as typeof DropdownMenuRadioGroup,
  RadioItem: ContextMenuRadioItem as unknown as typeof DropdownMenuRadioItem,
  Separator: ContextMenuSeparator as unknown as typeof DropdownMenuSeparator,
};

export interface NoteActionsMenuProps {
  noteId: string;
  surface: "card" | "editor";
  placement?: Placement;
  /** A custom trigger; defaults to a "more" icon button. */
  children?: ReactNode;
  /** Tells the card its menu is open, so its hover row stays while the pointer is on the menu. */
  onOpenChange?(open: boolean): void;
  /** Editor: closes it after archive, trash or delete. Defaults to closing the note route. */
  onClose?(): void;
  /** Editor: converts the open draft itself (it holds the text being typed). */
  onConvert?(kind: NoteKind): void;
  /** Editor: rewrites the open draft; the card rewrites the stored note. */
  onRewrite?(task: NoteRewriteTask): void;
  /** Editor: opens find-in-note. */
  onFind?(): void;
  /** Editor: archives or unarchives and closes, as the editor does it. */
  onArchive?(): void;
  /** Editor: shares the open draft. */
  onShare?(): void;
}

export function NoteActionsMenu(props: NoteActionsMenuProps) {
  return <NoteMenu {...props} variant="dropdown" />;
}

/**
 * Right-click on a card opens the same actions at the pointer. The rows (and
 * their store subscriptions) are only built once the menu first opens, so a
 * grid of cards pays for one trigger each. Touch keeps its long press for
 * selection, so the menu is off there.
 */
export function NoteContextMenu({
  noteId,
  placement,
  disabled,
  onOpenChange,
  children,
}: {
  noteId: string;
  placement: Placement;
  disabled?: boolean;
  onOpenChange?(open: boolean): void;
  children: ReactNode;
}) {
  const [built, setBuilt] = useState(false);
  return (
    <ContextMenu
      modal={false}
      onOpenChange={(open) => {
        if (open) {
          setBuilt(true);
        }
        onOpenChange?.(open);
      }}
    >
      <ContextMenuTrigger asChild disabled={disabled}>
        {children}
      </ContextMenuTrigger>
      {built ? <NoteMenu noteId={noteId} surface="card" placement={placement} variant="context" /> : null}
    </ContextMenu>
  );
}

function NoteMenu({ noteId, surface, placement, children, onOpenChange, onClose, onConvert, onRewrite, onFind, onArchive, onShare, variant }: NoteActionsMenuProps & { variant: "dropdown" | "context" }) {
  const t = useT();
  const notes = useNotesController();
  const note = useNote(noteId);
  const can = useNoteAvailability(noteId);
  const rewriting = useIsRewriting(noteId);
  const workspace = useWorkspace(note?.workspaceId);
  const workspaces = useWorkspaces();
  const stages = useStagesForNote(noteId);
  const [dialog, setDialog] = useState<Dialog>(null);
  // An action that opens something else once the menu has finished closing.
  const afterClose = useRef<(() => void) | null>(null);

  if (!note) {
    return children && variant === "dropdown" ? <>{children}</> : null;
  }
  const M = variant === "dropdown" ? DROPDOWN_KIT : CONTEXT_KIT;

  const editor = surface === "editor";
  const close = (): void => (onClose ? onClose() : closeTo());
  /** Runs [action] once the menu has finished closing, so a dialog never opens under it. */
  const queue = (action: () => void): void => {
    afterClose.current = action;
  };


  const trash = (): void => {
    trashNote(notes, note.id);
    if (editor) {
      close();
    }
  };

  const share = (): void => {
    if (isNoteEmpty(note)) {
      showAppSnack(t.addContentBeforeSharing);
      return;
    }
    setDialog("share");
  };

  const restore = (collectionId?: string): void => {
    notes.restoreFromTrash(note.id, collectionId);
    showAppSnack(t.noteRestored, { icon: RotateCcw, undo: () => notes.moveToTrash(note.id) });
  };

  const moveToWorkspace = (targetId: string): void => {
    if (targetId === note.workspaceId) {
      return;
    }
    const dropped = note.labelIds.filter((id) => notes.labelById(id)?.workspaceId !== targetId).length;
    notes.moveNoteToWorkspace(note.id, targetId);
    if (dropped > 0) {
      showAppSnack(t.labelsDroppedOnMove(dropped), { kind: "warning" });
    }
  };

  const convert = (kind: NoteKind): void => (onConvert ? onConvert(kind) : notes.convertKind(note.id, kind));
  const rewrite = (task: NoteRewriteTask): void => (onRewrite ? onRewrite(task) : void rewriteWithAi(notes, note.id, task));
  const rewriteTasks = can.canRewrite && (!editor || onRewrite) ? can.rewriteTasks : [];
  // The editor's list explains each row (`NoteActionsButton`); the card's is a short, plain menu.
  const hint = (text: string): string | undefined => (editor ? text : undefined);

  const collections = workspace?.collections ?? [];
  const collectionLive = collections.some((c) => c.id === note.collectionId);
  const boardShortcut = placement === "board" || editor;
  const filedOnBoard = collections.some((c) => c.id === note.collectionId && c.layout === "board");
  const columnMenu = can.canMoveToStage && (boardShortcut || filedOnBoard) ? (
    <M.Sub>
      <M.SubTrigger>
        <Kanban />
        <MenuLabel label={t.moveToColumn} hint={hint(t.moveStageHint)} />
      </M.SubTrigger>
      <M.SubContent>
        <M.RadioGroup value={note.stageId ?? ""} onValueChange={(value) => notes.setNoteStage(note.id, value === "" ? null : value)}>
          {stages.map((stage) => (
            <M.RadioItem key={stage.id} value={stage.id}>
              <span className="truncate">{stage.name}</span>
            </M.RadioItem>
          ))}
          <M.RadioItem value="">{t.unassigned}</M.RadioItem>
        </M.RadioGroup>
      </M.SubContent>
    </M.Sub>
  ) : null;
  const convertTargets = KIND_TARGETS.filter((target) => target.kind !== note.kind);

  const trigger = children ?? (
    <IconButton
      label={editor ? t.noteActions : t.moreNoteOptions}
      size="sm"
      icon={<EllipsisVertical />}
      onClick={(event) => event.stopPropagation()}
      onPointerDown={(event) => event.stopPropagation()}
    />
  );

  const runAfterClose = (event: Event): void => {
    const action = afterClose.current;
    afterClose.current = null;
    if (action) {
      event.preventDefault();
      action();
    }
  };

  const rows = (
    <>
          {note.trashed ? (
            <>
              {collectionLive || collections.length === 0 ? (
                <M.Item onSelect={() => restore()}>
                  <RotateCcw />
                  <MenuLabel label={t.restore} hint={t.restoreHint} />
                </M.Item>
              ) : (
                <M.Sub>
                  <M.SubTrigger>
                    <RotateCcw />
                    <MenuLabel label={t.restoreTo} hint={t.restoreToHint} />
                  </M.SubTrigger>
                  <M.SubContent>
                    {collections.map((c) => (
                      <M.Item key={c.id} onSelect={() => restore(c.id)}>
                        {c.icon ? <LabelIcon iconKey={c.icon} /> : <Folder />}
                        <span className="truncate">{c.name}</span>
                      </M.Item>
                    ))}
                  </M.SubContent>
                </M.Sub>
              )}
              {can.canCopy ? (
                <M.Item onSelect={() => void copyNoteText(note)}>
                  <Copy />
                  <MenuLabel label={t.copyToClipboard} hint={t.copyAsPlainText} />
                </M.Item>
              ) : null}
              {can.canShowHistory ? (
                <M.Item onSelect={() => navigate({ name: "history", noteId: note.id })}>
                  <History />
                  <MenuLabel label={t.versionHistory} hint={t.versionHistoryHint} />
                </M.Item>
              ) : null}
              {can.isOwner ? (
                <>
                  <M.Separator />
                  <M.Item variant="destructive" onSelect={() => queue(() => setDialog("deleteForever"))}>
                    <X />
                    <MenuLabel label={t.deleteForever} hint={t.cannotBeUndone} tone="destructive" />
                  </M.Item>
                </>
              ) : null}
            </>
          ) : (
            <>
              {rewriteTasks.length > 0 || (editor && convertTargets.length > 0) || (editor && can.canSetGridSpan) ? (
                <>
                  {rewriteTasks.length > 0 ? (
                    <M.Sub>
                      <M.SubTrigger disabled={rewriting}>
                        <WandSparkles />
                        <MenuLabel label={editor ? t.rewriteWithAi : t.aiEdit} hint={rewriting ? t.working : undefined} />
                      </M.SubTrigger>
                      <M.SubContent>
                        {rewriteTasks.map((task) => (
                          <M.Item key={task.id} disabled={rewriting} onSelect={() => rewrite(task)}>
                            <WandSparkles />
                            <span className="truncate">{task.name}</span>
                          </M.Item>
                        ))}
                        {editor ? null : (
                          <M.Item disabled={rewriting} onSelect={() => queue(() => setDialog("rewrite"))}>
                            <NotebookPen />
                            <span className="truncate">{t.rewriteCustom}</span>
                          </M.Item>
                        )}
                      </M.SubContent>
                    </M.Sub>
                  ) : null}
                  {editor && convertTargets.length > 0 ? (
                    <M.Sub>
                      <M.SubTrigger>
                        <Repeat />
                        <MenuLabel label={t.turnInto} />
                      </M.SubTrigger>
                      <M.SubContent>
                        {convertTargets.map(({ kind, label, icon: Icon }) => (
                          <M.Item key={kind} onSelect={() => convert(kind)}>
                            <Icon />
                            {label(t)}
                          </M.Item>
                        ))}
                      </M.SubContent>
                    </M.Sub>
                  ) : null}
                  {editor && can.canSetGridSpan ? (
                    <M.Sub>
                      <M.SubTrigger>
                        <Columns3 />
                        <MenuLabel label={t.cardWidth} hint={note.gridSpan === 1 ? t.cardWidthStandard : t.columnsCount(note.gridSpan)} />
                      </M.SubTrigger>
                      <M.SubContent>
                        <M.RadioGroup value={String(note.gridSpan)} onValueChange={(value) => notes.setGridSpan(note.id, Number(value))}>
                          {GRID_SPANS.map((span) => (
                            <M.RadioItem key={span} value={String(span)}>
                              {span === 1 ? t.cardWidthStandard : t.columnsCount(span)}
                            </M.RadioItem>
                          ))}
                        </M.RadioGroup>
                      </M.SubContent>
                    </M.Sub>
                  ) : null}
                  <M.Separator />
                </>
              ) : null}

              {editor && onFind ? (
                <M.Item onSelect={() => queue(onFind)}>
                  <Search />
                  <MenuLabel label={t.findInNote} hint={t.findInNoteHint} />
                </M.Item>
              ) : null}
              {editor ? (
                <M.Item disabled={!can.canCopy} onSelect={() => void copyNoteText(note)}>
                  <Copy />
                  <MenuLabel label={t.copyToClipboard} hint={t.copyAsPlainText} />
                </M.Item>
              ) : null}
              {editor && onArchive ? (
                <M.Item onSelect={onArchive}>
                  {note.archived ? <ArchiveRestore /> : <Archive />}
                  <MenuLabel label={note.archived ? t.unarchive : t.archive} hint={note.archived ? t.unarchiveHint : t.archiveHint} />
                </M.Item>
              ) : null}
              {can.canEdit ? (
                <M.Item onSelect={() => queue(onShare ?? share)}>
                  <UserPlus />
                  <MenuLabel label={editor ? t.collaborators : t.share} hint={hint(t.shareHint)} />
                </M.Item>
              ) : null}
              {editor ? null : (
                <>
                  <M.Item disabled={!can.canCopy} onSelect={() => void copyNoteText(note)}>
                    <Copy />
                    <MenuLabel label={t.copyToClipboard} />
                  </M.Item>
                  <M.Item disabled={!can.canDuplicate} onSelect={() => duplicateNote(notes, note.id)}>
                    <CopyPlus />
                    <MenuLabel label={t.duplicate} />
                  </M.Item>
                </>
              )}

              {boardShortcut ? columnMenu : null}

              {can.canMoveToCollection && collections.length > 0 ? (
                <M.Sub>
                  <M.SubTrigger>
                    <Folder />
                    <MenuLabel label={t.moveToCollection} hint={hint(t.moveCollectionHint)} />
                  </M.SubTrigger>
                  <M.SubContent>
                    <M.RadioGroup
                      value={note.collectionId ?? ""}
                      onValueChange={(value) => {
                        if (value !== note.collectionId) {
                          notes.moveToCollection(note.id, value);
                        }
                      }}
                    >
                      {collections.map((c) => (
                        <M.RadioItem key={c.id} value={c.id}>
                          <span className="truncate">{c.name}</span>
                        </M.RadioItem>
                      ))}
                    </M.RadioGroup>
                    {!boardShortcut ? columnMenu : null}
                  </M.SubContent>
                </M.Sub>
              ) : null}

              {can.canMoveToWorkspace ? (
                <M.Sub>
                  <M.SubTrigger>
                    <FolderInput />
                    <MenuLabel label={t.moveToWorkspace} hint={hint(t.moveWorkspaceHint)} />
                  </M.SubTrigger>
                  <M.SubContent>
                    <M.RadioGroup value={note.workspaceId} onValueChange={moveToWorkspace}>
                      {workspaces.map((w) => (
                        <M.RadioItem key={w.id} value={w.id}>
                          <span className="truncate">{w.name}</span>
                        </M.RadioItem>
                      ))}
                    </M.RadioGroup>
                  </M.SubContent>
                </M.Sub>
              ) : null}

              {editor && can.canShowHistory ? (
                <M.Item onSelect={() => navigate({ name: "history", noteId: note.id })}>
                  <History />
                  <MenuLabel label={t.versionHistory} hint={t.versionHistoryHint} />
                </M.Item>
              ) : null}
              {editor ? (
                <M.Item disabled={!can.canDuplicate} onSelect={() => duplicateNote(notes, note.id)}>
                  <CopyPlus />
                  <MenuLabel label={t.duplicate} hint={t.duplicateHint} />
                </M.Item>
              ) : null}

              {editor ? <M.Separator /> : null}
              <M.Item variant={can.canTrash ? "destructive" : "default"} disabled={!can.canTrash} onSelect={trash}>
                <Trash2 />
                <MenuLabel
                  label={can.canTrash ? (editor ? t.delete : t.moveToTrashCap) : t.onlyOwnerCanDelete}
                  hint={can.canTrash ? hint(t.moveToTrash) : undefined}
                  tone={can.canTrash ? "destructive" : "default"}
                />
              </M.Item>
            </>
          )}
    </>
  );

  return (
    <>
      {variant === "dropdown" ? (
        <DropdownMenu modal={false} onOpenChange={onOpenChange}>
          <DropdownMenuTrigger asChild>{trigger}</DropdownMenuTrigger>
          <DropdownMenuContent align="end" className="w-max min-w-72 max-w-[26rem]" onClick={(event) => event.stopPropagation()} onCloseAutoFocus={runAfterClose}>
            {rows}
          </DropdownMenuContent>
        </DropdownMenu>
      ) : (
        <ContextMenuContent className="w-max min-w-72 max-w-[26rem]" onClick={(event) => event.stopPropagation()} onCloseAutoFocus={runAfterClose}>
          {rows}
        </ContextMenuContent>
      )}

      <RewriteInstructionDialog open={dialog === "rewrite"} onOpenChange={(open) => !open && setDialog(null)} onRewrite={(task) => void rewriteWithAi(notes, note.id, task)} />

      {dialog === "share" ? <ShareDialog noteId={note.id} open onOpenChange={(open) => !open && setDialog(null)} /> : null}

      <AlertDialog open={dialog === "deleteForever"} onOpenChange={(open) => !open && setDialog(null)}>
        <AlertDialogContent onClick={(event) => event.stopPropagation()}>
          <AlertDialogHeader>
            <AlertDialogTitle>{t.deleteForeverTitle}</AlertDialogTitle>
            <AlertDialogDescription>{t.deleteForeverBody}</AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>{t.cancel}</AlertDialogCancel>
            <AlertDialogAction
              onClick={() => {
                notes.deleteForever(note.id);
                if (editor) {
                  close();
                }
              }}
            >
              {t.deleteForever}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </>
  );
}
