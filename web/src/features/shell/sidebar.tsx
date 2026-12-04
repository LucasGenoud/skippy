"use client";

import { useT } from "@/lib/i18n";
import { useUi } from "@/lib/store";
import { DURATION, prefersReducedMotion } from "@/lib/theme/motion";
import { WorkspaceMenu } from "./workspace-menu";
import { Collections, Labels, LibraryRows, SectionRule, SmartViews } from "./sidebar-sections";

/** Docked widths, open and as an icon rail (`AppSidebar`). */
export const SIDEBAR_OPEN_PX = 268;
export const SIDEBAR_RAIL_PX = 72;

export type SidebarPlacement = "docked" | "drawer";

/**
 * The sidebar's contents: the workspace switcher, the open workspace's
 * collections, labels and smart views, and the library (reminders, archive,
 * trash). [onNavigate] closes the phone drawer once a row is chosen.
 */
export function SidebarContent({ compact, placement, onNavigate }: { compact: boolean; placement: SidebarPlacement; onNavigate?: () => void }) {
  const t = useT();
  const destination = useUi((s) => s.destination);
  const done = (): void => onNavigate?.();
  // A dialog or page opened from the phone drawer waits for the drawer to
  // finish closing, so the two surfaces never animate through each other.
  const after = (show: () => void): void => {
    if (placement !== "drawer") {
      show();
      return;
    }
    done();
    window.setTimeout(show, prefersReducedMotion() ? 0 : DURATION.slow);
  };

  return (
    <nav aria-label={t.mainMenu} className="flex flex-col py-3">
      <div className="px-3 pb-4">
        <WorkspaceMenu compact={compact} beforeAction={placement === "drawer" ? after : undefined} />
      </div>
      <Collections compact={compact} destination={destination} done={done} after={after} />
      <SectionRule />
      <Labels compact={compact} destination={destination} done={done} after={after} />
      <SectionRule />
      <SmartViews compact={compact} destination={destination} done={done} after={after} />
      <SectionRule />
      <LibraryRows compact={compact} destination={destination} done={done} after={after} />
    </nav>
  );
}
