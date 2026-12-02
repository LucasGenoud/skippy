# Skippy web design reference

The tokens, primitives and shared components every feature builds on. The
Flutter client (`app/lib/theme.dart` and the widgets named below) is the
specification; this is its web form.

## Design principles

The result must look polished and quiet, and stay simple.

- Flutter decides which controls exist and where. The look may differ; the
  set of buttons, menu rows and labels may not. No web-only chrome: no key
  chips, no extra header buttons, no extra menu rows.
- Build on the shadcn primitives in `components/ui` (Dialog, Popover,
  DropdownMenu, ContextMenu, Command, Tabs, Select, Switch, Checkbox,
  Calendar, Sheet, Drawer, Tooltip, Sonner). They are already restyled. Do
  not write a bespoke widget where a primitive fits.
- Restyle through tokens and variants, never one-off CSS. No hex colours, no
  inline shadows, no custom radii, no hand-picked durations in feature code.
- A small radius ladder (`theme.dart`): 4px (`rounded-xs`) checkboxes and
  inline marks, 6px (`rounded-sm`) menu rows, sidebar and compact list rows,
  8px (`rounded-md`) every control, field, chip, tag, tooltip and board
  column, 10px (`rounded-lg`) cards, menus, popovers and toasts, 12px
  (`rounded-xl`) dialogs and sheets. The bigger a surface, the rounder, so a
  control inside a card inside a dialog stays concentric. No pills, no circle
  controls (avatars, calendar day marks and radio buttons are the
  exceptions).
- One accent on a quiet zinc structure. Neutrals are a near-grey scale with
  a faint accent hue; edges are one quiet line. The user's accent is the only
  colour with a job, used the same way everywhere: as a fill for the one
  primary action (primary button, FAB, checked checkbox, avatar) and as a wash
  for what is selected (sidebar row, active toggle or chip). Group labels are
  sentence case in the muted text colour, never tracked small caps.
- Soft layered shadows (`shadow-card`, `shadow-raised`, `shadow-popover`,
  `shadow-dialog`), no heavy drop shadows, no ink ripples.
- Crisp, fast hover and press: a faint veil (`hover:bg-hover`,
  `active:bg-pressed`) at 150ms. A control's hover shape never touches the
  edge of the bar, pill or tray it sits in: keep an inset (4px or more). Every interactive element shows a visible
  keyboard focus ring (`focus-visible:ring-[3px] focus-visible:ring-ring/50`,
  already built into the primitives).
- Nothing snaps. Every appearance, removal, reorder and size change animates,
  with the idiom that fits: fade/scale for overlays, height for collapses,
  layout springs for reorders, a pop for a check. Transforms and opacity only
  on anything that repeats per card.
- Generous spacing. Prefer the scales below over arbitrary values.

### Type scale

The UI font is `--font-app` (Inter by default); code is `font-mono`
(JetBrains Mono). Body text is 14/20.

| Use | Class | Size / line |
| --- | --- | --- |
| Chips, tags, counts, tooltips | `text-2xs` (+ `font-medium`) | 11 / 16 |
| Group labels (SectionLabel, menu headings), meta lines, descriptions, menu hints, card dates | `text-xs` | 12 / 16 |
| Dialog descriptions | `text-[13px] leading-5` | 13 / 20 |
| Body, controls, menu items, card text (default) | `text-sm` | 14 / 20 |
| Card and dialog titles, editor body | `text-base` (+ `font-semibold` for titles) | 16 / 24 |
| Editor title | `text-xl font-semibold` | 20 / 28 |
| Page titles (PageHeader) | `text-2xl font-semibold tracking-tight` | 24 / 32 |

Weights: 400 body, 500 labels and controls, 600 titles. No 700.

### Spacing scale

Tailwind's 4px step plus the named steps Flutter's `theme.dart` defines off
the grid. Use these and nothing in between. JS layout reads the same numbers
from `lib/theme/spacing.ts` (`SPACE`, `MODAL`, `RADIUS`, `MENU`, `ICON`,
`DIALOG_WIDTH`, `ROW_TITLE_INSET`).

