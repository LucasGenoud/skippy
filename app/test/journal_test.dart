import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/journal.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/settings_store.dart';
import 'package:skippy/theme.dart';
import 'package:skippy/widgets/journal/journal_view.dart';
import 'package:skippy/widgets/month_calendar.dart';
import 'package:skippy/widgets/quick_add_bar.dart';
import 'fake_api.dart';
import 'widget_test.dart' show homeApp;

Note note(
  String id, {
  required DateTime created,
  DateTime? updated,
  String title = '',
  String collectionId = 'journal',
}) => Note(
  id: id,
  workspaceId: 'w-default',
  collectionId: collectionId,
  title: title.isEmpty ? id : title,
  createdAt: created,
  updatedAt: updated ?? created,
);

const journal = NoteCollection(
  id: 'journal',
  workspaceId: 'w-default',
  name: 'Journal',
  layout: 'calendar',
);

void main() {
  group('journal rules', () {
    final nov = DateTime(2026, 11);
    final dec = DateTime(2026, 12);

    test('groups a month by day, newest day and newest note first', () {
      final notes = [
        note('a', created: DateTime(2026, 11, 3, 9)),
        note('b', created: DateTime(2026, 11, 3, 18)),
        note('c', created: DateTime(2026, 11, 20, 7)),
        note('october', created: DateTime(2026, 10, 31, 23)),
        note('december', created: DateTime(2026, 12, 1)),
      ];
      final days = journalDays(notes, JournalDate.created, nov, dec);
      expect(days.map((d) => d.day), [
        DateTime(2026, 11, 20),
        DateTime(2026, 11, 3),
      ]);
      expect(days.last.notes.map((n) => n.id), ['b', 'a']);
    });

    test('the edited basis files a note on the day it last changed', () {
      final notes = [
        note(
          'old',
          created: DateTime(2026, 8, 1),
          updated: DateTime(2026, 11, 29, 10),
        ),
      ];
      expect(journalDays(notes, JournalDate.created, nov, dec), isEmpty);
      expect(
        journalDays(notes, JournalDate.edited, nov, dec).single.day,
        DateTime(2026, 11, 29),
      );
    });

    test('dates are read in local time', () {
      final utc = DateTime.utc(2026, 11, 29, 12);
      final local = utc.toLocal();
      final notes = [note('n', created: utc)];
      expect(journalCounts(notes, JournalDate.created, nov, dec), {
        DateTime(local.year, local.month, local.day): 1,
      });
    });

    test('counts notes per day within the range', () {
      final notes = [
        note('a', created: DateTime(2026, 11, 3, 9)),
        note('b', created: DateTime(2026, 11, 3, 18)),
        note('c', created: DateTime(2026, 12, 3)),
      ];
      expect(journalCounts(notes, JournalDate.created, nov, dec), {
        DateTime(2026, 11, 3): 2,
      });
    });

    test('on this day finds the same date in earlier years only', () {
      final notes = [
        note('2024', created: DateTime(2024, 11, 29, 8)),
        note('2025', created: DateTime(2025, 11, 29, 8)),
        note('today', created: DateTime(2026, 11, 29, 8)),
        note('other day', created: DateTime(2025, 11, 28)),
      ];
      expect(
        onThisDay(
          notes,
          JournalDate.created,
          DateTime(2026, 11, 29),
        ).map((n) => n.id),
        ['2025', '2024'],
      );
    });

    test('a leap day looks back only to leap days', () {
      final notes = [
        note('leap', created: DateTime(2024, 2, 29)),
        note('march', created: DateTime(2023, 3, 1)),
      ];
      expect(
        onThisDay(
          notes,
          JournalDate.created,
          DateTime(2028, 2, 29),
        ).map((n) => n.id),
        ['leap'],
      );
    });

    test('a streak counts back from today, or yesterday while today is '
        'unwritten', () {
      final now = DateTime(2026, 11, 29, 12);
      final notes = [
        note('a', created: DateTime(2026, 11, 28)),
        note('b', created: DateTime(2026, 11, 27)),
        note('c', created: DateTime(2026, 11, 25)),
      ];
      expect(journalStreak(notes, JournalDate.created, now), 2);
      expect(
        journalStreak(
          [...notes, note('d', created: DateTime(2026, 11, 29, 8))],
          JournalDate.created,
          now,
        ),
        3,
      );
      expect(
        journalStreak(
          [note('x', created: DateTime(2026, 11, 20))],
          JournalDate.created,
          now,
        ),
        0,
      );
    });

    test('a streak runs across a month boundary', () {
      final notes = [
        note('a', created: DateTime(2026, 12, 1)),
        note('b', created: DateTime(2026, 11, 30)),
      ];
      expect(
        journalStreak(notes, JournalDate.created, DateTime(2026, 12, 1, 9)),
        2,
      );
    });

    test('the latest month is the newest note\'s', () {
      expect(latestMonth(const [], JournalDate.created), isNull);
      expect(
        latestMonth([
          note('a', created: DateTime(2025, 3, 4)),
          note('b', created: DateTime(2026, 1, 2)),
        ], JournalDate.created),
        DateTime(2026, 1),
      );
    });
  });

  group('calendar layout', () {
    late FakeApi api;
    late NotesStore store;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 0, 1);
    final month = kMonthNames[now.month - 1];

    setUp(() async {
      api = FakeApi();
      api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
        collections: [journal],
      );
      for (final n in [
        note('Morning pages', created: today),
        note(
          'Old trip',
          created: DateTime(now.year, now.month - 3, 2),
          updated: today,
        ),
        note('Last year', created: DateTime(now.year - 1, now.month, now.day)),
      ]) {
        api.notes[n.id] = n;
      }
      store = NotesStore(api: api, currentUserId: 'u-me');
      await store.load();
      store.selectCollection(journal.id);
    });

    tearDown(() => store.dispose());

    testWidgets('files notes by day beside a calendar on a wide screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      expect(find.byType(MonthCalendar), findsOneWidget);
      expect(find.text('Morning pages'), findsOneWidget);
      expect(find.text('Old trip'), findsNothing);
      expect(find.textContaining('1 written'), findsOneWidget);

      // Last year's note comes back on its date.
      expect(find.text('On this day'), findsOneWidget);
      expect(find.text('1 year ago'), findsOneWidget);

      expect(find.text('Edited'), findsNothing);

      // Picking a day narrows the calendar to it, and back.
      await tester.tap(find.widgetWithText(TextButton, 'Today'));
      await tester.pumpAndSettle();
      final back = find.widgetWithText(TextButton, 'All of $month');
      expect(back, findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(back, findsNothing);
    });

    testWidgets('timeline shows notes from all months by creation date', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 340);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Timeline'));
      await tester.pumpAndSettle();
      final calendar = find.byType(MonthCalendar);
      final previous = DateTime(now.year, now.month - 3);
      expect(calendar, findsOneWidget);
      final switcher = tester.widget<SegmentedButton<bool>>(
        find.byType(SegmentedButton<bool>),
      );
      expect(switcher.selected, {true});
      expect(
        switcher.style?.backgroundColor?.resolve({WidgetState.selected}),
        Theme.of(tester.element(calendar)).colorScheme.secondaryContainer,
      );
      expect(
        tester.widget<MonthCalendar>(calendar).month,
        DateTime(now.year, now.month),
      );
      expect(find.text('On this day'), findsNothing);
      expect(find.text('3 written'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Old trip')).dy,
        greaterThan(tester.getTopLeft(find.text('Morning pages')).dy),
      );
      final timelineScrollable = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      ScrollPosition timelinePosition() =>
          tester.state<ScrollableState>(timelineScrollable).position;
      // Old trip's title just under the top edge: its day leads the view.
      final offset =
          tester.getTopLeft(find.text('Old trip')).dy -
          tester.getTopLeft(find.byType(CustomScrollView)).dy -
          10;
      timelinePosition().jumpTo(offset);
      await tester.pumpAndSettle();
      expect(tester.widget<MonthCalendar>(calendar).month, previous);
      expect(
        find.text('${kMonthNames[previous.month - 1]} ${previous.year}'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(TextButton, 'Today').first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<MonthCalendar>(calendar).selectedDay,
        DateTime(now.year, now.month, now.day),
      );
      expect(find.text('Morning pages').hitTestable(), findsOneWidget);

      timelinePosition().jumpTo(offset);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Today').first);
      await tester.pumpAndSettle();
      expect(find.text('Morning pages').hitTestable(), findsOneWidget);

      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      expect(find.text('Old trip'), findsNothing);
    });

    testWidgets('a card\'s selection badge is not clipped by its entry', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: store),
            ChangeNotifierProvider(
              create: (_) => SettingsStore(api: store.api),
            ),
          ],
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            home: Scaffold(
              body: JournalView(
                notes: store.notesInWorkspace('w-default').toList(),
                selectionMode: true,
                selectedIds: {store.notesInWorkspace('w-default').first.id},
                onSelectionChanged: (_, _) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final badge = find.byTooltip('Deselect note').first;
      final clip = find.ancestor(of: badge, matching: find.byType(ClipRect));
      expect(
        tester.getRect(badge).top,
        greaterThanOrEqualTo(tester.getRect(clip.first).top),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    for (final size in const [
      Size(1280, 900),
      Size(800, 900),
      Size(400, 860),
    ]) {
      testWidgets('switching modes leaves the view in place at $size', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        // Without a look-back, which only the month shows, today's entry
        // opens both modes.
        api.notes.remove('Last year');
        await store.refresh();
        await tester.pumpWidget(homeApp(store));
        await tester.pumpAndSettle();

        // What both modes show: today's entry and the month, in a pane or a bar.
        final wide = size.width >= 840;
        final shared = [
          if (size.width >= 600) find.byType(QuickAddBar),
          find.byType(SegmentedButton<bool>),
          wide
              ? find.byType(MonthCalendar)
              : find.text('$month ${now.year}').first,
          find.text('Morning pages'),
        ];
        List<Rect> where() => [for (final f in shared) tester.getRect(f)];

        final before = where();
        await tester.tap(find.text('Timeline'));
        await tester.pumpAndSettle();
        expect(where(), before);
      });
    }

    testWidgets('a phone folds the calendar into a month bar', (tester) async {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      expect(find.byType(MonthCalendar), findsNothing);
      expect(find.text('Morning pages'), findsOneWidget);
      expect(find.text('On this day'), findsOneWidget);

      await tester.tap(find.text('$month ${now.year}'));
      await tester.pumpAndSettle();
      expect(find.byType(MonthCalendar), findsOneWidget);

      // A month with nothing in it offers the way back to the latest one.
      await tester.tap(find.byTooltip('Previous month').first);
      await tester.pumpAndSettle();
      final previous = DateTime(now.year, now.month - 1);
      final name = kMonthNames[previous.month - 1];
      expect(
        find.text('Nothing written in $name ${previous.year}'),
        findsOneWidget,
      );
      await tester.tap(find.text('Go to $month ${now.year}'));
      await tester.pumpAndSettle();
      expect(find.text('Morning pages'), findsOneWidget);

      await tester.tap(find.text('Timeline'));
      await tester.pumpAndSettle();
      expect(find.byType(MonthCalendar), findsOneWidget);
      expect(find.text('Morning pages').hitTestable(), findsOneWidget);
    });
  });
}
