import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/reminder_agenda.dart' show dayOf;
import '../state/settings_store.dart';
import '../theme.dart';
import '../util/motion.dart';

/// A calendar week is always drawn as six rows, so paging between months
/// never changes the calendar's height.
const int _weeksShown = 6;
const double _cellHeight = 48;
const double _dayMarkSize = 32;
const double _dotSize = 5;

/// More marks than this on one day still show this many dots.
const int _maxDots = 3;

/// Months either side of the opening one a swipe can reach. Far more than
/// anyone scrolls; it only has to be finite for [PageView].
const int _monthsReachable = 1200;

const List<String> kMonthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> _weekdayInitials = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

/// How many marks fall on each day from `start` (inclusive) to `end`
/// (exclusive), keyed by midnight.
typedef DayCounts = Map<DateTime, int> Function(DateTime start, DateTime end);

/// Wraps a day's cell, for example in a drop target. [cell] draws it, with
/// `highlighted` tinting it as something about to land there.
typedef DayCellWrapper =
    Widget Function(DateTime day, Widget Function(bool highlighted) cell);

/// Whether the calendar draws its own month title, Today button and arrows.
enum CalendarHeader {
  shown,

  /// A caller that already shows the month and its arrows above.
  hidden,
}

/// How a day before today draws its marks.
enum PastMarks {
  /// Faded: what was due there is behind you (reminders).
  faded,

  /// Like any other day: what is there is a record (a journal).
  plain,
}

/// A month of days, each marked with how many things fall on it. Swipe or use
/// the arrows to change month; tap a day to pick it.
///
/// The month follows [month] when the caller drives it, and otherwise the
/// month of a newly [selectedDay].
class MonthCalendar extends StatefulWidget {
  final DateTime now;
  final DateTime? selectedDay;

  /// The month to show, for a caller that keeps its own. Null leaves paging
  /// to the calendar.
  final DateTime? month;
  final ValueChanged<DateTime> onDaySelected;
  final ValueChanged<DateTime>? onMonthChanged;
  final DayCounts counts;

  /// How a day's marks are read out: "3 reminders".
  final String Function(int count) describe;
  final PastMarks pastMarks;
  final CalendarHeader header;
  final DayCellWrapper? wrapDay;

  const MonthCalendar({
    super.key,
    required this.now,
    required this.selectedDay,
    required this.onDaySelected,
    required this.counts,
    required this.describe,
    this.month,
    this.onMonthChanged,
    this.pastMarks = PastMarks.faded,
    this.header = CalendarHeader.shown,
    this.wrapDay,
  });

  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  late final DateTime _origin = _monthOf(
    widget.month ?? widget.selectedDay ?? widget.now,
  );
  final _pages = PageController(initialPage: _monthsReachable);
  int _page = _monthsReachable;

  /// The page an arrow or a caller is gliding to. The months it passes on the
  /// way are not reported as chosen.
  int? _gliding;

  static DateTime _monthOf(DateTime t) => DateTime(t.year, t.month);

  DateTime _monthAt(int page) =>
      DateTime(_origin.year, _origin.month + page - _monthsReachable);

  int _pageOf(DateTime month) =>
      _monthsReachable +
      (month.year - _origin.year) * DateTime.monthsPerYear +
      month.month -
      _origin.month;

