import '../models/note.dart';
import 'reminder_agenda.dart' show dayOf;

/// The rules behind the calendar layout, which files a collection's notes on
/// the days they were written or last edited, like entries in a journal.

/// Which of a note's dates places it on the calendar.
enum JournalDate {
  /// The day it was written. A note stays where it was put.
  created,

  /// The day its content last changed. Editing an old note brings it to today.
  edited,
}

/// One day of entries, newest first.
typedef JournalDay = ({DateTime day, List<Note> notes});

/// When [note] falls on the calendar, in local time.
DateTime journalTime(Note note, JournalDate by) => switch (by) {
  JournalDate.created => note.createdAt,
  JournalDate.edited => note.updatedAt,
}.toLocal();

/// Days with notes, optionally from [from] (inclusive) to [to] (exclusive),
/// newest day first, and each day's notes newest first.
List<JournalDay> journalDays(
  Iterable<Note> notes,
  JournalDate by, [
  DateTime? from,
  DateTime? to,
]) {
  final inRange = notes.where((note) {
    final at = journalTime(note, by);
    return (from == null || !at.isBefore(from)) &&
        (to == null || at.isBefore(to));
  }).toList()..sort((a, b) => journalTime(b, by).compareTo(journalTime(a, by)));

  final days = <JournalDay>[];
  for (final note in inRange) {
    final day = dayOf(journalTime(note, by));
    if (days.isEmpty || days.last.day != day) {
      days.add((day: day, notes: [note]));
      continue;
    }
    days.last.notes.add(note);
  }
  return days;
}

/// How many notes fall on each day from [from] to [to], keyed by midnight.
Map<DateTime, int> journalCounts(
  Iterable<Note> notes,
  JournalDate by,
  DateTime from,
  DateTime to,
) {
  final counts = <DateTime, int>{};
  for (final note in notes) {
    final at = journalTime(note, by);
    if (!_within(at, from, to)) {
      continue;
    }
    final day = dayOf(at);
    counts[day] = (counts[day] ?? 0) + 1;
  }
  return counts;
}

/// Notes from the same date as [day] in earlier years, most recent year
/// first. A 29 February looks back only to other leap days.
List<Note> onThisDay(Iterable<Note> notes, JournalDate by, DateTime day) {
  final matches = [
    for (final note in notes)
      if (_sameDateEarlierYear(journalTime(note, by), day)) note,
  ]..sort((a, b) => journalTime(b, by).compareTo(journalTime(a, by)));
  return matches;
}

/// Consecutive days with at least one note, counting back from today, or from
/// yesterday while today is still unwritten. Zero when neither has one.
int journalStreak(Iterable<Note> notes, JournalDate by, DateTime now) {
  final written = {for (final note in notes) dayOf(journalTime(note, by))};
  var day = dayOf(now);
  if (!written.contains(day)) {
    day = DateTime(day.year, day.month, day.day - 1);
  }
  var streak = 0;
  while (written.contains(day)) {
    streak++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return streak;
}

/// The most recent note's month, to jump to from an empty one.
DateTime? latestMonth(Iterable<Note> notes, JournalDate by) {
  DateTime? latest;
  for (final note in notes) {
    final at = journalTime(note, by);
    if (latest == null || at.isAfter(latest)) {
      latest = at;
    }
  }
  return latest == null ? null : DateTime(latest.year, latest.month);
}

bool _within(DateTime at, DateTime from, DateTime to) =>
    !at.isBefore(from) && at.isBefore(to);

bool _sameDateEarlierYear(DateTime at, DateTime day) =>
    at.year < day.year && at.month == day.month && at.day == day.day;
