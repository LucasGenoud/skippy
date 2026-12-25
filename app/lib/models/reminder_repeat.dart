import '../l10n/l10n.dart';

/// The step a repeat takes. [wire] is shared with the backend.
enum RepeatUnit {
  daily('daily'),
  weekly('weekly'),
  monthly('monthly'),
  yearly('yearly'),

  /// Monday to Friday; it takes no interval.
  weekdays('weekdays');

  final String wire;
  const RepeatUnit(this.wire);

  /// The units an interval counts in.
  static const List<RepeatUnit> intervals = [daily, weekly, monthly, yearly];
}

/// What a repeat counts its next turn from: the reminder's own date, or the
/// day the note was marked done.
enum RepeatFrom { date, done }

/// How a reminder repeats, in the form the server stores:
///
/// ```text
///   weekdays                 Monday to Friday
///   <unit>[:<every>][:done]  weekly, weekly:2, daily:3:done
/// ```
///
/// Mirrors the server's `repeat.rs` and the web's `reminder-repeat.ts`. Null
/// on a reminder means it is one-shot.
class ReminderRepeat {
  final RepeatUnit unit;
  final int every;
  final RepeatFrom from;

  const ReminderRepeat(this.unit, {this.every = 1, this.from = RepeatFrom.date})
    : assert(every >= 1 && every <= maxEvery);

  static const ReminderRepeat daily = ReminderRepeat(RepeatUnit.daily);
  static const ReminderRepeat weekdays = ReminderRepeat(RepeatUnit.weekdays);
  static const ReminderRepeat weekly = ReminderRepeat(RepeatUnit.weekly);
  static const ReminderRepeat monthly = ReminderRepeat(RepeatUnit.monthly);
  static const ReminderRepeat yearly = ReminderRepeat(RepeatUnit.yearly);

  /// The repeats offered by name; any other is an interval.
  static const List<ReminderRepeat> presets = [
    daily,
    weekdays,
    weekly,
    monthly,
    yearly,
  ];

  static const int maxEvery = 99;

  static final RegExp _wire = RegExp(
    r'^(daily|weekly|monthly|yearly)(?::([1-9]\d?))?(:done)?$',
  );

  bool get isAfterDone => from == RepeatFrom.done;

  String get wire =>
      '${unit.wire}${every > 1 ? ':$every' : ''}${isAfterDone ? ':done' : ''}';

  /// "Every 2 weeks", "Every weekday", "3 days after done".
  String get label {
    if (isAfterDone) {
      return L10n.current.repeatAfterDone(span);
    }
    return every == 1
        ? L10n.current.repeatName(unit.wire)
        : L10n.current.repeatEvery(unit.wire, every);
  }

  /// How long one turn is: "2 weeks".
  String get span => L10n.current.repeatSpan(unit.wire, every);

  ReminderRepeat copyWith({RepeatUnit? unit, int? every, RepeatFrom? from}) =>
      ReminderRepeat(
        unit ?? this.unit,
        every: every ?? this.every,
        from: from ?? this.from,
      );

  /// An unknown repeat, from a newer client, reads as none.
  static ReminderRepeat? fromWire(String? value) {
    if (value == RepeatUnit.weekdays.wire) {
      return weekdays;
    }
    final match = value == null ? null : _wire.firstMatch(value);
    if (match == null) {
      return null;
    }
    return ReminderRepeat(
      RepeatUnit.values.firstWhere((unit) => unit.wire == match[1]),
      every: int.parse(match[2] ?? '1'),
      from: match[3] == null ? RepeatFrom.date : RepeatFrom.done,
    );
  }

  /// [first] moved [turns] repeats on, at the same time of day. Months clamp
  /// to their last day (Jan 31 -> Feb 28), as the server's do, so the
  /// calendar draws the days the alarms actually fire on. A weekday turn is
  /// one day; the caller skips the ones [fallsOn] refuses.
  DateTime nth(DateTime first, int turns) {
    final steps = turns * every;
    return switch (unit) {
      RepeatUnit.daily || RepeatUnit.weekdays => _addDays(first, steps),
      RepeatUnit.weekly => _addDays(first, steps * DateTime.daysPerWeek),
      RepeatUnit.monthly => _addMonths(first, steps),
      RepeatUnit.yearly => _addMonths(first, steps * DateTime.monthsPerYear),
    };
  }

  /// Whether this repeat ever falls on [day].
  bool fallsOn(DateTime day) =>
      unit != RepeatUnit.weekdays || day.weekday <= DateTime.friday;

  /// [at], or for a weekday repeat the Monday after a weekend it fell on.
  DateTime firstFrom(DateTime at) {
    var first = at;
    while (!fallsOn(first)) {
      first = _addDays(first, 1);
    }
    return first;
  }

  /// When a reminder counted from completion comes back: one turn from today,
  /// at the time of day [at] has.
  DateTime nextAfterDone(DateTime at, DateTime now) =>
      nth(DateTime(now.year, now.month, now.day, at.hour, at.minute), 1);

  static DateTime _addDays(DateTime from, int days) =>
      DateTime(from.year, from.month, from.day + days, from.hour, from.minute);

  static DateTime _addMonths(DateTime from, int months) {
    final month = DateTime(from.year, from.month + months);
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    return DateTime(
      month.year,
      month.month,
      from.day > lastDay ? lastDay : from.day,
      from.hour,
      from.minute,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReminderRepeat && other.wire == wire;

  @override
  int get hashCode => wire.hashCode;
}

/// A reminder's time as the server stores it. A repeating one keeps this
/// device's UTC offset, so the server counts weekdays and months on the
/// calendar the person sees.
String reminderAtToWire(DateTime at, ReminderRepeat? repeat) {
  if (repeat == null) {
    return at.toUtc().toIso8601String();
  }
  final local = at.toLocal();
  final offset = local.timeZoneOffset;
  final size = offset.abs();
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${local.toIso8601String()}${offset.isNegative ? '-' : '+'}'
      '${pad(size.inHours)}:${pad(size.inMinutes % Duration.minutesPerHour)}';
}
