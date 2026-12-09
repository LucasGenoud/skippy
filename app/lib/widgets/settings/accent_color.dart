import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/settings_store.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../form_dialog.dart';
import '../../l10n/l10n.dart';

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

/// Accent-color row: preset seeds plus a custom slot. The chosen seed reseeds
/// the whole Material scheme via [buildTheme] (see [SettingsStore.accentColor]),
/// so this recolors the app's chrome, FAB, checkboxes, selection, section
/// headers, while surfaces stay neutral.
class AccentColorTile extends StatelessWidget {
  const AccentColorTile({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final selected = settings.accentColor;
    final isPreset = kAccentPresets.any((c) => c == selected);
    return ListTile(
      leading: const Icon(Icons.palette_outlined),
      title: Text(context.l10n.accentColor),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Wrap(
          spacing: kSpaceSm,
          runSpacing: kSpaceSm,
          children: [
            for (final color in kAccentPresets)
              _AccentDot(
                color: color,
                selected: color == selected,
                onTap: () => settings.setAccentColor(color),
              ),
            _AccentDot(
              // A non-preset current value lives in the custom slot, selected.
              color: isPreset ? null : selected,
              custom: true,
              selected: !isPreset,
              onTap: () => _AccentCustomDialog.show(context, selected),
            ),
          ],
        ),
      ),
    );
  }
}

/// One tappable circle in the accent row. A [custom] dot with no [color] shows
/// a "+"; otherwise the fill is the seed, with a contrast-aware check when
/// selected.
class _AccentDot extends StatelessWidget {
  final Color? color;
  final bool selected;
  final bool custom;
  final VoidCallback onTap;

  const _AccentDot({
    required this.color,
    required this.onTap,
    this.selected = false,
    this.custom = false,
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
    final dot = InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      // Same motion as the note and label swatches: the ring thickens and the
      // check pops in, so the accent visibly moves to the dot you picked.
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
          switchInCurve: Motion.pop,
          switchOutCurve: Motion.standard,
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: fill == null
              ? Icon(
                  Icons.add,
                  key: const ValueKey('custom'),
                  size: 18,
                  color: scheme.onSurfaceVariant,
                )
              : selected
              ? Icon(
                  Icons.check,
                  key: const ValueKey('check'),
                  size: 18,
                  color: onFill,
                )
              : const SizedBox.shrink(key: ValueKey('none')),
        ),
      ),
    );
    // Tooltip asserts on a null message, so only wrap the custom slot (the one
    // dot whose purpose isn't obvious from its color).
    return custom
        ? Tooltip(message: context.l10n.accentCustomEllipsis, child: dot)
        : dot;
  }
}

/// Pick any accent by swatch or hex. A live chip previews the toned `primary`
/// the seed actually produces (Material mutes vivid seeds), so the choice is
/// WYSIWYG rather than a surprise.
class _AccentCustomDialog extends StatefulWidget {
  final Color initial;
  const _AccentCustomDialog({required this.initial});

  static Future<void> show(BuildContext context, Color initial) {
    final settings = context.read<SettingsStore>();
    return showFormDialog<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(
        value: settings,
        child: _AccentCustomDialog(initial: initial),
      ),
    );
  }

  @override
  State<_AccentCustomDialog> createState() => _AccentCustomDialogState();
}

class _AccentCustomDialogState extends State<_AccentCustomDialog> {
  late Color _color = widget.initial;
  late final TextEditingController _hex = TextEditingController(
    text: PaletteEntry.colorToHex(widget.initial),
  );

  // A vivid board spanning the hue wheel, good starting points before hex.
  static const _board = [
    Color(0xFFFBBC04),
    Color(0xFFF9AB00),
    Color(0xFFFF7043),
    Color(0xFFEA4335),
    Color(0xFFD81B60),
    Color(0xFF9334E6),
    Color(0xFF7C4DFF),
    Color(0xFF3F51B5),
    Color(0xFF1A73E8),
    Color(0xFF039BE5),
    Color(0xFF00897B),
    Color(0xFF188038),
    Color(0xFF7CB342),
    Color(0xFF8D6E63),
    Color(0xFF5F6368),
  ];

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _select(Color c) {
    setState(() => _color = c);
    _hex.text = PaletteEntry.colorToHex(c);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final primary = ColorScheme.fromSeed(
      seedColor: _color,
      brightness: Theme.of(context).brightness,
    ).primary;
    return FormDialog(
      title: Text(context.l10n.accentCustom),
      width: kDialogWidth,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add,
                  size: 20,
                  color: scheme.brightness == Brightness.dark
                      ? Colors.black
                      : Colors.white,
                ),
              ),
              const SizedBox(width: kSpaceMd),
              Expanded(
                child: Text(
                  context.l10n.accentPreview,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpaceLg),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in _board)
                InkWell(
                  onTap: () => _select(c),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: c == _color
                            ? scheme.onSurface
                            : scheme.outlineVariant,
                        width: c == _color ? 2.5 : 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: kSpaceLg),
          SizedBox(
            width: 130,
            child: TextField(
              controller: _hex,
              decoration: const InputDecoration(
                isDense: true,
                border: kFieldBorder,
                labelText: 'Hex',
              ),
              onChanged: (value) {
                final parsed = PaletteEntry.hexToColor(value);
                if (parsed != null) setState(() => _color = parsed);
              },
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            context.read<SettingsStore>().setAccentColor(_color);
            Navigator.of(context).pop();
          },
          child: Text(context.l10n.accentUseColor),
        ),
      ],
    );
  }
}