| Class step | px | Flutter | Typical use |
| --- | --- | --- | --- |
| `hair` | 2 | `kSpaceHair` | an optical nudge inside a dense element (dots in a calendar day) |
| `line` | 2 | `kSpaceLineGap` | a line and the smaller line under it (`mt-line`: title and subtitle) |
| `row` | 2 | `kRowGap` | between two selectable rows, so highlights never touch (`mb-row`) |
| `chip` | 3 | `kChipPadding` vertical | inside a chip (`py-chip`), with `px-2` |
| `1` | 4 | `kSpaceXs` | icon to text in chips, tight stacks |
| `menu` | 4 | `kMenuInset` | a menu's inset on every side (`p-menu`) |
| `inline` | 6 | `kSpaceInline` | icon and label in a compact row, an error under its text; badge and key cap side padding (`px-inline`) |
| `2` | 8 | `kSpaceSm` | gaps between chips, grid gap |
| `3` | 12 | `kSpaceMd` | gaps inside a card, icon to label in a menu row |
| `4` / `modal-gap` | 16 | `kSpaceLg` / `kModalHeaderGap` | card padding, between groups, under a modal's header |
| `5` / `modal` | 20 | `kModalInset` | every modal edge (`p-modal`); a modal's footer buttons end on that edge |
| `6` / `8` | 24 / 32 | | section spacing, empty states |

Icons: 20px (`size-5`, `kCompactIconSize`) in menus and compact rows, 24px
(`size-6`) for standard toolbar icons; 16px only inside buttons and chips.

Dialogs come in two widths: 360px (`sm:max-w-[360px]`, a confirmation or one
field; AlertDialog's default) and 420px (DialogContent's default).

## Colour tokens

Defined in `src/app/globals.css`, generated from `src/lib/theme/accent.ts`.
Every token is a Tailwind colour (`bg-*`, `text-*`, `border-*`, `ring-*`,
with `/NN` opacity) and a CSS variable (`var(--surface)`).

### The depth model

| Layer | Token / class | Use |
| --- | --- | --- |
| Canvas | `bg-canvas` (`--canvas`, also `bg-background`) | The page background, and nothing else. |
| Surface | `bg-surface` (`bg-card`, `bg-popover`, `bg-sidebar`) | Cards, top bar, docked sidebar, dialogs, menus, toasts. |
| Trough | `bg-trough`, edge `border-trough-border` | Board columns: a region cards are dropped into. |

The docked sidebar is always `bg-surface` (or `bg-sidebar`), never the canvas.
Chrome seams (top bar underline, sidebar edge, separators) use
`border-hairline` / `bg-hairline`.

Raised steps on a surface, for inset panels and inputs that need a fill:
`bg-surface-container-lowest`, `-low`, `bg-surface-container`, `-high`,
`-highest`, and `bg-surface-bright`.

### Text and lines

| Token | Use |
| --- | --- |
| `text-on-surface` (`text-foreground`) | Body text, titles. |
| `text-on-surface-variant` (`text-muted-foreground`) | Secondary text, icons at rest, meta. |
| `border-outline-variant` (`border-border`, `border-input`) | Control and card edges. |
| `border-outline` | A stronger edge (a field on hover). |
| `border-hairline` | Seams and separators. |

### The accent

| Token | Role |
| --- | --- |
| `bg-primary-container` + `text-on-primary-container` | The accent as a fill: primary button, checked checkbox and switch, selected calendar day, avatar, the all-done label. |
| `text-primary` (`ring-ring`) | The accent as text or an icon on a surface (readable tone): links, the selected swatch's check, a finished checklist ring, focus rings. Never a fill. |
| `bg-secondary-container` + `text-on-secondary-container` | The accent worn quietly: the selected sidebar row, an active chip or toggle, text selection. |
| `bg-excluded` | A filter that excludes (`-has:link`), the negative of the accent wash. |

### Status and utility

`bg-error` / `text-error` / `text-on-error`, `bg-error-container` +
`text-on-error-container` (error banners, the danger snack chip).
`bg-hover` / `bg-pressed` (state veils), `bg-code-fill` (code spans and
blocks), `bg-toolbar-tray` (the recessed tray behind the editor's formatting
buttons, `toolbarTrayColor`: a veil fainter than code-fill, so a button's
hover still reads on it), `bg-scrim` (behind dialogs and sheets: Flutter's
black54 barrier) and `bg-scrim-editor` (the lighter black 45% the desktop
editor opens over), `var(--code-keyword|string|number|comment|type|call)` (syntax
colours), `bg-pattern-ink` (note patterns; use NotePattern), `bg-tooltip`.

### Runtime theme

