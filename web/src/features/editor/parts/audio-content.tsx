"use client";

import type { ReactNode } from "react";
import { AnimatePresence } from "motion/react";
import { PresenceRow } from "@/components/common/motion-kit";
import { AudioPlayer } from "@/features/notes/audio-player";
import { TranscribingIndicator, TranscriptFailed } from "@/features/notes/transcribing-indicator";

export function AudioContent({
  noteId,
  attachmentId,
  transcribing,
  failed,
  onRetry,
  children,
}: {
  noteId: string;
  attachmentId: string | null;
  transcribing: boolean;
  failed: boolean;
  onRetry?: () => void;
  children: ReactNode;
}) {
  return (
    <div className="flex flex-col">
      {attachmentId !== null ? (
        <div className="py-3">
          <AudioPlayer noteId={noteId} attachmentId={attachmentId} variant="editor" />
        </div>
      ) : null}
      {/* Transcribing, failed and the transcript come and go as the server works; each grows in or out. */}
      <AnimatePresence initial={false}>
        {transcribing ? (
          <PresenceRow key="transcribing">
            <div className="py-2">
              <TranscribingIndicator />
            </div>
          </PresenceRow>
        ) : null}
        {!transcribing && failed ? (
          <PresenceRow key="failed">
            <div className="py-1">
              <TranscriptFailed onRetry={onRetry} />
            </div>
          </PresenceRow>
        ) : null}
        {!transcribing ? <PresenceRow key="transcript">{children}</PresenceRow> : null}
      </AnimatePresence>
    </div>
  );
}
