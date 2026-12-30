import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'state/text_color.dart';
import 'util/page_slide.dart';

// Note colors live in SettingsStore (user-customizable palette); this file
// only builds the app-wide themes.
//
// THE DEPTH MODEL. Three layers, and every surface in the app is one of them:
//
//   * the canvas ([ColorScheme.surfaceDim]) is the ground everything sits on —
//     the scaffold background, and nothing else;
//   * surfaces ([ColorScheme.surface]) rise off it: note cards, the top bar,
//     the sidebar, dialogs, menus and toasts;
//   * troughs ([boardColumnColor]) recess into it: board columns, the one
//     container that has to read as a region cards are dropped *into*.
//
// Both directions used to be a couple of RGB units wide, which is why the app
// read as one flat sheet: a white card on an F8F9FA canvas is a 1.04:1
// difference, invisible on anything but a good display. `test/theme_test.dart`
// pins the separation, along with the contrast rules below.

/// The app's default accent, amber. Users can override it in Settings;
/// [SettingsStore] stores the choice and feeds it back in as [buildTheme]'s
/// seed, so one color reseeds the whole Material scheme for both brightnesses.
const Color kDefaultAccent = Color(0xFFFBBC04);

/// A handful of pleasant seeds to pick from, the amber ([kDefaultAccent])
/// first so the out-of-the-box state reads as selected. Any hex is reachable
/// through the custom picker.
const List<Color> kAccentPresets = [
  kDefaultAccent, // Amber
  Color(0xFFFF7043), // Deep orange
  Color(0xFFEA4335), // Red
  Color(0xFFD81B60), // Pink
  Color(0xFF9334E6), // Purple
  Color(0xFF3F51B5), // Indigo
  Color(0xFF1A73E8), // Blue
  Color(0xFF00897B), // Teal
  Color(0xFF188038), // Green
  Color(0xFF5F6368), // Slate
];

/// The corner ladder. The bigger a surface, the rounder its corner, so a
/// control inside a card inside a dialog stays concentric:
///
///   4  [kRadiusXs]    checkboxes, tiny marks
///   6  [kRadiusSm]    sidebar rows, compact list rows
///   8  [kRadius]      controls: buttons, fields, chips, tags, tooltips,
///                     board columns
///   10 [kCardRadius]  note cards, menus, toasts
///   12 [kDialogRadius] dialogs, sheets
///
/// Nowhere near the pills and circles Material defaults to.
const double kRadiusXs = 4;
const double kRadiusSm = 6;
const double kRadius = 8;
const double kCardRadius = 10;
const double kMenuRadius = 10;

/// A menu row's height and the gap above the first row and below the last.
const double kMenuRowHeight = 40;
const double kMenuInset = 4;
const double _menuElevation = 6;
const double kDialogRadius = 12;

/// A checkbox's corner: at 18px anything rounder reads as a pill.
const BorderRadius kCheckBorderRadius = BorderRadius.all(
  Radius.circular(kRadiusXs),
);

/// The outline shared by editable checklist boxes and their previews.
const double kCheckBorderWidth = 2;

/// Shared layout rhythm for the compact controls built outside Material
/// components. Keeping these values together prevents individual features
/// from slowly drifting into slightly different spacings and icon sizes.
const double kSpaceXs = 4;
const double kSpaceSm = 8;

/// Between an icon and its label inside a chip or a compact row, and between
/// two closely tied lines (an error under the text it interrupts).
const double kSpaceInline = 6;

/// Between a line and the smaller line under it that qualifies it: a title
/// and its subtitle, a label and its hint.
const double kSpaceLineGap = 2;

/// An optical nudge inside a dense element, below the grid on purpose: a
/// row's rhythm in a compact list, a baseline fix, the gap between marks in
/// a chart. A 4px step is visibly too much there.
const double kSpaceHair = 2;

/// Half the gap between two selectable rows in a list (the sidebar, the
/// settings index, the collections list), so their highlights never touch.
const double kRowGap = 2;

/// Inside a chip: a reminder, a label, a collection tag. Tighter than the
/// grid vertically, because a chip's line height already carries its air.
const EdgeInsets kChipPadding = EdgeInsets.symmetric(
  horizontal: kSpaceSm,
  vertical: 3,
);

