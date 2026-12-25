import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../models/note.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../state/version_diff.dart';
import '../theme.dart';
import '../util/motion.dart';
import 'form_dialog.dart';
import 'small_spinner.dart';
import 'version_changes.dart';

/// A note changed in two places: both versions in one comparison, and which
/// of them to keep.
class ConflictDialog extends StatefulWidget {
  final SyncIssue issue;

  const ConflictDialog({super.key, required this.issue});

  static Future<void> show(BuildContext context, SyncIssue issue) =>
      showFormDialog<void>(
        context,
        builder: (_) => ConflictDialog(issue: issue),
      );

  @override
  State<ConflictDialog> createState() => _ConflictDialogState();
}

class _ConflictDialogState extends State<ConflictDialog> {
  late final Note? _mine = widget.issue.mine;
  Note? _theirs;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    Note? theirs;
    try {
      theirs = await context.read<NotesStore>().conflictingNote(widget.issue);
    } catch (_) {
      // Offline or refused: the dialog says so and offers another try.
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _theirs = theirs;
      _failed = theirs == null;
    });
  }

  void _retry() {
    setState(() => _failed = false);
    _load();
  }

  void _choose(ConflictChoice choice) {
    context.read<NotesStore>().resolveConflict(widget.issue, _theirs!, choice);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready = _theirs != null && _mine != null;

    VoidCallback? choose(ConflictChoice choice) =>
        ready ? () => _choose(choice) : null;

    return FormDialog(
      title: Text(l10n.conflictTitle),
      width: kDialogWidth,
      content: AnimatedSwitcher(
        duration: Motion.reduced(context) ? Duration.zero : Motion.base,
        child: _body(context),
      ),
      actions: [
        TextButton(
          onPressed: choose(ConflictChoice.both),
          child: Text(l10n.conflictKeepBoth),
        ),
        TextButton(
          onPressed: choose(ConflictChoice.theirs),
          child: Text(l10n.conflictKeepTheirs),
        ),
        FilledButton(
          onPressed: choose(ConflictChoice.mine),
          child: Text(l10n.conflictKeepMine),
        ),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final l10n = context.l10n;
    final quiet = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    if (_failed) {
      return Column(
        key: const ValueKey('failed'),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.conflictUnavailable),
          const SizedBox(height: kSpaceSm),
          OutlinedButton(onPressed: _retry, child: Text(l10n.retry)),
        ],
      );
    }
    final mine = _mine;
    final theirs = _theirs;
    if (mine == null || theirs == null) {
      return const Padding(
        key: ValueKey('loading'),
        padding: EdgeInsets.all(kSpaceLg),
        child: Center(child: SmallSpinner()),
      );
    }
    final colors = diffColors(Theme.of(context).colorScheme);
    final before = _contentOf(theirs);
    final after = _contentOf(mine);
    return Column(
      key: const ValueKey('ready'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Side(
          sign: '+',
          color: colors.added,
          name: l10n.conflictMine,
          detail: l10n.conflictMineHint,
        ),
        const SizedBox(height: kSpaceSm),
        _Side(
          sign: '−',
          color: colors.removed,
          name: l10n.conflictTheirs,
          detail: _stamp(context, theirs.updatedAt.toLocal()),
        ),
        // A drawing or a tracker is data, which reads as noise line by line.
        if (canDiff(before, after)) ...[
          const SizedBox(height: kSpaceMd),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: kBorderRadius,
              border: Border.all(
                color: hairlineColor(Theme.of(context).colorScheme),
              ),
            ),
            child: ClipRRect(
              borderRadius: kBorderRadius,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: kSpaceSm),
                child: VersionChanges(
                  before: before,
                  after: after,
                  inset: kSpaceMd,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: kSpaceMd),
        Text(l10n.conflictKeepBothHint, style: quiet),
      ],
    );
  }

  String _stamp(BuildContext context, DateTime at) {
    final settings = context.read<SettingsStore>();
    final withYear = at.year != DateTime.now().year;
    return '${settings.formatDate(at, withYear: withYear)} · '
        '${settings.formatClock(at)}';
  }

  static VersionContent _contentOf(Note note) => (
    kind: note.kind,
    title: note.title,
    content: note.content,
    items: note.items,
  );
}

/// One version's line in the legend: its sign and colour in the comparison,
/// its name, and where or when it was written.
class _Side extends StatelessWidget {
  final String sign;
  final ({Color tint, Color mark, Color sign}) color;
  final String name;
  final String detail;

  const _Side({
    required this.sign,
    required this.color,
    required this.name,
    required this.detail,
  });

  static const double _swatch = 20;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: _swatch,
            height: _swatch,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.tint,
              borderRadius: BorderRadius.circular(kRadiusXs),
            ),
            child: Text(
              sign,
              style: theme.textTheme.labelMedium?.copyWith(color: color.sign),
            ),
          ),
        ),
        const SizedBox(width: kSpaceSm),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: name,
              style: theme.textTheme.titleSmall,
              children: [
                TextSpan(
                  text: '  ·  $detail',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
