import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../models/note.dart';
import '../../theme.dart';
import '../app_icon_button.dart';
import '../form_dialog.dart';

/// The editor's bottom action strip: everything that puts something *into* the
/// note on the left, the edited stamp in the middle, undo/redo on the right.
/// A null callback renders its button disabled.
///
/// Managing the note itself — sharing, filing, converting, deleting — lives in
/// the app bar's `NoteActionsButton` instead. The two bars are split by intent,
/// which keeps either menu short enough to read without a second level.
class EditorBottomBar extends StatelessWidget {
  final bool trashed;
  final String editedStamp;

  /// A template offers no reminder and no files, so it shows neither.
  final NotePurpose purpose;
  final VoidCallback? onPalette;
  final VoidCallback? onLabels;
  final VoidCallback? onReminder;
  final VoidCallback? onImage;
  final VoidCallback? onAttach;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;

  const EditorBottomBar({
    super.key,
    required this.trashed,
    required this.editedStamp,
    this.purpose = NotePurpose.note,
    this.onPalette,
    this.onLabels,
    this.onReminder,
    this.onImage,
    this.onAttach,
    this.onUndo,
    this.onRedo,
  });

  /// Space below the row of buttons.
  static const double _bottomPadding = 8;

  /// Space between the divider above and the buttons' hover shapes.
  static const double _topPadding = kSpaceXs;

  /// An empty box as tall as the bar, to hold its place before it is built.
  static Widget placeholder(BuildContext context) {
    final buttons = Theme.of(context).visualDensity.effectiveConstraints(
      const BoxConstraints(minHeight: kMinInteractiveDimension),
    );
    return SizedBox(height: buttons.minHeight + _topPadding + _bottomPadding);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Seven 48 px targets need 336 px, so every phone down to 360 keeps the
        // whole compose row in reach. Below that the two insert actions fold
        // into one "Add to note" button — a single, predictable category rather
        // than a general-purpose overflow.
        final veryNarrow = constraints.maxWidth < 360;
        final wide = constraints.maxWidth >= 600;

        Future<void> showInsertActions() async {
          final action = await showAdaptiveSelectionSurface<String>(
            context,
            builder: (context) => SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.image_outlined),
                    title: Text(context.l10n.addImage),
                    enabled: onImage != null,
                    onTap: () => Navigator.pop(context, 'image'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.attach_file),
                    title: Text(context.l10n.attachFile),
                    enabled: onAttach != null,
                    onTap: () => Navigator.pop(context, 'attach'),
                  ),
                ],
              ),
            ),
          );
          if (action == 'image') onImage?.call();
          if (action == 'attach') onAttach?.call();
        }

        Widget action({
          required IconData icon,
          required String tooltip,
          required VoidCallback? onPressed,
        }) => AppIconButton(
          icon: Icon(icon),
          tooltip: tooltip,
          onPressed: onPressed,
        );

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            12,
            _topPadding,
            12,
            _bottomPadding,
          ),
          child: Row(
            children: [
              action(
                icon: Icons.palette_outlined,
                tooltip: context.l10n.noteColor,
                onPressed: onPalette,
              ),
              action(
                icon: Icons.label_outline,
                tooltip: context.l10n.labels,
                onPressed: onLabels,
              ),
              if (purpose == NotePurpose.note) ...[
                action(
                  icon: Icons.notification_add_outlined,
                  tooltip: context.l10n.remindMe,
                  onPressed: onReminder,
                ),
                if (veryNarrow)
                  action(
                    icon: Icons.add_circle_outline,
                    tooltip: context.l10n.addToNote,
                    // Nothing to insert into a trashed note.
                    onPressed: onImage == null && onAttach == null
                        ? null
                        : showInsertActions,
                  )
                else ...[
                  action(
                    icon: Icons.image_outlined,
                    tooltip: context.l10n.addImage,
                    onPressed: onImage,
                  ),
                  action(
                    icon: Icons.attach_file,
                    tooltip: context.l10n.attachFile,
                    onPressed: onAttach,
                  ),
                ],
              ],
              if (wide)
                // Takes the whole middle band (not a third of it, the way two
                // Spacers flanking a Flexible would) so the stamp isn't
                // needlessly truncated to "Edit…".
                Expanded(
                  child: Center(
                    child: Text(
                      editedStamp,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                const Spacer(),
              // Editing should never require opening a menu, including on the
              // smallest phones.
              action(
                icon: Icons.undo,
                tooltip: context.l10n.undo,
                onPressed: onUndo,
              ),
              action(
                icon: Icons.redo,
                tooltip: context.l10n.redo,
                onPressed: onRedo,
              ),
            ],
          ),
        );
      },
    );
  }
}
