"use client";

import { useState, type ReactNode } from "react";
import { useDraggable, useDroppable } from "@dnd-kit/core";
import { BellPlus, ChevronDown, CopyPlus, ListChecks, Plus } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { PresenceRow } from "@/components/common/motion-kit";
import { ReminderChip } from "@/components/common/reminder-chip";
import { REMINDER_POPOVER_CLASS, ReminderPicker, type ReminderValue } from "@/components/common/reminder-picker";
import { Reveal } from "@/components/common/reveal";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { openNote } from "@/features/editor/lib/morph";
import { PopCheckbox } from "@/features/editor/checklist/checklist-row";
import { useT } from "@/lib/i18n";
import type { ChecklistItem, Note, ReminderRepeat } from "@/lib/models/note";
import { noteDisplayTitle } from "@/lib/state/display-title";
import type { TaskBlock, TaskFilter, TaskSection } from "@/lib/state/task-list";
import { reminderLabel, useNotesController, useSettings } from "@/lib/store";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";

// The pieces of the task-list layout (`widgets/tasks/task_rows.dart` and
// `task_composer.dart`): a list's section, its rows, and the composer.

/** What a dragged task carries: the list it leaves and its top row. */
export interface TaskDrag {
  readonly noteId: string;
  readonly itemId: string;
}

export const TASK_DRAG_TYPE = "task";

/** How far each level of subtask steps in, matching the editor's indent. */
const INDENT_STEP_PX = 24;

/** The rounded surface a group of task rows sits on, outlined in the accent while a task hovers over it. */
export function TaskGroup({ children, highlighted = false }: { children: ReactNode; highlighted?: boolean }) {
  return (
    <div
      className={cn(
        "overflow-hidden rounded-lg border bg-surface shadow-card transition-[border-color,box-shadow] duration-150 ease-standard",
        highlighted ? "border-primary ring-1 ring-primary" : "border-hairline",
      )}
    >
      {children}
    </div>
  );
}

/** One list: its title, its open tasks, and its finished ones folded under "N done". A task dropped on it moves here. */
export function TaskSectionCard({ section, filter }: { section: TaskSection; filter: TaskFilter }) {
  const t = useT();
  const allDone = filter === "all" && section.open === 0;
  // A list with nothing left opens folded; one the user opened stays open.
  const [collapsed, setCollapsed] = useState(allDone);
  const [showDone, setShowDone] = useState(false);
  const { setNodeRef, isOver, active } = useDroppable({ id: `task-list:${section.note.id}`, data: { type: TASK_DRAG_TYPE, noteId: section.note.id } });
  const carried = active?.data.current as { drag?: TaskDrag } | undefined;
  const highlighted = isOver && carried?.drag !== undefined && carried.drag.noteId !== section.note.id;

  return (
    <div ref={setNodeRef} data-task-section={section.note.id}>
      <TaskGroup highlighted={highlighted}>
        <div className="flex items-center gap-1 pt-1 pr-2 pl-1">
          <IconButton
            label={collapsed ? t.tasksShowNotes : t.tasksHideNotes}
            size="sm"
            onClick={() => setCollapsed((c) => !c)}
            icon={<ChevronDown className={cn("text-on-surface-variant transition-transform duration-150 ease-standard", collapsed && "-rotate-90")} />}
          />
          <button
            type="button"
            data-note-card={section.note.id}
            onClick={(event) => openNote(section.note.id, event.currentTarget)}
            className={cn(
              "min-w-0 flex-1 truncate rounded-md px-1 py-2 text-left text-sm font-semibold outline-none hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50",
              collapsed && section.open === 0 ? "text-on-surface-variant" : "text-on-surface",
            )}
          >
            {noteDisplayTitle(section.note)}
          </button>
          <span className="shrink-0 pl-2 text-xs text-on-surface-variant">{allDone ? t.taskListAllDone : t.tasksOpen(section.open)}</span>
        </div>
        <Reveal>
          {collapsed ? null : (
            <div className="pb-1">
              <TaskRows tasks={section.tasks} />
              {section.finished.length > 0 ? (
                <>
                  <button
                    type="button"
                    onClick={() => setShowDone((s) => !s)}
                    className="mx-1 flex items-center gap-1 rounded-md py-2 pr-2 text-xs text-on-surface-variant outline-none hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50"
                  >
                    {/* The chevron sits in the checkbox column and the count starts where task text does. */}
                    <span className="grid size-10 place-items-center">
                      <ChevronDown className={cn("size-[18px] transition-transform duration-150 ease-standard", !showDone && "-rotate-90")} />
                    </span>
                    {t.tasksDoneCount(section.finished.length)}
                  </button>
                  <Reveal>{showDone ? <TaskRows tasks={section.finished} /> : null}</Reveal>
                </>
              ) : null}
            </div>
          )}
        </Reveal>
      </TaskGroup>
    </div>
  );
}