/// Inside a count badge or a key cap, which sit inline with text.
const EdgeInsets kBadgePadding = EdgeInsets.symmetric(
  horizontal: kSpaceInline,
  vertical: 2,
);
const double kSpaceMd = 12;
const double kSpaceLg = 16;
const double kCompactIconSize = 20;

/// The edge every modal surface keeps: dialogs, bottom sheets, and the
/// full-screen page a phone gets instead of a dialog. One number, because a
/// modal's footer has to line up with the body above it, and two modals opened
/// one after the other must not shift their content sideways. The Material
/// defaults (24 for a dialog, whatever each sheet hand-picked here) had the
/// app running three different insets at once.
const double kModalInset = 20;

/// Gap between a modal's header block (title, and any one-line explanation
/// under it) and the body it introduces.
const double kModalHeaderGap = 16;

/// The three insets a dialog is built from, shared with the hand-rolled sheets
/// through `ModalHeader`/`ModalFooter` so a sheet and a dialog showing the same
/// thing are laid out identically. The action row's buttons end on the
/// content edge, like a `ModalFooter`'s: a filled button's box would otherwise
/// hang past the body above it. Only the bottom is tighter, since a button
/// brings height of its own.
const EdgeInsets kModalTitlePadding = EdgeInsets.fromLTRB(
  kModalInset,
  kModalInset,
  kModalInset,
  0,
);
const EdgeInsets kModalContentPadding = EdgeInsets.fromLTRB(
  kModalInset,
  kModalHeaderGap,
  kModalInset,
  kModalInset,
);

const EdgeInsets kModalActionsPadding = EdgeInsets.fromLTRB(
  kModalInset,
  0,
  kModalInset,
  kModalInset - kSpaceSm,
);

/// The two widths a dialog comes in. Content decides which — a confirmation or
/// a single field is a [kDialogWidthCompact]; anything with a list, a grid or a
/// paragraph in it is a [kDialogWidth] — but nothing picks its own number, so
/// two dialogs opened in a row stay the same shape.
const double kDialogWidthCompact = 360;
const double kDialogWidth = 420;

/// [kRadius] as a [Radius]/[BorderRadius] for the many hand-rolled containers
/// that can't read a shape from the theme.
const Radius kRadiusCorner = Radius.circular(kRadius);
const BorderRadius kBorderRadius = BorderRadius.all(kRadiusCorner);
const BorderRadius kSmallBorderRadius = BorderRadius.all(
  Radius.circular(kRadiusSm),
);
const Radius kCardCorner = Radius.circular(kCardRadius);
const BorderRadius kCardBorderRadius = BorderRadius.all(kCardCorner);
const BorderRadius kDialogBorderRadius = BorderRadius.all(
  Radius.circular(kDialogRadius),
);

/// Inset of a tappable list row inside a dialog or sheet. Paired with
/// [kRoundedShape], its hover and press fill is a rounded tile with room
/// around the text, not a square band with the text against its edge.
const EdgeInsets kModalRowPadding = EdgeInsets.symmetric(horizontal: kSpaceSm);

/// The outline of a boxed text field, at [kRadius] like every other control.
/// Named rather than set theme-wide: see the note on `inputDecorationTheme`.
const OutlineInputBorder kFieldBorder = OutlineInputBorder(
  borderRadius: kBorderRadius,
);

/// A [RoundedRectangleBorder] at [kRadius], for widgets whose `shape` we set.
const RoundedRectangleBorder kRoundedShape = RoundedRectangleBorder(
  borderRadius: kBorderRadius,
);

/// The quietest line in the app: chrome seams, the top bar's underline, the
/// sidebar and drawer edges, the separators inside them. One opaque step off
/// the surface, so it reads the same over any fill behind it.
Color hairlineColor(ColorScheme scheme) => scheme.outlineVariant;

/// The line round a picture, translucent so it also shows over the picture's
/// own pixels: a white screenshot stands out from a white note.
Color pictureEdgeColor(ColorScheme scheme) =>
    scheme.onSurface.withValues(alpha: 0.14);

