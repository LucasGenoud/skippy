import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/notes_store.dart';
import '../theme.dart';
import 'animated_presence.dart';

/// What the two calendar destinations, the calendar layout and Reminders,
/// share.

/// Below this the calendar and the list beside it share one column.
const double kTwoPaneBreakpoint = 840;
const double kCalendarPaneWidth = 360;

/// Room under the last row for the phone's floating new-note buttons.
const double kFabClearance = 96;

/// Whether the calendar and its list stack in one column or sit side by side.
enum CalendarPanes { one, two }

/// Whole days from [from] to [to], counted on the calendar rather than in
/// hours, so a daylight-saving night still counts as one day.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// The surface the month sits on.
class CalendarCard extends StatelessWidget {
  final Widget child;

  const CalendarCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: kBorderRadius,
        border: Border.all(color: hairlineColor(scheme)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          kSpaceXs,
          kSpaceXs,
          kSpaceXs,
          kSpaceSm,
        ),
        child: child,
      ),
    );
  }
}

/// A pull-to-refresh column of keyed sections, capped to [maxWidth].
/// Sections that come and go (a day's last reminder done) fold away rather
/// than popping.
class CalendarSectionList extends StatelessWidget {
  final List<Widget> children;

  /// Centred with side gutters in one pane; against the calendar in two,
  /// where the view already pads the edges.
  final CalendarPanes panes;
  final double maxWidth;

  const CalendarSectionList({
    super.key,
    required this.children,
    required this.panes,
    required this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gutter = panes == CalendarPanes.one ? kSpaceLg : 0.0;
    return RefreshIndicator(
      onRefresh: context.read<NotesStore>().refresh,
      color: scheme.primary,
      backgroundColor: scheme.surfaceContainerHigh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          gutter,
          0,
          gutter,
          kFabClearance + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: [
          Align(
            alignment: panes == CalendarPanes.one
                ? Alignment.topCenter
                : AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: AnimatedPresence(
                layout: (children) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
