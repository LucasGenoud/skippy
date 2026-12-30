import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/note.dart';
import '../../state/journal.dart';
import '../../state/notes_store.dart';
import '../../state/reminder_agenda.dart' show dayOf;
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../animated_presence.dart';
import '../animated_reveal.dart';
import '../calendar_panes.dart';
import '../empty_state.dart';
import '../month_calendar.dart';
import '../note_card.dart';
import '../opens_note.dart';
import '../page_header.dart';
import '../reminders/reminder_tiles.dart'
    show ReminderGroup, ReminderGroupHeader;
import '../roll_switcher.dart';

part 'journal_days.dart';

/// Entries read best as one column; wider and a card's text runs too long.
const double _timelineMaxWidth = 640;

/// The gutter an entry's time sits in, left of its card.
const double _timeGutter = 52;

/// Drops the time level with the first line of text in the card beside it.
const double _timeTopInset = 14;

List<String> get _weekdayNames => L10n.current.weekdayNames;

/// The calendar layout: a collection's notes filed on the days they were
/// written, with a month browser and an all-dates timeline.
///
/// ```text
///   wide                                  narrow
///   +------------+--------------------+   +-----------------------+
///   | November   | [composer]         |   | 12 notes  [Calendar|…]|
///   |  calendar  | Today              |   | < November 2026 >  [#]|
///   |            |  09:12  [card]     |   | (month, when opened)  |
///   | On this day| Friday 27 Nov      |   | Today                 |
///   |   2025 ... |  18:40  [card]     |   |  09:12  [card]        |
///   +------------+--------------------+   +-----------------------+
/// ```
///
/// Picking a day narrows the timeline to it; picking it again widens it back
/// to the month.
class JournalView extends StatefulWidget {
  /// The collection's notes, already filtered by the open view and search.
  final List<Note> notes;
  final String query;

  /// Shown over the current month's entries, to write today's.
  final Widget? composer;
  final bool selectionMode;
  final ValueListenable<bool>? selectionModeListenable;
  final Set<String> selectedIds;
  final void Function(String id, bool selected) onSelectionChanged;

  const JournalView({
    super.key,
    required this.notes,
    required this.onSelectionChanged,
    this.query = '',
    this.composer,
    this.selectionMode = false,
    this.selectionModeListenable,
    this.selectedIds = const {},
  });

  @override
  State<JournalView> createState() => _JournalViewState();
}

class _JournalViewState extends State<JournalView> {
  static const _by = JournalDate.created;
  bool _showTimeline = false;
  late DateTime _now = DateTime.now();
  late DateTime _month = _monthOf(_now);
  DateTime? _selectedDay;
  late DateTime _timelineMonth = _monthOf(_now);
  DateTime? _timelineDay;
  DateTime? _timelineAnchor;
  int _timelineJump = 0;
  final _newerDays = GlobalKey();
  final _olderDays = GlobalKey();

  /// Whether a phone shows the month over the timeline.
  bool _calendarOpen = false;

  /// Which way the timeline last moved through time, for its roll.
  RollDirection _roll = RollDirection.up;

  /// Moves "Today" along at midnight while the view sits open.
  Timer? _midnight;

  static DateTime _monthOf(DateTime t) => DateTime(t.year, t.month);

  @override
  void initState() {
    super.initState();
    _armMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }

  void _armMidnight() {
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now) + const Duration(seconds: 1), () {
      if (!mounted) {
        return;
      }
      setState(() => _now = DateTime.now());
      _armMidnight();
    });
  }

  /// The moment the timeline shows: the picked day, else the month's start.
  DateTime get _focus => _selectedDay ?? _month;

  /// Rolls up when [change] moves the timeline later, down when earlier.
  void _moveFocus(VoidCallback change) => setState(() {
    final before = _focus;
    change();
    final after = _focus;
    if (after == before) {
      return;
    }
    _roll = after.isAfter(before) ? RollDirection.up : RollDirection.down;
  });

  void _toggleDay(DateTime day) => _moveFocus(() {
    _selectedDay = _selectedDay == day ? null : day;
    _month = _monthOf(day);
  });

  void _showMonth(DateTime month) => _moveFocus(() {
    _month = _monthOf(month);
    final selected = _selectedDay;
    if (selected != null && _monthOf(selected) != _month) {
      _selectedDay = null;
    }
  });

  void _stepMonth(int by) =>
      _showMonth(DateTime(_month.year, _month.month + by));

  DateTime get _calendarMonth => _showTimeline ? _timelineMonth : _month;

  void _changeMode(bool timeline) {
    if (timeline) {
      final first = latestMonth(widget.notes, _by);
      _timelineMonth = first ?? _monthOf(_now);
      _timelineDay = null;
      _timelineAnchor = null;
    }
    setState(() => _showTimeline = timeline);
  }

  void _browseTimeline(DateTime date, {DateTime? day}) {
    final month = _monthOf(date);
    if (month == _timelineMonth && day == _timelineDay) {
      return;
    }
    final entries = journalDays(
      widget.notes,
      _by,
      day ?? month,
      day == null
          ? DateTime(month.year, month.month + 1)
          : DateTime(day.year, day.month, day.day + 1),
    );
    setState(() {
      _timelineMonth = month;
      _timelineDay = day;
      if (entries.isNotEmpty) {
        _timelineAnchor = entries.first.day;
        _timelineJump++;
      }
    });
  }

  bool _followTimeline(
    ScrollUpdateNotification notification,
    List<JournalDay> days,
    int start,
    int leading,
  ) {
    if (notification.depth != 0 || notification.metrics.outOfRange) {
      return false;
    }
    final jump = _timelineJump;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _showTimeline && _timelineJump == jump) {
        _followVisibleDay(days, start, leading);
      }
    });
    return false;
  }

  void _followVisibleDay(List<JournalDay> days, int start, int leading) {
    // Inspect only the rows the lazy slivers have laid out. Cached rows
    // above and below the viewport can still have render boxes.
    DateTime? visible;
    var top = double.infinity;
    for (final key in [_newerDays, _olderDays]) {
      final sliver = key.currentContext?.findRenderObject();
      if (sliver is! RenderSliverList) {
        continue;
      }
      final viewport = RenderAbstractViewport.of(sliver) as RenderBox;
      for (
        var row = sliver.firstChild;
        row != null;
        row = sliver.childAfter(row)
      ) {
        final y = row.localToGlobal(Offset.zero, ancestor: viewport).dy;
        if (y + row.size.height > 0 && y < viewport.size.height && y < top) {
          final index = key == _olderDays
              ? start + sliver.indexOf(row)
              : start - 1 - sliver.indexOf(row);
          final day = index - leading;
          if (day >= 0 && day < days.length) {
            visible = days[day].day;
            top = y;
          }
        }
      }
    }
    if (visible != null && _monthOf(visible) != _timelineMonth) {
      final month = _monthOf(visible);
      setState(() {
        _timelineMonth = month;
        _timelineDay = null;
      });
    }
  }

  DateTime get _monthEnd => DateTime(_month.year, _month.month + 1);

  bool get _searching => widget.query.trim().isNotEmpty;

  String _summary() {
    if (_showTimeline) {
      return context.l10n.journalWritten(widget.notes.length);
    }
    final count = journalCounts(
      widget.notes,
      _by,
      _month,
      _monthEnd,
    ).values.fold(0, (sum, n) => sum + n);
    final parts = [context.l10n.journalWritten(count)];
    final streak = journalStreak(widget.notes, _by, _now);
    if (streak > 1) {
      parts.add(context.l10n.journalStreak(streak));
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= kTwoPaneBreakpoint;
        return wide ? _twoPanes() : _onePane(constraints.maxHeight);
      },
    );
  }

  Widget _header() => Padding(
    // The grid opens a gap above its own header; match it.
    padding: const EdgeInsets.only(top: kSpaceLg),
    child: PageHeader(
      title: null,
      subtitle: _summary(),
      subtitleRoll: _roll,
      trailing: SegmentedButton<bool>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          selectedBackgroundColor: Theme.of(
            context,
          ).colorScheme.secondaryContainer,
          selectedForegroundColor: Theme.of(
            context,
          ).colorScheme.onSecondaryContainer,
        ),
        segments: [
          ButtonSegment(value: false, label: Text(context.l10n.layoutCalendar)),
          ButtonSegment(value: true, label: Text(context.l10n.journalTimeline)),
        ],
        selected: {_showTimeline},
        onSelectionChanged: (value) => _changeMode(value.single),
      ),
    ),
  );

  Widget _allDates({required CalendarPanes panes}) {
    final days = journalDays(widget.notes, _by);
    final composer = _searching ? null : widget.composer;
    final empty = days.isEmpty;
    final leading = composer != null || empty ? 1 : 0;
    final scheme = Theme.of(context).colorScheme;
    final index = days.indexWhere((day) => day.day == _timelineAnchor);
    final start = index < 0 ? 0 : index + leading;
    final gutter = panes == CalendarPanes.one ? kSpaceLg : 0.0;

    Widget row(BuildContext context, int index) {
      final day = index < leading ? null : days[index - leading];
      return Align(
        alignment: panes == CalendarPanes.one
            ? Alignment.topCenter
            : AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _timelineMaxWidth),
          child: day == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Spaced like the month's composer, so switching modes
                    // leaves the entries where they were.
                    if (composer != null)
                      Padding(
                        padding: const EdgeInsets.only(top: kSpaceSm),
                        child: composer,
                      ),
                    if (empty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: EmptyState(
                          icon: _searching
                              ? Icons.search_off
                              : Icons.edit_calendar_outlined,
                          message: _searching
                              ? context.l10n.noMatchingNotes
                              : context.l10n.noNotesYet,
                        ),
                      ),
                  ],
                )
              : _DaySection(
                  key: ValueKey(day.day),
                  day: day.day,
                  now: _now,
                  by: _by,
                  notes: day.notes,
                  card: _card,
                ),
        ),
      );
    }

    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (event) => _followTimeline(event, days, start, leading),
      child: RefreshIndicator(
        onRefresh: context.read<NotesStore>().refresh,
        color: scheme.primary,
        backgroundColor: scheme.surfaceContainerHigh,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          // A calendar jump starts at the chosen row. Both sides still build
          // lazily, so the timeline can scroll back to newer entries.
          child: CustomScrollView(
            key: ValueKey(_timelineJump),
            center: _olderDays,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverList.builder(
                key: _newerDays,
                itemCount: start,
                itemBuilder: (context, index) =>
                    row(context, start - 1 - index),
              ),
              SliverList.builder(
                key: _olderDays,
                itemCount: days.length + leading - start,
                itemBuilder: (context, index) => row(context, start + index),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: kFabClearance)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _calendar(CalendarHeader header) => CalendarCard(
    child: MonthCalendar(
      header: header,
      now: _now,
      month: _calendarMonth,
      selectedDay: _showTimeline ? _timelineDay : _selectedDay,
      onDaySelected: _showTimeline
          ? (day) => _browseTimeline(day, day: day == _timelineDay ? null : day)
          : _toggleDay,
      onMonthChanged: _showTimeline ? _browseTimeline : _showMonth,
      pastMarks: PastMarks.plain,
      counts: (start, end) => journalCounts(widget.notes, _by, start, end),
      describe: (count) => switch (count) {
        _ => context.l10n.notesCountLower(count),
      },
    ),
  );

  Widget _twoPanes() {
    const pad = 32.0;
    final lookBackDay = _selectedDay ?? dayOf(_now);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: pad),
      child: Column(
        children: [
          _header(),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: kCalendarPaneWidth,
                  child: ListView(
                    padding: EdgeInsets.only(
                      top: kSpaceSm,
                      bottom:
                          kSpaceLg + MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    children: [
                      _calendar(CalendarHeader.shown),
                      if (!_showTimeline)
                        _OnThisDay(
                          notes: onThisDay(widget.notes, _by, lookBackDay),
                          by: _by,
                          day: lookBackDay,
                          now: _now,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: _showTimeline
                      ? _allDates(panes: CalendarPanes.two)
                      : RollSwitcher(
                          direction: _roll,
                          child: CalendarSectionList(
                            maxWidth: _timelineMaxWidth,
                            key: ValueKey((_month, _selectedDay, _by)),
                            panes: CalendarPanes.two,
                            children: _timeline(CalendarPanes.two),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthBar() {
    final current = _calendarMonth;
    final picked = _showTimeline ? _timelineDay : _selectedDay;
    return _MonthBar(
      key: const ValueKey('bar'),
      month: current,
      open: _calendarOpen,
      showingToday:
          current == _monthOf(_now) &&
          (picked == null || picked == dayOf(_now)),
      onToday: () => _showTimeline ? _browseTimeline(_now) : _showMonth(_now),
      onStep: (by) => _showTimeline
          ? _browseTimeline(DateTime(current.year, current.month + by))
          : _stepMonth(by),
      onToggle: () => setState(() => _calendarOpen = !_calendarOpen),
    );
  }

  Widget _phoneCalendar() => AnimatedReveal(
    key: const ValueKey('calendar'),
    child: _calendarOpen
        ? Padding(
            padding: const EdgeInsets.only(top: kSpaceXs),
            child: _calendar(CalendarHeader.hidden),
          )
        : null,
  );

  Widget _onePane(double height) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpaceLg),
          child: _header(),
        ),
        if (_showTimeline) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpaceLg),
            child: Column(
              children: [
                _monthBar(),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: height / 2),
                  child: SingleChildScrollView(
                    primary: false,
                    child: _phoneCalendar(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _allDates(panes: CalendarPanes.one)),
        ] else
          Expanded(
            child: CalendarSectionList(
              maxWidth: _timelineMaxWidth,
              panes: CalendarPanes.one,
              children: [
                _monthBar(),
                _phoneCalendar(),
                // A new month or day trades the whole timeline at once rather
                // than folding each day away one by one.
                AnimatedSize(
                  key: const ValueKey('timeline'),
                  duration: Motion.reduced(context)
                      ? Duration.zero
                      : Motion.base,
                  curve: Motion.emphasized,
                  alignment: Alignment.topCenter,
                  child: RollSwitcher(
                    direction: _roll,
                    child: AnimatedPresence(
                      key: ValueKey((_month, _selectedDay, _by)),
                      layout: (children) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                      children: _timeline(CalendarPanes.one),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// The month's days, or the picked day, as keyed sections.
  List<Widget> _timeline(CalendarPanes panes) {
    final selected = _selectedDay;
    final today = dayOf(_now);
    final composer = widget.composer;
    final writesToday =
        composer != null &&
        !_searching &&
        _month == _monthOf(today) &&
        (selected == null || selected == today);
    final lookBack = panes == CalendarPanes.one && !_searching
        ? onThisDay(widget.notes, _by, selected ?? today)
        : const <Note>[];
    final showLookBack =
        lookBack.isNotEmpty && (selected != null || _month == _monthOf(today));

    if (selected != null) {
      final days = journalDays(
        widget.notes,
        _by,
        selected,
        DateTime(selected.year, selected.month, selected.day + 1),
      );
      return [
        if (writesToday)
          Padding(
            key: const ValueKey('composer'),
            padding: const EdgeInsets.only(top: kSpaceSm),
            child: composer,
          ),
        _DaySection(
          key: ValueKey(selected),
          day: selected,
          now: _now,
          by: _by,
          notes: days.firstOrNull?.notes ?? const [],
          card: _card,
          onClose: () => setState(() => _selectedDay = null),
          closeLabel: context.l10n.allOfMonth(kMonthNames[_month.month - 1]),
        ),
        if (showLookBack)
          _OnThisDay(
            key: const ValueKey('look-back'),
            notes: lookBack,
            by: _by,
            day: selected,
            now: _now,
          ),
      ];
    }

    final days = journalDays(widget.notes, _by, _month, _monthEnd);
    return [
      if (writesToday)
        Padding(
          key: const ValueKey('composer'),
          padding: const EdgeInsets.only(top: kSpaceSm),
          child: composer,
        ),
      if (showLookBack)
        _OnThisDay(
          key: const ValueKey('look-back'),
          notes: lookBack,
          by: _by,
          day: today,
          now: _now,
        ),
      if (days.isEmpty) _emptyMonth(),
      for (final day in days)
        _DaySection(
          key: ValueKey(day.day),
          day: day.day,
          now: _now,
          by: _by,
          notes: day.notes,
          card: _card,
        ),
    ];
  }

  Widget _emptyMonth() {
    final month = kMonthNames[_month.month - 1];
    final latest = latestMonth(widget.notes, _by);
    final jump = latest != null && latest != _month ? latest : null;
    return Padding(
      key: const ValueKey('empty'),
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: EmptyState(
        icon: _searching ? Icons.search_off : Icons.edit_calendar_outlined,
        message: _searching
            ? context.l10n.journalNoMatches(month)
            : _month == _monthOf(_now)
            ? context.l10n.journalNothingThisMonth
            : context.l10n.journalNothingIn('$month ${_month.year}'),
        actionLabel: jump == null
            ? null
            : context.l10n.goTo('${kMonthNames[jump.month - 1]} ${jump.year}'),
        actionIcon: Icons.history,
        onAction: jump == null ? null : () => _showMonth(jump),
      ),
    );
  }

  Widget _card(Note note) => NoteTile(
    key: ValueKey(note.id),
    note: note,
    query: widget.query,
    selectionMode: widget.selectionMode,
    selectionModeListenable: widget.selectionModeListenable,
    selected: widget.selectedIds.contains(note.id),
    onSelectionChanged: (selected) =>
        widget.onSelectionChanged(note.id, selected),
  );
}