/// The quiet label over a group: "Pinned" above the grid, a sidebar section, a
/// settings section, a filter sheet's group. Sentence case in the muted text
/// colour, not tracked small caps: the accent marks what is selected, and a
/// loud header competes with the selection below it.
TextStyle? sectionLabelStyle(ThemeData theme) =>
    theme.textTheme.labelMedium?.copyWith(
      fontSize: 12,
      letterSpacing: 0,
      fontWeight: FontWeight.w500,
      color: theme.colorScheme.onSurfaceVariant,
    );

/// The wash behind a filter that excludes rather than matches: `hasnot:link`
/// on a chip, and the same operator tinted inside the search box.
///
/// Built exactly like the accent wash `secondaryContainer` carries (the same
/// alpha, over the same surface) but from the scheme's error hue, so an
/// excluding filter is legibly the negative of a matching one at a glance
/// while still reading as one of this app's washes. It cannot come from the
/// accent itself: two weights of one hue say "more" and "less", not "with"
/// and "without". `tertiaryContainer` was the other candidate and is worse —
/// it is whatever third hue `fromSeed` happened to derive, so it would drift
/// with the accent someone picks in Settings instead of meaning something.
///
/// Text on it is the app's ordinary body colour, like every other wash here
/// (5:1 or better against it for every accent, in both themes). Colour is
/// never the only signal: where someone's accent is itself a red, the two
/// washes land within about 1.1:1 of each other, so the chip also carries a
/// block glyph and spells the negative operator out.
Color excludedFilterColor(ColorScheme scheme) => Color.alphaBlend(
  scheme.error.withValues(
    alpha: scheme.brightness == Brightness.light
        ? _washAlphaLight
        : _washAlphaDark,
  ),
  scheme.surface,
);

/// Added and removed lines in a note's history: the row's tint, the stronger
/// [mark] behind its reworded words, and its [sign]. Fixed per brightness
/// rather than taken from the accent, since green and red carry the meaning;
/// the sign repeats it for anyone who cannot tell them apart.
typedef DiffColors = ({Color tint, Color mark, Color sign});

({DiffColors added, DiffColors removed}) diffColors(ColorScheme scheme) =>
    scheme.brightness == Brightness.light
    ? (
        added: (
          tint: const Color(0xFFE1F4E6),
          mark: const Color(0xFFABE0BA),
          sign: const Color(0xFF0E5A2B),
        ),
        removed: (
          tint: const Color(0xFFFCE6E4),
          mark: const Color(0xFFF3BAB4),
          sign: const Color(0xFFA3211B),
        ),
      )
    : (
        added: (
          tint: const Color(0xFF14281B),
          mark: const Color(0xFF27603A),
          sign: const Color(0xFF9BE0AE),
        ),
        removed: (
          tint: const Color(0xFF341A18),
          mark: const Color(0xFF73302B),
          sign: const Color(0xFFFFB4AB),
        ),
      );

/// How far a card rises off whatever it sits on.
enum CardLift { resting, raised }

/// A card's shadow: barely there at rest, where the card's edge does the work,
/// and a soft, pulled-in drop when raised. The negative spread keeps the blur
/// from haloing past the corners. Dark needs far more opacity for the same
/// lift, since there is little light left to take away.
List<BoxShadow> cardShadow(ColorScheme scheme, CardLift lift) {
  final dark = scheme.brightness == Brightness.dark;
  Color ink(double light, double inDark) =>
      _shadowInk.withValues(alpha: dark ? inDark : light);

  return switch (lift) {
    CardLift.resting => [
      BoxShadow(
        color: ink(0.04, 0.3),
        offset: const Offset(0, 1),
        blurRadius: 1,
      ),
      BoxShadow(
        color: ink(0.06, 0.3),
        offset: const Offset(0, 4),
        blurRadius: 10,
        spreadRadius: -6,
      ),
    ],
    CardLift.raised => [
      BoxShadow(
        color: ink(0.12, 0.48),
        offset: const Offset(0, 8),
        blurRadius: 20,
        spreadRadius: -8,
      ),
      BoxShadow(
        color: ink(0.06, 0.32),
        offset: const Offset(0, 1),
        blurRadius: 3,
        spreadRadius: -1,
      ),
    ],
  };
}

/// Shadows are cast in a deep ink rather than pure black, which reads muddy
/// on a tinted canvas.
const Color _shadowInk = Color(0xFF0D101A);

