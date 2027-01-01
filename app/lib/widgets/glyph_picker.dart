import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/settings_store.dart';
import '../theme.dart';
import '../util/label_style.dart';
import '../util/motion.dart';
import '../util/platform.dart';
import 'form_dialog.dart';

/// The colour and icon pickers shared by everything that carries the app's
/// label glyph vocabulary: labels themselves, and saved smart views. One
/// implementation so the two never drift apart visually.

/// One tappable colour circle. A null [color] is the "default" slot (theme
/// colour, shown as a neutral swatch) or the way to one, as [emptyIcon] says.
class ColorDot extends StatelessWidget {
  final Color? color;
  final IconData emptyIcon;
  final bool selected;
  final VoidCallback onTap;
  const ColorDot({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
    this.emptyIcon = Icons.format_color_reset_outlined,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = color;
    final onFill =
        fill != null &&
            ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? Colors.white
        : Colors.black87;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      // The ring thickens into place and the check pops in, so picking a
      // colour is something you watch land rather than a redraw.
      child: AnimatedContainer(
        duration: Motion.fast,
        curve: Motion.standard,
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: fill ?? scheme.surfaceContainerHighest,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? scheme.onSurface : scheme.outlineVariant,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: AnimatedSwitcher(
          duration: Motion.fast,
          switchInCurve: Motion.swapInPop,
          switchOutCurve: Motion.swapOut,
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: selected
              ? Icon(
                  Icons.check,
                  key: const ValueKey('check'),
                  size: 18,
                  color: fill == null ? scheme.onSurfaceVariant : onFill,
                )
              : fill == null
              ? Icon(
                  emptyIcon,
                  key: const ValueKey('empty'),
                  size: 18,
                  color: scheme.onSurfaceVariant,
                )
              : const SizedBox.shrink(key: ValueKey('none')),
        ),
      ),
    );
  }
}

/// The colours a label or a smart view may take: a "default" slot, then the
/// accent presets. [color] and [onChanged] speak `#RRGGBB`, null for default.
class ColorDotRow extends StatelessWidget {
  final String? color;
  final ValueChanged<String?> onChanged;

  const ColorDotRow({super.key, required this.color, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final selected = color == null ? null : PaletteEntry.hexToColor(color);
    return Wrap(
      spacing: kSpaceSm,
      runSpacing: kSpaceSm,
      children: [
        ColorDot(
          color: null,
          selected: color == null,
          onTap: () => onChanged(null),
        ),
        for (final preset in kAccentPresets)
          ColorDot(
            color: preset,
            selected: preset == selected,
            onTap: () => onChanged(PaletteEntry.colorToHex(preset)),
          ),
      ],
    );
  }
}

const double _cellSize = 40;
const double _cellGap = 8;

/// The inline picker's grid, "All icons" included.
const int _inlineRows = 2;
const int _inlineColumns = 8;

/// The browser's grid cells stretch to fill a row up to this.
const double _browserCellExtent = 48;
const double _browserWidth = 640;
const double _browserHeight = 560;
const double _railWidth = 188;

/// The curated icons, two rows of them inline: a leading "default" slot (no
/// custom icon), the most common picks, and a last cell that opens the whole
/// set to search and browse.
///
/// ```text
///   [def] [*] [flag] [heart] ... [work]
///   [home] ...            [picked] [All]
/// ```
///
/// An icon picked from the full set takes the slot before "All", so the
/// choice stays in sight.
class IconGrid extends StatelessWidget {
  final String? selected;
  final Color tint;
  final IconData defaultIcon;
  final ValueChanged<String?> onSelect;
  const IconGrid({
    super.key,
    required this.selected,
    required this.tint,
    this.defaultIcon = kDefaultLabelIcon,
    required this.onSelect,
  });

