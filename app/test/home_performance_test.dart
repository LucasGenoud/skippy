import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/screens/editor_screen.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/settings_store.dart';
import 'package:skippy/util/motion.dart';
import 'package:skippy/widgets/app_drawer.dart';
import 'package:skippy/widgets/masonry.dart';
import 'package:skippy/widgets/measure_size.dart';
import 'package:skippy/widgets/note_card.dart';

import 'fake_api.dart';
import 'finders.dart';
import 'notes_store_test.dart' show serverNote;
import 'widget_test.dart' show flushTimers, homeApp;

void main() {
  test(
    'unchanged selections reuse results; edits and filters invalidate them',
    () async {
      final api = FakeApi()..notes['n1'] = serverNote('n1', title: 'First');
      final store = NotesStore(api: api, currentUserId: 'u-me');
      addTearDown(store.dispose);
      await store.load();
      final first = store.notesFor(ViewSelection.notes, '');
      expect(store.notesFor(ViewSelection.notes, ''), same(first));

      store.togglePin('n1');
      final changed = store.notesFor(ViewSelection.notes, '');
      expect(changed, isNot(same(first)));
      expect(changed.pinned.single.id, 'n1');
      expect(store.notesFor(ViewSelection.notes, 'absent').isEmpty, isTrue);
      await Future<void>.delayed(Duration.zero);
    },
  );

  testWidgets('sorted list builds nearby cards and loads more on scroll', (
    tester,
  ) async {
    final api = FakeApi();
    for (var i = 0; i < 100; i++) {
      api.notes['n$i'] = serverNote('n$i', title: 'Card $i');
    }
    final store = NotesStore(api: api, currentUserId: 'u-me');
    addTearDown(store.dispose);
    await store.load();
    final collection = store.activeCollection!;
    store.saveCollection(
      NoteCollection(
        id: collection.id,
        workspaceId: collection.workspaceId,
        name: collection.name,
        layout: 'list',
        sort: 'newest',
      ),
    );
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    expect(find.byType(NoteTile).evaluate().length, lessThan(30));
    final before = tester
        .widgetList<NoteTile>(find.byType(NoteTile))
        .map((tile) => tile.note.id)
        .toSet();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    final after = tester
        .widgetList<NoteTile>(find.byType(NoteTile))
        .map((tile) => tile.note.id)
        .toSet();
    expect(after.difference(before), isNotEmpty);

    // Custom ordering retains the existing drag and sidebar-drop gestures.
    store.setSortMode(SortMode.custom);
    await tester.pumpAndSettle();
    expect(find.byType(AnimatedMasonry), findsOneWidget);
    await flushTimers(tester);
  });

  testWidgets('5000-note masonry mounts nearby cards as the grid scrolls', (
    tester,
  ) async {
    final api = FakeApi();
    for (var i = 0; i < 5000; i++) {
      api.notes['n$i'] = serverNote(
        'n$i',
        title: 'Card $i',
        position: i.toDouble(),
      );
    }
    final store = NotesStore(api: api, currentUserId: 'u-me');
    addTearDown(store.dispose);
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();

    final initial = tester
        .widgetList<NoteTile>(find.byType(NoteTile))
        .map((card) => card.note.id)
        .toSet();
    expect(initial.length, lessThan(40));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    final scrolled = tester
        .widgetList<NoteTile>(find.byType(NoteTile))
        .map((card) => card.note.id)
        .toSet();
    expect(scrolled.length, lessThan(40));
    expect(scrolled.difference(initial), isNotEmpty);
    await flushTimers(tester);
  });

  testWidgets(
    'desktop selection reuses cards without breaking open and select',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      final api = FakeApi()
        ..notes['n1'] = serverNote('n1', title: 'First')
        ..notes['n2'] = serverNote('n2', title: 'Second');
      final store = NotesStore(api: api, currentUserId: 'u-me');
      addTearDown(store.dispose);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.tap(find.text('First'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      NoteTile secondCard() => tester
          .widgetList<NoteTile>(find.byType(NoteTile))
          .singleWhere((card) => card.note.id == 'n2');
      final before = secondCard();
      tester
          .widgetList<NoteTile>(find.byType(NoteTile))
          .singleWhere((card) => card.note.id == 'n1')
          .onSelectionChanged!(true);
      await tester.pumpAndSettle();
      expect(secondCard(), same(before));
      expect(findSelectionCount(1), findsOneWidget);
      await tester.tap(find.text('Second'));
      await tester.pump();
      expect(findSelectionCount(2), findsOneWidget);
      expect(find.byType(EditorScreen), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsOneWidget);
      await flushTimers(tester);
    },
  );

  testWidgets('card updates when the editor closes', (tester) async {
    final api = FakeApi()..notes['n1'] = serverNote('n1', title: 'Before');
    final store = NotesStore(api: api, currentUserId: 'u-me');
    addTearDown(store.dispose);
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(NoteTile).first);
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'After');
    await tester.pump(const Duration(milliseconds: 250));
    expect(store.noteById('n1')!.title, 'After');
    expect(tester.widget<NoteTile>(find.byType(NoteTile)).note.title, 'Before');

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(tester.widget<NoteTile>(find.byType(NoteTile)).note.title, 'After');
    await flushTimers(tester);
  });

  testWidgets('unrelated settings leave the home grid widget intact', (
    tester,
  ) async {
    final api = FakeApi()..notes['n1'] = serverNote('n1', title: 'First');
    final store = NotesStore(api: api, currentUserId: 'u-me');
    addTearDown(store.dispose);
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    final grid = tester.widget<AnimatedMasonry>(find.byType(AnimatedMasonry));
    store.setSortMode(store.sortMode);
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedMasonry>(find.byType(AnimatedMasonry)),
      same(grid),
    );
    final settings = tester
        .element(find.byType(AnimatedMasonry))
        .read<SettingsStore>();
    settings.setLlmConfig(baseUrl: 'http://x/v1', apiKey: '', model: 'm');
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedMasonry>(find.byType(AnimatedMasonry)),
      same(grid),
    );
    settings.setGridDensity(GridDensity.compact);
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedMasonry>(find.byType(AnimatedMasonry)),
      isNot(same(grid)),
    );
    await flushTimers(tester);
  });

  group('switching collections', () {
    const ideas = 'ideas';

    /// Cards of uneven height, so a grid that guesses heights before measuring
    /// visibly puts them somewhere else first.
    Future<NotesStore> twoCollections() async {
      final api = FakeApi();
      for (var i = 0; i < 6; i++) {
        final body = List.filled(1 + i % 4, 'A line of text.').join('\n');
        api.notes['g$i'] = serverNote(
          'g$i',
          title: 'General $i',
          content: body,
          position: i.toDouble(),
          workspaceId: 'w-default',
        );
        api.notes['i$i'] = serverNote(
          'i$i',
          title: 'Idea $i',
          content: body,
          position: i.toDouble(),
          workspaceId: 'w-default',
        ).copyWith(collectionId: ideas);
      }
      final store = NotesStore(api: api, currentUserId: 'u-me');
      await store.load();
      store.saveCollection(
        const NoteCollection(
          id: ideas,
          workspaceId: 'w-default',
          name: 'Ideas',
        ),
      );
      return store;
    }

    /// Wide enough for several columns, where the packing depends on every
    /// card above.
    void desktopWindow(WidgetTester tester) {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    // Measure each slot outside the card's entrance transform. The card
    // slides over its slot while the grid packs directly into place.
    Map<String, Rect> cardRects(WidgetTester tester, String prefix) => {
      for (var i = 0; i < 6; i++)
        '$prefix $i': () {
          final card = find.text('$prefix $i');
          final grid = find.ancestor(
            of: card,
            matching: find.byType(AnimatedMasonry),
          );
          final slot = find
              .ancestor(of: card, matching: find.byType(MeasureSize))
              .first;
          return tester.getRect(slot).shift(-tester.getTopLeft(grid));
        }(),
    };

    testWidgets('a collection shown before reopens where its cards settled', (
      tester,
    ) async {
      desktopWindow(tester);
      final store = await twoCollections();
      addTearDown(store.dispose);
      final general = store.activeCollection!.id;
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();
      final settled = cardRects(tester, 'General');

      store.selectCollection(ideas);
      await tester.pumpAndSettle();
      store.selectCollection(general);
      await tester.pump();

      expect(cardRects(tester, 'General'), settled);
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });

    testWidgets('a collection shown for the first time packs directly', (
      tester,
    ) async {
      desktopWindow(tester);
      final store = await twoCollections();
      addTearDown(store.dispose);
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      store.selectCollection(ideas);
      // One frame lays the cards out on estimates; the next has measured
      // them and must put them straight where they belong.
      await tester.pump();
      await tester.pump();
      final early = cardRects(tester, 'Idea');
      await tester.pumpAndSettle();

      expect(early, cardRects(tester, 'Idea'));
      await flushTimers(tester);
    });

    testWidgets('a new grid mounts one screen of cards on its first frame', (
      tester,
    ) async {
      final api = FakeApi();
      for (var i = 0; i < 40; i++) {
        api.notes['i$i'] = serverNote(
          'i$i',
          title: 'Idea $i',
          position: i.toDouble(),
          workspaceId: 'w-default',
        ).copyWith(collectionId: ideas);
      }
      final store = NotesStore(api: api, currentUserId: 'u-me');
      addTearDown(store.dispose);
      await store.load();
      store.saveCollection(
        const NoteCollection(
          id: ideas,
          workspaceId: 'w-default',
          name: 'Ideas',
        ),
      );
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();
      // Counted whether or not they show yet: the grid's height grows from the
      // empty collection's, so its first frame can be all below its extent.
      final ideaCards = find.textContaining('Idea ', skipOffstage: false);
      int mounted() => ideaCards.evaluate().length;

      store.selectCollection(ideas);
      await tester.pump();
      // The rest of the margin below the screen can wait a frame.
      final firstFrame = mounted();
      final screen =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      final tops = [
        for (final card in ideaCards.evaluate())
          (card.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
      ];
      // Measured from the grid's own top: before it has a place on screen,
      // a new grid can only count a screen down from where it starts.
      final gridTop = tops.reduce((a, b) => a < b ? a : b);
      expect(tops, everyElement(lessThan(gridTop + screen)));
      await tester.pumpAndSettle();
      expect(mounted(), greaterThan(firstFrame));
      await flushTimers(tester);
    });

    /// An Ideas collection of [count] cards, the first [pinned] of them pinned.
    Future<NotesStore> manyIdeas({required int count, int pinned = 0}) async {
      final api = FakeApi();
      for (var i = 0; i < count; i++) {
        api.notes['i$i'] = serverNote(
          'i$i',
          title: 'Idea $i',
          position: i.toDouble(),
          pinned: i < pinned,
          workspaceId: 'w-default',
        ).copyWith(collectionId: ideas);
      }
      final store = NotesStore(api: api, currentUserId: 'u-me');
      await store.load();
      store.saveCollection(
        const NoteCollection(
          id: ideas,
          workspaceId: 'w-default',
          name: 'Ideas',
        ),
      );
      return store;
    }

    testWidgets('a grid below the pinned cards mounts only what shows', (
      tester,
    ) async {
      final store = await manyIdeas(count: 40, pinned: 6);
      addTearDown(store.dispose);
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();
      final ideaCards = find.textContaining('Idea ', skipOffstage: false);

      store.selectCollection(ideas);
      await tester.pump();
      final screen =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      final tops = [
        for (final card in ideaCards.evaluate())
          (card.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
      ];
      // The grid of the rest starts below the pinned one, so a screen down
      // from its own top would mount cards well past the bottom edge.
      expect(tops, everyElement(lessThan(screen)));
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });

    testWidgets('the outgoing grid fades out as it is, without rebuilding', (
      tester,
    ) async {
      desktopWindow(tester);
      final store = await twoCollections();
      addTearDown(store.dispose);
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();
      final outgoing = tester.state(find.byType(AnimatedMasonry));

      store.selectCollection(ideas);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      // Remounting it would build every one of its cards again to fade out.
      expect(
        tester.stateList(find.byType(AnimatedMasonry, skipOffstage: false)),
        contains(same(outgoing)),
      );
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });

    testWidgets('the outgoing grid fades out before the new one fades in', (
      tester,
    ) async {
      desktopWindow(tester);
      final store = await twoCollections();
      addTearDown(store.dispose);
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      store.selectCollection(ideas);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      double opacityOf(String text) => tester
          .widgetList<Opacity>(
            find.ancestor(of: find.text(text), matching: find.byType(Opacity)),
          )
          .fold(1.0, (value, fade) => value * fade.opacity);
      expect(opacityOf('General 0'), inExclusiveRange(0, 1));
      expect(opacityOf('Idea 0'), 0);

      await tester.pump(const Duration(milliseconds: 40));
      expect(opacityOf('General 0'), 0);
      expect(opacityOf('Idea 0'), inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      expect(find.text('General 0'), findsNothing);
      expect(opacityOf('Idea 0'), 1);
      await flushTimers(tester);
    });
  });

  group('on a desktop', () {
    void desktopWindow(WidgetTester tester) {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    bool shown(WidgetTester tester, String title) => tester
        .widget<Visibility>(
          find
              .ancestor(of: find.text(title), matching: find.byType(Visibility))
              .first,
        )
        .visible;

    testWidgets('a card hides while its note is open and returns after', (
      tester,
    ) async {
      desktopWindow(tester);
      final api = FakeApi()
        ..notes['n1'] = serverNote('n1', title: 'Open me', content: 'Body');
      final store = NotesStore(api: api, currentUserId: 'u-me');
      addTearDown(store.dispose);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();
      final card = find.descendant(
        of: find.byType(AnimatedMasonry),
        matching: find.text('Open me'),
      );

      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsOneWidget);
      expect(shown(tester, 'Body'), isFalse);

      // Still lent while the editor shrinks back into it.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(Motion.slow ~/ 2);
      expect(shown(tester, 'Body'), isFalse);

      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsNothing);
      expect(shown(tester, 'Body'), isTrue);
      await flushTimers(tester);
    });

    testWidgets('the last card fades out before the empty state shows', (
      tester,
    ) async {
      desktopWindow(tester);
      final api = FakeApi()..notes['n1'] = serverNote('n1', title: 'Last one');
      final store = NotesStore(api: api, currentUserId: 'u-me');
      addTearDown(store.dispose);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      store.setArchived('n1', true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Last one'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('Last one'), findsNothing);
      expect(find.text('Notes you add appear here'), findsOneWidget);
      await flushTimers(tester);
    });

    testWidgets('a pinned card flies up from Others into Pinned', (
      tester,
    ) async {
      desktopWindow(tester);
      final api = FakeApi();
      for (var i = 0; i < 4; i++) {
        api.notes['n$i'] = serverNote(
          'n$i',
          title: 'Card $i',
          position: i * 1.0,
        );
      }
      final store = NotesStore(api: api, currentUserId: 'u-me');
      addTearDown(store.dispose);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();
      final card = find.text('Card 3');
      final before = tester.getTopLeft(card);

      store.togglePin('n3');
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));

      // One card, fully shown, on its way.
      expect(card, findsOneWidget);
      final during = tester.getTopLeft(card);
      final opacity = tester
          .widgetList<FadeTransition>(
            find.ancestor(of: card, matching: find.byType(FadeTransition)),
          )
          .fold(1.0, (value, fade) => value * fade.opacity.value);
      expect(opacity, 1);

      await tester.pumpAndSettle();
      final after = tester.getTopLeft(card);
      expect(during, isNot(after));
      expect(during, isNot(before));
      await flushTimers(tester);
    });

    testWidgets('a card shown by both labels glides between them', (
      tester,
    ) async {
      desktopWindow(tester);
      final api = FakeApi()
        ..labels['l1'] = const Label(
          id: 'l1',
          name: 'Errands',
          workspaceId: 'w-default',
        );
      api.notes['a'] = serverNote('a', title: 'Unlabelled', position: 0);
      api.notes['b'] = serverNote(
        'b',
        title: 'Shared',
        position: 1,
        labelIds: const {'l1'},
      );
      final store = NotesStore(api: api, currentUserId: 'u-me');
      addTearDown(store.dispose);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();
      final shared = find.descendant(
        of: find.byType(AnimatedMasonry),
        matching: find.text('Shared'),
      );
      final before = tester.getTopLeft(shared);
      final card = find.ancestor(of: shared, matching: find.byType(NoteTile));
      final element = tester.element(card);

      await tester.tap(
        find.descendant(
          of: find.byType(AppSidebar),
          matching: find.text('Errands'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      // The same card, not rebuilt, part of the way to its new slot.
      expect(tester.element(card), same(element));
      final during = tester.getTopLeft(shared);
      await tester.pumpAndSettle();
      final after = tester.getTopLeft(shared);
      expect(after.dx, lessThan(before.dx));
      expect(during.dx, lessThan(before.dx));
      expect(during.dx, greaterThan(after.dx));
      await flushTimers(tester);
    });
  });
}