  @override
  void didUpdateWidget(MonthCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final month = widget.month;
    if (month != null && month != oldWidget.month) {
      _showMonth(_monthOf(month));
      return;
    }
    // Follow a selection made elsewhere (the Today button, a day in the next
    // month's leading row) to its month.
    final selected = widget.selectedDay;
    if (selected != null && selected != oldWidget.selectedDay) {
      _showMonth(_monthOf(selected));
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _showMonth(DateTime month) {
    final page = _pageOf(month);
    if (page == _page || !_pages.hasClients) {
      return;
    }
    if (Motion.reduced(context)) {
      _pages.jumpToPage(page);
      return;
    }
    _gliding = page;
    _pages
        .animateToPage(page, duration: Motion.slow, curve: Motion.emphasized)
        .whenComplete(() {
          if (_gliding == page) {
            _gliding = null;
          }
        });
  }

  void _pageChanged(int page) {
    setState(() => _page = page);
    final gliding = _gliding;
    if (gliding != null && gliding != page) {
      return;
    }
    widget.onMonthChanged?.call(_monthAt(page));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final firstWeekday = context.select<SettingsStore, int>(
      (s) => s.firstWeekday,
    );
    final month = _monthAt(_page);
    final today = dayOf(widget.now);
    final showingToday =
        _monthOf(today) == month && widget.selectedDay == today;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.header == CalendarHeader.shown) ...[
          Row(
            children: [
              const SizedBox(width: kSpaceSm),
              Expanded(
                child: AnimatedSwitcher(
                  duration: Motion.fast,
                  switchInCurve: Motion.standard,
                  switchOutCurve: Motion.standard,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [...previous, ?current],
                  ),
                  child: Text(
                    '${kMonthNames[month.month - 1]} ${month.year}',
                    key: ValueKey(month),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              AnimatedOpacity(
                opacity: showingToday ? 0 : 1,
                duration: Motion.fast,
                curve: Motion.standard,
                child: TextButton(
                  onPressed: showingToday
                      ? null
                      : () {
                          widget.onDaySelected(today);
                          _showMonth(_monthOf(today));
                        },
                  child: const Text('Today'),
                ),
              ),
              IconButton(
                tooltip: 'Previous month',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _showMonth(_monthAt(_page - 1)),
              ),
              IconButton(
                tooltip: 'Next month',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _showMonth(_monthAt(_page + 1)),
              ),
            ],
          ),
          const SizedBox(height: kSpaceXs),
        ],
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < DateTime.daysPerWeek; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      _weekdayInitials[(firstWeekday - 1 + i) %
                          DateTime.daysPerWeek],
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: kSpaceXs),
        SizedBox(
          height: _cellHeight * _weeksShown,
          child: PageView.builder(
            controller: _pages,
            itemCount: _monthsReachable * 2,
            onPageChanged: _pageChanged,
            itemBuilder: (context, page) => _MonthGrid(
              month: _monthAt(page),
              firstWeekday: firstWeekday,
              calendar: widget,
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final int firstWeekday;
  final MonthCalendar calendar;

  const _MonthGrid({
    required this.month,
    required this.firstWeekday,
    required this.calendar,
  });

  @override
  Widget build(BuildContext context) {
    // Back up from the 1st to the week's first day: the grid opens on the
    // tail of the previous month and closes on the head of the next one.
    final lead = (month.weekday - firstWeekday) % DateTime.daysPerWeek;
    final start = DateTime(month.year, month.month, 1 - lead);
    final end = DateTime(
      start.year,
      start.month,
      start.day + _weeksShown * DateTime.daysPerWeek,
    );
    final byDay = calendar.counts(start, end);
    final today = dayOf(calendar.now);

    return Column(
      children: [
        for (var week = 0; week < _weeksShown; week++)
          SizedBox(
            height: _cellHeight,
            child: Row(
              children: [
                for (var weekday = 0; weekday < DateTime.daysPerWeek; weekday++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final day = DateTime(
                          start.year,
                          start.month,
                          start.day + week * DateTime.daysPerWeek + weekday,
                        );
                        Widget cell(bool highlighted) => _DayCell(
                          day: day,
                          inMonth: day.month == month.month,
                          isToday: day == today,
                          isSelected: day == calendar.selectedDay,
                          fadeMarks:
                              calendar.pastMarks == PastMarks.faded &&
                              day.isBefore(today),
                          isDropTarget: highlighted,
                          count: byDay[day] ?? 0,
                          describe: calendar.describe,
                          onTap: () => calendar.onDaySelected(day),
                        );
                        final wrap = calendar.wrapDay;
                        return wrap == null ? cell(false) : wrap(day, cell);
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final bool fadeMarks;
  final bool isDropTarget;
  final int count;
  final String Function(int count) describe;
  final VoidCallback onTap;

  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.fadeMarks,
    required this.isDropTarget,
    required this.count,
    required this.describe,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = context.read<SettingsStore>();
    final Color numberColor;
    if (isSelected) {
      numberColor = scheme.onPrimaryContainer;
    } else if (isToday) {
      numberColor = scheme.primary;
    } else if (!inMonth) {
      numberColor = scheme.onSurfaceVariant.withValues(alpha: 0.5);
    } else {
      numberColor = scheme.onSurface;
    }
    final Color fill;
    if (isSelected) {
      fill = scheme.primaryContainer;
    } else if (isDropTarget) {
      fill = scheme.primaryContainer.withValues(alpha: 0.4);
    } else {
      fill = scheme.primaryContainer.withValues(alpha: 0);
    }
    final dotColor = fadeMarks
        ? scheme.onSurfaceVariant.withValues(alpha: 0.5)
        : scheme.primary;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${settings.formatDate(day)}, ${describe(count)}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: _cellHeight / 2,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: Motion.fast,
              curve: Motion.standard,
              width: _dayMarkSize,
              height: _dayMarkSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                border: Border.all(
                  width: 1.5,
                  color: isToday && !isSelected
                      ? scheme.primary
                      : scheme.primary.withValues(alpha: 0),
                ),
              ),
              child: Text(
                '${day.day}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: numberColor,
                  fontWeight: isToday || isSelected ? FontWeight.w600 : null,
                ),
              ),
            ),
            const SizedBox(height: kSpaceHair),
            SizedBox(
              height: _dotSize,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < count && i < _maxDots; i++)
                    // Marks grow in as the day fills rather than appearing.
                    TweenAnimationBuilder<double>(
                      key: ValueKey(i),
                      tween: Tween(begin: 0, end: 1),
                      duration: Motion.fast,
                      curve: Motion.pop,
                      builder: (context, t, child) =>
                          Transform.scale(scale: t, child: child),
                      child: Container(
                        width: _dotSize,
                        height: _dotSize,
                        margin: const EdgeInsets.symmetric(
                          horizontal: kSpaceHair / 2,
                        ),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dotColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
