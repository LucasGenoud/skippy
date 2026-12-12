"use client";

import { cn } from "cn";

import { RollingText } from "@/components/common/roll-switcher";
import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import { ChevronRight } from "@/lib/theme/material-icons";

/** "N checked items", folding the section open and shut, with Clear beside it. */
export function CheckedHeader({ count, expanded, onToggle, onClear }: { count: number; expanded: boolean; onToggle(): void; onClear: (() => void) | null }) {
  const t = useT();
  return (
    <div className="flex items-center gap-2 py-1">
      <button
        type="button"
        aria-expanded={expanded}
        onClick={onToggle}
        className="flex min-h-9 flex-1 items-center gap-2 rounded-md px-1 text-left text-xs text-on-surface-variant transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
      >
        <ChevronRight aria-hidden className={cn("size-5 transition-transform duration-150 ease-standard", expanded && "rotate-90")} />
        <RollingText value={count} label={t.checkedItems(count)} />
      </button>
      {onClear ? (
        <Button variant="ghost" size="sm" onClick={onClear}>
          {t.clearChecked}
        </Button>
      ) : null}
    </div>
  );
}
