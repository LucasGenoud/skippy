import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../models/note.dart';
import '../state/drawing.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../state/tracker.dart';
import '../state/version_diff.dart';
import '../theme.dart';
import '../util/motion.dart';
import '../util/snack.dart';
import '../widgets/checklist/check_mark.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/drawing/drawing_painter.dart';
import '../widgets/small_spinner.dart';
import '../widgets/state_cross_fade.dart';
import '../widgets/version_changes.dart';

/// The edit-history timeline for a single note: the current state on top,
/// then every past version newest-first, each restorable. Each shows what it
/// changed from the version before it, or its full text. Restoring rolls the
/// note's content back; the server checkpoints the current state first, so it
/// is always reversible from this same screen.
class NoteHistoryScreen extends StatefulWidget {
  final String noteId;

  const NoteHistoryScreen({super.key, required this.noteId});

  /// Push the timeline over whatever's on screen (works from the fullscreen
  /// editor and the wide-screen modal alike, it uses the root navigator).
  static Future<void> open(BuildContext context, String noteId) {
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(builder: (_) => NoteHistoryScreen(noteId: noteId)),
    );
  }

  @override
  State<NoteHistoryScreen> createState() => _NoteHistoryScreenState();
}

/// What each card of the timeline shows.
enum _HistoryView { changes, full }

VersionContent _contentOf(NoteVersion version) => (
  kind: version.kind,
  title: version.title,
  content: version.content,
  items: version.items,
);

class _NoteHistoryScreenState extends State<NoteHistoryScreen> {
  late final NotesStore _store;
  late Future<List<NoteVersion>> _future;
  String? _restoringId;
  _HistoryView _view = _HistoryView.changes;

  @override
  void initState() {
    super.initState();
    _store = context.read<NotesStore>();
    _future = _store.noteVersions(widget.noteId);
  }

  void _reload() {
    setState(() => _future = _store.noteVersions(widget.noteId));
  }

  Future<void> _restore(NoteVersion version) async {
    final settings = context.read<SettingsStore>();
    final confirmed = await confirmAction(
      context,
      title: context.l10n.historyRestoreTitle,
      body: context.l10n.historyRestoreBody(
        _stamp(settings, version.createdAt),
      ),
      action: context.l10n.restore,
    );
    if (!confirmed || !mounted) return;
    await Motion.waitForOverlayDismissal(context);
    if (!mounted) return;

    setState(() => _restoringId = version.id);
    try {
      await _store.restoreNoteVersion(widget.noteId, version.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      showAppSnack(
        L10n.current.historyRestored(_stamp(settings, version.createdAt)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _restoringId = null);
      showAppSnack(L10n.current.historyRestoreFailed);
    }
  }

  String _stamp(SettingsStore settings, DateTime t) =>
      '${settings.formatDate(t, withYear: t.year != DateTime.now().year)} · '
      '${settings.formatClock(t)}';

  @override
  Widget build(BuildContext context) {
    // Watch so a live edit (or the restore itself) refreshes the current card.
    context.watch<NotesStore>();
    final settings = context.watch<SettingsStore>();
    final note = _store.noteById(widget.noteId);
    final canRestore = note != null && !note.trashed;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.versionHistory)),
      body: FutureBuilder<List<NoteVersion>>(
        future: _future,
        // The spinner cross-fades into the list (or the failure) instead of
        // the page cutting over once the versions arrive.
        builder: (context, snapshot) => StateCrossFade(
          alignment: Alignment.center,
          duration: Motion.base,
          state: (snapshot.connectionState, snapshot.hasError),
          child: _body(context, snapshot, note, settings, canRestore),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AsyncSnapshot<List<NoteVersion>> snapshot,
    Note? note,
    SettingsStore settings,
    bool canRestore,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return _Message(
        icon: Icons.cloud_off_outlined,
        text: context.l10n.historyLoadFailed,
        action: FilledButton.tonal(
          onPressed: _reload,
          child: Text(context.l10n.tryAgain),
        ),
      );
    }
    final versions = snapshot.data ?? const <NoteVersion>[];

    /// What the version at [index] changed from, unless it is the oldest or
    /// the full text was asked for.
    VersionContent? before(int index) =>
        _view == _HistoryView.changes && index < versions.length
        ? _contentOf(versions[index])
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (versions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: kSpaceMd),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: SegmentedButton<_HistoryView>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: _HistoryView.changes,
                    label: Text(context.l10n.historyChanges),
                  ),
                  ButtonSegment(
                    value: _HistoryView.full,
                    label: Text(context.l10n.historyFullVersion),
                  ),
                ],
                selected: {_view},
                onSelectionChanged: (selection) =>
                    setState(() => _view = selection.single),
              ),
            ),
          ),
        if (note != null)
          _VersionCard(
            settings: settings,
            isCurrent: true,
            after: (
              kind: note.kind,
              title: note.title,
              content: note.content,
              items: note.items,
            ),
            before: before(0),
            stamp: _stamp(settings, note.updatedAt),
            author: null,
          ),
        if (versions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(
              context.l10n.historyEmpty,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final (index, version) in versions.indexed)
          _VersionCard(
            settings: settings,
            isCurrent: false,
            after: _contentOf(version),
            before: before(index + 1),
            stamp: _stamp(settings, version.createdAt),
            author: _authorLabel(version),
            onRestore: canRestore && _restoringId == null
                ? () => _restore(version)
                : null,
            restoring: _restoringId == version.id,
          ),
      ],
    );
  }

  /// Show the editor's name only when it isn't the signed-in user, on a
  /// personal note every version is "you", which is just noise.
  String? _authorLabel(NoteVersion version) {
    final editor = version.editedBy;
    if (editor == null || editor.id == _store.currentUserId) return null;
    return editor.name;
  }
}

