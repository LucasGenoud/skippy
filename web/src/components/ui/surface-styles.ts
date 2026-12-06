// Class strings shared by the floating primitives, so menus, popovers,
// tooltips and dialogs read as one family and animate the same way.

/** Menus, popovers, hover cards, select lists: 10px, outlined, raised. */
export const floatingSurface = "rounded-lg border border-outline-variant bg-popover text-popover-foreground shadow-popover";

/**
 * In over BASE on the emphasized curve, out over FAST on the standard curve
 * played backwards (ease-exit), fading and scaling from the trigger side
 * (Motion.menu).
 */
export const floatingMotion =
  "data-[state=open]:animate-in data-[state=open]:fade-in-0 data-[state=open]:zoom-in-95 data-[state=open]:duration-240 data-[state=open]:ease-emphasized data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=closed]:zoom-out-95 data-[state=closed]:duration-150 data-[state=closed]:ease-exit data-[side=bottom]:slide-in-from-top-1 data-[side=left]:slide-in-from-right-1 data-[side=right]:slide-in-from-left-1 data-[side=top]:slide-in-from-bottom-1";

/**
 * The padding inside a menu: 4px all round, so a highlighted row sits inside
 * the menu with the same gap on every side (`kMenuInset`).
 */
export const menuInset = "p-menu";

/**
 * A row in a menu or list (`menuButtonTheme`): 32px under a pointer and 40px
 * on touch (--menu-row-height), 12px side padding, a 20px icon in the muted
 * colour 12px before its label, and a 6px corner (the menu's 10 less its 4px
 * inset, so the two stay concentric). Quiet hover. Disabled skips
 * data-disabled="false", which cmdk writes on every enabled row.
 */
export const menuItem =
  "relative flex min-h-(--menu-row-height) cursor-default items-center gap-3 rounded-sm px-3 py-1 text-sm text-on-surface outline-hidden select-none transition-colors duration-150 ease-standard focus:bg-hover data-[highlighted]:bg-hover active:bg-pressed data-[disabled]:not-data-[disabled=false]:pointer-events-none data-[disabled]:not-data-[disabled=false]:text-on-surface/38 [&_svg]:pointer-events-none [&_svg]:shrink-0 [&_svg:not([class*='size-'])]:size-5 [&_svg:not([class*='text-'])]:text-on-surface-variant";

/** Where a menu row's label starts when its icon slot is empty or holds a mark. */
export const menuItemInset = "pl-11";

/** A menu row's leading mark slot (check or radio dot), on the icon column. */
export const menuIndicator = "pointer-events-none absolute left-3 flex size-5 items-center justify-center";

/** The grey one-line hint beside a menu item's label (`MenuLabel`). */
export const menuDescription = "shrink-0 whitespace-nowrap text-xs text-on-surface-variant";

/** The scrim behind a modal: a quiet ink veil that fades. */
export const scrim =
  "fixed inset-0 z-50 bg-scrim data-[state=open]:animate-in data-[state=open]:fade-in-0 data-[state=open]:duration-240 data-[state=open]:ease-emphasized data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=closed]:duration-150 data-[state=closed]:ease-exit";
