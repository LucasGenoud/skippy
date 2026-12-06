"use client";

import { useEffect, useState } from "react";
import { DndContext, DragOverlay, MouseSensor, TouchSensor, useSensor, useSensors, type DragEndEvent, type DragStartEvent } from "@dnd-kit/core";
import { CalendarEvent, CalendarEventFilled, Check, FileDescription } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { PageHeader } from "@/components/common/page-header";
import { Reveal } from "@/components/common/reveal";
import { Button } from "@/components/ui/button";
import { openNote } from "@/features/editor/lib/morph";
import { swallowNextClick } from "@/lib/browser/swallow-click";
import { useT, type Messages } from "@/lib/i18n";
import type { Note } from "@/lib/models/note";
import { noteDisplayTitle } from "@/lib/state/display-title";
import {
  defaultTaskOrder,
  nonTaskNotes,
  TASK_FILTERS,
  taskCounts,
  taskLists,
  taskSections,
  tasksByDue,
  type TaskFilter,
  type TaskOrder,
} from "@/lib/state/task-list";
import { useNotesController } from "@/lib/store";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";

import { TASK_DRAG_TYPE, TaskComposer, TaskDragPreview, TaskGroup, TaskRows, TaskSectionCard, type TaskDrag } from "./task-parts";

// The task-list layout (`widgets/tasks/task_list_view.dart`): a collection's
// checklist notes as lists of tasks.
//
//   9 open · 2 overdue                       [order]
//   (All) (Today) (Overdue) (Done)
//   [+ Add a task ........... Groceries v  alarm]
//   +- Groceries ------------------- 3 open -+
//   | [ ] Coffee beans        Today 18:00    |
//   | [ ] Dinner Saturday                    |
//   |     [ ] Lemons                         |
//   | > 2 done                               |
//   +----------------------------------------+
//   2 other notes aren't lists  Show
//
// In list order each list is a section; by due date the sections give way to
// one list across all of them, each task naming its list.

/** Entries read best as one column; wider and a task's text runs too long. */
const MAX_WIDTH = 640;
const MOUSE_DISTANCE_PX = 6;
const TOUCH_HOLD_MS = 250;
const TOUCH_TOLERANCE_PX = 8;
const MINUTE_MS = 60_000;

const FILTER_LABELS: Record<TaskFilter, (t: Messages) => string> = {
  all: (t) => t.taskFilterAll,
  today: (t) => t.taskFilterToday,
  overdue: (t) => t.taskFilterOverdue,
  done: (t) => t.taskFilterDone,
};

export interface TaskListViewProps {
  /** The collection's notes, already in its sort and narrowed by search. */
  notes: readonly Note[];
  /** Whether the view shows its composer: not while searching. */
  composes: boolean;
}