  Future<void> _browse(BuildContext context) async {
    final picked = await IconBrowser.show(
      context,
      selected: selected,
      tint: tint,
    );
    if (picked != null) {
      onSelect(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Less the default slot and "All".
    final common = [
      for (final glyph in kGlyphs.take(_inlineColumns * _inlineRows - 2))
        glyph.key,
    ];
    final selected = this.selected;
    final known = selected != null && kLabelIcons.containsKey(selected);
    final lastKey = known && !common.contains(selected)
        ? selected
        : common.last;

    final cells = <Widget>[
      _GlyphCell(
        icon: defaultIcon,
        name: context.l10n.colorDefault,
        selected: !known,
        tint: tint,
        size: null,
        onTap: () => onSelect(null),
      ),
      for (final key in common.take(common.length - 1))
        _GlyphCell(
          icon: kLabelIcons[key]!,
          name: _nameOf(key),
          selected: selected == key,
          tint: tint,
          size: null,
          onTap: () => onSelect(key),
        ),
      // The slot an icon from the full set lands in pops its new glyph in
      // place rather than shifting the row along.
      AnimatedSwitcher(
        duration: Motion.fast,
        switchInCurve: Motion.swapInPop,
        switchOutCurve: Motion.swapOut,
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, ?current]),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: animation, child: child),
        ),
        child: _GlyphCell(
          key: ValueKey(lastKey),
          icon: kLabelIcons[lastKey]!,
          name: _nameOf(lastKey),
          selected: selected == lastKey,
          tint: tint,
          size: null,
          onTap: () => onSelect(lastKey),
        ),
      ),
      _MoreCell(onTap: () => _browse(context)),
    ];

