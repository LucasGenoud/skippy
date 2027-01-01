import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/util/motion.dart';
import 'package:skippy/widgets/masonry.dart';

import 'notes_store_test.dart' show serverNote;

void main() {
  testWidgets('cards rise straight up on successive beats', (tester) async {
    final notes = [
      serverNote('first', title: 'First'),
      serverNote('second', title: 'Second'),
    ];
    Widget grid({required bool reduced}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Scaffold(
          body: AnimatedMasonry(
            notes: notes,
            columns: 2,
            entranceOffset: 0,
            itemBuilder: (_, note) =>
                SizedBox(height: 40, child: Text(note.title)),
          ),
        ),
      ),
    );
    await tester.pumpWidget(grid(reduced: false));
    final first = find.text('First');
    final second = find.text('Second');
    final firstStart = tester.getTopLeft(first);
    final secondStart = tester.getTopLeft(second);
    // The grid being replaced leaves first.
    await tester.pump(Motion.swapLead);
    expect(tester.getTopLeft(first).dy, firstStart.dy);

    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getTopLeft(first).dx, firstStart.dx);
    expect(tester.getTopLeft(second).dx, secondStart.dx);
    expect(tester.getTopLeft(first).dy, lessThan(firstStart.dy));
    expect(tester.getTopLeft(second).dy, secondStart.dy);

    await tester.pumpWidget(grid(reduced: true));
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
    expect(tester.getTopLeft(second).dy, lessThan(secondStart.dy));

    await tester.pumpWidget(grid(reduced: false));
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
  });

  testWidgets('selection rebuilds only the changed card', (tester) async {
    final notes = [
      for (var i = 0; i < 3; i++) serverNote('n$i', title: 'Card $i'),
    ];
    var selected = <String>{};
    final builds = <String, int>{};
    Widget grid() => MaterialApp(
      home: Scaffold(
        body: AnimatedMasonry(
          notes: notes,
          columns: 1,
          itemBuildKey: (note) => selected.contains(note.id),
          itemBuilder: (_, note) {
            builds.update(note.id, (count) => count + 1, ifAbsent: () => 1);
            return SizedBox(height: 40, child: Text(note.title));
          },
        ),
      ),
    );

    await tester.pumpWidget(grid());
    await tester.pumpAndSettle();
    builds.clear();
    selected = {'n1'};
    await tester.pumpWidget(grid());
    await tester.pumpAndSettle();
    expect(builds, {'n1': 1});
  });

  testWidgets('large grids mount cards progressively', (tester) async {
    final notes = [
      for (var i = 0; i < 45; i++) serverNote('n$i', title: 'Card $i'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedMasonry(
            notes: notes,
            columns: 3,
            itemBuilder: (_, note) => Text(note.title),
          ),
        ),
      ),
    );

    expect(find.textContaining('Card ').evaluate().length, 20);
    await tester.pumpAndSettle();
    expect(find.textContaining('Card ').evaluate().length, notes.length);
  });

  testWidgets('the margin below the screen fills in a few cards a frame', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final notes = [
      for (var i = 0; i < 60; i++) serverNote('n$i', title: 'Card $i'),
    ];
    // As tall as the grid guesses an unmeasured card is, so the first frame
    // places every card where it stays.
    const cardHeight = 120.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            controller: controller,
            slivers: [
              SliverToBoxAdapter(
                child: AnimatedMasonry(
                  notes: notes,
                  columns: 2,
                  scrollController: controller,
                  itemBuilder: (_, note) =>
                      SizedBox(height: cardHeight, child: Text(note.title)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final cards = find.textContaining('Card ', skipOffstage: false);
    final mounted = [cards.evaluate().length];
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      mounted.add(cards.evaluate().length);
    }

    // The first frame builds the screen: five rows of two in 600 px.
    expect(mounted.first, 10);
    // Nobody sees the margin arrive, so no frame pays for all of it.
    for (var frame = 1; frame < mounted.length; frame++) {
      expect(mounted[frame] - mounted[frame - 1], lessThanOrEqualTo(3));
    }
    expect(mounted.last, greaterThan(mounted.first + 3));
  });

  testWidgets('a grid pulled onto the screen from below builds its cards', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final above = ValueNotifier<double>(3000);
    addTearDown(above.dispose);
    final notes = [
      for (var i = 0; i < 4; i++) serverNote('n$i', title: 'Card $i'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            controller: controller,
            slivers: [
              SliverToBoxAdapter(
                child: ValueListenableBuilder(
                  valueListenable: above,
                  builder: (_, height, _) => SizedBox(height: height),
                ),
              ),
              SliverToBoxAdapter(
                child: AnimatedMasonry(
                  notes: notes,
                  columns: 2,
                  scrollController: controller,
                  itemBuilder: (_, note) =>
                      SizedBox(height: 40, child: Text(note.title)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Card 0'), findsNothing);

    // What a pinned grid does when its cards shrink: no scroll, no rebuild.
    above.value = 100;
    await tester.pumpAndSettle();
    expect(find.textContaining('Card '), findsNWidgets(4));
  });

  testWidgets('cards are visible immediately on opening and switching views', (
    tester,
  ) async {
    for (final view in ['notes', 'archive']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnimatedMasonry(
              key: ValueKey(view),
              notes: [serverNote('n1', title: 'Visible card')],
              columns: 1,
              itemBuilder: (_, note) => Text(note.title),
            ),
          ),
        ),
      );

      expect(find.text('Visible card'), findsOneWidget);
      expect(
        tester
            .widgetList<Opacity>(
              find.ancestor(
                of: find.text('Visible card'),
                matching: find.byType(Opacity),
              ),
            )
            .every((opacity) => opacity.opacity == 1),
        isTrue,
        reason: 'cards must not wait for measurement or an entrance animation',
      );
    }
    await tester.pumpAndSettle();
  });

  group('cards arriving and leaving', () {
    late List<Note> notes;
    Widget grid() => MaterialApp(
      home: Scaffold(
        body: AnimatedMasonry(
          notes: notes,
          columns: 1,
          itemBuilder: (_, note) =>
              SizedBox(height: 40, child: Text(note.title)),
        ),
      ),
    );

    // Product of every fade between the card's text and the grid.
    double opacityOf(WidgetTester tester, String text) {
      var opacity = 1.0;
      for (final fade in tester.widgetList<FadeTransition>(
        find.ancestor(
          of: find.text(text),
          matching: find.byType(FadeTransition),
        ),
      )) {
        opacity *= fade.opacity.value;
      }
      return opacity;
    }

    testWidgets('a removed card fades out where it was, then goes', (
      tester,
    ) async {
      notes = [
        serverNote('n0', title: 'Gone'),
        serverNote('n1', title: 'Kept'),
      ];
      await tester.pumpWidget(grid());
      await tester.pumpAndSettle();
      final centre = tester.getCenter(find.text('Gone'));

      notes = [notes[1]];
      await tester.pumpWidget(grid());
      await tester.pump(Motion.fast ~/ 2);
      expect(find.text('Gone'), findsOneWidget);
      expect(tester.getCenter(find.text('Gone')), centre);
      expect(opacityOf(tester, 'Gone'), inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      expect(find.text('Gone'), findsNothing);
      expect(find.text('Kept'), findsOneWidget);
    });

    testWidgets('a card added to a shown grid fades in and rises into place', (
      tester,
    ) async {
      notes = [serverNote('n0', title: 'Old')];
      await tester.pumpWidget(grid());
      await tester.pumpAndSettle();

      notes = [serverNote('n1', title: 'New'), ...notes];
      await tester.pumpWidget(grid());
      final next = find.text('New');
      final start = tester.getTopLeft(next);
      await tester.pump(Motion.base ~/ 3);
      final midway = tester.getTopLeft(next);
      expect(opacityOf(tester, 'New'), inExclusiveRange(0, 1));
      expect(opacityOf(tester, 'Old'), 1);

      await tester.pumpAndSettle();
      expect(opacityOf(tester, 'New'), 1);
      final end = tester.getTopLeft(next);
      expect(midway.dx, end.dx);
      expect(midway.dy, inExclusiveRange(end.dy, start.dy));
    });

    testWidgets('cards below a new one glide all the way to make room', (
      tester,
    ) async {
      notes = [serverNote('n0', title: 'Old')];
      await tester.pumpWidget(grid());
      await tester.pumpAndSettle();
      final start = tester.getTopLeft(find.text('Old')).dy;

      notes = [serverNote('n1', title: 'New'), ...notes];
      await tester.pumpWidget(grid());
      // The new card is placed on a guess, then measured. Correcting that
      // guess must not cut the neighbour's glide short.
      await tester.pump();
      await tester.pump(Motion.base ~/ 3);
      final midway = tester.getTopLeft(find.text('Old')).dy;
      await tester.pumpAndSettle();
      final end = tester.getTopLeft(find.text('Old')).dy;

      expect(end, greaterThan(start));
      expect(midway, greaterThan(start));
      expect(midway, lessThan(end));
    });

    testWidgets('a glide retargeted midway keeps its speed', (tester) async {
      notes = [serverNote('n0', title: 'Old')];
      await tester.pumpWidget(grid());
      await tester.pumpAndSettle();
      double top() => tester.getTopLeft(find.text('Old')).dy;
      // Short enough that a step is speed, not the new run's acceleration.
      const sample = Duration(milliseconds: 2);

      notes = [serverNote('n1', title: 'A'), ...notes];
      await tester.pumpWidget(grid());
      await tester.pump();
      await tester.pump(Motion.base ~/ 3);
      final before = top();
      await tester.pump(sample);
      final stepBefore = top() - before;

      // A second card arrives above while the first glide is under way.
      notes = [serverNote('n2', title: 'B'), ...notes];
      final from = top();
      await tester.pumpWidget(grid());
      await tester.pump(sample);
      final stepAfter = top() - from;
      await tester.pumpAndSettle();

      // Restarting a tween from rest, or with its curve's opening speed,
      // jumps the speed; a spring carries the current one into the new run.
      expect(stepBefore, greaterThan(0));
      expect(stepAfter / stepBefore, inInclusiveRange(0.6, 1.6));
    });

    testWidgets(
      'a grid reopened from known heights still glides to make room',
      (tester) async {
        final heights = MasonryHeights();
        Widget reopened(String key) => MaterialApp(
          home: Scaffold(
            body: AnimatedMasonry(
              key: ValueKey(key),
              notes: notes,
              columns: 1,
              heights: heights,
              itemBuilder: (_, note) =>
                  SizedBox(height: 40, child: Text(note.title)),
            ),
          ),
        );
        notes = [serverNote('n0', title: 'Old')];
        await tester.pumpWidget(reopened('first'));
        await tester.pumpAndSettle();
        // Every height is known, so this grid never corrects a guess.
        await tester.pumpWidget(reopened('second'));
        await tester.pumpAndSettle();
        final start = tester.getTopLeft(find.text('Old')).dy;

        notes = [serverNote('n1', title: 'New'), ...notes];
        await tester.pumpWidget(reopened('second'));
        await tester.pump();
        await tester.pump(Motion.base ~/ 3);
        final midway = tester.getTopLeft(find.text('Old')).dy;
        await tester.pumpAndSettle();

        expect(midway, greaterThan(start));
        expect(midway, lessThan(tester.getTopLeft(find.text('Old')).dy));
      },
    );

    testWidgets('a card returning mid-exit comes back instead of leaving', (
      tester,
    ) async {
      final note = serverNote('n0', title: 'Undone');
      notes = [note];
      await tester.pumpWidget(grid());
      await tester.pumpAndSettle();

      notes = [];
      await tester.pumpWidget(grid());
      await tester.pump(Motion.fast ~/ 2);
      notes = [note];
      await tester.pumpWidget(grid());
      await tester.pumpAndSettle();
      expect(find.text('Undone'), findsOneWidget);
      expect(opacityOf(tester, 'Undone'), 1);
    });

    testWidgets('cards mounted later by progressive loading do not fade in', (
      tester,
    ) async {
      notes = [
        for (var i = 0; i < 45; i++) serverNote('n$i', title: 'Card $i'),
      ];
      await tester.pumpWidget(grid());
      expect(find.text('Card 30'), findsNothing);

      await tester.pump();
      await tester.pump();
      expect(find.text('Card 30'), findsOneWidget);
      expect(opacityOf(tester, 'Card 30'), 1);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('a released card glides back from where it was let go', (
    tester,
  ) async {
    // Alone, so nothing reorders and the card's slot never moves.
    final notes = [serverNote('a', title: 'Carried')];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedMasonry(
            notes: notes,
            columns: 2,
            dragEnabled: true,
            onReorder: (_) => MasonryReorderDecision.restore,
            itemBuilder: (_, note) =>
                SizedBox(height: 60, child: Text(note.title)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final slot = tester.getTopLeft(find.text('Carried'));

    // Carried off to the side, onto nothing, and let go.
    const travel = Offset(300, 300);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Carried')),
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 1; i <= 10; i++) {
      await gesture.moveBy(travel / 10);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump();

    // The card starts where its lifted copy was, not back in its slot.
    final released = tester.getTopLeft(find.text('Carried'));
    expect((released - (slot + travel)).distance, lessThan(16));

    await tester.pump(Motion.fast);
    final midway = tester.getTopLeft(find.text('Carried'));
    expect((midway - slot).distance, lessThan((released - slot).distance));
    expect((midway - slot).distance, greaterThan(0));

    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Carried')), slot);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
