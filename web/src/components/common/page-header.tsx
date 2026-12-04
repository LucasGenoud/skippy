import type { ReactNode } from "react";

import type { RollDirection } from "@/lib/theme/motion";

import { RollingText } from "./roll-switcher";

/**
 * The title block a destination opens with: Reminders, Archive, Trash
 * (`PageHeader`).
 *
 *   Title                                  [trailing]
 *   subtitle
 *
 * Callers place it on the same edge as the cards below; the title is inset a
 * touch from that edge, like a section label, and `trailing` sits flush with
 * it. Pass no title where the top bar already names the view. The subtitle
 * rolls when it changes: up by default, down where the page went back in
 * time (`subtitleRoll`).
 */
export function PageHeader({
  title,
  subtitle,
  subtitleRoll = "up",
  trailing,
}: {
  title?: string;
  subtitle?: string;
  subtitleRoll?: RollDirection;
  trailing?: ReactNode;
}) {
  return (
    <header className="flex items-center gap-3 pt-4 pb-1 pl-2">
      <div className="min-w-0 flex-1">
        {title ? <h1 className="truncate text-2xl leading-8 font-semibold tracking-tight text-on-surface">{title}</h1> : null}
        {subtitle ? (
          <RollingText
            label={subtitle}
            direction={subtitleRoll}
            className={title ? "mt-line text-xs text-on-surface-variant" : "text-xs text-on-surface-variant"}
          />
        ) : null}
      </div>
      {trailing}
    </header>
  );
}
