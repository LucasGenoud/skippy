"use client";

import { useRef, useState, type ReactNode } from "react";
import { cn } from "cn";
import { useWide } from "@/hooks/use-media-query";
import { ScrollArea } from "@/components/ui/scroll-area";
import { Sheet, SheetContent, SheetDescription, SheetTitle } from "@/components/ui/sheet";
import { useT } from "@/lib/i18n";
import { isWorkspaceWide, useActiveCollection, useActiveLayout, useUi, useUiController, useViewSelection } from "@/lib/store";
import { FileDropOverlay, useFileIntake } from "./file-intake";
import { HomeFabs } from "./home-fabs";
import { useTitledBar } from "./responsive";
import { SelectionPillHost } from "./selection-pill";
import { ScrollRootContext } from "./shell-actions";
import { ShellDialogsProvider } from "./shell-dialogs";
import { SIDEBAR_OPEN_PX, SIDEBAR_RAIL_PX, SidebarContent } from "./sidebar";
import { TopBar } from "./top-bar";
import { useHomeShortcuts } from "./use-shortcuts";
import { OfflineBanner, ViewEmptyState, ViewHeader } from "./view-chrome";

export { useShellScrollRoot } from "./shell-actions";
export { openShortcutHelp, ShortcutHelpHost } from "./shortcut-help";

/**
 * The signed-in frame around the active view (`HomeScreen`'s scaffold): the
 * top bar, the docked sidebar on a wide window or a drawer on a phone, the
 * grid views' headers and empty states, the offline banner, the new-note
 * button, window file drop and paste, and the keyboard
 * shortcuts.
 */
export function AppShell({ children }: { children: ReactNode }) {
  return (
    <ShellDialogsProvider>
      <ShellFrame>{children}</ShellFrame>
    </ShellDialogsProvider>
  );
}

/** Whether the shell frames a grid (headers, empty states) or hands a board or agenda the whole area. */
function useGridView(): boolean {
  const destination = useUi((s) => s.destination);
  const layout = useActiveLayout();
  return destination !== "reminders" && !(layout === "board" && !isWorkspaceWide(destination));
}

/** A calendar collection's journal heads its own days, so the shell adds no header over it. */
function useJournal(): boolean {
  const selection = useViewSelection();
  const layout = useActiveLayout();
  return (selection.view === "notes" || selection.view === "label" || selection.view === "smart") && layout === "calendar";
}

function ShellFrame({ children }: { children: ReactNode }) {
  const t = useT();
  const wide = useWide();
  const journal = useJournal();
  const ui = useUiController();
  const sidebarOpen = useUi((s) => s.sidebarOpen);
  const [drawerOpen, setDrawerOpen] = useState(false);
  const scrollRoot = useRef<HTMLElement | null>(null);
  const grid = useGridView();
  const dragging = useFileIntake();
  useHomeShortcuts();

  const onMenu = (): void => {
    if (wide) {
      ui.toggleSidebar();
    } else {
      setDrawerOpen(true);
    }
  };

  return (
    <ScrollRootContext.Provider value={scrollRoot}>
      <div className="flex h-dvh flex-col overflow-hidden bg-canvas text-on-surface">
        <TopBar onMenu={onMenu} />
        <div className="flex min-h-0 flex-1">
          {wide ? (
            <aside
              aria-label={t.mainMenu}
              className="shrink-0 overflow-hidden border-r border-hairline bg-sidebar transition-[width] duration-240 ease-emphasized motion-reduce:transition-none"
              style={{ width: sidebarOpen ? SIDEBAR_OPEN_PX : SIDEBAR_RAIL_PX }}
            >
              <ScrollArea className="h-full" style={{ width: SIDEBAR_OPEN_PX }}>
                <div
                  style={{ width: sidebarOpen ? SIDEBAR_OPEN_PX : SIDEBAR_RAIL_PX }}
                  className="transition-[width] duration-240 ease-emphasized motion-reduce:transition-none"
                >
                  <SidebarContent compact={!sidebarOpen} placement="docked" />
                </div>
              </ScrollArea>
            </aside>
          ) : null}
          <div className="relative min-w-0 flex-1">
            <main
              ref={scrollRoot}
              data-shell-scroll
              className={cn("relative flex h-full flex-col overflow-x-hidden pb-[env(safe-area-inset-bottom)]", grid ? "overflow-y-auto" : "overflow-y-hidden")}
            >
              <div className={cn("shrink-0", grid ? "px-4 lg:px-8" : "px-4")}>
                <OfflineBanner />
                {grid && !journal ? <ViewHeader /> : null}
              </div>
              {grid ? (
                <>
                  {children}
                  <ViewEmptyState />
                  {/* Clearance under the last card for the new-note button. */}
                  <div aria-hidden className={cn("shrink-0", wide ? "h-20" : "h-28")} />
                </>
              ) : (
                <div className="min-h-0 flex-1">{children}</div>
              )}
            </main>
            <CornerControls />
            <SelectionPillHost />
          </div>
        </div>
        {wide ? null : (
          <Sheet open={drawerOpen} onOpenChange={setDrawerOpen}>
            <SheetContent side="left" showCloseButton={false} className="w-[288px] max-w-[85vw] gap-0 bg-sidebar p-0 pt-[env(safe-area-inset-top)]">
              <SheetTitle className="sr-only">{t.mainMenu}</SheetTitle>
              <SheetDescription className="sr-only">{t.collections}</SheetDescription>
              <ScrollArea className="h-full">
                <SidebarContent compact={false} placement="drawer" onNavigate={() => setDrawerOpen(false)} />
              </ScrollArea>
            </SheetContent>
          </Sheet>
        )}
        <FileDropOverlay visible={dragging} />
      </div>
    </ScrollRootContext.Provider>
  );
}

/** The corner button that starts any kind of note. It steps aside while the selection pill holds the bottom edge. */
function CornerControls() {
  const collection = useActiveCollection();
  const titled = useTitledBar();
  const pill = useUi((s) => s.selectedIds.length > 0) && titled;
  return (
    <div
      className={cn(
        "pointer-events-none absolute right-4 bottom-[calc(1rem+env(safe-area-inset-bottom))] z-10 transition-[opacity,scale] duration-150 ease-standard",
        pill && "scale-90 opacity-0",
      )}
      inert={pill}
    >
      {collection !== null ? <HomeFabs /> : null}
    </div>
  );
}
