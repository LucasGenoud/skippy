import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/version_diff.dart';
import '../theme.dart';
import 'checklist/check_mark.dart';

/// A version's text with what it added in green and what it dropped in red.
/// The tints run the full width; [inset] keeps their text on the content
/// column of whatever holds this.
class VersionChanges extends StatefulWidget {
  final VersionContent before;
  final VersionContent after;
  final double inset;

  const VersionChanges({
    super.key,
    required this.before,
    required this.after,
    required this.inset,
  });

  @override
  State<VersionChanges> createState() => _VersionChangesState();
}

class _VersionChangesState extends State<VersionChanges> {
  late List<DiffEntry> _entries = diffVersions(widget.before, widget.after);

  @override
  void didUpdateWidget(VersionChanges old) {
    super.didUpdateWidget(old);
    if (old.before != widget.before || old.after != widget.after) {
      _entries = diffVersions(widget.before, widget.after);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.colorScheme.onSurfaceVariant;
    if (_entries.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: widget.inset),
        child: Text(
          context.l10n.historyNoTextChanges,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontStyle: FontStyle.italic,
            color: quiet,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in _entries)
          switch (entry) {
            DiffGap(:final count) => Padding(
              padding: EdgeInsetsDirectional.only(
                start: widget.inset + _DiffLine.signWidth + kSpaceSm,
                end: widget.inset,
                top: kSpaceXs,
                bottom: kSpaceXs,
              ),
              child: Text(
                context.l10n.historyUnchangedLines(count),
                style: theme.textTheme.labelSmall?.copyWith(color: quiet),
              ),
            ),
            DiffRow() => _DiffLine(row: entry, inset: widget.inset),
          },
      ],
    );
  }
}

class _DiffLine extends StatelessWidget {
  static const double signWidth = 12;
  static const double _depthIndent = 16;

  final DiffRow row;
  final double inset;

  const _DiffLine({required this.row, required this.inset});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = diffColors(scheme);
    final (colors, sign, spoken) = switch (row.tone) {
      DiffTone.same => (null, '', null),
      DiffTone.added => (palette.added, '+', context.l10n.historyLineAdded),
      DiffTone.removed => (
        palette.removed,
        '−',
        context.l10n.historyLineRemoved,
      ),
    };
    final line = row.line;
    final style = theme.textTheme.bodyMedium?.copyWith(
      color: colors == null ? scheme.onSurfaceVariant : scheme.onSurface,
      fontWeight: line.type == NoteLineType.title ? FontWeight.w600 : null,
    );
    return Container(
      color: colors?.tint,
      padding: EdgeInsets.symmetric(horizontal: inset, vertical: kSpaceHair),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: signWidth,
            child: Text(
              sign,
              semanticsLabel: spoken,
              textAlign: TextAlign.center,
              style: style?.copyWith(color: colors?.sign),
            ),
          ),
          SizedBox(width: kSpaceSm + line.depth * _depthIndent),
          if (line.type == NoteLineType.item) ...[
            Padding(
              padding: const EdgeInsets.only(top: kSpaceHair),
              child: CheckMark(checked: line.done),
            ),
            const SizedBox(width: kSpaceInline),
          ],
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  for (final span in row.spans)
                    TextSpan(
                      text: span.text,
                      style: span.changed
                          ? TextStyle(backgroundColor: colors?.mark)
                          : null,
                    ),
                ],
              ),
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
