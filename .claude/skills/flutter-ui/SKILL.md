---
name: flutter-ui
description: How to build or change UI in the Flutter app (app/lib) so it lines up with the rest of Skippy. Use before writing or editing any widget, dialog, sheet, list row, menu, bar or animation, and before reporting a UI change as done.
---

# Writing UI in Skippy

Every defect this skill exists to stop has the same root: a value picked by
hand where the app already has a named one. Before writing a number, a
colour, a `Duration` or a new container, find what the neighbouring code
uses and use that.

## 1. Start from the nearest sibling

Before building anything, find the closest existing screen, dialog or row
that does the same job and copy its structure, not just its look.

- A switch, radio or tappable row inside a dialog or sheet:
  `duplicate_workspace_dialog.dart`, `board/stage_editor.dart`.
- A form with fields: `FormDialog` + `FormSectionLabel` (`widgets/form_dialog.dart`),
  opened through its helper so phones get a full-screen page.
- A hand-rolled modal or picker: `ModalHeader` / `ModalFooter`.
- A destination's title block: `PageHeader`.
- A text field among list rows: `rowAlignedFieldDecoration` (`row_aligned_field.dart`).
- Settings rows: the components in `widgets/settings/`.

`grep -rn "SwitchListTile\|ListTile(" app/lib` and read two call sites before
adding a third. If yours differs from them, it needs a reason.

## 2. Tokens, never literals

All in `app/lib/theme.dart` and `app/lib/util/motion.dart`. Read the doc
comment on a token before using it; each says where it belongs.

| Need | Use |
|---|---|
| Spacing | `kSpaceXs` 4, `kSpaceSm` 8, `kSpaceMd` 12, `kSpaceLg` 16; `kSpaceInline` icon-to-label; `kSpaceLineGap` title-to-subtitle; `kRowGap` between selectable rows |
| Modal edges | `kModalInset`, `kModalHeaderGap`, `kModalTitlePadding`, `kModalContentPadding`, `kModalActionsPadding` |
| Row inside a dialog/sheet | `contentPadding: kModalRowPadding` + `shape: kRoundedShape`, always together |
| Corners | the ladder: `kRadiusXs` 4 marks, `kRadiusSm` 6 compact rows, `kRadius` 8 controls, `kCardRadius` 10 cards/menus/toasts, `kDialogRadius` 12 dialogs/sheets. Inner corner smaller than its container's |
| Field border | `kFieldBorder` |
| Dialog width | `kDialogWidthCompact` or `kDialogWidth`, never a new number |
| Icon size | `kCompactIconSize`, `kStandardIconSize` |
| Chip / badge inside | `kChipPadding`, `kBadgePadding` |
| Group heading | `sectionLabelStyle(theme)` / `FormSectionLabel` |
| Hairlines | `hairlineColor(scheme)` |
| Colour | `Theme.of(context).colorScheme` only. `primary` for accent text/icons, `primaryContainer` for accent fills. Change colours in `theme.dart`, not in a widget |
| Motion | `Motion.*` durations and curves, nothing over `Motion.slow` (250ms), never linear; gate decoration on `Motion.reduced(context)` |
| Toast | `showAppSnack`, only for failures, destructive changes with Undo, and significant background work |

A literal is acceptable only where the sibling code already uses the same
literal for the same job (form sections in a `FormDialog` are separated by
`SizedBox(height: 20)`); match it rather than inventing a new one.

## 3. The alignment rules people notice

- **A fill never touches its text.** Any widget whose hover, press, selection
  or tile colour paints a shape (`ListTile`, `SwitchListTile`, `InkWell`,
  buttons in a bar) keeps padding between that shape's edge and its content.
  `contentPadding: EdgeInsets.zero` on a tile with a shape is the classic
  mistake: the text sits on the fill's edge and the control on the other.
- **A control keeps an inset from its container.** An icon button inside a
  pill, bar or field keeps at least `kSpaceXs` between its hover shape and the
  container edge, and its corner stays concentric with the container's.
- **Columns line up.** Icons share one column, titles share one column, and
  the trailing control of every row ends on the same edge as the content
  above it (fields, footer buttons). A field placed among rows uses
  `rowAlignedFieldDecoration` so it starts where the row titles start.
- **One rhythm per surface.** Gaps between sibling sections in one dialog are
  equal. A new section uses the gap the others already use.
- **Text fits.** Full labels, single column. No two-column tile grids that
  force ellipsis. Check French (`app_fr.arb`) strings, which run longer.

## 4. House design decisions

These were decided by the user; do not undo them while "cleaning up":

- Away from stock Material: no pills or circles for controls, no ink ripples,
  the radius ladder above. One accent colour everywhere.
- Surfaces follow the depth model in `theme.dart`: canvas `surfaceDim`,
  raised `surface`, troughs `boardColumnColor`. The docked sidebar stays a
  surface, never the canvas colour.
- Menus split by intent across surfaces (compose vs manage); never a "More"
  inside a "More". Sibling options collapse into a chip row.
- Nothing snaps. Every visible state flip animates, with the idiom that fits
  (fade, pop, morph, slide), not one idiom everywhere. A one-slot control
  swap never translates. Key the empty child of an `AnimatedSwitcher`.
- Propose a visual change one at a time, with a before/after, rather than
  bundling a redesign.

## 5. Strings and structure

- Every string through `context.l10n`, added to both `app_en.arb` and
  `app_fr.arb`, then `flutter gen-l10n`.
- Small widgets over long build methods; a large screen stays a coordinator.
- Always brace `if`; enums, not `bool`s, for behaviour-selecting parameters.

## 6. Look before saying it is done

Analyze and tests do not see a misaligned row. After any visual change:

1. Render it. Fastest: a throwaway golden test (`app/test/zz_probe_test.dart`
   pumping the widget in light and dark at a generous `physicalSize`, real
   fonts loaded in `setUpAll`), `flutter test --update-goldens`, read the PNG,
   delete both. Or the web preview.
2. Check the hover/pressed/selected state too, not only the resting one:
   that is where fills meet text.
3. Walk the checklist: fill-to-text padding, control-to-container inset,
   column alignment against the rows and fields above, equal section gaps,
   concentric corners, both themes, a phone width and a wide width, French
   strings.
4. Then `dart format` only the touched files, `flutter analyze`, and the
   relevant `flutter test` files.