```ts
import { applyTheme, themeColors, ACCENT_PRESETS, DEFAULT_ACCENT } from "@/lib/theme/accent";

applyTheme(settings.accent, settings.themeMode); // "light" | "dark" | "system"
```

`applyTheme` injects the variables for any accent (both brightnesses) and sets
the `dark` class on `<html>`; "system" follows the OS live. Call it from an
effect whenever the accent or mode changes. `themeColors(hex, brightness)`
returns the same colours as hex strings, for canvas drawing or previews;
`accentPreview(hex, brightness)` is the toned primary a custom accent
produces. `ACCENT_PRESETS` and `ACCENT_BOARD` are the Settings choices.

Dark mode in classes: `dark:` variants work, but tokens already switch, so
you should rarely need one.

### Note colours and labels

```ts
import { DEFAULT_PALETTE, noteColor, noteBackground } from "@/lib/theme/palette";
import { labelStyle, LabelIcon, labelIconFor, LABEL_ICONS } from "@/lib/theme/label-style";

noteColor("blue", "dark", settings.palette); // "#2D555E", or null for plain
<div style={{ background: noteBackground(note.color, brightness, palette) }} />
<span style={labelStyle(label.color)} />     // tinted chip colours
<LabelIcon iconKey={label.icon} className="size-4" />
```

`noteColor` falls back to the default palette for keys missing from the
user's palette, and to null (the surface) for "default" and unknown keys.
A palette entry still holding its stock (Keep) colour is drawn with a soft
tint instead (`displayFill`); a colour the user picked is drawn as picked, and
the stored settings are never rewritten. A coloured card's edge is its fill
mixed 9-10% toward the text colour.

Label chips are neutral badges (`labelStyle`): a translucent surface, the
quiet edge and the text colour. The label's colour rides in `--label-tint`,
used by its icon (`text-(--label-tint)`) or, with no icon, a small square.

## Radius, shadow and motion utilities

