import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../state/notes_store.dart';
import '../theme.dart';
import '../util/motion.dart';
import '../util/search_query.dart';
import 'form_dialog.dart';
import 'roll_switcher.dart';
import 'search_query_controller.dart';

/// What the sheet asked the search box to do once it closes. Filter toggling
/// is not in here: the sheet edits the query directly and stays open, so
/// several filters can be picked in one visit.
sealed class SearchFilterResult {
  const SearchFilterResult();
}

/// Save what is currently in the box as a smart view.
class SaveAsSmartView extends SearchFilterResult {
  const SaveAsSmartView();
}

/// The search box's cheat sheet: every operator, tapped on and off.
///
/// Operators are only useful if you know they exist, and a text field
/// advertises nothing. This is the discovery surface, so it lists the real
/// vocabulary rather than a curated sample, and doubles as the way into a
/// smart view.
///
/// It writes straight to the box's controller and does NOT close on a tap:
/// narrowing a search usually takes more than one filter, and a sheet that
/// dismissed itself each time would have to be reopened for every one of them.
///
/// Every chip has three states, not two. "Notes with no link" is as ordinary a
/// question as "notes with a link", so each filter can also be excluded, and a
/// tap cycles off -> match -> exclude. The chip's own text is the token it
/// stands for and rewrites itself to the negative spelling (`hasnot:link`),
/// which is what teaches the operator: the sheet is the only place the query
/// language is ever spelled out.
class SearchFiltersSheet extends StatelessWidget {
  /// The live search box. Chips reflect it and toggle against it.
  final SearchQueryController controller;

  /// Tells the screen the query moved. A `TextField`'s own `onChanged` never
  /// fires for a programmatic edit, so without this the grid would not refilter.
  final ValueChanged<String> onChanged;