export function TaskListView({ notes, composes }: TaskListViewProps) {
  const t = useT();
  const store = useNotesController();
  const reduced = useReducedMotion();
  const [filter, setFilter] = useState<TaskFilter>("all");
  const [order, setOrder] = useState<TaskOrder>(defaultTaskOrder("all"));
  const [showOthers, setShowOthers] = useState(false);
  const [carried, setCarried] = useState<{ drag: TaskDrag; text: string } | null>(null);
  const [now, setNow] = useState(() => new Date());
  const sensors = useSensors(
    useSensor(MouseSensor, { activationConstraint: { distance: MOUSE_DISTANCE_PX } }),
    useSensor(TouchSensor, { activationConstraint: { delay: TOUCH_HOLD_MS, tolerance: TOUCH_TOLERANCE_PX } }),
  );

  // Moves "overdue" along while the view sits open.
  useEffect(() => {
    const tick = setInterval(() => setNow(new Date()), MINUTE_MS);
    return () => clearInterval(tick);
  }, []);

  const lists = taskLists(notes);
  const others = nonTaskNotes(notes);
  const counts = taskCounts(notes, now);
  const summary = [t.tasksOpen(counts.open), ...(counts.overdue > 0 ? [t.tasksOverdue(counts.overdue)] : [])].join(" · ");
  const byDue = order === "due";

  const pickFilter = (next: TaskFilter): void => {
    setFilter(next);
    setOrder(defaultTaskOrder(next));
  };

  const onDragStart = ({ active }: DragStartEvent): void => {
    const data = active.data.current as { type?: string; drag?: TaskDrag; text?: string } | undefined;
    setCarried(data?.type === TASK_DRAG_TYPE && data.drag ? { drag: data.drag, text: data.text ?? "" } : null);
  };
  const onDragEnd = ({ over }: DragEndEvent): void => {
    const target = over?.data.current as { type?: string; noteId?: string } | undefined;
    if (carried && target?.type === TASK_DRAG_TYPE && target.noteId && target.noteId !== carried.drag.noteId) {
      store.moveTask(carried.drag.noteId, target.noteId, carried.drag.itemId);
    }
    setCarried(null);
    swallowNextClick();
  };

  const emptyMessage =
    lists.length === 0 ? t.tasksNoLists : filter === "today" ? t.tasksNoneToday : filter === "overdue" ? t.tasksNoneOverdue : t.tasksNoneDone;

  let tasks: React.ReactNode;
  if (byDue) {
    const due = tasksByDue(notes, filter, now);
    tasks =
      due.length === 0 ? (
        <Empty message={emptyMessage} />
      ) : (
        <TaskGroup>
          <div className="py-1">
            <TaskRows tasks={due} tagged />
          </div>
        </TaskGroup>
      );
  } else {
    const sections = taskSections(notes, filter, now);
    tasks =
      sections.length === 0 ? (
        <Empty message={emptyMessage} />
      ) : (
        <div className="flex flex-col gap-3">
          {sections.map((section) => (
            <TaskSectionCard key={section.note.id} section={section} filter={filter} />
          ))}
        </div>
      );
  }

  return (
    <DndContext sensors={sensors} onDragStart={onDragStart} onDragEnd={onDragEnd} onDragCancel={() => setCarried(null)}>
      <div className="mx-auto flex w-full flex-col" style={{ maxWidth: MAX_WIDTH }} data-task-list>
        <PageHeader
          subtitle={summary}
          trailing={
            <IconButton
              label={byDue ? t.taskOrderList : t.taskOrderDue}
              active={byDue}
              onClick={() => setOrder(byDue ? "list" : "due")}
              icon={byDue ? <CalendarEventFilled /> : <CalendarEvent />}
            />
          }
        />
        <div className="mt-2 flex flex-wrap gap-2" role="radiogroup">
          {TASK_FILTERS.map((f) => (
            <FilterChip key={f} label={FILTER_LABELS[f](t)} selected={f === filter} onSelect={() => pickFilter(f)} />
          ))}
        </div>
        {composes ? (
          <div className="mt-4">
            <TaskComposer lists={lists} />
          </div>
        ) : null}
        <div className="mt-4">
          <AnimatePresence initial={false} mode="popLayout">
            <motion.div
              key={`${filter}-${order}`}
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              transition={transitionFor(TRANSITION.base, reduced)}
            >
              {tasks}
            </motion.div>
          </AnimatePresence>
        </div>
        {others.length > 0 ? (
          <div className="mt-2 flex flex-col">
            <div className="flex items-center gap-1.5 pl-2 text-xs text-on-surface-variant">
              <FileDescription aria-hidden className="size-4 shrink-0" />
              <span className="min-w-0">{t.tasksOtherNotes(others.length)}</span>
              <Button variant="ghost" size="sm" onClick={() => setShowOthers((s) => !s)}>
                {showOthers ? t.tasksHideNotes : t.tasksShowNotes}
              </Button>
            </div>
            <Reveal>
              {showOthers ? (
                <TaskGroup>
                  {others.map((note) => (
                    <button
                      key={note.id}
                      type="button"
                      data-note-card={note.id}
                      onClick={(event) => openNote(note.id, event.currentTarget)}
                      className="block w-full truncate px-3 py-3 text-left text-sm text-on-surface outline-none hover:bg-hover focus-visible:bg-hover"
                    >
                      {noteDisplayTitle(note)}
                    </button>
                  ))}
                </TaskGroup>
              ) : null}
            </Reveal>
          </div>
        ) : null}
      </div>
      <DragOverlay dropAnimation={null}>{carried ? <TaskDragPreview text={carried.text} /> : null}</DragOverlay>
    </DndContext>
  );
}

/** A filter as a chip, with a tick when chosen (Flutter's `ChoiceChip`). */
function FilterChip({ label, selected, onSelect }: { label: string; selected: boolean; onSelect(): void }) {
  const reduced = useReducedMotion();
  return (
    <motion.button
      layout="size"
      transition={transitionFor(TRANSITION.fast, reduced)}
      type="button"
      role="radio"
      aria-checked={selected}
      onClick={onSelect}
      className={cn(
        "inline-flex h-8 items-center gap-1.5 rounded-lg border px-3 text-sm transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
        selected ? "border-transparent bg-primary-container text-on-primary-container" : "border-outline-variant bg-surface text-on-surface hover:bg-hover",
      )}
    >
      <AnimatePresence initial={false} mode="popLayout">
        {selected ? (
          <motion.span
            key="tick"
            className="inline-flex"
            initial={{ opacity: 0, scale: 0.5 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.5 }}
            transition={transitionFor(TRANSITION.pop, reduced)}
          >
            <Check aria-hidden className="size-4" />
          </motion.span>
        ) : null}
      </AnimatePresence>
      {label}
    </motion.button>
  );
}

/** A short line where the tasks would be. */
function Empty({ message }: { message: string }) {
  return <p className="py-12 text-center text-sm text-on-surface-variant">{message}</p>;
}