/// How far the Restore button reaches past the card's content edge: its end
/// padding, so the label itself ends on the edge.
const double _restoreOverhang = kSpaceSm;

/// The card's side margin, which a change's tint crosses to reach its edges.
const double _cardInset = kSpaceLg;

class _VersionCard extends StatelessWidget {
  final SettingsStore settings;
  final bool isCurrent;
  final VersionContent after;

  /// The state this one changed from; null shows [after] in full.
  final VersionContent? before;
  final String stamp;
  final String? author;
  final VoidCallback? onRestore;
  final bool restoring;

  const _VersionCard({
    required this.settings,
    required this.isCurrent,
    required this.after,
    required this.before,
    required this.stamp,
    required this.author,
    this.onRestore,
    this.restoring = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: _cardInset),
      child: child,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: kSpaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            inset(
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            stamp,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        if (author != null) ...[
                          Text(
                            '  ·  $author',
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (isCurrent)
                    Container(
                      padding: kBadgePadding,
                      decoration: BoxDecoration(
                        color: scheme.secondaryContainer,
                        borderRadius: kBorderRadius,
                      ),
                      child: Text(
                        context.l10n.historyCurrent,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: kSpaceSm),
            _body(context, inset),
            if (onRestore != null || restoring) ...[
              const SizedBox(height: kSpaceXs),
              inset(
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  // The label ends on the content edge, where Current sits; the
                  // button's own end padding hangs into the card's margin.
                  child: Transform.translate(
                    offset: Offset(
                      Directionality.of(context) == TextDirection.rtl
                          ? -_restoreOverhang
                          : _restoreOverhang,
                      0,
                    ),
                    child: AnimatedSwitcher(
                      duration: Motion.fast,
                      switchInCurve: Motion.standard,
                      switchOutCurve: Motion.standard,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(scale: animation, child: child),
                      ),
                      child: restoring
                          ? const Padding(
                              key: ValueKey('restoring'),
                              padding: EdgeInsets.all(8),
                              child: SmallSpinner(),
                            )
                          : TextButton.icon(
                              key: const ValueKey('restore'),
                              onPressed: onRestore,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsetsDirectional.only(
                                  start: kSpaceMd,
                                  end: _restoreOverhang,
                                ),
                              ),
                              icon: const Icon(Icons.restore, size: 18),
                              label: Text(context.l10n.restore),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// What changed, or the whole version; the two cross-fade.
  Widget _body(BuildContext context, Widget Function(Widget) inset) {
    final before = this.before;
    final changes = before != null && canDiff(before, after);
    return AnimatedSize(
      duration: Motion.reduced(context) ? Duration.zero : Motion.base,
      curve: Motion.emphasized,
      alignment: Alignment.topCenter,
      child: StateCrossFade(
        state: changes,
        child: changes
            ? VersionChanges(before: before, after: after, inset: _cardInset)
            : inset(_preview(context)),
      ),
    );
  }

  /// Compact, read-only rendering of a version's content: the title (if any),
  /// then the body text or the checklist rows, both capped so long notes don't
  /// dominate the timeline.
  Widget _preview(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (:kind, :title, :content, :items) = after;
    final hasTitle = title.trim().isNotEmpty;
    final children = <Widget>[];
    if (hasTitle) {
      children.add(
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      );
    }
    if (kind == NoteKind.checklist) {
      final shown = items.take(8).toList();
      for (final item in shown) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CheckMark(checked: item.done),
                const SizedBox(width: kSpaceInline),
                Expanded(
                  child: Text(
                    item.text.isEmpty ? ' ' : item.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      decoration: item.done ? TextDecoration.lineThrough : null,
                      color: item.done ? scheme.onSurfaceVariant : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      if (items.length > shown.length) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              context.l10n.moreCount(items.length - shown.length),
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        );
      }
    } else if (kind == NoteKind.tracker) {
      children.add(
        Padding(
          padding: EdgeInsets.only(top: hasTitle ? 4 : 0),
          child: Text(
            Tracker.parse(content).summary(DateTime.now()),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    } else if (kind == NoteKind.drawing) {
      children.add(
        Padding(
          padding: EdgeInsets.only(top: hasTitle ? 4 : 0),
          child: DrawingPreview(drawing: Drawing.parse(content)),
        ),
      );
    } else if (content.trim().isNotEmpty) {
      children.add(
        Padding(
          padding: EdgeInsets.only(top: hasTitle ? 4 : 0),
          child: Text(
            content,
            maxLines: 8,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }
    if (children.isEmpty) {
      children.add(
        Text(
          context.l10n.emptyNote,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontStyle: FontStyle.italic,
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;

  const _Message({required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: scheme.onSurfaceVariant),
          const SizedBox(height: kSpaceMd),
          Text(text, style: Theme.of(context).textTheme.bodyLarge),
          if (action != null) ...[const SizedBox(height: kSpaceLg), action!],
        ],
      ),
    );
  }
}
