import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme.dart';
import '../form_dialog.dart';

/// How to add a widget where the app cannot do it itself.
///
/// iOS exposes no API for placing a widget, so this walks through the system
/// gesture instead. Naming the note in the last step matters: the widget's own
/// picker is where the note is actually chosen, and it is not obvious that the
/// choice happens there rather than here.
class AddToHomeScreenHelp extends StatelessWidget {
  const AddToHomeScreenHelp({super.key, required this.noteTitle});

  final String noteTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = [
      context.l10n.widgetStep1,
      context.l10n.widgetStep2,
      context.l10n.widgetStep3,
    ];
    return AppDialog(
      icon: const Icon(Icons.widgets_outlined),
      title: Text(context.l10n.addSkippyWidget),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: kSpaceMd),
              child: _Step(number: i + 1, text: steps[i]),
            ),
          _Step(
            number: steps.length + 1,
            text: context.l10n.widgetChooseNote(noteTitle),
          ),
          const SizedBox(height: kSpaceMd),
          Text(
            context.l10n.widgetTickItems,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.gotIt),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.colorScheme.secondaryContainer,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$number',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSecondaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: kSpaceSm),
        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
      ],
    );
  }
}
