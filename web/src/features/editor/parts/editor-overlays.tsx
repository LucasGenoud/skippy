"use client";

import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { useT } from "@/lib/i18n";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";

/** One sweep of the indeterminate upload bar, in seconds. */
const PROGRESS_SWEEP_S = 1.1;

/** The thin indeterminate bar above the bottom bar while files upload. */
export function UploadProgress({ visible }: { visible: boolean }) {
  const t = useT();
  const reduced = useReducedMotion();
  return (
    <div className="relative h-0.5 shrink-0 overflow-hidden" aria-hidden={!visible}>
      <AnimatePresence initial={false}>
        {visible ? (
          <motion.span
            key="uploading"
            className="absolute inset-0"
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={transitionFor(TRANSITION.fast, reduced)}
          >
            <motion.span
              role="progressbar"
              aria-label={t.uploading("").trim()}
              className="absolute inset-y-0 w-1/3 bg-primary"
              initial={{ x: "-100%" }}
              animate={reduced ? { x: "100%" } : { x: ["-100%", "300%"] }}
              transition={reduced ? { duration: 0 } : { duration: PROGRESS_SWEEP_S, ease: "easeInOut", repeat: Infinity }}
            />
          </motion.span>
        ) : null}
      </AnimatePresence>
    </div>
  );
}

/** The dashed target shown over the editor while files are dragged onto it. */
export function EditorDropZone({ visible }: { visible: boolean }) {
  const t = useT();
  const reduced = useReducedMotion();
  return (
    <AnimatePresence>
      {visible ? (
        <motion.div
          key="drop"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={transitionFor(TRANSITION.fast, reduced)}
          className="pointer-events-none absolute inset-2 z-40 flex items-center justify-center rounded-md border-2 border-dashed border-primary bg-surface/85 text-sm font-medium text-primary"
        >
          {t.dropFilesAttach}
        </motion.div>
      ) : null}
    </AnimatePresence>
  );
}