/// The fill behind code in a note: a veil of the text colour rather than a
/// surface of its own, so it reads as recessed on every note colour.
Color codeFillColor(ColorScheme scheme) => scheme.onSurface.withValues(
  alpha: scheme.brightness == Brightness.light ? 0.06 : 0.09,
);

/// The tray behind the editor's formatting buttons: a trough in the note,
/// drawn as a veil so it recesses into every note colour. Fainter than
/// [codeFillColor], since a button's hover shape has to read on top of it.
Color toolbarTrayColor(ColorScheme scheme) => scheme.onSurface.withValues(
  alpha: scheme.brightness == Brightness.light ? 0.04 : 0.06,
);

/// The ink a note's background pattern is drawn in: faint enough that text
/// over it keeps its contrast, on any note colour.
Color notePatternInk(ColorScheme scheme) => scheme.onSurface.withValues(
  alpha: scheme.brightness == Brightness.light ? 0.09 : 0.12,
);

/// Syntax colours for code blocks, one per token kind. Fixed hues rather
/// than the accent, so code reads the same in every theme, tuned per
/// brightness for contrast on light and dark notes.
({
  Color keyword,
  Color string,
  Color number,
  Color comment,
  Color type,
  Color call,
})
codeSyntaxColors(ColorScheme scheme) {
  final light = scheme.brightness == Brightness.light;
  return (
    keyword: light ? const Color(0xFF8E3FB5) : const Color(0xFFD7A2F0),
    string: light ? const Color(0xFF2F7D32) : const Color(0xFF9CD69A),
    number: light ? const Color(0xFFB35A00) : const Color(0xFFF2B572),
    comment: scheme.onSurfaceVariant,
    type: light ? const Color(0xFF0B6E99) : const Color(0xFF7FCBEB),
    call: light ? const Color(0xFF3A55B5) : const Color(0xFFA6B8F5),
  );
}

/// Coloured text in a markdown note, legible on a card in either brightness.
Color tintedTextColor(ColorScheme scheme, TextTint tint) {
  final light = scheme.brightness == Brightness.light;
  return switch (tint) {
    TextTint.red => light ? const Color(0xFFC62828) : const Color(0xFFF2908A),
    TextTint.orange =>
      light ? const Color(0xFFA85400) : const Color(0xFFF2B572),
    TextTint.yellow =>
      light ? const Color(0xFF7D6300) : const Color(0xFFE8CF6B),
    TextTint.green => light ? const Color(0xFF2F7D32) : const Color(0xFF9CD69A),
    TextTint.blue => light ? const Color(0xFF1F62B8) : const Color(0xFF8FBFF5),
    TextTint.purple =>
      light ? const Color(0xFF8E3FB5) : const Color(0xFFD7A2F0),
    TextTint.pink => light ? const Color(0xFFB8327A) : const Color(0xFFF29BC4),
  };
}

/// The background behind coloured text, soft enough for ordinary text on it.
Color tintedFillColor(ColorScheme scheme, TextTint tint) {
  final light = scheme.brightness == Brightness.light;
  return switch (tint) {
    TextTint.red => light ? const Color(0xFFFAD4D1) : const Color(0xFF6B2F2C),
    TextTint.orange =>
      light ? const Color(0xFFFBDDBB) : const Color(0xFF6A4420),
    TextTint.yellow =>
      light ? const Color(0xFFFBEFA6) : const Color(0xFF5F5318),
    TextTint.green => light ? const Color(0xFFCDEBCD) : const Color(0xFF2C5731),
    TextTint.blue => light ? const Color(0xFFCFE3FA) : const Color(0xFF264D78),
    TextTint.purple =>
      light ? const Color(0xFFEAD6F5) : const Color(0xFF573169),
    TextTint.pink => light ? const Color(0xFFF9D3E4) : const Color(0xFF692F4C),
  };
}

/// The fill behind a board column: the trough of the depth model at the top of
/// this file. A step under the canvas in light; in dark, where the canvas is
/// already near black, a step above it, with the cards rising further. Takes
/// the canvas's hue, so it keeps the accent's tint and moves with it.
Color boardColumnColor(ColorScheme scheme) =>
    _neutralLike(scheme, _Neutral.trough);

