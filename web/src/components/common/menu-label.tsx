import { cn } from "cn";

import { menuDescription } from "@/components/ui/surface-styles";

/**
 * A menu entry's text: what it is, and a few grey words on what it does, on
 * one line when there is room, with the hint wrapping below in narrow menus.
 *
 *   Duplicate  Make a copy
 *   Delete     Move to trash
 *
 * Put it inside a DropdownMenuItem / ContextMenuItem after the icon.
 */
export function MenuLabel({
  label,
  hint,
  tone = "default",
}: {
  label: string;
  hint?: string;
  /** "destructive" tints the label, for an entry like Delete. */
  tone?: "default" | "destructive";
}) {
  return (
    <span className="flex min-w-0 flex-1 flex-wrap items-baseline gap-x-2">
      <span className={cn("max-w-full flex-[1_0_auto] truncate", tone === "destructive" && "text-error")}>{label}</span>
      {hint ? <span className={cn(menuDescription, "max-w-full whitespace-normal")}>{hint}</span> : null}
    </span>
  );
}