  const SearchFiltersSheet({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  static Future<SearchFilterResult?> show(
    BuildContext context, {
    required SearchQueryController controller,
    required ValueChanged<String> onChanged,
  }) {
    final store = context.read<NotesStore>();
    return showAdaptiveSelectionSurface<SearchFilterResult>(
      context,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: SearchFiltersSheet(controller: controller, onChanged: onChanged),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SafeArea(
      top: false,
      // Rebuilds on every edit, whether it came from a chip here or from the
      // field behind the sheet, so the selected chips are never stale.
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final query = controller.text;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ModalHeader(
                icon: Icons.tune,
                title: context.l10n.searchFilters,
                subtitle: context.l10n.searchFiltersHint,
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: modalBodyPadding(hasFooter: true),
                  children: [
                    SearchFilterChips(
                      query: query,
                      onChanged: (next) {
                        controller.setQuery(next);
                        onChanged(next);
                      },
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: hairlineColor(scheme)),
              ModalFooter(
                children: [
                  Expanded(
                    // On a phone the sheet covers the search box, so the
                    // query it is editing has to be visible from in here.
                    child: Text(
                      query.trim().isEmpty
                          ? context.l10n.buildSearchToSave
                          : query.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontFamily: query.trim().isEmpty ? null : 'monospace',
                      ),
                    ),
                  ),
                  const SizedBox(width: kSpaceSm),
                  FilledButton.tonalIcon(
                    onPressed: query.trim().isEmpty
                        ? null
                        : () => Navigator.of(
                            context,
                          ).pop(const SaveAsSmartView()),
                    icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                    label: Text(context.l10n.saveAsSmartView),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class SearchFilterChips extends StatelessWidget {
  final String query;
  final ValueChanged<String> onChanged;

  const SearchFilterChips({
    super.key,
    required this.query,
    required this.onChanged,
  });

  void _cycle(String token) => onChanged(cycleSearchFilter(query, token));

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final labels = store.labels;
    final workspace = store.activeWorkspace;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labels.isNotEmpty)
          _Group(
            title: context.l10n.labels,
            tokens: [for (final label in labels) _quoted('label', label.name)],
            query: query,
            onCycle: _cycle,
          ),
        if (workspace != null && workspace.isShared)
          _Group(
            title: context.l10n.assignee,
            tokens: [
              'assignee:me',
              'assignee:none',
              for (final person in [?workspace.owner, ...workspace.members])
                if (person.id != store.currentUserId)
                  _quoted('assignee', person.name),
            ],
            query: query,
            onCycle: _cycle,
          ),
        _Group(
          title: context.l10n.filterState,
          tokens: const [
            'is:pinned',
            'is:archived',
            'is:trashed',
            'is:shared',
            'is:open',
            'is:done',
          ],
          query: query,
          onCycle: _cycle,
        ),
        _Group(
          title: context.l10n.filterContents,
          tokens: const [
            'has:reminder',
            'has:attachment',
            'has:image',
            'has:audio',
            'has:link',
            'has:label',
          ],
          query: query,
          onCycle: _cycle,
        ),
        _Group(
          title: context.l10n.filterKind,
          tokens: const [
            'kind:text',
            'kind:checklist',
            'kind:markdown',
            'kind:audio',
          ],
          query: query,
          onCycle: _cycle,
        ),
        _Group(
          title: context.l10n.color,
          tokens: const [
            'color:red',
            'color:yellow',
            'color:green',
            'color:blue',
          ],
          query: query,
          onCycle: _cycle,
        ),
      ],
    );
  }

  /// `label:name`, quoted when the name has a space in it, which is exactly
  /// what the parser needs to keep it as one value.
  static String _quoted(String field, String value) =>
      value.contains(' ') ? '$field:"$value"' : '$field:$value';
}

class _Group extends StatelessWidget {
  final String title;

  /// Positive tokens only; the negative of each is derived, so a group never
  /// has to list a filter twice.
  final List<String> tokens;
  final String query;
  final ValueChanged<String> onCycle;

  const _Group({
    required this.title,
    required this.tokens,
    required this.query,
    required this.onCycle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: sectionLabelStyle(theme)),
          const SizedBox(height: kSpaceSm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final token in tokens)
                _FilterCycleChip(
                  token: token,
                  query: query,
                  onCycle: () => onCycle(token),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What one chip is currently asking of the search.
enum _Cycle { off, matching, excluding }

/// A filter chip that cycles off -> match -> exclude on tap.
///
/// The exclusion is a peer of the match rather than a mode hidden behind a
/// long press or a second control: it costs no extra hit target, which is what
/// keeps the sheet usable one-thumbed on a phone.
///
/// Drawn by hand rather than as a [FilterChip], whose check, fill and width
/// each animate on their own clock: here the fill, the mark's slot, the mark
/// and the label all move on one beat ([Motion.base]), so a tap reads as one
/// change and the chips beside it flow along with the width.
class _FilterCycleChip extends StatelessWidget {
  /// The positive form, e.g. `has:link`.
  final String token;
  final String query;
  final VoidCallback onCycle;

  const _FilterCycleChip({
    required this.token,
    required this.query,
    required this.onCycle,
  });

  static const double _height = 32;
  static const double _markSize = 16;

  /// The mark plus the gap between it and the label.
  static const double _markSlot = _markSize + kSpaceInline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final excluded = negateSearchFilter(token);
    final state = searchQueryHas(query, token)
        ? _Cycle.matching
        : searchQueryHas(query, excluded)
        ? _Cycle.excluding
        : _Cycle.off;
    final excluding = state == _Cycle.excluding;
    final shown = excluding ? excluded : token;

    // Exclusion gets its own wash rather than the selected one, so "with" and
    // "without" are told apart at a glance and not only by reading the three
    // letters in the middle of the token.
    final reduced = Motion.reduced(context);
    final duration = reduced ? Duration.zero : Motion.base;
    final fill = switch (state) {
      _Cycle.off => scheme.secondaryContainer.withValues(alpha: 0),
      _Cycle.matching => scheme.secondaryContainer,
      _Cycle.excluding => excludedFilterColor(scheme),
    };
    final ink = state == _Cycle.off
        ? scheme.onSurfaceVariant
        : scheme.onSecondaryContainer;

    // Padded to the hit height the chips had as [FilterChip]s.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kSpaceXs),
      child: Tooltip(
        message: switch (state) {
          _Cycle.off => context.l10n.matchThing(token),
          _Cycle.matching => context.l10n.excludeInstead,
          _Cycle.excluding => context.l10n.clear,
        },
        child: Semantics(
          button: true,
          selected: state != _Cycle.off,
          // Read out as words: a screen reader saying "hasnot colon link"
          // explains nothing.
          label: excluding ? context.l10n.excludingThing(token) : token,
          excludeSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onCycle,
              borderRadius: kBorderRadius,
              child: AnimatedContainer(
                duration: duration,
                curve: Motion.standard,
                height: _height,
                padding: const EdgeInsets.symmetric(horizontal: kSpaceMd - 1),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: kBorderRadius,
                  border: Border.all(
                    color: state == _Cycle.off ? scheme.outlineVariant : fill,
                  ),
                ),
                child: AnimatedDefaultTextStyle(
                  duration: duration,
                  curve: Motion.standard,
                  style: theme.textTheme.bodySmall!.copyWith(color: ink),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _mark(state, scheme, duration),
                      // The label's width follows its roll, on the same beat.
                      AnimatedSize(
                        duration: duration,
                        curve: Motion.emphasized,
                        alignment: AlignmentDirectional.centerStart,
                        child: RollingText(
                          label: shown,
                          sizing: RollSizing.incoming,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The check or the stop sign, in a slot that opens and closes with it. The
  /// two marks trade the slot in place, shrinking out as the other grows in.
  Widget _mark(_Cycle state, ColorScheme scheme, Duration duration) {
    final Widget mark = switch (state) {
      _Cycle.off => const SizedBox(key: ValueKey('none'), width: _markSize),
      _Cycle.matching => Icon(
        Icons.check,
        key: const ValueKey('check'),
        size: _markSize,
        color: scheme.onSecondaryContainer,
      ),
      _Cycle.excluding => Icon(
        Icons.block,
        key: const ValueKey('block'),
        size: _markSize,
        color: scheme.error,
      ),
    };
    return AnimatedContainer(
      duration: duration,
      curve: Motion.emphasized,
      width: state == _Cycle.off ? 0 : _markSlot,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(),
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        minWidth: _markSize,
        maxWidth: _markSize,
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: Motion.swapInPop,
          switchOutCurve: Motion.swapOut,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: animation, child: child),
          ),
          child: mark,
        ),
      ),
    );
  }
}