/// The edge of a board column: one step further than the trough, and in dark
/// still short of the card fill, so the column never reads as an outline
/// drawn over the board.
Color boardColumnBorderColor(ColorScheme scheme) =>
    _neutralLike(scheme, _Neutral.troughBorder);

/// [role] in the canvas's hue and saturation. Its lightness follows how far
/// the canvas is between dark and light, so it fades with the theme;
/// `brightness` would flip it halfway.
Color _neutralLike(ColorScheme scheme, _Neutral role) {
  const canvas = _Neutral.canvas;
  final ground = HSLColor.fromColor(scheme.surfaceDim);
  final light =
      ((ground.lightness - canvas.dark) / (canvas.light - canvas.dark)).clamp(
        0.0,
        1.0,
      );
  return ground
      .withLightness(role.dark + (role.light - role.dark) * light)
      .toColor();
}

/// How much accent a wash carries over [ColorScheme.surface]: the selected
/// sidebar row, an active chip. [excludedFilterColor] is built the same way.
const double _washAlphaLight = 0.34;
const double _washAlphaDark = 0.30;

/// How much of the accent's hue bleeds into the app's neutrals.
///
/// The neutrals are a zinc-like grey scale carrying the accent's *hue* at a
/// low, fixed saturation: amber gives stone, blue gives slate, and every
/// surface moves together when someone changes their accent in Settings.
/// Saturation is pinned here rather than inherited from the seed so that a
/// vivid accent tints the chrome no harder than a muted one does.
const double _neutralTintLight = 0.06;
const double _neutralTintDark = 0.05;

/// The lightness of each neutral role, light and dark. The canvas sits a step
/// under white surfaces, and edges are one quiet line; the separation between
/// a card and the canvas comes from that edge more than from the fill.
enum _Neutral {
  canvas(0.955, 0.035),
  surface(1, 0.1),
  surfaceBright(1, 0.17),
  surfaceContainerLowest(1, 0.03),
  surfaceContainerLow(0.982, 0.11),
  surfaceContainer(0.962, 0.13),
  surfaceContainerHigh(0.945, 0.15),
  surfaceContainerHighest(0.915, 0.17),
  trough(0.92, 0.06),
  troughBorder(0.88, 0.085),
  onSurface(0.06, 0.96),
  onSurfaceVariant(0.40, 0.66),
  outline(0.66, 0.44),
  outlineVariant(0.875, 0.18);

  final double light;
  final double dark;
  const _Neutral(this.light, this.dark);
}

/// Under this, a seed is a grey and `HSLColor` reports a meaningless hue for
/// it. Tinting by that hue would turn the whole app pink.
const double _minTintableSaturation = 0.06;

/// [role] carrying the accent's hue. See [_neutralTintLight].
Color _neutral(Color seed, _Neutral role, {required bool light}) {
  final hsl = HSLColor.fromColor(seed);
  final tint = hsl.saturation < _minTintableSaturation
      ? 0.0
      : (light ? _neutralTintLight : _neutralTintDark);
  return hsl
      .withSaturation(tint)
      .withLightness(light ? role.light : role.dark)
      .toColor();
}

/// Black or white, whichever the accent can actually carry. A yellow accent
/// takes near-black text; a navy one takes white. Reading it off the fill
/// rather than off the theme is what lets a single rule serve any accent
/// someone picks in Settings.
///
/// Where the two are close (a mid-tone accent clears roughly 4.5:1 either way)
/// white wins, which is the conventional look; ink only takes over when it is
/// clearly the more legible of the two.
Color _onAccent(Color fill) {
  const ink = Color(0xFF1B1A16);
  double contrast(Color a, Color b) {
    final l1 = a.computeLuminance(), l2 = b.computeLuminance();
    return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
  }

  return contrast(ink, fill) > contrast(Colors.white, fill) * 1.2
      ? ink
      : Colors.white;
}

/// Status bar icons legible over a [brightness] theme.
SystemUiOverlayStyle statusBarStyle(Brightness brightness) =>
    (brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark)
        .copyWith(statusBarColor: Colors.transparent);

