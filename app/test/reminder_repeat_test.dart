import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/reminder_repeat.dart';

void main() {
  test('reads only the spellings the server stores', () {
    for (final valid in [
      'daily',
      'weekdays',
      'weekly:2',
      'daily:3:done',
      'monthly:done',
      'yearly:99',
    ]) {
      expect(ReminderRepeat.fromWire(valid)?.wire, valid);
    }
    for (final invalid in [
      'hourly',
      'weekly:0',
      'weekly:02',
      'weekly:100',
      'weekdays:done',
      '',
      null,
    ]) {
      expect(ReminderRepeat.fromWire(invalid), isNull, reason: '$invalid');
    }
  });

  test('names each repeat', () {
    expect(ReminderRepeat.weekdays.label, 'Every weekday');
    expect(ReminderRepeat.fromWire('weekly:2')!.label, 'Every 2 weeks');
    expect(ReminderRepeat.fromWire('daily:done')!.label, '1 day after done');
  });

  test('moves by its interval and clamps short months', () {
    expect(
      ReminderRepeat.fromWire('weekly:2')!.nth(DateTime(2026, 12, 1, 9), 1),
      DateTime(2026, 12, 15, 9),
    );
    expect(
      ReminderRepeat.monthly.nth(DateTime(2026, 1, 31, 9), 1),
      DateTime(2026, 2, 28, 9),
    );
  });

  test('counts from completion at the reminder\'s own time', () {
    expect(
      ReminderRepeat.fromWire(
        'daily:3:done',
      )!.nextAfterDone(DateTime(2026, 12, 1, 9), DateTime(2026, 12, 10, 22)),
      DateTime(2026, 12, 13, 9),
    );
  });

  test('starts a weekday repeat after the weekend', () {
    final saturday = DateTime(2026, 12, 26, 9);
    expect(
      ReminderRepeat.weekdays.firstFrom(saturday),
      DateTime(2026, 12, 28, 9),
    );
    expect(ReminderRepeat.weekly.firstFrom(saturday), saturday);
  });

  test('keeps the device offset on a repeating reminder\'s time', () {
    final at = DateTime(2026, 12, 1, 9);
    expect(reminderAtToWire(at, null), at.toUtc().toIso8601String());
    final wire = reminderAtToWire(at, ReminderRepeat.weekdays);
    expect(wire, matches(r'^2026-12-01T09:00:00\.000[+-]\d\d:\d\d$'));
    expect(DateTime.parse(wire).toLocal(), at);
  });
}
