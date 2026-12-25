import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/reminder_action_queue.dart';
import 'package:skippy/state/reminder_scheduler.dart';
import 'package:skippy/state/settings_store.dart';

import 'package:skippy/util/reminder_actions.dart';
import 'package:skippy/util/reminder_schedule.dart';

import 'device_notifications_test.dart' show FakeLocalNotifications;
import 'fake_api.dart';
import 'notes_store_test.dart' show serverNote;

class MemoryActionQueue implements ReminderActionQueue {
  final List<ReminderActionOp> ops = [];

  @override
  Future<void> add(ReminderActionOp op) async => ops.add(op);

  @override
  Future<List<ReminderActionOp>> pending() async => [...ops];

  @override
  Future<void> remove(ReminderActionOp op) async => ops.remove(op);

  @override
  Future<void> clear() async => ops.clear();
}

void main() {
  final due = DateTime(2026, 3, 9, 9);
  final pressed = DateTime(2026, 3, 10, 20, 15);
  const milk = ChecklistItem(id: 'milk', text: 'Milk');

  ReminderActionOp press(
    ReminderAction action, {
    String? itemId,
    DateTime? forDue,
  }) => ReminderActionOp(
    noteId: 'n1',
    itemId: itemId,
    due: forDue ?? due,
    action: action,
    pressedAt: pressed,
  );

  Note reminded([String? repeat]) => serverNote(
    'n1',
    title: 'Water plants',
    reminderAt: due,
  ).copyWith(reminderAt: due, reminderRepeat: ReminderRepeat.fromWire(repeat));

  Note list([String? repeat]) => serverNote(
    'n1',
    kind: NoteKind.checklist,
    items: const [milk],
    itemReminders: {
      'milk': ItemReminder(
        itemId: 'milk',
        at: due,
        repeat: ReminderRepeat.fromWire(repeat),
      ),
    },
  );

  group('what a press does', () {
    test('done clears a one-time reminder', () {
      final change = resolveReminderAction(
        reminded(),
        press(ReminderAction.done),
      );
      expect((change! as MoveReminder).at, isNull);
    });

    test('done starts the next turn of one counted from completion', () {
      final change =
          resolveReminderAction(
                reminded('daily:3:done'),
                press(ReminderAction.done),
              )!
              as MoveReminder;
      expect(change.at, DateTime(2026, 3, 13, 9));
      expect(change.repeat?.wire, 'daily:3:done');
    });

    test('done leaves one that comes back on schedule alone', () {
      expect(
        resolveReminderAction(reminded('weekly'), press(ReminderAction.done)),
        isNull,
      );
    });

    test('done ticks a checklist row', () {
      final change = resolveReminderAction(
        list(),
        press(ReminderAction.done, itemId: 'milk'),
      );
      expect((change! as TickItem).itemId, 'milk');
    });

    test('snooze moves the reminder an hour on, or to tomorrow', () {
      DateTime? at(ReminderAction action) =>
          (resolveReminderAction(reminded(), press(action))! as MoveReminder)
              .at;
      expect(at(ReminderAction.snoozeHour), DateTime(2026, 3, 10, 21, 15));
      expect(at(ReminderAction.snoozeTomorrow), DateTime(2026, 3, 11, 9));
    });

    test('snoozing a scheduled repeat keeps its schedule', () {
      final note = reminded('daily');
      final op = press(ReminderAction.snoozeHour);
      final change = resolveReminderAction(note, op)!;
      final alarm = snoozedAlarm(note, op, change)!;
      expect((change as SnoozeAlarm).at, DateTime(2026, 3, 10, 21, 15));
      expect(alarm.id, isNot(reminderNotificationId('n1')));
      // Tapping it still opens the note, and answering it again still works.
      final target = ScheduledReminder.targetFromPayload(alarm.payload)!;
      expect(target.noteId, 'n1');
      expect(target.due, DateTime(2026, 3, 10, 21, 15).toUtc());
    });

    test('a reminder that has moved since is left alone', () {
      final old = press(
        ReminderAction.done,
        forDue: due.subtract(const Duration(days: 1)),
      );
      expect(resolveReminderAction(reminded(), old), isNull);
    });
  });

  test('a press survives being stored', () {
    final op = press(ReminderAction.snoozeTomorrow, itemId: 'milk');
    expect(ReminderActionOp.fromJson(op.toJson()).toJson(), op.toJson());
  });

  test('a snooze stays armed until its note goes', () {
    final note = reminded('daily');
    final op = press(ReminderAction.snoozeHour);
    final alarm = snoozedAlarm(note, op, resolveReminderAction(note, op)!)!;
    List<int> cancelled({required bool live}) => diffReminders(
      desired: const [],
      pending: [
        (id: alarm.id, title: null, body: null, payload: alarm.payload),
      ],
      now: pressed,
      isLive: (_) => live,
    ).cancel;
    expect(cancelled(live: true), isEmpty);
    expect(cancelled(live: false), [alarm.id]);
  });

  testWidgets('the app applies a press once, then arms from it', (
    tester,
  ) async {
    final api = FakeApi();
    final past = DateTime.now().subtract(const Duration(minutes: 5));
    api.notes['n1'] = serverNote('n1', title: 'Call Ana', reminderAt: past);
    final notes = NotesStore(api: api);
    final settings = SettingsStore(api: api);
    await notes.load();
    await settings.load();
    settings.setDeviceNotificationsEnabled(true);
    final platform = FakeLocalNotifications();
    final actions = MemoryActionQueue();
    await actions.add(
      ReminderActionOp(
        noteId: 'n1',
        due: past,
        action: ReminderAction.snoozeHour,
        pressedAt: DateTime.now(),
      ),
    );
    final scheduler = ReminderScheduler(
      notes: notes,
      settings: settings,
      platform: platform,
      actions: actions,
    );

    await scheduler.reconcile();
    await tester.pump(const Duration(milliseconds: 50));

    expect(actions.ops, isEmpty);
    expect(notes.noteById('n1')!.reminderAt!.isAfter(DateTime.now()), isTrue);
    expect(platform.armed.keys, [reminderNotificationId('n1')]);
    expect(api.notes['n1']!.reminderAt!.isAfter(DateTime.now()), isTrue);

    scheduler.dispose();
    notes.dispose();
    settings.dispose();
    await tester.pump(const Duration(seconds: 2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('opening the app offline keeps the armed alarms', (tester) async {
    final api = FakeApi()..failWith = Exception('offline');
    final notes = NotesStore(api: api);
    final settings = SettingsStore(api: api);
    final platform = FakeLocalNotifications();
    platform.armed[1] = (
      id: 1,
      title: 'Call Ana',
      body: null,
      payload: 'skippy-snooze:n1|b-en|1',
    );
    final scheduler = ReminderScheduler(
      notes: notes,
      settings: settings,
      platform: platform,
      actions: MemoryActionQueue(),
    );

    await scheduler.reconcile();
    await settings.load();
    await scheduler.reconcile();

    expect(platform.armed.keys, [1]);

    scheduler.dispose();
    notes.dispose();
    settings.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the app arms a snooze the background could not', (tester) async {
    final api = FakeApi();
    final next = DateTime.now().add(const Duration(days: 1));
    api.notes['n1'] = serverNote(
      'n1',
      title: 'Stretch',
      reminderAt: next,
    ).copyWith(reminderAt: next, reminderRepeat: ReminderRepeat.daily);
    final notes = NotesStore(api: api);
    final settings = SettingsStore(api: api);
    await notes.load();
    await settings.load();
    settings.setDeviceNotificationsEnabled(true);
    final platform = FakeLocalNotifications();
    final actions = MemoryActionQueue();
    await actions.add(
      ReminderActionOp(
        noteId: 'n1',
        due: DateTime.now(),
        action: ReminderAction.snoozeHour,
        pressedAt: DateTime.now(),
      ),
    );
    final scheduler = ReminderScheduler(
      notes: notes,
      settings: settings,
      platform: platform,
      actions: actions,
    );

    await scheduler.reconcile();

    final payloads = platform.armed.values.map((alarm) => alarm.payload!);
    expect(payloads, hasLength(2));
    expect(payloads.where((p) => p.startsWith('skippy-snooze:')), [isNotEmpty]);

    scheduler.dispose();
    notes.dispose();
    settings.dispose();
    await tester.pump(const Duration(seconds: 2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