| Utility | Value |
| --- | --- |
| `rounded-xl` | 12px: dialogs, sheets (top corners of a bottom sheet) |
| `rounded-lg` | 10px: cards, menus, popovers, select lists, toasts |
| `rounded-md` | 8px: controls, fields, chips, tooltips, board columns (`--radius`) |
| `rounded-sm` | 6px: menu rows (the menu's 10 less its 4px inset), sidebar rows, tab triggers |
| `rounded-xs` | 4px: keycaps, slim bars |
| `rounded-check` | 4px: checkbox |
| `shadow-card` | A card at rest (contact + soft drop) |
| `shadow-raised` | A lifted card, dragged item, tooltip, toast |
| `shadow-popover` | Menus and popovers (with `border-outline-variant`) |
| `shadow-dialog` | Dialogs and sheets |
| `ease-emphasized` | Enter, anything that grows or morphs |
| `ease-standard` | Hovers, fades, moves in place |
| `ease-back` / `ease-pop` | A small glyph landing: a check, a pin, a chosen icon, a calendar dot |
| `ease-accelerate` | Leaving: an exit that should not linger (a pin or chip popping out) |
| `ease-exit` | `standard` played backwards: how an overlay or page closes in Flutter |
| `ease-swell` | The rise and fall inside a loop |
| `ease-flourish` | Flutter's elasticOut, the checkbox tick's settle only (CSS `linear()`) |
| `duration-150` / `duration-240` / `duration-250` | FAST / BASE / SLOW |
| `animate-skeleton` / `animate-pulse-swell` | the 1.4s pulse on the swell curve (loading tiles) |
| `animate-spin-pulse` | a spinner turning once per 1.4s pulse (the sync badge) |
| `animate-check-draw` | a tick drawing along its stroke (path with `pathLength={1}`) |

Dark shadows are much denser automatically. Overlay primitives already
animate: in over 240ms emphasized, out over 150ms `ease-exit`.

### Motion in code

```ts
import { DURATION, EASE, TRANSITION, OVERLAY, transitionFor } from "@/lib/theme/motion";
import { motion, useReducedMotion } from "motion/react";

const reduced = useReducedMotion();
<motion.div animate={{ opacity: 1 }} transition={transitionFor(TRANSITION.base, reduced)} />
<motion.div layout transition={TRANSITION.spring} />   // reorders, dragged cards
```

| Token | Value |
| --- | --- |
| `DURATION.fast` | 150ms: state flips, hover, toggles |
| `DURATION.base` | 240ms: reflows, morphs, overlays |
| `DURATION.slow` | 250ms: the ceiling, larger entrances, a month page turn |
| `DURATION.celebration` | 1100ms: the all-done burst only |
| `DURATION.pulse` | 1400ms: one cycle of any looping indicator (shimmer, recording ripple, typing dots, sync spinner) |
| `DURATION.immediate` | 1ms: something dismissed that must get out of the way at once |
| `EASE.emphasized` | `[0.2, 0, 0, 1]` |
| `EASE.standard` | `[0.215, 0.61, 0.355, 1]` (ease-out cubic) |
| `EASE.back` = `EASE.pop` | `[0.175, 0.885, 0.32, 1.275]` |
| `EASE.accelerate` | `[0.42, 0, 1, 1]` (ease-in) |
| `EASE.exit` | `[0.645, 0, 0.785, 0.39]` (standard reversed) |
| `EASE.swell` | `[0.645, 0.045, 0.355, 1]` (ease-in-out cubic) |
| `flourish(t)` / `FLOURISH_CSS` | elasticOut, period 0.4 |
| `TRANSITION.fast/base/slow/pop/leave/pulse/spring` | ready `motion` transitions |
| `OVERLAY.open/close` | BASE emphasized in, FAST `exit` out (`Motion.menu`) |
| `PAGE`, `pageVariants(reduced)` | a pushed page: x +24 to 0 and fade (BASE, emphasized); back out to +24 (FAST, exit) |
| `viewSwapVariants(reduced)` | the fade through of `Motion.viewSwap`; prefer `ViewSwap` |
| `rollVariants(reduced)`, `RollDirection` | the vertical roll of `RollSwitcher`; prefer `RollSwitcher`/`RollingText` |

Nothing runs longer than 250ms except the celebration and the looping pulse.
Never linear easing (a spinner's constant turn is the one exception).
Under `prefers-reduced-motion`, globals.css collapses CSS animations and
`transitionFor(t, true)` returns an instant transition; the variant helpers
take the reduced flag themselves. Do not put a translation in a swap of one
control slot (the two controls would cross): use CrossFade. For changing
text, use RollingText, not CrossFade: Flutter rolls text vertically.

## Fonts

```ts
import { APP_FONTS, loadFont } from "@/lib/theme/fonts";
await loadFont(settings.font); // "system" | "inter" | "nunito" | "lora" | "jetBrainsMono"
```

The ids are the Dart `AppFont` names. `loadFont` fetches the four weights,
then sets `--font-app` (so text reflows once). The CSS starts in Inter
before settings load; "system" is the platform UI font. Faces live in
`public/fonts/<Family>/` with their OFL licences.

## Primitives (`components/ui`)

Standard shadcn APIs, restyled. Notes:

- `Button`: `default` is the accent fill (use one per surface), `outline`
  and `ghost` for everything else, `secondary` the accent wash, `destructive`
  for irreversible actions. Icon sizes `icon-sm` (32), `icon` (36),
  `icon-lg` (40). Prefer `IconButton` for icon-only buttons.
- `DropdownMenu` / `ContextMenu` / `Select` (Flutter `menuTheme` and
  `menuButtonTheme`): a 10px menu, outlined, raised, 4px inset on every side,
  at least 160px wide. Rows are 32px under a mouse and 40px on touch
  (`--menu-row-height`), 12px side padding, a 20px muted icon 12px before the
  label, a 6px corner. Items take an icon first, then text; checkbox and radio
  marks sit on the icon column (`menuIndicator`), labels after it
  (`menuItemInset`). Use `MenuLabel` (or `DropdownMenuItemDescription`) for
  the grey one-line hint. `DropdownMenuLabel` is a sentence-case group label.
  Keep menus flat: never nest a "More" inside a "More"; split by intent
  across surfaces instead.
- `Tooltip` works without a provider; wrap a toolbar in `TooltipProvider` to
  share the skip delay. Delay is 600ms.
- `Dialog` (420px) and `AlertDialog` (360px) use the 20px modal inset, a 12px
  corner, and the black54 scrim. Footer buttons end on the content edge (no
  negative margin). On a phone a Dialog becomes a page of its own rising from
  below. Open: fade and scale from 95% over BASE emphasized; close: FAST
  `ease-exit`.
- `Sheet` and `Drawer`: 12px top corners for a bottom sheet; same timing.
- `Checkbox`: 18px, 4px corner, 1.5px edge; accent fill when checked, the
  fill fading over FAST and the tick drawing along its stroke
  (`animate-check-draw`). Checked task text stays struck through in
  `text-on-surface-variant`. The checklist's pop and confetti are the row's
  (see adoption notes).
- `Switch`, `Slider`, `Progress`, `Tabs`: squared to the radius scale.
  Flutter's switch keeps Material's stadium; the web keeps the squared one
  on purpose (no pill controls).
- `Tooltip`: 600ms wait, 8px corner, 8x4 padding, 11px text, raised.
  Pass `delayDuration={DURATION.slow}` where Flutter waits `Motion.slow`
  (icon pickers).
- `Toaster` (`ui/sonner.tsx`): a 10px raised surface card with an outline,
  12/6/8/6 padding, icon chip 8px before the text, 13.5px text. Mount once at
  the app root; show toasts with `showAppSnack`, not `toast` directly.
- `Skeleton`: `animate-skeleton`, the 1.4s pulse.
- `surface-styles.ts`: `floatingSurface`, `floatingMotion`, `menuInset`,
  `menuItem`, `menuItemInset`, `menuIndicator`, `menuDescription`, `scrim`,
  for the rare custom floating element.

## Shared components (`components/common`)

All are presentational: they take props and never read a store.

### EmptyState

`{ icon: LucideIcon; message: string; actionLabel?: string; onAction?(): void; actionIcon?: LucideIcon; mark?: "icon" | "logo" }`

```tsx
<EmptyState icon={Archive} message="Archived notes appear here" />
```

### PageHeader and SectionLabel

`PageHeader { title?: string; subtitle?: string; subtitleRoll?: "up" | "down"; trailing?: ReactNode }`
(`widgets/page_header.dart`): a 24/32 title and a 12px muted subtitle 2px
under it, inset 8px from the cards' edge, `trailing` flush right. The
subtitle rolls when it changes (down where the page went back in time).
`SectionLabel { children; className? }` (`sectionLabelStyle`): 12px, weight
500, sentence case, muted, no tracking.

```tsx
<PageHeader title="Reminders" subtitle="3 upcoming" trailing={<Button variant="outline" size="sm">Today</Button>} />
<SectionLabel>Pinned</SectionLabel>
```

### RollSwitcher and RollingText

`RollSwitcher { stateKey; direction: "up" | "down"; travel?: number | "0.6em"; clip?: "none" | "clip"; className?; children }`
(`widgets/roll_switcher.dart`): swaps a pane by rolling it. "up" moves on
(old leaves upward, new rises from below), "down" goes back. Each side
travels 24px by default over BASE emphasized; the new side fades in over the
last 70%, the old one is gone by 60%. Use for day panes, the agenda beside a
calendar, a journal day.

`RollingText { label; value?: number | string | Date; direction?; className? }`:
one line that rolls when it changes, clipped to its line, truncating. With an
ordered `value` it rolls up as the value grows and down as it shrinks, and
the same value never rolls. Use for every piece of text that changes in
place: month titles, page subtitles, the top bar's view title, counts in
chips, a search chip cycling its state, a tracker's period.

```tsx
<RollingText value={month} label={`${monthName} ${year}`} className="text-base font-semibold" />
<RollSwitcher stateKey={day.getTime()} direction={later ? "up" : "down"}><DayPane day={day} /></RollSwitcher>
```

### ViewSwap

`ViewSwap { viewKey: string | number; className?; children }`
(`widgets/view_swap.dart`, `Motion.viewSwap`): one set of notes replacing
another. When `viewKey` changes the old view fades out where it is (FAST,
standard) as a frozen, inert copy of its markup, and the new one, hidden for
the first 35% of its eased progress, fades in as it rises 12px (BASE,
emphasized). The first view is just there. Use for collection and workspace
switches and the grid/board/journal/agenda layouts trading places. Label and
smart-view switches keep one grid instead (cards glide; see adoption notes).

```tsx
<ViewSwap viewKey={`${workspaceId}/${collectionId}/${layout}`} className="h-full"><Layout /></ViewSwap>
```

### UserAvatar

`UserAvatar { name: string; src?: string | null; size?: number; tone?: "accent" | "wash"; fallback?: ReactNode; className? }`
(`widgets/user_avatar.dart`): a round picture over the person's initial. The
caller passes the versioned picture URL (`/api/users/{id}/avatar?v={avatar}`
or whatever CORE's API helper returns), or null when `avatar` is null. The
picture fades in over BASE once loaded; a cached one shows at once; a failed
one leaves the initial. Size is the diameter (Flutter radius times 2: 40 in
rosters and the share dialog, 36 in the top bar). `tone`: "accent" for
yourself and a workspace owner (primaryContainer), "wash" for members and
collaborators (secondaryContainer). Use `avatarTitleGap(size)` from
`row-aligned-field` as the gap after it in a list row.

```tsx
<UserAvatar name={member.name} src={avatarUrl(member)} tone="wash" />
```

### MonthCalendar

`MonthCalendar { now; selectedDay: Date | null; month?: Date; onDaySelected(day); onMonthChanged?(month); counts(start, end): Map<dayKey, number>; describe(count): string; formatDay(day): string; weekStart?: number; pastMarks?: "faded" | "plain"; header?: "shown" | "hidden"; wrapDay?(day, cell); strings?; className? }`
(`widgets/month_calendar.dart`): six weeks always, so paging never changes
the height. Header: the month title as RollingText (16px, 600), a Today
button that fades out when today is already shown, previous/next arrows.
Weekday initials 11px muted. Days: 48px rows, a 32px circle mark; today
rings in `primary` (1.5px), the selected day fills with the accent, a drop
target with it at 40%, other months' days at 50% muted; up to three 5px dots
that pop in (FAST, pop), muted at 50% for past days when `pastMarks` is
"faded". Arrows, a horizontal swipe, a caller-driven `month`, or a selection
in another month turn the page: both months slide together over SLOW,
emphasized. `dayKey(day)` is the local-midnight key `counts` returns.
`wrapDay` wraps each cell, e.g. in a dnd-kit droppable, and calls
`cell(true)` while something hovers it. `weekStart` is 0 for Sunday as in
`Date.getDay()`. `strings` carries the translations (Today, month names,
weekday initials, arrow labels).

```tsx
<MonthCalendar now={now} selectedDay={day} onDaySelected={setDay}
  counts={(start, end) => reminderCounts(start, end)} describe={reminderCountLabel}
  formatDay={(d) => formatDate(d)} weekStart={weekStartsOn(dateFormat)} />
```

### RowAlignedField

`RowAlignedField { icon: LucideIcon; indent?: number; ...input props }` and
`avatarTitleGap(size)` (`widgets/row_aligned_field.dart`): a field among list
rows, its 20px icon centred on the rows' 24px icon column and its text on
their title column (40px in, `ROW_TITLE_INSET`), underlined like Flutter's
undecorated field (the line takes the accent on focus). `indent` is where the
rows' content starts from the field's edge (8 inside a dialog's row padding).

```tsx
<RowAlignedField icon={UserPlus} placeholder="Invite by email" type="email" onKeyDown={submitOnEnter} />
```

### IconButton and Kbd

`IconButton { label: string; icon: ReactNode; size?: "sm" | "default" | "lg"; active?: boolean; side?; ...button props }`.
The label is the tooltip and the accessible name. `Kbd { children }` draws a
key, and belongs only in the keyboard shortcut reference: tooltips, fields and
menus carry no key chips, as in Flutter.

```tsx
<IconButton label="Search" icon={<Search />} onClick={focusSearch} />
<span>Press <Kbd>⌘</Kbd><Kbd>K</Kbd></span>
```

### SyncPill

`{ state: "synced" | "syncing" | "connecting" | "offline" | "error"; count?: number }`,
count is the number of queued writes.

```tsx
<SyncPill state="syncing" count={2} />
```

### ColorPicker, PatternPicker, BackgroundPicker

```tsx
<ColorPicker value={note.color} onChange={setColor} brightness={brightness} palette={palette} />
<PatternPicker value={note.pattern} onChange={setPattern} fill={noteColor(note.color, brightness, palette)} />
<BackgroundPicker color={c} onColorChange={setC} pattern={p} onPatternChange={setP} brightness={b} palette={palette} />
```

Swatches are 40px squares (`Swatch`, `SwatchCheck` for custom rows).

### GlyphPicker, IconGrid and GlyphBrowser

The colour + icon vocabulary of labels, smart views and collections
(`widgets/glyph_picker.dart`).

`GlyphPicker { color: string | null; onColorChange(hex | null); icon: string | null; onIconChange(key | null); defaultIcon?: LucideIcon; customHex?: "shown" | "hidden"; strings? }`.

`IconGrid { value; onChange; tint?; defaultIcon?; strings? }`: two rows of
eight cells up to 40px each: the default slot, the first 13 glyphs, a slot
that holds an icon picked from the full set (it pops in there, so the choice
stays in sight), and "All icons", which opens the browser. A chosen cell
fills with the tint at 18% and rings in it, over FAST.

`GlyphBrowser { open; onOpenChange; selected; tint; onPick(key); strings? }`:
all 258 glyphs, searchable (every query word must start a word of the key or
its keywords) and browsable by category. Wide: a 640px dialog with a 188px
category rail; phone: a sheet 75% high with a category chip strip. Results
cross-fade over FAST. The search field focuses itself only under a fine
pointer. `GlyphCell` is the shared cell.

`strings` (`GlyphStrings`, English defaults in `GLYPH_STRINGS`) carries every
label, including `category(id)`, so the i18n layer can pass translations.

```tsx
<GlyphPicker color={draft.color} onColorChange={...} icon={draft.icon} onIconChange={...} />
```

The set lives in `lib/theme/glyphs.ts`: `GLYPHS` (key, lucide icon,
category, keywords, in Flutter's order), `GLYPH_CATEGORIES`, `glyphFor`,
`glyphName`, `glyphMatches`. Keys are Flutter's `kGlyphs` keys exactly and are
never renamed; `theme-helpers.test.ts` reads `app/lib/util/label_style.dart`
and fails when the two lists drift. `LABEL_ICONS`/`labelIconFor`/`LabelIcon`
in `label-style.ts` resolve through it. Flutter's filled forms (a selected
row's icon) have no lucide counterpart; draw the outline in the selection
colour instead.

### NotePattern

`{ pattern: NotePatternId; className? }`. Place first inside a `relative`
card or editor; content after it paints on top. One element per card, one
memoized mask per pattern, inked in `--pattern-ink`.

```tsx
<article className="relative rounded-md shadow-card" style={{ background: noteBackground(...) }}>
  <NotePattern pattern={note.pattern} />
  <div className="relative p-4">...</div>
</article>
```

`NOTE_PATTERNS`, `notePatternFromWire` are in `lib/theme/patterns`.

### ReminderChip and ReminderPicker

`ReminderChip { at: Date; repeat?: ReminderRepeat | null; label?: string; now?: Date; onClick?(): void }`.
Calendar icon, struck through once past, `kChipPadding` (8 by 3). Pass `label`
to use the settings' date format.

`ReminderPicker { value: { at: Date; repeat?: ReminderRepeat } | null; onChange(value | null); now?: Date; use24h?: boolean }`.
Presets apply at once; the custom view applies on Save; `null` removes. Place
it in a Popover (`w-[360px]`) or Dialog and close from `onChange`.

```tsx
<Popover open={open} onOpenChange={setOpen}>
  <PopoverTrigger asChild><Button variant="ghost" size="sm"><BellRing />Remind me</Button></PopoverTrigger>
  <PopoverContent className="w-[360px]">
    <ReminderPicker value={reminder} onChange={(v) => { setReminder(v); setOpen(false); }} />
  </PopoverContent>
</Popover>
```

`reminderPresets(now)`, `formatWhen`, `REPEAT_LABELS` come from
`common/reminder-format`.

### LabelChip, LabelMarker, LabelOverflowMarker

`LabelChip { name; color?: string | null; icon?: string | null }`, the
footer's compact `LabelMarker { name; color?; icon? }` and
`LabelOverflowMarker { count }`.

### ProgressRing and RollingCount

`ProgressRing { done: number; total: number }`, a 13px ring plus "3/5", in
the accent tone once complete. `RollingCount { count: number }`, an odometer.

### NotesSkeleton

`{ columns: number }`, the cold-load placeholder grid. For other placeholders
use `ui/skeleton`.

### AllDoneBurst

`{ onDone?(): void }`. Mount inside a `relative` box when a checklist is
finished; unmount on `onDone`; remount with a new key to replay.

### Reveal and CrossFade

`Reveal { children }`: grows and fades its child in and out (error lines,
probe results). `CrossFade { stateKey; children }`: swaps the content of one
slot without either side travelling.

### FormErrorBanner and AnimatedFormError

`FormErrorBanner { message }` (never empty), `AnimatedFormError { message: string | null }`
reveals it above a submit button.

### MenuLabel

`{ label: string; hint?: string; tone?: "default" | "destructive" }`.

```tsx
<DropdownMenuItem onSelect={duplicate}><Copy /><MenuLabel label="Duplicate" hint="Make a copy" /></DropdownMenuItem>
```

### AppLogo

`{ size?: number }` (default 28), from `/logo.svg`.

### showAppSnack

```ts
import { showAppSnack } from "@/components/common/snack";

showAppSnack("Note moved to trash", { undo: restore, icon: Trash2 });
showAppSnack("Could not reach the server", { kind: "danger", icon: CloudOff, action: { label: "Retry", onClick: retry } });
```

`{ action?: { label; onClick }; undo?(): void; icon?: LucideIcon; kind?: "normal" | "success" | "warning" | "danger" }`.
One toast at a time; 3s, or 5s with an action. Reserve for failures,
destructive changes with Undo, and significant background work.

## Adoption notes for feature agents

DESIGN owns `components/**`, `lib/theme/**`, `globals.css`; these feature
files should switch over (not edited by DESIGN):

- `features/app/signed-in-app.tsx`, `features/notes/notes-view.tsx`: replace
  the hand-rolled `AnimatePresence` + `viewSwapVariants` + `FrozenOnExit`
  with `<ViewSwap viewKey=...>`. `viewSwapVariants` is now Flutter's fade
  through (old fades in place, new rises 12px after a beat), so existing
  callers already get the new timing.
- `features/reminders/reminder-calendar.tsx`: replace react-day-picker and
  its month `CrossFade`/24px slide with `MonthCalendar` (use `wrapDay` for the
  dnd-kit droppable). The journal layout (Flutter `widgets/journal/`) should
  use it too, with `pastMarks="plain"`.
- `features/reminders/reminders-view.tsx`: the day pane beside the calendar
  rolls (`RollSwitcher`, `reminders_view.dart`), not cross-fades.
- `features/shell/top-bar.tsx`: the wide bar's view title fades; Flutter
  rolls it (`RollingText`, `home_top_bar.dart`).
- `features/shell/search-filters.tsx`: a chip cycling its state rolls its
  label up (`search_filters_sheet.dart`).
- `features/shell/top-bar-controls.tsx`, `features/workspace/people-section.tsx`,
  `features/editor/share-dialog.tsx`, settings account section: use
  `UserAvatar` with the versioned avatar URL (owner/self "accent", others
  "wash"); the invite fields use `RowAlignedField`, and `avatarTitleGap`.
- Every `CrossFade` around changing text (counts, subtitles, month names)
  should become `RollingText`.
- Spinners using `animate-spin` / `animate-pulse` (settings, chat, auth,
  shell): use `animate-spin-pulse` / `animate-pulse-swell` (1.4s pulse).
- Hand-built menus and popovers: use `menuItem`, `menuIndicator`,
  `menuItemInset` from `ui/surface-styles.ts`; rows are now 32px/40px with
  20px icons, so remove local `size-4` overrides on menu icons.
- Editor (`features/editor/parts/markdown-toolbar.tsx`): Flutter's toolbar is
  a rounded tray (`bg-toolbar-tray`) that rises out of the bottom bar at full
  width and fades back into it (861ac61); buttons keep an inset from its edge.
- Checklist row checkbox (`features/editor/checklist/checklist-row.tsx`):
  Flutter's `PopCheckbox` scales 1 to 1.6 (30%, standard) then back with
  `flourish` (70%) over SLOW, with ten confetti dots fading on `accelerate`.
- Cards and pins (`features/notes/pin-icon.tsx`, `note-card-content.tsx`):
  exits use `ease-accelerate` (`switchOutCurve: Motion.accelerate`).
- Desktop editor (f750a92, `editor_screen.dart`, `note_zoom.dart`): a card
  opens as a container transform over `bg-scrim-editor`; label and smart-view
  switches keep one grid so cards glide; the last card leaving fades before
  the empty state shows. See motion-audit-b.md for the web state.

Not ported: Flutter's filled glyph forms (lucide has none), the M3 stadium
switch (kept squared by design).
