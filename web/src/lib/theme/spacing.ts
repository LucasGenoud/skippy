// Layout rhythm, radii and sizes (`theme.dart`), for code that lays things out
// in JS (masonry gaps, measured popups). Class names carry the same values:
// Tailwind's 4px steps plus the named ones in globals.css (gap-inline, mt-line,
// py-chip, p-modal...). See docs/design.md.

/** The spacing scale in px. */
export const SPACE = {
  /** Icon to text in chips, tight stacks (`kSpaceXs`). */
  xs: 4,
  /** Between an icon and its label in a chip or compact row (`kSpaceInline`). */
  inline: 6,
  /** Gaps between chips, menu padding (`kSpaceSm`). */
  sm: 8,
  /** Gaps inside a card (`kSpaceMd`). */
  md: 12,
  /** Card padding, gaps between groups (`kSpaceLg`). */
  lg: 16,
  /** Between a line and the smaller line qualifying it (`kSpaceLineGap`). */
  lineGap: 2,
  /** An optical nudge inside a dense element (`kSpaceHair`). */
  hair: 2,
  /** Half the gap between two selectable rows, so highlights never touch (`kRowGap`). */
  rowGap: 2,
} as const;

/** Every modal surface's edge, and the gap under its header (`kModalInset`). */
export const MODAL = { inset: 20, headerGap: 16 } as const;

/** The two dialog widths: a confirmation or one field, and everything else. */
export const DIALOG_WIDTH = { compact: 360, regular: 420 } as const;

/**
 * The corner ladder: the bigger a surface, the rounder its corner, so a
 * control inside a card inside a dialog stays concentric.
 */
export const RADIUS = {
  /** Checkboxes, tiny marks (`rounded-xs`, `rounded-check`). */
  xs: 4,
  /** Sidebar rows, compact list rows, menu rows (`rounded-sm`). */
  sm: 6,
  /** Controls: buttons, fields, chips, tags, tooltips, board columns (`rounded-md`). */
  control: 8,
  /** Note cards, menus, toasts (`rounded-lg`). */
  card: 10,
  /** Dialogs, sheets (`rounded-xl`). */
  dialog: 12,
} as const;

/** Menu geometry: a row is the menu's radius less its inset (concentric). */
export const MENU = { rowHeight: 32, touchRowHeight: 40, inset: 4, minWidth: 160 } as const;

/** Icon sizes: menus and compact rows, and standard toolbar icons. */
export const ICON = { compact: 20, standard: 24 } as const;

/** Where a list row's title starts after a 24px icon (`kRowTitleInset`). */
export const ROW_TITLE_INSET = 40;
