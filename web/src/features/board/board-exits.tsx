"use client";

import { useDroppable } from "@dnd-kit/core";
import { Archive, Trash2 } from "@/lib/theme/material-icons";
import { useAnimate, useReducedMotion } from "motion/react";
import { cn } from "cn";
import { useT, type Messages } from "@/lib/i18n";
import { useNotesController } from "@/lib/store";
import { EASE, TRANSITION } from "@/lib/theme/motion";
import { canDropOnExit, type BoardExitKind } from "./board-drag";
import { exitId } from "./board-ids";

const EXIT_COPY: Record<BoardExitKind, { title: (t: Messages) => string; icon: typeof Archive }> = {
  archive: { title: (t) => t.archive, icon: Archive },
  trash: { title: (t) => t.trash, icon: Trash2 },
};

/**
 * Archive and Trash as drop targets, not stages: filing a card away keeps its
 * stage, so restoring it puts it back in the same column.
 */
export function ExitTarget({ exit, draggedIds, variant }: { exit: BoardExitKind; draggedIds: readonly string[] | null; variant: "large" | "compact" }) {
  const t = useT();
  const notes = useNotesController();
  const reduced = useReducedMotion();
  const [iconScope, animate] = useAnimate<HTMLSpanElement>();
  const confirmDrop = (): void => {
    if (!reduced && iconScope.current) {
      void animate(iconScope.current, { scale: [1, 0.78, 1] }, { ...TRANSITION.base, ease: [...EASE.standard], times: [0, 0.35, 1] });
    }
  };
  const { setNodeRef, isOver } = useDroppable({ id: exitId(exit), data: { type: "exit", confirmDrop } });
  const allowed =
    draggedIds !== null &&
    canDropOnExit(
      draggedIds.map((id) => notes.noteById(id)),
      exit,
      (id) => notes.canTrash(id),
    );
  const active = isOver && allowed;
  const { icon: Icon } = EXIT_COPY[exit];
  const title = EXIT_COPY[exit].title(t);
  const icon = (
    <span ref={iconScope} className={variant === "large" ? "mb-2" : undefined}>
      <Icon className={variant === "large" ? "size-8" : "size-4"} strokeWidth={variant === "large" ? 1.5 : undefined} />
    </span>
  );
  // Trash lights up red: the drop is destructive.
  const tone = exit === "trash" ? "border-error bg-error-container text-on-error-container" : "border-primary bg-primary-container text-on-primary-container";

  if (variant === "compact") {
    return (
      <div
        ref={setNodeRef}
        className={cn(
          "flex h-8 shrink-0 items-center gap-1.5 rounded-md border px-3 text-sm font-medium transition-colors duration-150 ease-standard",
          active ? tone : "border-trough-border bg-trough text-on-surface-variant",
        )}
      >
        {icon}
        {title}
      </div>
    );
  }
  return (
    <div
      ref={setNodeRef}
      className={cn(
        "flex flex-1 flex-col items-center justify-center gap-1 rounded-md border p-4 text-center transition-colors duration-150 ease-standard",
        active ? tone : "border-trough-border bg-trough text-on-surface-variant",
      )}
    >
      {icon}
      <span className="text-sm font-semibold text-on-surface">{title}</span>
      <span className="text-xs">{t.dropNotesHere}</span>
    </div>
  );
}