/** Tasks as rows, each followed by its subtasks. Rows that leave, checked off or moved, shrink out. */
export function TaskRows({ tasks, tagged = false }: { tasks: readonly TaskBlock[]; tagged?: boolean }) {
  return (
    <AnimatePresence initial={false}>
      {tasks.map((task) => (
        <PresenceRow key={`${task.note.id}/${task.rows[0]?.id ?? ""}`}>
          <DraggableTask task={task} tagged={tagged} />
        </PresenceRow>
      ))}
    </AnimatePresence>
  );
}

/** A task and its subtasks, picked up together to move to another list. */
function DraggableTask({ task, tagged }: { task: TaskBlock; tagged: boolean }) {
  const first = task.rows[0];
  const drag: TaskDrag = { noteId: task.note.id, itemId: first?.id ?? "" };
  const { attributes, listeners, setNodeRef, isDragging } = useDraggable({
    id: `task:${task.note.id}/${drag.itemId}`,
    data: { type: TASK_DRAG_TYPE, drag, text: first?.text ?? "" },
  });
  return (
    <div
      ref={setNodeRef}
      {...attributes}
      {...listeners}
      tabIndex={-1}
      role={undefined}
      className={cn("transition-opacity duration-150", isDragging && "opacity-40")}
    >
      {task.rows.map((row) => (
        <TaskTile key={row.id} note={task.note} item={row} listTag={tagged && row === first ? noteDisplayTitle(task.note) : null} />
      ))}
    </div>
  );
}

/** What follows the pointer while a task is dragged: its title on a surface. */
export function TaskDragPreview({ text }: { text: string }) {
  return <div className="max-w-80 truncate rounded-lg border border-hairline bg-surface px-3 py-2 text-sm text-on-surface shadow-lg">{text}</div>;
}

/** One row: its box, its text, and when it is due. The box ticks it off in place; the text opens the list; the date picks a new one. */
export function TaskTile({ note, item, listTag }: { note: Note; item: ChecklistItem; listTag: string | null }) {
  const t = useT();
  const notes = useNotesController();
  const use24h = useSettings((s) => s.use24hTime);
  const dateFormat = useSettings((s) => s.dateFormat);
  const reminder = item.done ? undefined : note.itemReminders[item.id];
  const setReminder = (value: ReminderValue | null): void => notes.setItemReminder(note.id, item.id, value?.at ?? null, value?.repeat ?? null);

  return (
    <div className="group/task flex items-center gap-1 pr-2" style={{ paddingLeft: 4 + item.depth * INDENT_STEP_PX }}>
      <span className="grid size-10 shrink-0 place-items-center" onPointerDown={(event) => event.stopPropagation()}>
        <PopCheckbox checked={item.done} label={item.text} onToggle={() => notes.setChecklistItemDone(note.id, item.id, !item.done)} />
      </span>
      <button
        type="button"
        data-note-card={note.id}
        onClick={(event) => openNote(note.id, event.currentTarget)}
        className={cn(
          "min-w-0 flex-1 rounded-md px-1 py-2 text-left text-sm break-words transition-colors duration-150 ease-standard outline-none hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50",
          item.done ? "text-on-surface-variant line-through" : "text-on-surface",
        )}
      >
        {item.text}
      </button>
      {listTag !== null ? (
        <span className="inline-flex max-w-36 min-w-0 shrink-0 items-center gap-1 pl-2 text-2xs text-on-surface-variant">
          <ListChecks aria-hidden className="size-3.5 shrink-0" />
          <span className="truncate">{listTag}</span>
        </span>
      ) : null}
      {item.done ? null : (
        <ReminderPopover value={reminder ? { at: reminder.at, repeat: reminder.repeat ?? undefined } : null} use24h={use24h} onChange={setReminder}>
          {reminder ? (
            <ReminderChip
              className="ml-2 shrink-0"
              at={reminder.at}
              repeat={reminder.repeat}
              label={reminderLabel(reminder.at, { use24hTime: use24h, dateFormat })}
              tone="deadline"
              onClick={() => undefined}
            />
          ) : (
            <IconButton
              label={t.addReminder}
              size="sm"
              className="opacity-0 transition-opacity duration-150 group-hover/task:opacity-100 focus-visible:opacity-100 pointer-coarse:hidden"
              icon={<BellPlus className="text-on-surface-variant" />}
            />
          )}
        </ReminderPopover>
      )}
    </div>
  );
}

/** The reminder picker in a popover, opened from [children]. */
function ReminderPopover({
  value,
  use24h,
  onChange,
  children,
}: {
  value: ReminderValue | null;
  use24h: boolean;
  onChange(value: ReminderValue | null): void;
  children: ReactNode;
}) {
  const t = useT();
  const [open, setOpen] = useState(false);
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>{children}</PopoverTrigger>
      <PopoverContent className={REMINDER_POPOVER_CLASS} align="end">
        <ReminderPicker
          title={t.setReminder}
          value={value}
          use24h={use24h}
          onChange={(next) => {
            onChange(next);
            setOpen(false);
          }}
        />
      </PopoverContent>
    </Popover>
  );
}

