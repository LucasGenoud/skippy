import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../form_dialog.dart';
import '../glyph_picker.dart';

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
              ColorDot(
                color: color,
                selected: color == selected,
                onTap: () => settings.setAccentColor(color),
              ),
            Tooltip(
              message: context.l10n.accentCustomEllipsis,
              child: ColorDot(
                // A non-preset current value lives here, selected.
                color: isPreset ? null : selected,
                emptyIcon: Icons.add,
                selected: !isPreset,
                onTap: () => _AccentCustomDialog.show(context, selected),
              ),
            ),
          ],
        ),
      ),
    );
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