    // A fixed grid whose cells flex rather than a measured wrap: the dialogs
    // hosting it ask for intrinsic sizes, which a LayoutBuilder cannot give.
    // Capped so a roomy pane keeps the cells at their usual size.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth:
              _inlineColumns * _cellSize + (_inlineColumns - 1) * _cellGap,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < _inlineRows; row++) ...[
              if (row > 0) const SizedBox(height: _cellGap),
              Row(
                children: [
                  for (var col = 0; col < _inlineColumns; col++) ...[
                    if (col > 0) const SizedBox(width: _cellGap),
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: cells[row * _inlineColumns + col],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Opens the full set. Filled and borderless, so it reads as a way to more
/// icons rather than as one more icon to pick.
class _MoreCell extends StatelessWidget {
  final VoidCallback onTap;

  const _MoreCell({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: context.l10n.allIcons,
      waitDuration: Motion.slow,
      child: Semantics(
        button: true,
        label: context.l10n.allIcons,
        excludeSemantics: true,
        child: Material(
          color: scheme.surfaceContainerHighest,
          borderRadius: kBorderRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Icon(
              Icons.more_horiz,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

String _nameOf(String key) =>
    kGlyphs.firstWhere((glyph) => glyph.key == key).name;

/// One icon to pick. The cell fills with the tint and the glyph takes it as
/// it is chosen, rather than snapping.
class _GlyphCell extends StatelessWidget {
  final IconData icon;
  final String name;
  final bool selected;
  final Color tint;
  final VoidCallback onTap;

  /// Null lets the grid around the cell size it.
  final double? size;

  const _GlyphCell({
    super.key,
    required this.icon,
    required this.name,
    required this.selected,
    required this.tint,
    required this.onTap,
    this.size = _cellSize,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: name,
      waitDuration: Motion.slow,
      child: Semantics(
        button: true,
        selected: selected,
        label: name,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: kBorderRadius,
          child: AnimatedContainer(
            duration: Motion.fast,
            curve: Motion.standard,
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: kBorderRadius,
              color: selected
                  ? tint.withValues(alpha: 0.18)
                  : tint.withValues(alpha: 0),
            ),
            // Drawn over the cell, so thickening it never nudges the glyph.
            foregroundDecoration: BoxDecoration(
              borderRadius: kBorderRadius,
              border: Border.all(
                color: selected ? tint : scheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: selected ? tint : scheme.onSurface),
              duration: Motion.fast,
              curve: Motion.standard,
              builder: (context, color, _) =>
                  Icon(icon, size: 20, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every curated icon, to search by name and browse by category. A phone
/// gets a sheet with the categories in a strip; a wide window a dialog with
/// them in a rail beside the grid.
///
/// ```text
///   wide                                 narrow
///   +----------+-------------------+    | [Search icons        ] |
///   | All      | [Search icons   ] |    | [All][Essentials][...] |
///   | Essent.. | ESSENTIALS        |    | [] [] [] [] [] [] []   |
///   | Work     | [] [] [] [] [] [] |    | [] [] [] [] [] [] []   |
///   +----------+-------------------+
/// ```
class IconBrowser extends StatefulWidget {
  final String? selected;
  final Color tint;

  const IconBrowser({super.key, required this.selected, required this.tint});

  /// The key picked, or null when dismissed.
  static Future<String?> show(
    BuildContext context, {
    required String? selected,
    required Color tint,
  }) => showAdaptiveSelectionSurface<String>(
    context,
    isScrollControlled: true,
    maxWidth: _browserWidth,
    builder: (_) => IconBrowser(selected: selected, tint: tint),
  );

  @override
  State<IconBrowser> createState() => _IconBrowserState();
}

class _IconBrowserState extends State<IconBrowser> {
  final _search = TextEditingController();

  /// Null browses every category at once.
  GlyphCategory? _category;

  String get _query => _search.text.trim();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(String key) => Navigator.of(context).pop(key);

  void _choose(GlyphCategory? category) => setState(() {
    _category = category;
    // Choosing a category browses it; a leftover search would hide it.
    _search.clear();
  });

  @override
  Widget build(BuildContext context) {
    final sheet = modalIsSheet(context);
    final height = MediaQuery.sizeOf(context).height * (sheet ? 0.75 : 0.8);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            sheet ? kModalInset : kSpaceLg,
            sheet ? 0 : kModalInset,
            sheet ? kModalInset : kModalInset,
            kSpaceSm,
          ),
          child: _SearchField(
            controller: _search,
            onChanged: () => setState(() {}),
          ),
        ),
        if (sheet)
          _CategoryStrip(
            selected: _query.isEmpty ? _category : null,
            onSelected: _choose,
          ),
        Expanded(
          child: AnimatedSwitcher(
            duration: Motion.fast,
            switchInCurve: Motion.swapIn,
            switchOutCurve: Motion.swapOut,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            ),
            child: _results(sheet),
          ),
        ),
      ],
    );

    return SizedBox(
      height: sheet ? height : _browserHeight.clamp(0, height),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ModalHeader(
            title: context.l10n.chooseIcon,
            subtitle: context.l10n.iconsCount(kGlyphs.length),
            onClose: sheet ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: kSpaceSm),
          Expanded(
            child: sheet
                ? body
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: _railWidth,
                        child: _CategoryRail(
                          selected: _query.isEmpty ? _category : null,
                          onSelected: _choose,
                        ),
                      ),
                      Expanded(child: body),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _results(bool sheet) {
    final query = _query;
    final pad = EdgeInsets.fromLTRB(
      sheet ? kModalInset : kSpaceLg,
      kSpaceXs,
      kModalInset,
      kModalInset,
    );
    if (query.isNotEmpty) {
      final found = [
        for (final glyph in kGlyphs)
          if (glyph.matches(query)) glyph,
      ];
      if (found.isEmpty) {
        return _NoMatches(key: ValueKey(('none', query)), query: query);
      }
      return CustomScrollView(
        key: const ValueKey('search'),
        slivers: [SliverPadding(padding: pad, sliver: _grid(found))],
      );
    }

    final categories = _category == null ? GlyphCategory.values : [_category!];
    return CustomScrollView(
      key: ValueKey(_category),
      slivers: [
        for (final category in categories) ...[
          if (_category == null)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                pad.left + kSpaceXs,
                kSpaceMd,
                pad.right,
                kSpaceSm,
              ),
              sliver: SliverToBoxAdapter(
                child: Text(
                  category.label,
                  style: sectionLabelStyle(Theme.of(context)),
                ),
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              pad.left,
              _category == null ? 0 : kSpaceXs,
              pad.right,
              category == categories.last ? pad.bottom : 0,
            ),
            sliver: _grid([
              for (final glyph in kGlyphs)
                if (glyph.category == category) glyph,
            ]),
          ),
        ],
      ],
    );
  }

  Widget _grid(List<Glyph> glyphs) => SliverGrid(
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: _browserCellExtent,
      mainAxisSpacing: _cellGap,
      crossAxisSpacing: _cellGap,
    ),
    delegate: SliverChildBuilderDelegate((context, index) {
      final glyph = glyphs[index];
      return _GlyphCell(
        icon: glyph.icon,
        name: glyph.name,
        selected: glyph.key == widget.selected,
        tint: widget.tint,
        size: null,
        onTap: () => _pick(glyph.key),
      );
    }, childCount: glyphs.length),
  );
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onChanged;

  const _SearchField({required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final empty = controller.text.isEmpty;
    return TextField(
      controller: controller,
      // A phone keeps the icons in view until someone asks to type.
      autofocus: !isTouchPrimaryPlatform,
      textInputAction: TextInputAction.search,
      onChanged: (_) => onChanged(),
      decoration: InputDecoration(
        isDense: true,
        border: kFieldBorder,
        hintText: context.l10n.searchIcons,
        prefixIcon: const Icon(Icons.search, size: kCompactIconSize),
        suffixIcon: AnimatedSwitcher(
          duration: Motion.fast,
          switchInCurve: Motion.swapInPop,
          switchOutCurve: Motion.swapOut,
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: empty
              ? const SizedBox.shrink(key: ValueKey('empty'))
              : IconButton(
                  key: const ValueKey('clear'),
                  tooltip: context.l10n.clear,
                  icon: const Icon(Icons.close, size: kCompactIconSize),
                  onPressed: () {
                    controller.clear();
                    onChanged();
                  },
                ),
        ),
      ),
    );
  }
}

/// The wide browser's categories, a column of rows beside the grid.
class _CategoryRail extends StatelessWidget {
  final GlyphCategory? selected;
  final ValueChanged<GlyphCategory?> onSelected;

  const _CategoryRail({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(kSpaceMd, kModalInset, 0, kModalInset),
      children: [
        _CategoryRow(
          icon: Icons.apps,
          label: context.l10n.all,
          selected: selected == null,
          onTap: () => onSelected(null),
        ),
        for (final category in GlyphCategory.values)
          _CategoryRow(
            icon: category.icon,
            label: category.label,
            selected: selected == category,
            onTap: () => onSelected(category),
          ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryRow({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: kRowGap),
      // The fill fades in under the chosen row rather than jumping to it.
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: selected ? 1 : 0),
        duration: Motion.fast,
        curve: Motion.standard,
        builder: (context, t, child) => Material(
          color: Color.lerp(
            scheme.secondaryContainer.withValues(alpha: 0),
            scheme.secondaryContainer,
            t,
          ),
          borderRadius: kBorderRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpaceSm,
                vertical: kSpaceSm,
              ),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: kCompactIconSize,
                    color: Color.lerp(
                      scheme.onSurfaceVariant,
                      scheme.onSecondaryContainer,
                      t,
                    ),
                  ),
                  const SizedBox(width: kSpaceMd),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Color.lerp(
                          scheme.onSurface,
                          scheme.onSecondaryContainer,
                          t,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A phone's categories, a strip that scrolls under the thumb.
class _CategoryStrip extends StatelessWidget {
  final GlyphCategory? selected;
  final ValueChanged<GlyphCategory?> onSelected;

  const _CategoryStrip({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: kModalInset),
        children: [
          _CategoryChip(
            label: context.l10n.all,
            selected: selected == null,
            onTap: () => onSelected(null),
          ),
          for (final category in GlyphCategory.values)
            _CategoryChip(
              label: category.label,
              selected: selected == category,
              onTap: () => onSelected(category),
            ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: kSpaceSm),
      child: Center(
        child: InkWell(
          onTap: onTap,
          borderRadius: kBorderRadius,
          child: AnimatedContainer(
            duration: Motion.fast,
            curve: Motion.standard,
            padding: const EdgeInsets.symmetric(
              horizontal: kSpaceMd,
              vertical: kSpaceInline,
            ),
            decoration: BoxDecoration(
              borderRadius: kBorderRadius,
              color: selected
                  ? scheme.secondaryContainer
                  : scheme.secondaryContainer.withValues(alpha: 0),
              border: Border.all(
                color: selected
                    ? scheme.secondaryContainer
                    : scheme.outlineVariant,
              ),
            ),
            child: AnimatedDefaultTextStyle(
              duration: Motion.fast,
              curve: Motion.standard,
              style: theme.textTheme.labelLarge!.copyWith(
                color: selected
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
              ),
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoMatches extends StatelessWidget {
  final String query;

  const _NoMatches({super.key, required this.query});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off, size: 32, color: scheme.onSurfaceVariant),
          const SizedBox(height: kSpaceMd),
          Text(
            context.l10n.noIconsMatch(query),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
