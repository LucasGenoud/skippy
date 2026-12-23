"use client";

import { useMemo } from "react";
import { cn } from "cn";

import { useT } from "@/lib/i18n";
import { diffVersions, type DiffEntry, type DiffTone, type VersionContent } from "@/lib/state/version-diff";

export function CheckMark({ checked }: { checked: boolean }) {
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

const ROW_TINT: Record<DiffTone, string> = {
  same: "",
  added: "bg-(--diff-added-bg)",
  removed: "bg-(--diff-removed-bg)",
};

/** A version's text with what it added in green and what it dropped in red. */
export function VersionChanges({ before, after }: { before: VersionContent; after: VersionContent }) {
  const t = useT();
  const entries = useMemo(() => diffVersions(before, after), [before, after]);
  if (entries.length === 0) {
    return <p className="text-sm text-on-surface-variant italic">{t.historyNoTextChanges}</p>;
  }
  return (
    // The tints run to the edges of a card padded by 4, their text on its content column.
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
