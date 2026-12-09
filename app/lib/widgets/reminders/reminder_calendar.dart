import 'package:flutter/material.dart';

import '../../state/reminder_agenda.dart';
import '../month_calendar.dart';
import '../../l10n/l10n.dart';

/// A month of days, each marked with how many reminders fall on it. Swipe or
/// use the arrows to change month; tap a day to see its reminders.
///
/// With a pointer, a reminder dragged from a list can be dropped on a day to
/// move it there, keeping its time.
class ReminderCalendar extends StatelessWidget {
  final List<ReminderOccurrence> scheduled;
  final DateTime now;
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onDaySelected;
  final void Function(ReminderOccurrence reminder, DateTime day)
  onReminderDropped;

  const ReminderCalendar({
    super.key,
    required this.scheduled,
    required this.now,
    required this.selectedDay,
    required this.onDaySelected,
    required this.onReminderDropped,
  });

  @override
  Widget build(BuildContext context) => MonthCalendar(
    now: now,
    selectedDay: selectedDay,
    onDaySelected: onDaySelected,
    counts: (start, end) => {
      for (final entry in remindersByDay(scheduled, start, end).entries)
        entry.key: entry.value.length,
    },
    describe: (count) => switch (count) {
      _ => context.l10n.remindersCountLower(count),
    },
    wrapDay: (day, cell) => DragTarget<ReminderOccurrence>(
      onWillAcceptWithDetails: (details) => dayOf(details.data.at) != day,
      onAcceptWithDetails: (details) => onReminderDropped(details.data, day),
      builder: (context, candidates, _) => cell(candidates.isNotEmpty),
    ),
  );
}