const NEW_LIST = "\u0000new-list";

/**
 * Adds a task to one of [lists], optionally with a reminder. With no list to
 * add to, or after "New list", the field names a new list instead.
 *
 *   [+  Add a task ................  [Groceries v]  [alarm]]
 */
export function TaskComposer({ lists }: { lists: readonly Note[] }) {
  const t = useT();
  const notes = useNotesController();
  const reduced = useReducedMotion();
  const use24h = useSettings((s) => s.use24hTime);
  const dateFormat = useSettings((s) => s.dateFormat);
  const [text, setText] = useState("");
  const [targetId, setTargetId] = useState<string | null>(null);
  const [naming, setNaming] = useState(false);
  const [reminder, setReminder] = useState<{ at: Date; repeat: ReminderRepeat | null } | null>(null);
  const namesList = naming || lists.length === 0;
  // The one picked while it still exists, else the first with something left, else the first.
  const target = lists.find((l) => l.id === targetId) ?? lists.find((l) => l.items.some((i) => !i.done)) ?? lists[0] ?? null;

  const submit = (): void => {
    const trimmed = text.trim();
    if (trimmed === "") {
      return;
    }
    if (namesList) {
      const list = notes.createDraft({ kind: "checklist" });
      notes.updateNoteContent(list.id, { title: trimmed });
      setTargetId(list.id);
      setNaming(false);
    } else if (target) {
      notes.addTask(target.id, trimmed, reminder ?? {});
      setReminder(null);
    }
    setText("");
  };

  return (
    <div className="flex items-center gap-2 rounded-lg border border-hairline bg-surface py-1 pr-1 pl-3">
      <AnimatePresence initial={false} mode="popLayout">
        <motion.span
          key={namesList ? "name" : "add"}
          className="inline-flex text-on-surface-variant"
          initial={{ opacity: 0, scale: 0.6 }}
          animate={{ opacity: 1, scale: 1 }}
          exit={{ opacity: 0, scale: 0.6 }}
          transition={transitionFor(TRANSITION.fast, reduced)}
        >
          {namesList ? <CopyPlus aria-hidden className="size-5" /> : <Plus aria-hidden className="size-5" />}
        </motion.span>
      </AnimatePresence>
      <input
        data-task-composer
        value={text}
        onChange={(event) => setText(event.target.value)}
        onKeyDown={(event) => {
          if (event.key === "Enter" && !event.nativeEvent.isComposing) {
            event.preventDefault();
            submit();
          }
        }}
        placeholder={namesList ? t.nameNewList : t.addATask}
        aria-label={namesList ? t.nameNewList : t.addATask}
        className="min-w-0 flex-1 bg-transparent py-2 text-base text-on-surface outline-none placeholder:text-on-surface-variant"
      />
      {lists.length > 0 ? (
        <DropdownMenu>
          <DropdownMenuTrigger asChild>
            <button
              type="button"
              aria-label={t.addToList}
              className="inline-flex max-w-40 min-w-0 items-center gap-1 rounded-md px-2 py-2 text-sm font-medium text-on-surface-variant outline-none hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50"
            >
              <ListChecks aria-hidden className="size-4 shrink-0" />
              <span className="truncate">{namesList ? t.newList : target ? noteDisplayTitle(target) : ""}</span>
              <ChevronDown aria-hidden className="size-4 shrink-0" />
            </button>
          </DropdownMenuTrigger>
          <DropdownMenuContent align="end">
            <DropdownMenuRadioGroup
              value={namesList ? NEW_LIST : (target?.id ?? "")}
              onValueChange={(id) => {
                setTargetId(id);
                setNaming(false);
              }}
            >
              {lists.map((list) => (
                <DropdownMenuRadioItem key={list.id} value={list.id}>
                  <span className="truncate">{noteDisplayTitle(list)}</span>
                </DropdownMenuRadioItem>
              ))}
            </DropdownMenuRadioGroup>
            <DropdownMenuSeparator />
            <DropdownMenuItem onSelect={() => setNaming(true)}>
              <CopyPlus />
              {t.newList}
            </DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>
      ) : null}
      {namesList ? null : (
        <ReminderPopover
          value={reminder ? { at: reminder.at, repeat: reminder.repeat ?? undefined } : null}
          use24h={use24h}
          onChange={(value) => setReminder(value ? { at: value.at, repeat: value.repeat ?? null } : null)}
        >
          {reminder ? (
            <ReminderChip
              className="mx-1"
              at={reminder.at}
              repeat={reminder.repeat}
              label={reminderLabel(reminder.at, { use24hTime: use24h, dateFormat })}
              tone="deadline"
              onClick={() => undefined}
            />
          ) : (
            <IconButton label={t.addReminder} icon={<BellPlus className="text-on-surface-variant" />} />
          )}
        </ReminderPopover>
      )}
    </div>
  );
}