ThemeData buildTheme(
  Brightness brightness, {
  Color seed = kDefaultAccent,
  String? fontFamily,
}) {
  final light = brightness == Brightness.light;
  Color neutral(_Neutral role) => _neutral(seed, role, light: light);

  // The canvas: the floor of the depth model above. A near-white grey under
  // white cards in light, near black under raised cards in dark; the cards'
  // edges carry the separation (see [hairlineColor]).
  final canvas = neutral(_Neutral.canvas);
  final surface = neutral(_Neutral.surface);
  final onSurface = neutral(_Neutral.onSurface);

  // M3 derives `primary` by dropping the seed to tone 40 (tone 80 in dark) so
  // that accent-coloured *text* clears 4.5:1 on a surface. For a yellow seed
  // that tone is brown, and the app's most prominent control — a filled button
  // — was rendering the brand amber as mud. So the accent gets two roles:
  // `primary` keeps M3's readable tone for text and icons, and
  // `primaryContainer` becomes the accent at full strength, for the places the
  // accent is a *fill* and the text sits on top of it (buttons, the FAB, the
  // avatar, chat bubbles). `secondaryContainer` is the same accent worn quietly
  // — the wash behind a selected row or an active chip.
  final accent = seed;
  final onAccent = _onAccent(accent);
  final accentWash = Color.alphaBlend(
    accent.withValues(alpha: light ? _washAlphaLight : _washAlphaDark),
    surface,
  );
  final seeded = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
  final scheme = seeded.copyWith(
    primaryContainer: accent,
    onPrimaryContainer: onAccent,
    secondaryContainer: accentWash,
    // A wash is a background, not a container in M3's sense: the text on it is
    // the app's ordinary body colour, at full strength.
    onSecondaryContainer: onSurface,
    surface: surface,
    onSurface: onSurface,
    onSurfaceVariant: neutral(_Neutral.onSurfaceVariant),
    outline: neutral(_Neutral.outline),
    outlineVariant: neutral(_Neutral.outlineVariant),
    surfaceDim: canvas,
    surfaceBright: neutral(_Neutral.surfaceBright),
    surfaceContainerLowest: neutral(_Neutral.surfaceContainerLowest),
    surfaceContainerLow: neutral(_Neutral.surfaceContainerLow),
    surfaceContainer: neutral(_Neutral.surfaceContainer),
    surfaceContainerHigh: neutral(_Neutral.surfaceContainerHigh),
    surfaceContainerHighest: neutral(_Neutral.surfaceContainerHighest),
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    pageTransitionsTheme: PageSlideTransitionsBuilder.theme,
    // Null keeps the platform's own UI font.
    fontFamily: fontFamily,
    scaffoldBackgroundColor: canvas,
    // No ink ripple: a press darkens the control's own shape, the way a
    // desktop app answers a click, instead of Material's spreading splash.
    splashFactory: NoSplash.splashFactory,
    hoverColor: scheme.onSurface.withValues(alpha: light ? 0.045 : 0.06),
    highlightColor: scheme.onSurface.withValues(alpha: light ? 0.08 : 0.10),
    focusColor: scheme.onSurface.withValues(alpha: light ? 0.08 : 0.10),
  );
  final menuShadow = _shadowInk.withValues(alpha: light ? 0.16 : 0.5);
  final menuShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(kMenuRadius),
    side: BorderSide(color: scheme.outlineVariant),
  );
  final menuText = base.textTheme.bodyMedium?.copyWith(color: scheme.onSurface);
  return base.copyWith(
    // Chrome is a surface, not the canvas: the home screen's hand-rolled top
    // bar has always painted itself `surface`, and every other screen's app
    // bar now matches it, so the band across the top of the app is the same
    // paper everywhere instead of dissolving into the background on some
    // screens and not others.
    appBarTheme: base.appBarTheme.copyWith(
      // Set, not derived: an app bar guesses it from its own background, and
      // a transparent one (the editor's) reads as black.
      systemOverlayStyle: statusBarStyle(scheme.brightness),
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    drawerTheme: base.drawerTheme.copyWith(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      // Material rounds the drawer's trailing edge to 16; that lone big curve
      // reads as a different app next to everything else here. The side gives
      // it the same seam the top bar draws, only the trailing edge is ever
      // on screen, the other three sit under the device bezel.
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.horizontal(right: kRadiusCorner),
        side: BorderSide(color: hairlineColor(scheme)),
      ),
      endShape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.horizontal(left: kRadiusCorner),
        side: BorderSide(color: hairlineColor(scheme)),
      ),
    ),
    // Every rule in the app, including the separators inside the drawer.
    dividerTheme: base.dividerTheme.copyWith(color: hairlineColor(scheme)),
    // The drawer's selection indicator defaults to a stadium (fully rounded)
    // pill. Square it off to match the sidebar rail's own selection fill,
    // which is hand-rolled at [kRadius] (see _RowHighlight in app_drawer.dart).
    navigationDrawerTheme: base.navigationDrawerTheme.copyWith(
      indicatorShape: kRoundedShape,
    ),
    // Near-square corners everywhere the theme reaches. Hand-rolled containers
    // in individual widgets use [kBorderRadius]/[kRoundedShape] to match.
    cardTheme: base.cardTheme.copyWith(shape: kRoundedShape),
    // Everything that floats is a `surface`, the same paper a note card is
    // made of: M3's default puts dialogs on `surfaceContainerHigh`, which in
    // this ladder sits within a couple of units of the canvas and left a
    // dialog looking like a patch of background with a scrim around it.
    // Only the action row's inset is theme-wide: the title/content insets are
    // not settable here in this Flutter version, and a text style frozen from
    // `base` would lose its size (the geometry is localized in later), so
    // [AppDialog] applies both and every dialog in the app goes through it.
    dialogTheme: base.dialogTheme.copyWith(
      shape: const RoundedRectangleBorder(borderRadius: kDialogBorderRadius),
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      actionsPadding: kModalActionsPadding,
    ),
    // Popup menus borrow the compact, outlined floating-surface treatment used
    // by the motion preview: enough separation from the canvas without a
    // heavy Material dialog feel.
    //
    // Popup menus and anchored menus (with their submenus) are two Flutter
    // widgets for one thing on screen, so both get the same surface, row
    // text and icon size.
    popupMenuTheme: base.popupMenuTheme.copyWith(
      color: scheme.surface,
      elevation: _menuElevation,
      surfaceTintColor: Colors.transparent,
      shadowColor: menuShadow,
      menuPadding: const EdgeInsets.symmetric(vertical: kMenuInset),
      shape: menuShape,
      labelTextStyle: WidgetStatePropertyAll(menuText),
      iconColor: scheme.onSurfaceVariant,
      iconSize: kCompactIconSize,
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(_menuElevation),
        shadowColor: WidgetStatePropertyAll(menuShadow),
        // Inset on every side, so a highlighted row sits inside the menu
        // with the same gap all round instead of only above the first row
        // and below the last.
        padding: const WidgetStatePropertyAll(EdgeInsets.all(kMenuInset)),
        shape: WidgetStatePropertyAll(menuShape),
      ),
      submenuIcon: WidgetStatePropertyAll(
        Icon(
          Icons.chevron_right,
          size: kCompactIconSize,
          color: scheme.onSurfaceVariant,
        ),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(160, kMenuRowHeight)),
        // Concentric with the menu: its radius less the inset around rows.
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(
              Radius.circular(kMenuRadius - kMenuInset),
            ),
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: kSpaceMd),
        ),
        iconSize: const WidgetStatePropertyAll(kCompactIconSize),
        iconColor: WidgetStatePropertyAll(scheme.onSurfaceVariant),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurface.withValues(alpha: 0.38)
              : scheme.onSurface,
        ),
        textStyle: WidgetStatePropertyAll(menuText),
      ),
    ),
    bottomSheetTheme: base.bottomSheetTheme.copyWith(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(kDialogRadius),
        ),
      ),
    ),
    // NOTE: no inputDecorationTheme border override on purpose. The fields
    // that opt into an outline (login, chat, settings) use [kFieldBorder].
    // Forcing
    // per-state borders here would also override the many `InputBorder.none`
    // fields (editor title/body, search, quick-add) and draw boxes they never
    // wanted.
    // The app's one loud control, and the only place the accent appears at
    // full strength across a whole shape. It wears `primaryContainer` (see the
    // accent note above) rather than `primary`, so the brand colour arrives as
    // itself instead of as M3's readable-on-white tone of it.
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(kRoundedShape),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurface.withValues(alpha: 0.12)
              : scheme.primaryContainer,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurface.withValues(alpha: 0.38)
              : scheme.onPrimaryContainer,
        ),
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.pressed)
              ? scheme.onPrimaryContainer.withValues(alpha: 0.12)
              : states.contains(WidgetState.hovered)
              ? scheme.onPrimaryContainer.withValues(alpha: 0.08)
              : null,
        ),
      ),
    ),
    elevatedButtonTheme: const ElevatedButtonThemeData(
      style: ButtonStyle(shape: WidgetStatePropertyAll(kRoundedShape)),
    ),
    outlinedButtonTheme: const OutlinedButtonThemeData(
      style: ButtonStyle(shape: WidgetStatePropertyAll(kRoundedShape)),
    ),
    textButtonTheme: const TextButtonThemeData(
      style: ButtonStyle(shape: WidgetStatePropertyAll(kRoundedShape)),
    ),
    chipTheme: base.chipTheme.copyWith(shape: kRoundedShape),
    // Icon buttons hover as a rounded square like every other control, not
    // Material's circle.
    iconButtonTheme: const IconButtonThemeData(
      style: ButtonStyle(shape: WidgetStatePropertyAll(kRoundedShape)),
    ),
    // A checked box is the accent at full strength, the same fill a filled
    // button wears, so ticking a task reads as the brand colour, not M3's
    // darker text tone of it.
    checkboxTheme: base.checkboxTheme.copyWith(
      shape: const RoundedRectangleBorder(borderRadius: kCheckBorderRadius),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.primaryContainer
            : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(scheme.onPrimaryContainer),
    ),
    listTileTheme: base.listTileTheme.copyWith(shape: kRoundedShape),
    // Flat track and thumb in the app's own colours rather than M3's outlined
    // track with a growing thumb.
    switchTheme: SwitchThemeData(
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.primaryContainer
            : scheme.onSurface.withValues(alpha: 0.14),
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.onPrimaryContainer
            : (light ? Colors.white : scheme.onSurfaceVariant),
      ),
      thumbIcon: const WidgetStatePropertyAll(null),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(kRadius),
      thumbColor: WidgetStatePropertyAll(
        scheme.onSurface.withValues(alpha: 0.16),
      ),
    ),
    // SegmentedButton defaults to a stadium (pill) shape, square it off.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        // Narrower than Material's 12, so four French labels ("Moyenne")
        // still fit a phone's width on one line.
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: kSpaceSm),
        ),
        shape: WidgetStatePropertyAll(
          kRoundedShape.copyWith(side: BorderSide(color: scheme.outline)),
        ),
      ),
    ),
    floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
      shape: kRoundedShape,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
    ),
    // Light "elevated toast" snackbars, a raised surface card, not the dark
    // inverse bar, so they read as native to the note cards. showAppSnack
    // (util/snack.dart) fills in a tinted leading icon chip. The outline is
    // what keeps it a card: a toast lands over the canvas *and* over white
    // note cards, so the shadow alone cannot be trusted to draw its edge.
    snackBarTheme: base.snackBarTheme.copyWith(
      behavior: SnackBarBehavior.floating,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 96, 16),
      width: null,
      elevation: 6,
      backgroundColor: scheme.surface,
      contentTextStyle: base.textTheme.bodyMedium?.copyWith(
        color: scheme.onSurface,
        fontSize: 13.5,
      ),
      actionTextColor: scheme.primary,
      closeIconColor: scheme.onSurfaceVariant,
      shape: RoundedRectangleBorder(
        borderRadius: kCardBorderRadius,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    // A small raised label in the app's surface colours instead of M3's dark
    // grey slab.
    tooltipTheme: base.tooltipTheme.copyWith(
      waitDuration: const Duration(milliseconds: 600),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      textStyle: base.textTheme.labelSmall?.copyWith(color: scheme.onSurface),
      decoration: BoxDecoration(
        color: light ? scheme.surface : scheme.surfaceBright,
        borderRadius: kBorderRadius,
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: cardShadow(scheme, CardLift.raised),
      ),
    ),
  );
}
