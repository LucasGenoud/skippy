import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:skippy/api/api_client.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/models/saved_location.dart';
import 'package:skippy/models/workspace.dart';
import 'package:skippy/screens/editor_screen.dart';
import 'package:skippy/screens/history_screen.dart';
import 'package:skippy/screens/home_screen.dart';
import 'package:skippy/state/auth_store.dart';
import 'package:skippy/state/link_preview_cache.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/settings_store.dart';
import 'package:skippy/theme.dart';
import 'package:skippy/util/launch_action.dart';
import 'package:skippy/util/motion.dart';
import 'package:skippy/util/snack.dart';
import 'package:skippy/widgets/all_done_burst.dart';
import 'package:skippy/widgets/app_drawer.dart';
import 'package:skippy/widgets/app_icon_button.dart';
import 'package:skippy/widgets/checklist/animated_checklist.dart';
import 'package:skippy/widgets/checklist/check_mark.dart';
import 'package:skippy/widgets/editor/highlighted_text_field.dart';
import 'package:skippy/widgets/home_fabs.dart';
import 'package:skippy/widgets/home_top_bar.dart';
import 'package:skippy/widgets/labels_sheet.dart';
import 'package:skippy/widgets/link_preview.dart';
import 'package:skippy/widgets/linked_text.dart';
import 'package:skippy/widgets/markdown_toolbar.dart';
import 'package:skippy/widgets/masonry.dart';
import 'package:skippy/widgets/note_actions.dart';
import 'package:skippy/widgets/note_card.dart';
import 'package:skippy/widgets/note_markdown.dart';
import 'package:skippy/widgets/note_zoom.dart';
import 'package:skippy/widgets/quick_add_bar.dart';
import 'package:skippy/widgets/screen_width.dart';
import 'package:skippy/widgets/selection_pill.dart';
import 'package:skippy/widgets/skeleton.dart';

import 'fake_api.dart';
import 'finders.dart';
import 'notes_store_test.dart' show serverNote;

Widget harness(NotesStore store, Widget child, {SettingsStore? settings}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: store),
      if (settings == null)
        ChangeNotifierProvider(create: (_) => SettingsStore(api: store.api))
      else
        ChangeNotifierProvider.value(value: settings),
      Provider(create: (_) => LinkPreviewCache(api: store.api)),
    ],
    child: MaterialApp(
      // Mirrors main.dart: the app publishes the screen width above every
      // route so screens can branch on it without depending on the height.
      builder: (context, child) =>
          ScreenWidth(child: child ?? const SizedBox()),
      home: Scaffold(body: child),
    ),
  );
}

/// The full home screen, as the app builds it. The top bar's avatar menu
/// watches an [AuthStore], which only supports the concrete [ApiClient]; a
/// signed-out store over a dummy client renders fine and never talks to it.
Widget homeApp(
  NotesStore store, {
  SettingsStore? settings,
  Brightness brightness = Brightness.light,
  ValueNotifier<LaunchNoteKind?>? newNoteRequest,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: store),
    if (settings == null)
      ChangeNotifierProvider(create: (_) => SettingsStore(api: store.api))
    else
      ChangeNotifierProvider.value(value: settings),
    ChangeNotifierProvider(
      create: (_) => AuthStore(api: ApiClient(baseUrl: 'http://unused')),
    ),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(brightness),
    scaffoldMessengerKey: scaffoldMessengerKey,
    builder: (context, child) => ScreenWidth(child: child ?? const SizedBox()),
    home: HomeScreen(newNoteRequest: newNoteRequest),
  ),
);

/// Opens find-in-note, which lives in the note actions menu.
Future<void> openFind(WidgetTester tester) async {
  await tester.tap(findAction('Note actions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Find'));
  await tester.pumpAndSettle();
}

/// Flush the store's debounce (400ms) so no timers leak out of the test.
Future<void> flushTimers(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  late FakeApi api;
  late NotesStore store;

  setUp(() {
    api = FakeApi();
    store = NotesStore(api: api, currentUserId: 'u-me');
  });

  tearDown(() => store.dispose());

  group('NoteTile', () {
    testWidgets('selection changes reuse the unchanged card body', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', content: 'Body');
      await store.load();
      var note = store.noteById('n1')!;
      var selectionMode = false;
      late StateSetter refresh;
      await tester.pumpWidget(
        harness(
          store,
          StatefulBuilder(
            builder: (context, setState) {
              refresh = setState;
              return SizedBox(
                width: 240,
                child: NoteTile(note: note, selectionMode: selectionMode),
              );
            },
          ),
        ),
      );
      final body = tester.widget<LinkedText>(find.byType(LinkedText));
      refresh(() => selectionMode = true);
      await tester.pump();
      expect(tester.widget<LinkedText>(find.byType(LinkedText)), same(body));

      refresh(() => note = note.copyWith(content: 'Changed'));
      await tester.pump();
      expect(
        tester.widget<LinkedText>(find.byType(LinkedText)),
        isNot(same(body)),
      );
    });

    testWidgets('only narrow cards mount a fullscreen container route', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', title: 'Note');
      await store.load();
      final card = harness(
        store,
        SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
      );
      final container = find.byWidgetPredicate((widget) => widget is NoteZoom);
      await tester.pumpWidget(card);
      expect(container, findsNothing);

      tester.view.physicalSize = const Size(500, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(card);
      expect(container, findsOneWidget);
    });

    testWidgets('shows immediately and resizes when content changes', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', content: 'Brief note');
      await store.load();
      var note = store.noteById('n1')!;
      late void Function(VoidCallback) refresh;

      await tester.pumpWidget(
        harness(
          store,
          StatefulBuilder(
            builder: (context, setState) {
              refresh = setState;
              return Align(
                alignment: Alignment.topCenter,
                child: SizedBox(width: 280, child: NoteTile(note: note)),
              );
            },
          ),
        ),
      );

      final card = find.byKey(const ValueKey('note-size-n1'));
      expect(
        find.ancestor(of: card, matching: find.byType(AnimatedOpacity)),
        findsNothing,
      );
      expect(tester.widget<AnimatedSize>(card).duration, Motion.base);
      note = note.copyWith(
        content: List.filled(12, 'A longer line').join('\n'),
      );
      refresh(() {});
      await tester.pump();

      expect(tester.widget<AnimatedSize>(card).duration, Motion.base);
    });

    testWidgets('shows progress while a link summary is running', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        content: 'https://example.com/article',
      ).copyWith(summarizingLinks: true);
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          SizedBox(width: 280, child: NoteTile(note: store.noteById('n1')!)),
        ),
      );

      expect(find.text('Summarizing link…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(findAction('Stop summarizing'));
      await tester.pump();
      expect(store.noteById('n1')!.summarizingLinks, isFalse);
      expect(api.log, contains('cancelLinkSummaries:n1'));
    });

    testWidgets(
      'shows its collection tag once when requested by the archive',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
          collections: const [
            NoteCollection(
              id: 'reading',
              workspaceId: 'w-default',
              name: 'Reading',
              icon: 'book',
              color: '#00897B',
            ),
          ],
        );
        api.notes['n1'] = serverNote(
          'n1',
          title: 'Archived book',
          workspaceId: 'w-default',
          archived: true,
        ).copyWith(collectionId: 'reading');
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            SizedBox(
              width: 280,
              child: NoteTile(
                note: store.noteById('n1')!,
                showCollection: true,
              ),
            ),
          ),
        );

        expect(findAction('Reading'), findsOneWidget);
        expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
      },
    );

    // With the pin hidden, its corner is empty: the tag sits there rather
    // than floating a slot in, and steps aside when the pin shows.
    testWidgets(
      'the collection tag takes the corner until the pin shows',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
          collections: const [
            NoteCollection(
              id: 'reading',
              workspaceId: 'w-default',
              name: 'Reading',
              icon: 'book',
            ),
          ],
        );
        api.notes['n1'] = serverNote(
          'n1',
          title: 'Archived book',
          workspaceId: 'w-default',
          archived: true,
        ).copyWith(collectionId: 'reading');
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            Center(
              child: SizedBox(
                width: 280,
                child: NoteTile(
                  note: store.noteById('n1')!,
                  showCollection: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        double inset() =>
            tester.getRect(find.byType(NoteTile)).right -
            tester.getCenter(find.byIcon(Icons.menu_book_outlined)).dx;
        expect(inset(), moreOrLessEquals(20, epsilon: 1));

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.byType(NoteTile)));
        await tester.pumpAndSettle();
        expect(inset(), moreOrLessEquals(52, epsilon: 1));
      },
    );

    testWidgets('groups at most five unique website previews', (tester) async {
      api.notes['n1'] = serverNote(
        'n1',
        title: 'Links https://one.example',
        content:
            'https://one.example repeated\n'
            'https://two.example\n'
            'https://three.example\n'
            'https://four.example\n'
            'https://five.example\n'
            'https://six.example',
      );
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          SizedBox(width: 280, child: NoteTile(note: store.noteById('n1')!)),
        ),
      );
      await tester.pumpAndSettle();

      final previews = tester
          .widgetList<LinkPreviewCard>(find.byType(LinkPreviewCard))
          .toList();
      expect(previews.map((preview) => preview.url), [
        'https://one.example',
        'https://two.example',
        'https://three.example',
        'https://four.example',
        'https://five.example',
      ]);
      expect(previews.every((preview) => preview.topDivider), isTrue);
      expect(previews.every((preview) => !preview.outlined), isTrue);
      expect(
        previews
            .take(previews.length - 1)
            .every((preview) => preview.borderRadius == BorderRadius.zero),
        isTrue,
      );
      expect(
        previews.last.borderRadius,
        const BorderRadius.vertical(bottom: kCardCorner),
      );
      expect(find.byKey(const Key('link-preview-group')), findsNothing);
      expect(
        tester.getRect(find.byType(LinkPreviewCard).first).width,
        tester.getRect(find.byType(NoteTile)).width,
      );
    });

    testWidgets(
      'previews links in checklist rows and renders markdown titles',
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          title: '**Read this**',
          items: const [
            ChecklistItem(id: 'i1', text: 'See https://example.com/guide'),
          ],
        );
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            SizedBox(width: 280, child: NoteTile(note: store.noteById('n1')!)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Read this'), findsOneWidget);
        expect(find.text('**Read this**'), findsNothing);
        expect(
          tester.widget<LinkPreviewCard>(find.byType(LinkPreviewCard)).url,
          'https://example.com/guide',
        );
      },
    );

    testWidgets('renders checklist preview with checked summary', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        title: 'Groceries',
        kind: NoteKind.checklist,
        items: [
          const ChecklistItem(id: 'i1', text: 'Milk'),
          const ChecklistItem(id: 'i2', text: 'Eggs', done: true),
          const ChecklistItem(id: 'i3', text: 'Bread', done: true),
        ],
      );
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
        ),
      );

      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('Milk'), findsOneWidget);
      expect(find.text('2/3'), findsOneWidget);
      // Done items are summarized, not listed.
      expect(find.text('Eggs'), findsNothing);
    });

    testWidgets('optically aligns card checkboxes with the first text line', (
      tester,
    ) async {
      const shortItem = 'Single line';
      const wrappedItem =
          'A long checklist item that wraps while text is scaled up for '
          'accessibility';
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: const [
          ChecklistItem(id: 'short', text: shortItem),
          ChecklistItem(id: 'wrapped', text: wrappedItem),
        ],
      );
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(1.8)),
              child: SizedBox(
                width: 240,
                child: NoteTile(note: store.noteById('n1')!),
              ),
            ),
          ),
        ),
      );

      double expectFirstLineAlignment(String id, String item) {
        final row = find.byKey(ValueKey('checklist-card-row-$id'));
        final text = find.descendant(of: row, matching: find.text(item));
        final textContext = tester.element(text);
        final painter = TextPainter(
          text: TextSpan(
            text: 'x',
            style: DefaultTextStyle.of(textContext).style,
          ),
          textDirection: Directionality.of(textContext),
          textScaler: MediaQuery.textScalerOf(textContext),
        );
        final lineHeight = painter.preferredLineHeight;
        painter.dispose();
        final checkbox = find.descendant(
          of: row,
          matching: find.byType(CheckMark),
        );
        expect(
          tester.getCenter(checkbox).dy,
          closeTo(tester.getTopLeft(text).dy + lineHeight / 2, 1),
        );
        return lineHeight;
      }

      expectFirstLineAlignment('short', shortItem);
      final wrappedLineHeight = expectFirstLineAlignment(
        'wrapped',
        wrappedItem,
      );
      expect(
        tester.getSize(find.text(wrappedItem)).height,
        greaterThan(wrappedLineHeight),
      );
    });

    testWidgets('markdown card renders formatted and clips long content', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        title: 'Trip',
        kind: NoteKind.markdown,
        content:
            '# Plan\n**bold** move\n${List.generate(40, (i) => '- item $i').join('\n')}',
      );
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
        ),
      );
      // Rendered, not raw: the heading text appears without its marker.
      expect(find.textContaining('# Plan', findRichText: true), findsNothing);
      expect(find.textContaining('Plan', findRichText: true), findsWidgets);
      // Long content is height-clipped; no layout overflow errors were thrown
      // (the test would fail on any).
    });

    testWidgets('content-heavy cards show twice as much preview content', (
      tester,
    ) async {
      api.notes['text'] = serverNote(
        'text',
        content: List.generate(30, (i) => 'line $i').join('\n'),
      );
      api.notes['checklist'] = serverNote(
        'checklist',
        kind: NoteKind.checklist,
        items: [
          for (var i = 0; i < 20; i++)
            ChecklistItem(id: 'i$i', text: 'item $i'),
        ],
      );
      await store.load();

      await tester.pumpWidget(
        harness(
          store,
          SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(
                  width: 240,
                  child: NoteTile(note: store.noteById('text')!),
                ),
                SizedBox(
                  width: 240,
                  child: NoteTile(note: store.noteById('checklist')!),
                ),
              ],
            ),
          ),
        ),
      );

      final textPreview = tester.widget<LinkedText>(
        find.byType(LinkedText).first,
      );
      expect(textPreview.maxLines, 20);
      expect(find.text('item 15'), findsOneWidget);
      expect(find.text('item 16'), findsNothing);
      expect(find.text('+ 4 more'), findsOneWidget);
    });

    testWidgets('shows reminder chip and shared indicator', (tester) async {
      api.notes['n1'] = serverNote(
        'n1',
        title: 'x',
      ).copyWith(reminderAt: DateTime(2030, 5, 1, 9));
      api.notes['n1'] = api.notes['n1']!.copyWith(
        collaborators: [const UserRef(id: 'u2', name: 'bob')],
      );
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
        ),
      );
      expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
      expect(find.byIcon(Icons.people_alt_outlined), findsOneWidget);
      expect(find.textContaining('2030'), findsOneWidget);
    });

    testWidgets('shared notes show their external owner with an ellipsis', (
      tester,
    ) async {
      api.notes['n1'] =
          serverNote(
            'n1',
            title: 'Shared note',
            owner: const UserRef(id: 'u-owner', name: 'abcdefghijklmnopq'),
          ).copyWith(
            collaborators: [const UserRef(id: 'u-me', name: 'me')],
          );
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
        ),
      );

      expect(find.byIcon(Icons.people_alt_outlined), findsOneWidget);
      expect(find.text('abcdefghijklmno…'), findsOneWidget);
      expect(findAction('Shared by abcdefghijklmnopq'), findsOneWidget);
    });

    testWidgets(
      'selection mode keeps the card size and puts the badge on the corner',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          title: 'Steady card',
          content: 'Body',
        );
        await store.load();

        Widget tile({required bool selectionMode, required bool selected}) =>
            harness(
              store,
              SizedBox(
                width: 240,
                child: NoteTile(
                  note: store.noteById('n1')!,
                  selectionMode: selectionMode,
                  selected: selected,
                ),
              ),
            );

        await tester.pumpWidget(tile(selectionMode: false, selected: false));
        final atRest = tester.getRect(find.byType(NoteTile));

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.byType(NoteTile)),
        );
        await tester.pumpAndSettle();
        // Hover alone must not move or resize the card either.
        expect(tester.getRect(find.byType(NoteTile)), atRest);

        final badge = findAction('Select note');
        // The whole tap target is the badge: no invisible padding around it.
        expect(tester.getSize(badge), const Size(20, 20));
        // ...and it straddles the card's top-left corner rather than sitting
        // inside it.
        final badgeRect = tester.getRect(badge);
        expect(badgeRect.left, lessThan(atRest.left));
        expect(badgeRect.top, lessThan(atRest.top));
        expect(badgeRect.center.dx, greaterThan(atRest.left));
        expect(badgeRect.center.dy, greaterThan(atRest.top));

        // Entering selection mode swaps the action icons for the labels, but
        // the reserved footer stays, so the card doesn't jump or resize.
        await tester.pumpWidget(tile(selectionMode: true, selected: false));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(NoteTile)), atRest);

        await tester.pumpWidget(tile(selectionMode: true, selected: true));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(NoteTile)), atRest);
        expect(findAction('Deselect note'), findsOneWidget);
      },
    );

    testWidgets(
      'a card at rest builds no hover controls until first hovered',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.notes['n1'] = serverNote('n1', title: 'Resting', content: 'Body');
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
          ),
        );

        // A grid mounts dozens of cards at once, and most are never hovered.
        expect(findAction('Pin note'), findsNothing);
        expect(findAction('Select note'), findsNothing);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.byType(NoteTile)),
        );
        await tester.pump();
        expect(findAction('Pin note'), findsOneWidget);
        expect(findAction('Select note'), findsOneWidget);

        // Leaving fades them out rather than cutting them.
        await mouse.moveTo(const Offset(-100, -100));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        final fading = tester
            .widgetList<AnimatedOpacity>(
              find.ancestor(
                of: findAction('Pin note'),
                matching: find.byType(AnimatedOpacity),
              ),
            )
            .first;
        expect(fading.opacity, 0);
        expect(findAction('Pin note'), findsOneWidget);
      },
    );

    testWidgets(
      'the pin sits in the card top-right corner',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.notes['n1'] = serverNote('n1', title: 'Pinned', pinned: true);
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
          ),
        );

        final card = tester.getRect(find.byType(NoteTile));
        final pin = tester.getRect(findAction('Unpin note'));
        expect(pin.size, const Size(32, 32));
        expect(card.right - pin.right, 4);
        expect(pin.top - card.top, 4);

        // Revealing the selection control must not shove the pin sideways.
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.byType(NoteTile)),
        );
        await tester.pumpAndSettle();
        expect(findAction('Select note'), findsOneWidget);
        expect(tester.getRect(findAction('Unpin note')), pin);
      },
    );

    testWidgets(
      'desktop hover mounts the reserved note action footer',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          title: 'Desktop actions',
          content: 'Body',
        );
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
          ),
        );

        final actions = find.byKey(const ValueKey('note-actions-n1'));
        expect(actions, findsNothing);
        expect(findAction('Note color'), findsNothing);
        final cardBottom = tester.getRect(find.byType(NoteTile)).bottom;
        final titleBottom = tester.getRect(find.text('Desktop actions')).bottom;
        expect(cardBottom - titleBottom, greaterThanOrEqualTo(48));

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.byType(NoteTile)),
        );
        await tester.pumpAndSettle();

        expect(actions, findsOneWidget);
        expect(findAction('Note color'), findsOneWidget);
        expect(findAction('Add label'), findsOneWidget);
        expect(findAction('Add reminder'), findsOneWidget);
        expect(findAction('Add image'), findsOneWidget);
        expect(findAction('Archive note'), findsOneWidget);
        expect(findAction('More note options'), findsOneWidget);
        expect(find.byIcon(Icons.more_vert), findsOneWidget);

        // A hovered button's fill must stop short of the rule above the row.
        final ruleGap =
            tester.getRect(findAction('Note color')).top -
            tester.getRect(actions).top;
        expect(ruleGap, greaterThanOrEqualTo(6));

        await tester.tap(findAction('More note options'));
        await tester.pumpAndSettle();
        expect(find.text('Share'), findsOneWidget);
        expect(find.text('Move to column'), findsNothing);
        expect(find.text('Move to Trash'), findsOneWidget);
        expect(find.text('Make concise'), findsNothing);
        expect(find.text('Fix grammar'), findsNothing);
        // Moving into the menu makes the card lose hover, but its action row
        // remains visible until the menu closes.
        await mouse.moveTo(Offset.zero);
        await tester.pump();
        expect(actions, findsOneWidget);
        await tester.tap(find.text('Move to Trash'));
        await tester.pump();
        expect(store.noteById('n1')!.trashed, isTrue);
        await flushTimers(tester);
      },
    );
    testWidgets(
      'desktop hover actions fade in and out rather than popping',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.notes['n1'] = serverNote('n1', title: 'Fading', content: 'Body');
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
          ),
        );
        final actions = find.byKey(const ValueKey('note-actions-n1'));
        double opacity() => tester
            .widget<FadeTransition>(
              find
                  .ancestor(of: actions, matching: find.byType(FadeTransition))
                  .first,
            )
            .opacity
            .value;

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.byType(NoteTile)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(opacity(), inExclusiveRange(0, 1));
        await tester.pumpAndSettle();
        expect(opacity(), 1);

        final card = tester.getRect(find.byType(NoteTile));
        await mouse.moveTo(card.bottomRight + const Offset(20, 20));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(actions, findsOneWidget);
        expect(opacity(), inExclusiveRange(0, 1));
        await tester.pumpAndSettle();
        expect(actions, findsNothing);
      },
    );
    testWidgets(
      'the card menu duplicates a note and copies it to the clipboard',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          title: 'Groceries',
          kind: NoteKind.checklist,
          items: [
            const ChecklistItem(id: 'i1', text: 'Milk', done: true),
            const ChecklistItem(id: 'i2', text: 'Eggs'),
          ],
        );
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
          ),
        );

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.byType(NoteTile)),
        );
        await tester.pumpAndSettle();

        // Clipboard: the note's text, checked state and all.
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = call.arguments['text'] as String;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await tester.tap(findAction('More note options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy to clipboard'));
        await tester.pumpAndSettle();
        expect(copied, 'Groceries\n\n[x] Milk\n[ ] Eggs');

        // Duplicate: a second note, same content. What exactly duplicate()
        // clones is NotesStore's business (covered there); what matters here
        // is that the menu reaches it, and that it isn't the clipboard entry.
        await tester.tap(findAction('More note options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Duplicate'));
        await tester.pumpAndSettle();
        final all = store.notesFor(ViewSelection.notes, '').others;
        expect(all.length, 2);
        expect(all.firstWhere((n) => n.id != 'n1').title, 'Groceries (copy)');
        await flushTimers(tester);
      },
    );
    testWidgets(
      'desktop note menu exposes enabled AI editing actions',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          title: 'AI actions',
          content: 'this sentence needs fixing',
          workspaceId: 'w-default',
        );
        api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
          ai: const WorkspaceAi(
            providerReady: true,
            rewriteTasks: kDefaultNoteRewriteTasks,
          ),
        );
        await store.load();
        final settings = SettingsStore(api: api);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: store),
              ChangeNotifierProvider.value(value: settings),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 240,
                  child: NoteTile(note: store.noteById('n1')!),
                ),
              ),
            ),
          ),
        );

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.byType(NoteTile)),
        );
        await tester.pumpAndSettle();
        await tester.tap(findAction('More note options'));
        await tester.pumpAndSettle();
        expect(find.text('AI edit'), findsOneWidget);
        expect(find.text('Make concise'), findsNothing);
        expect(find.text('Fix grammar'), findsNothing);

        await tester.tap(find.text('AI edit'));
        await tester.pumpAndSettle();
        expect(find.text('Make concise'), findsOneWidget);
        expect(find.text('Fix grammar'), findsOneWidget);

        api.rewriteGate = Completer<void>();
        await tester.tap(find.text('Fix grammar'));
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(find.byKey(const ValueKey('note-rewrite-progress')), findsOne);
        expect(api.log, isNot(contains('rewriteNote:n1:grammar')));

        api.rewriteGate!.complete();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('note-rewrite-progress')),
          findsNothing,
        );
        expect(api.log, contains('rewriteNote:n1:grammar'));
        expect(
          store.noteById('n1')!.content,
          'Fix grammar: this sentence needs fixing',
        );
      },
    );
    testWidgets(
      'desktop cards show labels in the reserved footer before hover actions',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.labels['l1'] = const Label(id: 'l1', name: 'Work');
        api.notes['n1'] = serverNote(
          'n1',
          title: 'Desktop labels',
          labelIds: const {'l1'},
        );
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
          ),
        );

        expect(find.text('Work'), findsOneWidget);
        expect(find.textContaining('Edited'), findsNothing);
        final footer = tester.widget<AnimatedOpacity>(
          find.byKey(const ValueKey('note-footer-labels-n1')),
        );
        expect(footer.opacity, 1);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.byType(NoteTile)),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<AnimatedOpacity>(
                find.byKey(const ValueKey('note-footer-labels-n1')),
              )
              .opacity,
          0,
        );
      },
    );

    testWidgets(
      'desktop card footer compacts overflowing labels to colored icons',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        api.labels['l1'] = const Label(
          id: 'l1',
          name: 'Very long work label',
          color: '#d44a3f',
          icon: 'work',
        );
        api.labels['l2'] = const Label(
          id: 'l2',
          name: 'Another lengthy travel label',
          color: '#2878d4',
          icon: 'travel',
        );
        api.labels['l3'] = const Label(
          id: 'l3',
          name: 'One more label that cannot fit',
          color: '#3c9b62',
          icon: 'home',
        );
        api.notes['n1'] = serverNote(
          'n1',
          title: 'Compact labels',
          labelIds: const {'l1', 'l2', 'l3'},
        );
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            SizedBox(width: 240, child: NoteTile(note: store.noteById('n1')!)),
          ),
        );

        expect(find.text('Very long work label'), findsNothing);
        expect(
          find.byKey(const ValueKey('note-footer-label-marker-n1-0')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('note-footer-label-marker-n1-1')),
          findsOneWidget,
        );
        expect(find.textContaining('Edited'), findsNothing);
        final cardRect = tester.getRect(find.byType(NoteTile));
        final markerRect = tester.getRect(
          find.byKey(const ValueKey('note-footer-label-marker-n1-0')),
        );
        expect(markerRect.left, closeTo(cardRect.left + 16, 0.1));
        expect(markerRect.bottom, closeTo(cardRect.bottom - 16, 0.1));
        final decoratedBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const ValueKey('note-footer-label-marker-n1-0')),
            matching: find.byType(DecoratedBox),
          ),
        );
        final decoration = decoratedBox.decoration as BoxDecoration;
        expect(decoration.color, isNotNull);
        expect(decoration.border, isNotNull);
      },
    );
  });

  testWidgets('masonry cards span columns and clamp to the grid width', (
    tester,
  ) async {
    Future<double> widthFor(int columns, int span) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 608,
              child: AnimatedMasonry(
                notes: [serverNote('wide', gridSpan: span)],
                columns: columns,
                itemBuilder: (context, note) =>
                    SizedBox(key: const ValueKey('wide-card'), height: 80),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getSize(find.byKey(const ValueKey('wide-card'))).width;
    }

    expect(await widthFor(3, 2), closeTo(402.7, 0.1));
    expect(await widthFor(2, 3), 608);
  });

  group('AnimatedMasonry drag reorder', () {
    testWidgets(
      'dragging a selected card reorders the selected cards together',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        final notes = [
          for (final id in ['a', 'b', 'c', 'd', 'e']) serverNote(id, title: id),
        ];
        MasonryReorder? reported;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AnimatedMasonry(
                  notes: notes,
                  columns: 1,
                  draggableIds: const {'a', 'c'},
                  reorderGroupIds: const {'a', 'c'},
                  dragFeedbackLabel: 'Move 2 cards',
                  onReorder: (reorder) {
                    reported = reorder;
                    return MasonryReorderDecision.keep;
                  },
                  itemBuilder: (context, note) => SizedBox(
                    height: 80,
                    child: Card(child: Center(child: Text(note.title))),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('a')),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Move 2 cards'), findsOneWidget);
        await gesture.moveTo(tester.getCenter(find.text('d')));
        await tester.pump(const Duration(milliseconds: 100));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(reported?.orderedIds, ['b', 'd', 'a', 'c', 'e']);
      },
    );

    testWidgets(
      'long-press drag to another tile reports the new order',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        final notes = [
          serverNote('a', title: 'AAA', position: 1),
          serverNote('b', title: 'BBB', position: 2),
          serverNote('c', title: 'CCC', position: 3),
          serverNote('d', title: 'DDD', position: 4),
        ];
        MasonryReorder? reported;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AnimatedMasonry(
                  notes: notes,
                  columns: 2,
                  onReorder: (reorder) {
                    reported = reorder;
                    return MasonryReorderDecision.keep;
                  },
                  itemBuilder: (context, note) => SizedBox(
                    height: 80,
                    child: Card(child: Center(child: Text(note.title))),
                  ),
                ),
              ),
            ),
          ),
        );
        // Let tiles measure and settle.
        await tester.pumpAndSettle();

        final from = tester.getCenter(find.text('AAA'));
        final to = tester.getCenter(find.text('DDD'));
        final gesture = await tester.startGesture(from);
        // Desktop drag delay is 150ms; hold longer before moving.
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.moveTo(to, timeStamp: const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 100));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(reported, isNotNull);
        expect(reported!.draggedId, 'a');
        expect(reported!.fromIndex, 0);
        expect(reported!.toIndex, isNot(0));
        expect(reported!.orderedIds, isNot(['a', 'b', 'c', 'd']));
        expect(reported!.orderedIds.toSet(), {'a', 'b', 'c', 'd'});
        expect(reported!.acceptedByTarget, isFalse);
      },
    );

    testWidgets(
      'reordering moves tiles without rebuilding any of them',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        // Twelve notes, the size at which the grid started dropping frames on
        // slower devices, because every reorder step rebuilt every card (twice:
        // once for the tile, once for its unused drag feedback).
        final notes = [
          for (var i = 0; i < 12; i++)
            serverNote('n$i', title: 'Note $i', position: i.toDouble()),
        ];
        final builds = <String, int>{};
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AnimatedMasonry(
                  notes: notes,
                  columns: 2,
                  onReorder: (_) => MasonryReorderDecision.keep,
                  itemBuilder: (context, note) {
                    builds[note.id] = (builds[note.id] ?? 0) + 1;
                    return SizedBox(
                      height: 80,
                      child: Card(child: Center(child: Text(note.title))),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Note 0')),
        );
        await tester.pump(const Duration(milliseconds: 300));
        // The lifted card builds one more time, that copy is the feedback
        // following the pointer, and it is the only extra build a drag costs.
        final afterLift = Map<String, int>.from(builds);

        var elapsed = 400;
        for (final target in ['Note 3', 'Note 7', 'Note 11', 'Note 5']) {
          await gesture.moveTo(
            tester.getCenter(find.text(target)),
            timeStamp: Duration(milliseconds: elapsed += 100),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        await gesture.up();
        await tester.pumpAndSettle();

        // Four reorder steps over twelve cards: not one of them was rebuilt.
        expect(builds, afterLift);
      },
    );

    testWidgets(
      'a consumer can reject a reorder owned by an accepting target',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        final notes = [
          serverNote('a', title: 'AAA', position: 1),
          serverNote('b', title: 'BBB', position: 2),
          serverNote('c', title: 'CCC', position: 3),
        ];
        MasonryReorder? reported;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DragTarget<String>(
                onWillAcceptWithDetails: (_) => true,
                builder: (context, candidate, rejected) =>
                    SingleChildScrollView(
                      child: AnimatedMasonry(
                        notes: notes,
                        columns: 1,
                        onReorder: (reorder) {
                          reported = reorder;
                          return MasonryReorderDecision.restore;
                        },
                        itemBuilder: (context, note) => SizedBox(
                          height: 80,
                          child: Card(child: Center(child: Text(note.title))),
                        ),
                      ),
                    ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('AAA')),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.moveTo(
          tester.getCenter(find.text('CCC')),
          timeStamp: const Duration(milliseconds: 400),
        );
        await tester.pump(const Duration(milliseconds: 100));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(reported, isNotNull);
        expect(reported!.acceptedByTarget, isTrue);
        expect(
          tester.getTopLeft(find.text('AAA')).dy,
          lessThan(tester.getTopLeft(find.text('BBB')).dy),
        );
        expect(
          tester.getTopLeft(find.text('BBB')).dy,
          lessThan(tester.getTopLeft(find.text('CCC')).dy),
        );
      },
    );

    group('reflow waits for the pointer to settle', () {
      final notes = [
        for (final id in ['AAA', 'BBB', 'CCC', 'DDD', 'EEE'])
          serverNote(id, title: id),
      ];

      Future<void> pumpGrid(
        WidgetTester tester,
        void Function(MasonryReorder) onReorder,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AnimatedMasonry(
                  notes: notes,
                  columns: 1,
                  onReorder: (reorder) {
                    onReorder(reorder);
                    return MasonryReorderDecision.keep;
                  },
                  itemBuilder: (context, note) => SizedBox(
                    height: 80,
                    child: Card(child: Center(child: Text(note.title))),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      // Where the tile is headed, not where its glide has got to.
      // Where the card is drawn: still while it is left be, moving once it
      // reflows.
      double slotOf(WidgetTester tester, String title) =>
          tester.getTopLeft(find.text(title)).dy;

      testWidgets(
        'sweeping across cards leaves them be; resting on one reflows',
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
        (tester) async {
          await pumpGrid(tester, (_) {});
          final bbb = slotOf(tester, 'BBB');

          final gesture = await tester.startGesture(
            tester.getCenter(find.text('AAA')),
          );
          await tester.pump(const Duration(milliseconds: 300));
          for (final target in ['BBB', 'CCC', 'DDD']) {
            await gesture.moveTo(tester.getCenter(find.text(target)));
            await tester.pump(const Duration(milliseconds: 10));
          }
          expect(slotOf(tester, 'BBB'), bbb);

          // Jitter inside one card must not keep postponing its reorder.
          for (var i = 0; i < 6; i++) {
            await gesture.moveBy(const Offset(0, 2));
            await tester.pump(const Duration(milliseconds: 20));
          }
          expect(slotOf(tester, 'BBB'), lessThan(bbb));

          await gesture.up();
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'a drop before the pointer settles lands where it was held',
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
        (tester) async {
          MasonryReorder? reported;
          await pumpGrid(tester, (reorder) => reported = reorder);

          final gesture = await tester.startGesture(
            tester.getCenter(find.text('AAA')),
          );
          await tester.pump(const Duration(milliseconds: 300));
          await gesture.moveTo(tester.getCenter(find.text('CCC')));
          await tester.pump(const Duration(milliseconds: 10));
          await gesture.up();
          await tester.pumpAndSettle();

          expect(reported?.orderedIds, ['BBB', 'CCC', 'AAA', 'DDD', 'EEE']);
        },
      );
    });

    testWidgets('touch long-press selects in place but movement reorders', (
      tester,
    ) async {
      final notes = [
        serverNote('a', title: 'AAA', position: 1),
        serverNote('b', title: 'BBB', position: 2),
        serverNote('c', title: 'CCC', position: 3),
        serverNote('d', title: 'DDD', position: 4),
      ];
      MasonryReorder? reported;
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AnimatedMasonry(
                notes: notes,
                columns: 2,
                onReorder: (reorder) {
                  reported = reorder;
                  return MasonryReorderDecision.keep;
                },
                onStationaryLongPress: (id) => selected = id,
                itemBuilder: (context, note) => SizedBox(
                  height: 80,
                  child: Card(child: Center(child: Text(note.title))),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final stationary = await tester.startGesture(
        tester.getCenter(find.text('AAA')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await stationary.up();
      await tester.pumpAndSettle();
      expect(selected, 'a');
      expect(reported, isNull);

      final drag = await tester.startGesture(
        tester.getCenter(find.text('BBB')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await drag.moveTo(
        tester.getCenter(find.text('DDD')),
        timeStamp: const Duration(milliseconds: 400),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await drag.up();
      await tester.pumpAndSettle();
      expect(reported, isNotNull);
      // The resulting list alone is ambiguous about which adjacent card was
      // moved. Masonry must preserve the actual gesture identity.
      expect(reported!.draggedId, 'b');
      expect(reported!.orderedIds.toSet(), {'a', 'b', 'c', 'd'});
    });
  });

  group('QuickAddBar', () {
    testWidgets('type and Close creates the note', (tester) async {
      await store.load();
      await tester.pumpWidget(harness(store, const QuickAddBar()));

      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Quick');
      await tester.enterText(
        find.widgetWithText(TextField, 'Take a note…'),
        'body text',
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      final note = store.notesFor(ViewSelection.notes, '').others.single;
      expect(note.title, 'Quick');
      expect(note.content, 'body text');
      // Composer collapsed back to the bar.
      expect(find.text('Close'), findsNothing);
      await flushTimers(tester);
      expect(api.notes[note.id]!.title, 'Quick');
    });

    testWidgets('a cleared composer chip shrinks away instead of popping', (
      tester,
    ) async {
      api.labels['l1'] = const Label(id: 'l1', name: 'Work');
      await store.load();
      await tester.pumpWidget(
        harness(store, const QuickAddBar(labelIds: {'l1'})),
      );
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      final chip = find.widgetWithText(InputChip, 'Work');
      expect(chip, findsOneWidget);

      await tester.tap(
        find.descendant(of: chip, matching: findAction('Delete')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(chip, findsOneWidget);
      await tester.pumpAndSettle();
      expect(chip, findsNothing);
    });

    testWidgets('filtering labels grows rows in and out', (tester) async {
      api.labels['l1'] = const Label(id: 'l1', name: 'Work');
      api.labels['l2'] = const Label(id: 'l2', name: 'Home');
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          Material(
            child: LabelsSheet(selection: const {}, onToggle: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // "Wo" filters Home out and offers to create the label; mid-change the
      // leaving row is still there and the new one is already arriving.
      await tester.enterText(find.byType(TextField), 'Wo');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Create "Wo"'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsNothing);
      expect(find.text('Work'), findsOneWidget);
    });

    testWidgets('closing an empty composer creates nothing', (tester) async {
      await store.load();
      await tester.pumpWidget(harness(store, const QuickAddBar()));
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(store.notesFor(ViewSelection.notes, '').others, isEmpty);
      await flushTimers(tester);
      expect(api.notes, isEmpty);
    });

    testWidgets('tapping outside the composer saves', (tester) async {
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          const Column(children: [QuickAddBar(), SizedBox(height: 400)]),
        ),
      );
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Take a note…'),
        'drive-by note',
      );
      await tester.tapAt(const Offset(400, 550)); // well below the bar
      await tester.pump(const Duration(milliseconds: 1));
      // Losing focus should return the space to the grid in the same frame;
      // opening remains animated, but an outside click must not feel delayed.
      expect(find.text('Close'), findsNothing);
      final note = store.notesFor(ViewSelection.notes, '').others.single;
      expect(note.content, 'drive-by note');
      expect(find.text('Close'), findsNothing);
      await flushTimers(tester);
    });

    testWidgets('Escape saves and collapses', (tester) async {
      await store.load();
      await tester.pumpWidget(harness(store, const QuickAddBar()));
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Take a note…'),
        'esc note',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(
        store.notesFor(ViewSelection.notes, '').others.single.content,
        'esc note',
      );
      expect(find.text('Close'), findsNothing);
      await flushTimers(tester);
    });

    for (final kind in ['Take a note…', 'New checklist']) {
      testWidgets('a new quick note opens on its title ($kind)', (
        tester,
      ) async {
        await store.load();
        await tester.pumpWidget(harness(store, const QuickAddBar()));
        await tester.tap(
          kind == 'New checklist' ? find.byTooltip(kind) : find.text(kind),
        );
        await tester.pumpAndSettle();

        final title = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextField, 'Title'),
            matching: find.byType(EditableText),
          ),
        );
        expect(title.focusNode.hasFocus, isTrue);
        await flushTimers(tester);
      });
    }

    testWidgets('Tab moves from the quick-note title to its content', (
      tester,
    ) async {
      await store.load();
      await tester.pumpWidget(harness(store, const QuickAddBar()));
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();

      final title = find.widgetWithText(TextField, 'Title');
      await tester.tap(title);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      final content = tester.widget<EditableText>(
        find.descendant(
          of: find.widgetWithText(TextField, 'Take a note…'),
          matching: find.byType(EditableText),
        ),
      );
      expect(content.focusNode.hasFocus, isTrue);
    });

    testWidgets('checklist icon composes a checklist inline, not in a popup', (
      tester,
    ) async {
      await store.load();
      await tester.pumpWidget(harness(store, const QuickAddBar()));

      await tester.tap(findAction('New checklist'));
      await tester.pumpAndSettle();

      // Editing happens in the bar itself, no editor route is pushed.
      expect(find.byType(AnimatedChecklist), findsOneWidget);
      expect(find.byType(EditorScreen), findsNothing);

      // Typing in the composer materializes a real item on the first
      // keystroke; Enter hands it to the list and starts the next one, all
      // without the caret ever leaving the composer.
      await tester.enterText(
        find.widgetWithText(TextField, 'List item'),
        'Milk',
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('Eggs');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      final note = store.notesFor(ViewSelection.notes, '').others.single;
      expect(note.kind, NoteKind.checklist);
      expect(note.items.map((i) => i.text), ['Milk', 'Eggs']);
      await flushTimers(tester);
    });

    testWidgets('markdown icon composes markdown inline with a toolbar', (
      tester,
    ) async {
      await store.load();
      await tester.pumpWidget(harness(store, const QuickAddBar()));

      await tester.tap(findAction('New markdown note'));
      await tester.pumpAndSettle();

      expect(find.byType(MarkdownToolbar), findsOneWidget);
      expect(find.byType(EditorScreen), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextField, 'Markdown…'),
        'hello',
      );
      // Bold with no selection drops the markers in at the caret.
      await tester.tap(findAction('Bold'));
      await tester.pump();

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      final note = store.notesFor(ViewSelection.notes, '').others.single;
      expect(note.kind, NoteKind.markdown);
      expect(note.content, 'hello****');
      await flushTimers(tester);
    });

    testWidgets('a color picked while composing lands on the created note', (
      tester,
    ) async {
      await store.load();
      await tester.pumpWidget(harness(store, const QuickAddBar()));
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Take a note…'),
        'tinted',
      );

      await tester.tap(findAction('Note color'));
      await tester.pumpAndSettle();
      await tester.tap(findAction('Green'));
      await tester.pumpAndSettle();
      // Picking happens in a sheet of its own: the tap that lands on it must
      // not read as a tap outside the composer and collapse it.
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.text('Close'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      final note = store.notesFor(ViewSelection.notes, '').others.single;
      expect(note.content, 'tinted');
      expect(note.color, 'green');
      await flushTimers(tester);
      // The colour rides along on the create request rather than trailing it.
      expect(api.notes[note.id]!.color, 'green');
      expect(api.log.where((l) => l.startsWith('patchNote')), isEmpty);
    });

    testWidgets('a label picked while composing files the created note', (
      tester,
    ) async {
      await store.load();
      final label = store.createLabel('Recipes');
      await tester.pumpWidget(harness(store, const QuickAddBar()));
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Take a note…'),
        'pancakes',
      );

      await tester.tap(findAction('Labels'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recipes'));
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      // The pick shows as a chip on the composer before the note exists.
      expect(find.widgetWithText(InputChip, 'Recipes'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      final note = store.notesFor(ViewSelection.notes, '').others.single;
      expect(note.labelIds, {label.id});
      await flushTimers(tester);
    });

    testWidgets('a place picked while composing reminds the created note', (
      tester,
    ) async {
      await store.load();
      // The composer is a wide-screen surface, so this is the desktop/web
      // case: the reminder is saved here and armed by the phone on its next
      // sync, with nothing to ask this device for.
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final settings = SettingsStore(api: api);
      final home = settings.addSavedLocation(
        name: 'Home',
        latitude: 46.2,
        longitude: 6.1,
        radiusMeters: 150,
      );
      await tester.pumpWidget(
        harness(store, const QuickAddBar(), settings: settings),
      );
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Take a note…'),
        'water the plants',
      );

      await tester.tap(findAction('Remind me'));
      await tester.pumpAndSettle();
      // The composer offers the same two kinds of reminder the editor does.
      await tester.tap(find.text('At a place'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save location reminder'));
      await tester.pumpAndSettle();

      // Chipped on the composer before the note it belongs to exists.
      expect(
        find.widgetWithText(InputChip, 'When I arrive · Home'),
        findsOneWidget,
      );

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      final note = store.notesFor(ViewSelection.notes, '').others.single;
      final reminder = settings.locationReminderForNote(note.id);
      expect(reminder?.locationId, home.id);
      expect(reminder?.trigger, LocationReminderTrigger.arrive);
      expect(note.reminderAt, isNull);
      await flushTimers(tester);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('Discard note throws the composed note away', (tester) async {
      await store.load();
      await tester.pumpWidget(harness(store, const QuickAddBar()));
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Take a note…'),
        'never mind',
      );

      await tester.tap(findAction('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard note'));
      await tester.pumpAndSettle();

      expect(find.text('Close'), findsNothing);
      expect(store.notesFor(ViewSelection.notes, '').others, isEmpty);
      await flushTimers(tester);
      expect(api.notes, isEmpty);
    });
  });

  group('EditorScreen', () {
    testWidgets('groups five links from title, body, and checklist rows', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        title: 'https://one.example',
        content: 'https://two.example',
        items: const [
          ChecklistItem(id: 'i1', text: 'https://three.example'),
          ChecklistItem(id: 'i2', text: 'https://four.example'),
          ChecklistItem(id: 'i3', text: 'https://five.example'),
          ChecklistItem(id: 'i4', text: 'https://six.example'),
        ],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      expect(
        tester
            .widgetList<LinkPreviewCard>(find.byType(LinkPreviewCard))
            .map((card) => card.url),
        [
          'https://one.example',
          'https://two.example',
          'https://three.example',
          'https://four.example',
          'https://five.example',
        ],
      );
      expect(find.byKey(const Key('link-preview-group')), findsOneWidget);
    });

    testWidgets('adds an optional URL summary to the note', (tester) async {
      const url = 'https://example.com/article';
      api.notes['n1'] = serverNote(
        'n1',
        content: url,
        workspaceId: 'w-default',
      );
      api.urlSummaries[url] = 'A very short summary.';
      api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
        ai: const WorkspaceAi(providerReady: true),
      );
      await store.load();
      final settings = SettingsStore(api: api);
      await tester.pumpWidget(
        harness(store, const EditorScreen(noteId: 'n1'), settings: settings),
      );
      await tester.pumpAndSettle();

      await tester.tap(findAction('Summarize page'));
      await tester.pumpAndSettle();

      expect(store.noteById('n1')!.content, '$url\n\nA very short summary.');
      await flushTimers(tester);
    });

    testWidgets('stops a URL summary that is still running', (tester) async {
      const url = 'https://example.com/article';
      api.notes['n1'] = serverNote(
        'n1',
        content: url,
        workspaceId: 'w-default',
      );
      api.urlSummaries[url] = 'A very short summary.';
      api.summarizeGate = Completer<void>();
      api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
        ai: const WorkspaceAi(providerReady: true),
      );
      await store.load();
      final settings = SettingsStore(api: api);
      await tester.pumpWidget(
        harness(store, const EditorScreen(noteId: 'n1'), settings: settings),
      );
      await tester.pumpAndSettle();

      await tester.tap(findAction('Summarize page'));
      await tester.pump();
      await tester.tap(findAction('Stop summarizing'));
      await tester.pumpAndSettle();

      expect(api.abortedSummaries, [url]);
      expect(findAction('Summarize page'), findsOneWidget);
      expect(find.text("Couldn't summarize page"), findsNothing);
      expect(store.noteById('n1')!.content, url);
      await flushTimers(tester);
    });

    testWidgets('a note is written with the keyboard capitalizing it', (
      tester,
    ) async {
      // Flutter's default is TextCapitalization.none, which is not "leave it
      // to the platform": it tells the keyboard to stop capitalizing. Every
      // field a note is written in has to ask for the ordinary behaviour, or
      // titles and bodies start lowercase on iOS.
      api.notes['n1'] = serverNote('n1', title: 'Existing', content: 'body');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      final title = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Existing'),
      );
      expect(title.textCapitalization, TextCapitalization.sentences);
      final body = tester.widget<TextField>(
        find.widgetWithText(TextField, 'body'),
      );
      expect(body.textCapitalization, TextCapitalization.sentences);

      // The find bar is a search box, and searching is not writing: it keeps
      // the keyboard's hands off.
      await openFind(tester);
      await tester.pumpAndSettle();
      final find_ = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Find in note'),
      );
      expect(find_.textCapitalization, TextCapitalization.none);
    });

    testWidgets(
      'full-screen editor separates the content from both mobile action bars',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        api.notes['n1'] = serverNote('n1', title: 'Separated');
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump();

        final scheme = Theme.of(
          tester.element(find.byType(EditorScreen)),
        ).colorScheme;
        final top = tester.widget<Container>(
          find.byKey(const Key('editor-top-separator')),
        );
        expect(top.color, hairlineColor(scheme));

        final bottom = tester.widget<DecoratedBox>(
          find.byKey(const Key('editor-bottom-separator')),
        );
        final border = (bottom.decoration as BoxDecoration).border! as Border;
        expect(border.top.color, hairlineColor(scheme));
      },
    );

    testWidgets('a right swipe from the left edge closes a mobile editor', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'Swipe me');
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          Builder(
            builder: (context) => FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const EditorScreen(noteId: 'n1'),
                ),
              ),
              child: const Text('Open note'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open note'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsOneWidget);

      await tester.dragFrom(const Offset(12, 200), const Offset(100, 0));
      await tester.pumpAndSettle();

      expect(find.byType(EditorScreen), findsNothing);
      expect(find.text('Open note'), findsOneWidget);
    });

    group('zoom route edge swipe', () {
      Future<void> openZoomed(WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        api.notes['n1'] = serverNote('n1', title: 'Swipe me');
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            Builder(
              builder: (context) => FilledButton(
                onPressed: () => Navigator.of(context).push(
                  NoteZoomRoute(
                    builder: (_) => const EditorScreen(noteId: 'n1'),
                  ),
                ),
                child: const Text('Open note'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open note'));
        await tester.pumpAndSettle();
        expect(find.text('Open note'), findsNothing);
      }

      testWidgets('the note follows the finger and shrinks', (tester) async {
        await openZoomed(tester);

        final gesture = await tester.startGesture(const Offset(8, 300));
        await gesture.moveBy(const Offset(40, 0));
        await gesture.moveBy(const Offset(120, 60));
        await tester.pump();

        final rect = tester.getRect(find.byType(EditorScreen));
        expect(rect.width, lessThan(390));
        expect(rect.left, greaterThan(100));
        expect(rect.top, greaterThan(0));
        // The list shows through behind the carried note.
        expect(find.text('Open note'), findsOneWidget);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byType(EditorScreen), findsNothing);
        expect(find.text('Open note'), findsOneWidget);
      });

      testWidgets('a short drag springs the note back', (tester) async {
        await openZoomed(tester);

        final gesture = await tester.startGesture(const Offset(8, 300));
        await gesture.moveBy(const Offset(20, 0));
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
        expect(tester.getRect(find.byType(EditorScreen)).width, lessThan(390));

        await gesture.up();
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byType(EditorScreen)),
          const Rect.fromLTWH(0, 0, 390, 844),
        );
        expect(find.text('Open note'), findsNothing);
      });

      testWidgets('a note flung back settles at the speed it was let go', (
        tester,
      ) async {
        await openZoomed(tester);
        double left() => tester.getRect(find.byType(EditorScreen)).left;

        // Out slowly, then back quickly: about 1000 px/s toward the edge. The
        // drag starts once the first move clears the slop.
        final gesture = await tester.startGesture(const Offset(8, 300));
        await gesture.moveBy(
          const Offset(20, 0),
          timeStamp: const Duration(milliseconds: 100),
        );
        await gesture.moveBy(
          const Offset(40, 0),
          timeStamp: const Duration(milliseconds: 200),
        );
        for (var ms = 210; ms <= 230; ms += 10) {
          await gesture.moveBy(
            const Offset(-10, 0),
            timeStamp: Duration(milliseconds: ms),
          );
        }
        await tester.pump();
        final released = left();
        await gesture.up(timeStamp: const Duration(milliseconds: 230));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 4));

        // A settle that starts from rest would barely have moved yet.
        expect(released - left(), greaterThan(1));
        await tester.pumpAndSettle();
        expect(left(), 0);
      });
    });

    testWidgets('adding media puts the keyboard away before the picker', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: null)));
      await tester.pump();

      await tester.tap(find.widgetWithText(TextField, 'Note'));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);

      // The picker is a native screen. A field left focused across it comes
      // back with the keyboard up, and it then survives the editor closing.
      await tester.tap(
        find.widgetWithIcon(AppIconButton, Icons.image_outlined),
      );
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);

      // Back out of the camera/gallery sheet the picker opened.
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      await flushTimers(tester);
    });

    testWidgets('duplicating carries on in the copy, not the original', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', title: 'Recipe', content: 'flour');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      await tester.tap(findAction('Note actions'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Duplicate'));
      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextField, 'Recipe (copy)'), findsOneWidget);

      // Typing now belongs to the copy; the original keeps what it had.
      await tester.enterText(
        find.widgetWithText(TextField, 'flour'),
        'flour and sugar',
      );
      await tester.pump();

      final notes = store.notesFor(ViewSelection.notes, '').others;
      expect(notes, hasLength(2));
      expect(store.noteById('n1')!.content, 'flour');
      final copy = notes.firstWhere((note) => note.id != 'n1');
      expect(copy.title, 'Recipe (copy)');
      expect(copy.content, 'flour and sugar');
      await flushTimers(tester);
    });

    testWidgets('markdown opens in preview and switches to styled source', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.markdown,
        content: '**Selectable** preview',
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      final preview = tester.widget<MarkdownBody>(find.byType(MarkdownBody));
      expect(preview.selectable, isTrue);
      expect(find.byType(SelectionArea), findsNothing);
      expect(find.byType(SelectableText), findsWidgets);
      expect(findAction('Edit markdown'), findsOneWidget);

      await tester.tap(findAction('Edit markdown'));
      await tester.pumpAndSettle();
      final source = tester
          .widgetList<EditableText>(find.byType(EditableText))
          .last;
      expect(source.focusNode.hasFocus, isTrue);
      expect(source.controller, isA<MarkdownEditingController>());
      await tester.enterText(find.byType(TextField).last, '**Edited** preview');
      expect(store.noteById('n1')!.content, '**Edited** preview');
      await tester.tap(findAction('Preview'));
      await tester.pumpAndSettle();
      expect(find.byType(MarkdownBody), findsOneWidget);
      expect(find.textContaining('Edited', findRichText: true), findsWidgets);
      await flushTimers(tester);
    });

    testWidgets('a task ticks from the preview without opening source', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.markdown,
        content: '## Trip\n- [ ] flights\n- [ ] passport',
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      final boxes = find.byType(PreviewTaskBox);
      expect(boxes, findsNWidgets(2));
      await tester.tap(boxes.last);
      await tester.pumpAndSettle();

      expect(
        store.noteById('n1')!.content,
        '## Trip\n- [ ] flights\n- [x] passport',
      );
      // Still the preview, now drawing the tick.
      expect(find.byType(MarkdownBody), findsOneWidget);
      expect(
        tester.widget<PreviewTaskBox>(find.byType(PreviewTaskBox).last).checked,
        isTrue,
      );
      await flushTimers(tester);
    });

    testWidgets('Enter carries a markdown list on', (tester) async {
      api.notes['n1'] = serverNote('n1', kind: NoteKind.markdown, content: '');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();
      if (findAction('Edit markdown').evaluate().isNotEmpty) {
        await tester.tap(findAction('Edit markdown'));
        await tester.pumpAndSettle();
      }

      final body = find.byType(TextField).last;
      await tester.enterText(body, '- milk');
      await tester.enterText(body, '- milk\n');
      expect(store.noteById('n1')!.content, '- milk\n- ');
      await flushTimers(tester);
    });

    testWidgets('markdown keeps no mode row above the body', (tester) async {
      api.notes['n1'] = serverNote('n1', kind: NoteKind.markdown, content: 'x');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('markdown-mode-switch')), findsNothing);
      expect(find.textContaining('syntax stays visible'), findsNothing);
      await flushTimers(tester);
    });

    testWidgets('formatting shows only while the body has focus', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        title: 'Title',
        kind: NoteKind.markdown,
        content: 'Body',
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();
      expect(find.byType(MarkdownToolbar), findsNothing);

      await tester.tap(findAction('Edit markdown'));
      await tester.pumpAndSettle();
      expect(find.byType(MarkdownToolbar), findsOneWidget);

      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      expect(find.byType(MarkdownToolbar), findsNothing);
      await flushTimers(tester);
    });

    testWidgets('a formatting button keeps the bar and the caret', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', kind: NoteKind.markdown, content: 'x');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();
      await tester.tap(findAction('Edit markdown'));
      await tester.pumpAndSettle();

      await tester.tap(findAction('Bold'));
      await tester.pumpAndSettle();

      expect(find.byType(MarkdownToolbar), findsOneWidget);
      expect(store.noteById('n1')!.content, contains('****'));
      await flushTimers(tester);
    });

    testWidgets('markdown source styles syntax without changing its text', (
      tester,
    ) async {
      final controller = MarkdownEditingController(
        text: '# Heading\nSome **bold** and `code`',
      );
      addTearDown(controller.dispose);
      late BuildContext buildContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              buildContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final root = controller.buildTextSpan(
        context: buildContext,
        style: const TextStyle(fontSize: 14),
        withComposing: false,
      );
      final spans = root.children!.cast<TextSpan>();
      expect(spans.map((span) => span.text).join(), controller.text);
      expect(
        spans.any(
          (span) =>
              span.text?.contains('Heading') == true &&
              span.style?.fontWeight == FontWeight.w700,
        ),
        isTrue,
      );
      expect(
        spans.any(
          (span) =>
              span.text == 'bold' && span.style?.fontWeight == FontWeight.w700,
        ),
        isTrue,
      );
      expect(
        spans.any(
          (span) =>
              span.text == 'code' && span.style?.fontFamily == 'monospace',
        ),
        isTrue,
      );
    });

    testWidgets('typing in a fresh editor creates the note; closing keeps it', (
      tester,
    ) async {
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: null)));
      await tester.enterText(
        find.widgetWithText(TextField, 'Note'),
        'hello world',
      );
      await tester.pump();

      final visible = store.notesFor(ViewSelection.notes, '').others;
      expect(visible, hasLength(1));
      expect(visible.single.content, 'hello world');
      await flushTimers(tester);
      expect(api.notes[visible.single.id]!.content, 'hello world');
    });

    testWidgets('labels can be set on a note before it has any content', (
      tester,
    ) async {
      await store.load();
      store.createLabel('Work');
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: null)));
      await tester.pumpAndSettle();

      // Filing a note is often the first thing you do, so the button is live
      // on an empty note, no typing required first.
      final labels = find.widgetWithIcon(AppIconButton, Icons.label_outline);
      expect(
        tester.widget<AppIconButton>(labels).onPressed,
        isNotNull,
        reason: 'the Labels button must never be greyed out on a new note',
      );

      await tester.tap(labels);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work'));
      await tester.pump();

      final draft = store.notesFor(ViewSelection.notes, '').others.single;
      expect(draft.labelIds, hasLength(1));
      await flushTimers(tester);
    });

    testWidgets('a note started in a label view is filed under it', (
      tester,
    ) async {
      await store.load();
      final label = store.createLabel('Recipes');
      await tester.pumpWidget(
        harness(store, EditorScreen(noteId: null, labelIds: {label.id})),
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Note'),
        'Pancakes',
      );
      await tester.pump();

      final note = store.notesFor(ViewSelection.notes, '').others.single;
      expect(note.labelIds, {label.id});
      await flushTimers(tester);
      // ...and the label survives the trip to the server, which for a draft
      // happens on the create request, not a later patch.
      expect(api.notes[note.id]!.labelIds, {label.id});
    });

    testWidgets('untouched new editor leaves no note behind', (tester) async {
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: null)));
      await tester.pumpWidget(harness(store, const SizedBox())); // close
      await flushTimers(tester);
      expect(store.notesFor(ViewSelection.notes, '').others, isEmpty);
      expect(api.notes, isEmpty);
    });

    testWidgets('empty retained notes keep Archive and Delete enabled', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        reminderAt: DateTime(2030),
        collaborators: const [UserRef(id: 'u2', name: 'Ada')],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      // The menu drops a row whose action is null, so the row being there is
      // the same statement as it being enabled.
      await tester.tap(findAction('Note actions'));
      await tester.pumpAndSettle();
      expect(find.text('Archive'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
    });

    testWidgets('find, copy and archive head the note menu', (tester) async {
      api.notes['n1'] = serverNote('n1', title: 'Archive me');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      // The bar keeps only pin and the menu, so opening a note stays cheap.
      for (final action in ['Find in note', 'Copy to clipboard', 'Archive']) {
        expect(findAction(action), findsNothing);
      }
      expect(findAction('Collaborators'), findsNothing);

      await tester.tap(findAction('Note actions'));
      await tester.pumpAndSettle();
      final rows = ['Find', 'Copy', 'Archive'];
      for (final row in rows) {
        expect(find.text(row), findsOneWidget);
      }
      // Above the rarer management actions.
      expect(
        tester.getCenter(find.text('Archive')).dy,
        lessThan(tester.getCenter(find.text('Duplicate')).dy),
      );
    });

    testWidgets('turning a note into a checklist cross-fades the body', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', title: 'Shopping', content: 'milk');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      await tester.tap(findAction('Note actions'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Checklist'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Checklist'));
      // The conversion waits for the menu to close first.
      for (var i = 0; i < 30; i++) {
        if (find.byType(AnimatedChecklist).evaluate().isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 50));
      // The text field is still fading out under the new row.
      expect(find.widgetWithText(TextField, 'milk'), findsNWidgets(2));
      expect(find.byType(AnimatedChecklist), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedChecklist), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AnimatedChecklist),
          matching: find.widgetWithText(TextField, 'milk'),
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextField, 'milk'), findsOneWidget);
    });

    testWidgets('find-in-note cross-fades the bar instead of swapping it', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', title: 'Findable', content: 'body');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      // Mid-swap both sets of controls are on screen, one fading for the
      // other; once it settles only the new set is left.
      await tester.tap(findAction('Note actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find'));
      for (var i = 0; i < 60; i++) {
        if (findAction('Close search').evaluate().isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 16));
      expect(findAction('Close search'), findsOneWidget);
      expect(findAction('Note actions'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(findAction('Note actions'), findsNothing);

      await tester.tap(findAction('Close search'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(findAction('Close search'), findsOneWidget);
      expect(findAction('Note actions'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(findAction('Close search'), findsNothing);
      expect(find.widgetWithText(TextField, 'Find in note'), findsNothing);
    });

    /// Find-in-note has to take the caret and give it back. Both halves were
    /// broken: `autofocus` only claims focus when nothing else in the scope
    /// holds it, so opening search from inside the note typed the query into
    /// the note, and closing it left that field focused with the soft keyboard
    /// still up.
    testWidgets('find-in-note takes the caret, and gives it back on close', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', title: 'Findable', content: 'body');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      bool noteFieldHasFocus() => tester
          .widgetList<EditableText>(find.byType(EditableText))
          .any(
            (field) =>
                field.controller.text == 'body' && field.focusNode.hasFocus,
          );
      int focusedFieldCount() => tester
          .widgetList<EditableText>(find.byType(EditableText))
          .where((field) => field.focusNode.hasFocus)
          .length;

      await tester.tap(find.text('body'));
      await tester.pumpAndSettle();
      expect(noteFieldHasFocus(), isTrue);

      await openFind(tester);
      // The query goes to the search box, not into the note.
      expect(noteFieldHasFocus(), isFalse);
      expect(focusedFieldCount(), 1);

      await tester.tap(findAction('Close search'));
      await tester.pumpAndSettle();
      expect(focusedFieldCount(), 0);
    });

    testWidgets('Move to column is only offered from the board editor', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'Board card', content: 'body');
      api.stages['todo'] = const Stage(
        id: 'todo',
        name: 'Todo',
        workspaceId: 'w-default',
        position: 1024,
      );
      await store.load();

      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();
      await tester.tap(findAction('Note actions'));
      await tester.pumpAndSettle();
      expect(find.text('Move to column'), findsNothing);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        harness(store, const EditorScreen(noteId: 'n1', openedFromBoard: true)),
      );
      await tester.pumpAndSettle();
      await tester.tap(findAction('Note actions'));
      await tester.pumpAndSettle();
      expect(find.text('Move to column'), findsOneWidget);
    });

    testWidgets('checklist editor: typing suggestions from history add items', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', kind: NoteKind.checklist);
      api.history = {
        'n1': ['Milk', 'Almond milk', 'Eggs'],
      };
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      // Focusing the new-item field surfaces this note's history right away.
      await tester.tap(find.widgetWithText(TextField, 'List item'));
      await tester.pump();
      expect(find.text('Milk'), findsOneWidget);
      expect(find.text('Eggs'), findsOneWidget);
      final suggestions = tester.widget<ListView>(
        find.byKey(const Key('checklist-suggestions')),
      );
      expect(suggestions.primary, isFalse);
      expect(suggestions.controller, isNotNull);

      // Typing materializes a real row on the first keystroke and hands focus
      // to it; its popup keeps narrowing the suggestions.
      await tester.enterText(
        find.widgetWithText(TextField, 'List item'),
        'alm',
      );
      await tester.pumpAndSettle();
      expect(store.noteById('n1')!.items.map((i) => i.text), ['alm']);
      expect(find.text('Almond milk'), findsOneWidget);
      expect(find.text('Eggs'), findsNothing);

      // Tapping a suggestion fills the row it was typed on.
      await tester.tap(find.text('Almond milk'));
      await tester.pump();
      final note = store.noteById('n1')!;
      expect(note.items.single.text, 'Almond milk');
      expect(note.isChecklist, isTrue);
      await flushTimers(tester);
    });

    testWidgets('a new checklist never suggests from other notes', (
      tester,
    ) async {
      // Another note has rich history; a brand-new checklist must not see it.
      api.notes['other'] = serverNote('other', kind: NoteKind.checklist);
      api.history = {
        'other': ['Milk', 'Eggs'],
      };
      await store.load();
      await tester.pumpWidget(
        harness(
          store,
          const EditorScreen(noteId: null, kind: NoteKind.checklist),
        ),
      );
      await tester.pump();

      // New-item field is focused; no foreign suggestions appear.
      expect(find.text('Milk'), findsNothing);
      await tester.enterText(find.widgetWithText(TextField, 'List item'), 'mi');
      await tester.pump();
      expect(find.text('Milk'), findsNothing);
      await flushTimers(tester);
    });

    testWidgets(
      'fast per-keystroke typing lands on a single item, not one per char',
      (tester) async {
        // The add field materializes a real row on the first keystroke and
        // hands focus to it a couple of frames later; a fast typist's next
        // keys can still hit the (cleared) add field before then. They must
        // append to that row, never spawn a new item per character.
        api.notes['n1'] = serverNote('n1', kind: NoteKind.checklist);
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(TextField, 'List item'));
        await tester.pump();

        // One char per single frame, outrunning the focus handoff.
        for (final ch in 'Milk'.split('')) {
          final focused = tester
              .widgetList<EditableText>(find.byType(EditableText))
              .firstWhere((e) => e.focusNode.hasFocus);
          tester.testTextInput.enterText(focused.controller.text + ch);
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(store.noteById('n1')!.items.map((i) => i.text), ['Milk']);
        await flushTimers(tester);
      },
    );

    testWidgets(
      'machine-speed typing into the add row lands on a single item',
      (tester) async {
        // Injected input (simctl-style, and a fast enough human on iOS) puts
        // every keystroke in before a single frame is built: the row spawned
        // by the first character does not exist in `items` yet, and each
        // report carries the whole accumulated value rather than the one
        // character that leaked back into the cleared add field.
        api.notes['n1'] = serverNote('n1', kind: NoteKind.checklist);
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(TextField, 'List item'));
        await tester.pump();

        const word = 'Pancake flour';
        for (var i = 1; i <= word.length; i++) {
          tester.testTextInput.updateEditingValue(
            TextEditingValue(
              text: word.substring(0, i),
              selection: TextSelection.collapsed(offset: i),
            ),
          );
        }
        // Not a single frame in between: the whole word arrives first.
        await tester.pumpAndSettle();

        expect(store.noteById('n1')!.items.map((i) => i.text), [word]);
        await flushTimers(tester);
      },
    );

    testWidgets('an IME batch of several characters adds one item', (
      tester,
    ) async {
      // Soft keyboards commit a whole composed word in one edit. The first
      // one materializes the row; the next one arrives accumulated, before
      // focus has moved off the add field.
      api.notes['n1'] = serverNote('n1', kind: NoteKind.checklist);
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      await tester.tap(find.widgetWithText(TextField, 'List item'));
      await tester.pump();

      tester.testTextInput.enterText('Pancake');
      await tester.idle();
      tester.testTextInput.enterText('Pancake flour');
      await tester.pumpAndSettle();

      expect(store.noteById('n1')!.items.map((i) => i.text), ['Pancake flour']);
      await flushTimers(tester);
    });

    testWidgets('materializing an item never moves the field being typed in', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', kind: NoteKind.checklist);
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      final composer = find.byKey(const ValueKey('__new__'));
      await tester.tap(find.widgetWithText(TextField, 'List item'));
      await tester.pumpAndSettle();
      final restingTop = tester.getRect(composer).top;

      tester.testTextInput.enterText('M');
      await tester.pump();

      // The item exists, but it is drawn by the composer, not by a row of its
      // own that would have to animate in and take the caret over.
      final itemId = store.noteById('n1')!.items.single.id;
      expect(find.byKey(ValueKey('checklist-entrance-$itemId')), findsNothing);
      expect(tester.getRect(composer).top, restingTop);
      expect(
        find.descendant(
          of: find.byType(AnimatedChecklist),
          matching: find.byType(TextField),
        ),
        findsOneWidget,
      );

      // Nor does the delayed store notification start one afterwards.
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(ValueKey('checklist-entrance-$itemId')), findsNothing);
      expect(tester.getRect(composer).top, restingTop);
      expect(store.noteById('n1')!.items.single.text, 'M');
      await flushTimers(tester);
    });

    testWidgets('typing and hovering rebuild only what changed', (
      tester,
    ) async {
      // A keystroke used to setState both the checklist and the editor, and a
      // hover setState the checklist, so every row (each a TextField with its
      // own gesture, focus and ink machinery) was rebuilt. On a 30-item list
      // that was ~2700 widgets per character, which is what made writing one
      // feel laggy. Only the field being typed in, the suggestion popup, and
      // the hover wrappers should rebuild now.
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: [
          for (var i = 0; i < 30; i++)
            ChecklistItem(id: 'i$i', text: 'item $i'),
        ],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      Future<int> rebuildsDuring(Future<void> Function() action) async {
        var count = 0;
        final printer = debugPrint;
        debugPrint = (String? message, {int? wrapWidth}) => count++;
        debugPrintRebuildDirtyWidgets = true;
        await action();
        debugPrintRebuildDirtyWidgets = false;
        debugPrint = printer;
        return count;
      }

      final row = find.widgetWithText(TextField, 'item 0');
      await tester.tap(row);
      await tester.pumpAndSettle();

      final typing = await rebuildsDuring(() async {
        await tester.enterText(row, 'item 0!');
        await tester.pump();
      });
      expect(store.noteById('n1')!.items.first.text, 'item 0!');

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      final hovering = await rebuildsDuring(() async {
        for (var i = 1; i < 6; i++) {
          await mouse.moveTo(tester.getCenter(find.byType(TextField).at(i)));
          await tester.pump();
        }
      });

      // Measured at ~40 and ~660; the bounds are loose enough to absorb
      // Flutter's own internals shifting, tight enough that reintroducing a
      // list-wide setState (thousands) fails.
      expect(typing, lessThan(300));
      expect(hovering, lessThan(2000));
      await flushTimers(tester);
    });

    testWidgets('only the checklist row being edited gets a subtle tint', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: const [
          ChecklistItem(id: 'first', text: 'Milk'),
          ChecklistItem(id: 'second', text: 'Eggs'),
        ],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();

      // The tint the row is heading for: it fades in over a few frames, and
      // what matters here is which row is being tinted at all.
      Color? rowColor(String id) {
        final box = tester.widget<AnimatedContainer>(
          find.byKey(ValueKey('checklist-row-background-$id')),
        );
        return (box.decoration as BoxDecoration?)?.color;
      }

      expect(rowColor('first'), isNull);
      expect(rowColor('second'), isNull);

      await tester.tap(find.widgetWithText(TextField, 'Eggs'));
      await tester.pump();

      final scheme = Theme.of(
        tester.element(find.widgetWithText(TextField, 'Eggs')),
      ).colorScheme;
      expect(rowColor('first'), isNull);
      expect(rowColor('second'), scheme.primary.withValues(alpha: 0.035));

      await tester.tap(find.widgetWithText(TextField, 'Milk'));
      await tester.pump();

      expect(rowColor('first'), scheme.primary.withValues(alpha: 0.035));
      expect(rowColor('second'), isNull);
      await flushTimers(tester);
    });

    testWidgets('a word is written into one field from start to finish', (
      tester,
    ) async {
      // Materializing an item used to hand the caret from the add field to
      // the row it had just spawned, mid-word. That tore down the platform's
      // text input connection between two keystrokes, and every client raced
      // it differently: some reported the next character as a replacement,
      // some attached the new field with an empty value, and characters (or
      // whole words) went missing on iOS. Nothing is handed over any more.
      api.notes['n1'] = serverNote('n1', kind: NoteKind.checklist);
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      final field = find.descendant(
        of: find.byType(AnimatedChecklist),
        matching: find.byType(EditableText),
      );
      await tester.tap(find.widgetWithText(TextField, 'List item'));
      await tester.pump();
      final editor = tester.state<EditableTextState>(field);

      for (final value in ['I', "I'", "I'd"]) {
        tester.testTextInput.enterText(value);
        await tester.pump();
        // Same field, same controller, same focus: there is no window for a
        // client to race.
        expect(field, findsOneWidget);
        expect(tester.state<EditableTextState>(field), same(editor));
        expect(editor.widget.controller.text, value);
        expect(editor.widget.focusNode.hasFocus, isTrue);
        expect(store.noteById('n1')!.items.single.text, value);
      }
      await flushTimers(tester);
    });

    testWidgets(
      'empty new checklist row can dismiss its keyboard with the close button',
      (tester) async {
        api.notes['n1'] = serverNote('n1', kind: NoteKind.checklist);
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump();

        final addField = find.widgetWithText(TextField, 'List item');
        await tester.tap(addField);
        await tester.pump();

        final addEditable = tester.widget<EditableText>(
          find.descendant(of: addField, matching: find.byType(EditableText)),
        );
        expect(addEditable.focusNode.hasFocus, isTrue);

        await tester.tap(find.byKey(const Key('checklist-new-row-close')));
        await tester.pump();

        expect(addEditable.focusNode.hasFocus, isFalse);
        await flushTimers(tester);
      },
    );

    testWidgets(
      'desktop checklist checkbox stays with the first line when text wraps',
      (tester) async {
        const longItem =
            'This is a very long checklist item that wraps onto several '
            'visible lines even inside the wider desktop editor, and keeps '
            'going long enough that wrapping is guaranteed at its modal width';
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          items: const [
            ChecklistItem(id: 'short', text: 'Single line'),
            ChecklistItem(id: 'long', text: longItem),
          ],
        );
        await store.load();
        // Desktop resolves to a compact density, and InputDecorator spends half
        // of that adjustment off its top padding: it used to lift the text ~4px
        // clear of the controls while every row measurement still looked right,
        // so the controls have to be checked against the text, not the row.
        await tester.pumpWidget(
          harness(
            store,
            Theme(
              data: ThemeData(visualDensity: VisualDensity.compact),
              child: const EditorScreen(noteId: 'n1', modal: true),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        Finder rowOf(String id) =>
            find.byKey(ValueKey('checklist-row-background-$id'));
        Rect textOf(String id) => tester.getRect(
          find.descendant(of: rowOf(id), matching: find.byType(EditableText)),
        );
        double controlOf(String id, Finder control) => tester
            .getCenter(find.descendant(of: rowOf(id), matching: control))
            .dy;

        expect(tester.getSize(rowOf('short')).height, closeTo(48, 1));
        expect(tester.getSize(rowOf('long')).height, greaterThan(48));
        for (final control in {
          'checkbox': find.byType(Checkbox),
          'drag handle': find.byIcon(Icons.drag_indicator),
          'remove button': find.byIcon(Icons.close),
        }.entries) {
          // One line, so the text box's own centre is that line's centre.
          expect(
            controlOf('short', control.value),
            closeTo(textOf('short').center.dy, 1),
            reason: control.key,
          );
          // The wrapped row holds that same offset into its first line; the
          // extra lines only grow below it.
          expect(
            controlOf('long', control.value) - textOf('long').top,
            closeTo(controlOf('short', control.value) - textOf('short').top, 1),
            reason: '${control.key}, wrapped',
          );
        }
        await flushTimers(tester);
      },
    );

    testWidgets(
      'an empty IME reset cannot erase the first word during focus handoff',
      (tester) async {
        api.notes['n1'] = serverNote('n1', kind: NoteKind.checklist);
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(TextField, 'List item'));
        tester.testTextInput.enterText('Pancake');
        await tester.pump();
        await tester.pump();

        tester.testTextInput.updateEditingValue(TextEditingValue.empty);
        await tester.pump();

        expect(store.noteById('n1')!.items.single.text, 'Pancake');
        final focused = tester
            .widgetList<EditableText>(find.byType(EditableText))
            .singleWhere((field) => field.focusNode.hasFocus);
        expect(focused.controller.text, 'Pancake');
        await flushTimers(tester);
      },
    );

    testWidgets(
      'backspace on an empty row focuses the previous one with a collapsed '
      'caret at the end (no select-all)',
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          items: [
            const ChecklistItem(id: 'a', text: 'Milk'),
            const ChecklistItem(id: 'b', text: ''),
          ],
        );
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final rows = find.descendant(
          of: find.byType(AnimatedChecklist),
          matching: find.byType(TextField),
        );
        await tester.tap(rows.at(1)); // the empty row
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pumpAndSettle();

        expect(store.noteById('n1')!.items.map((i) => i.text), ['Milk']);
        final milk = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextField, 'Milk'),
            matching: find.byType(EditableText),
          ),
        );
        expect(milk.controller.selection.isCollapsed, isTrue);
        expect(milk.controller.selection.baseOffset, 4);
        await flushTimers(tester);
      },
    );

    testWidgets(
      'an empty row goes away on backspace even when the keypress never '
      'arrives as a key event',
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          items: [
            const ChecklistItem(id: 'a', text: 'Milk'),
            const ChecklistItem(id: 'b', text: ''),
          ],
        );
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final rows = find.descendant(
          of: find.byType(AnimatedChecklist),
          matching: find.byType(TextField),
        );
        await tester.tap(rows.at(1)); // the empty row
        await tester.pump();

        // Soft keyboards (and the browser's text input) report nothing at all
        // when backspace lands in a field that is already empty, so an empty
        // row holds a zero-width space for the keypress to delete, which
        // reaches us as an ordinary edit down to the empty string.
        //
        // It is parked once the row has been written in and emptied again,
        // not on focus: a marker sitting in a row the caret has just landed
        // in is what stops iOS capitalizing the first letter typed into it.
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'x',
            selection: TextSelection.collapsed(offset: 1),
          ),
        );
        await tester.pumpAndSettle();
        tester.testTextInput.updateEditingValue(TextEditingValue.empty);
        // The marker waits for the keyboard to go quiet before it goes in.
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        final focused = tester
            .widgetList<EditableText>(find.byType(EditableText))
            .singleWhere((field) => field.focusNode.hasFocus);
        expect(focused.controller.text, '\u200b');
        tester.testTextInput.updateEditingValue(TextEditingValue.empty);
        await tester.pumpAndSettle();

        expect(store.noteById('n1')!.items.map((i) => i.text), ['Milk']);
        final milk = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextField, 'Milk'),
            matching: find.byType(EditableText),
          ),
        );
        expect(milk.focusNode.hasFocus, isTrue);
        expect(milk.controller.selection.baseOffset, 4);
        await flushTimers(tester);
      },
    );

    testWidgets(
      'the row above takes the caret within the keypress, before any rebuild',
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          items: [
            const ChecklistItem(id: 'a', text: 'Milk'),
            const ChecklistItem(id: 'b', text: ''),
          ],
        );
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final rows = find.descendant(
          of: find.byType(AnimatedChecklist),
          matching: find.byType(TextField),
        );
        await tester.tap(rows.at(1)); // the empty row
        await tester.pump();

        EditableText milk() => tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextField, 'Milk'),
            matching: find.byType(EditableText),
          ),
        );
        expect(milk().focusNode.hasFocus, isFalse);

        // Arm the marker the way a person does: write in the row, then take
        // it back out. It is deliberately not parked on focus (see above).
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'x',
            selection: TextSelection.collapsed(offset: 1),
          ),
        );
        await tester.pumpAndSettle();
        tester.testTextInput.updateEditingValue(TextEditingValue.empty);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        tester.testTextInput.updateEditingValue(TextEditingValue.empty);
        // No frame is pumped here on purpose. A browser only keeps the
        // on-screen keyboard up for a focus move made inside the keypress that
        // asked for it, so waiting for the rebuild would land the caret in a
        // field the keyboard has already abandoned.
        await tester.idle();
        expect(milk().focusNode.hasFocus, isTrue);

        await tester.pumpAndSettle();
        expect(store.noteById('n1')!.items.map((i) => i.text), ['Milk']);
        await flushTimers(tester);
      },
    );

    testWidgets(
      'an empty checked row hands the caret to the checked row above it',
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          items: [
            const ChecklistItem(id: 'a', text: 'Milk'),
            const ChecklistItem(id: 'b', text: 'Eggs', done: true),
            const ChecklistItem(id: 'c', text: '', done: true),
          ],
        );
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump(const Duration(milliseconds: 100));

        // Checked rows sit in their own section, folded away on open.
        await tester.tap(find.text('2 checked items'));
        await tester.pumpAndSettle();

        // Once unfolded, the last field on screen is the empty checked one.
        final rows = find.descendant(
          of: find.byType(AnimatedChecklist),
          matching: find.byType(TextField),
        );
        await tester.tap(rows.last);
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pumpAndSettle();

        expect(store.noteById('n1')!.items.map((i) => i.text), [
          'Milk',
          'Eggs',
        ]);
        final eggs = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextField, 'Eggs'),
            matching: find.byType(EditableText),
          ),
        );
        expect(eggs.focusNode.hasFocus, isTrue);
        expect(eggs.controller.selection.baseOffset, 4);
        await flushTimers(tester);
      },
    );

    testWidgets(
      'the marker never reaches the note: typing in an empty row stores '
      'exactly what was typed',
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          items: [const ChecklistItem(id: 'a', text: '')],
        );
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final row = find
            .descendant(
              of: find.byType(AnimatedChecklist),
              matching: find.byType(TextField),
            )
            .first;
        await tester.tap(row);
        await tester.pump();

        // A real keyboard appends to what the field already holds, marker
        // included. It has to come back off before the text goes anywhere.
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: '\u200bEggs',
            selection: TextSelection.collapsed(offset: 5),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(store.noteById('n1')!.items.single.text, 'Eggs');
        await flushTimers(tester);
      },
    );

    testWidgets(
      'checking an item moves it into the checked section, folded until asked '
      'for',
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          items: [
            const ChecklistItem(id: 'a', text: 'Apples'),
            const ChecklistItem(id: 'b', text: 'Bananas'),
          ],
        );
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('checked item'), findsNothing);
        await tester.tap(find.byType(Checkbox).first);
        await tester.pump(const Duration(milliseconds: 300)); // glide animation
        await tester.pump(const Duration(milliseconds: 300));

        // Item is done and has moved into the checked section, which is
        // folded: the header counts it, the row itself is gone from the list.
        expect(
          store.noteById('n1')!.items.firstWhere((i) => i.id == 'a').done,
          isTrue,
        );
        expect(find.text('1 checked item'), findsOneWidget);
        expect(find.text('Apples'), findsNothing);

        // Unfolding the section brings it back, struck through.
        await tester.tap(find.text('1 checked item'));
        await tester.pumpAndSettle();
        expect(find.text('Apples'), findsOneWidget);
        await flushTimers(tester);
      },
    );

    testWidgets('drag handle reorders checklist items', (tester) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: [
          const ChecklistItem(id: 'a', text: 'Apples'),
          const ChecklistItem(id: 'b', text: 'Bananas'),
          const ChecklistItem(id: 'c', text: 'Carrots'),
        ],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      // Let rows measure their real heights first.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      // Drag the first row's handle well past the next two rows, pumping
      // between moves like a real browser does, so mid-gesture rebuilds
      // (which once canceled the drag) are exercised.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.drag_indicator).first),
      );
      for (var step = 0; step < 8; step++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 300));

      final order = [for (final i in store.noteById('n1')!.items) i.id];
      expect(order.first, isNot('a'));
      expect(order.toSet(), {'a', 'b', 'c'});
      await flushTimers(tester);
    });

    testWidgets(
      'typing in an existing row pops suggestions; tap replaces text',
      (tester) async {
        api.history = {
          'n1': ['Chocolate', 'Chips'],
        };
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          items: [const ChecklistItem(id: 'a', text: 'Apples')],
        );
        await store.load();
        await tester.pumpWidget(
          harness(store, const EditorScreen(noteId: 'n1')),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // No popup on mere focus of an existing row...
        final row = find.widgetWithText(TextField, 'Apples');
        await tester.tap(row);
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Chocolate'), findsNothing);

        // ...but typing opens it, with matches from history.
        await tester.enterText(row, 'ch');
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Chocolate'), findsOneWidget);
        expect(find.text('Chips'), findsOneWidget);

        await tester.tap(find.text('Chips'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(store.noteById('n1')!.items.single.text, 'Chips');
        await flushTimers(tester);
      },
    );

    testWidgets('a checked-off item is offered back as a suggestion', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: [const ChecklistItem(id: 'a', text: 'Milk')],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump(const Duration(milliseconds: 50));

      // Check it off, it stays on the list, struck through, and remembered.
      await tester.tap(find.byType(Checkbox).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.history), findsNothing);

      // Focusing the new-item row now suggests the checked item back, so it
      // can be re-added, this is what was broken (checked items stayed on
      // the list and so were wrongly excluded from their own suggestions).
      await tester.tap(find.widgetWithText(TextField, 'List item'));
      await tester.pump();
      expect(find.byIcon(Icons.history), findsOneWidget);
      await flushTimers(tester);
    });

    testWidgets('a re-added item lands where it was written', (tester) async {
      api.history = {
        'n1': ['Milk'],
      };
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: const [
          ChecklistItem(id: 'a', text: 'Milk', done: true),
          ChecklistItem(id: 'b', text: 'Bread'),
          ChecklistItem(id: 'c', text: 'Eggs'),
        ],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump(const Duration(milliseconds: 50));

      // Write it again at the bottom of the list, and pick it out of history.
      await tester.tap(find.widgetWithText(TextField, 'List item'));
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('checklist-suggestions')),
          matching: find.text('Milk'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      // It comes back to the row it was written on, not to the place it was
      // checked off in, which on a long list is nowhere near the caret.
      final items = store.noteById('n1')!.items;
      expect(items.map((i) => i.text), ['Bread', 'Eggs', 'Milk']);
      expect(items.last.done, isFalse);
      await flushTimers(tester);
    });

    testWidgets('undo and redo walk the editor history', (tester) async {
      api.notes['n1'] = serverNote('n1', title: 'T', content: 'hello');
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump(const Duration(milliseconds: 50));

      await tester.enterText(
        find.widgetWithText(TextField, 'hello'),
        'hello world',
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(store.noteById('n1')!.content, 'hello world');

      await tester.tap(find.byIcon(Icons.undo));
      await tester.pump(const Duration(milliseconds: 50));
      expect(store.noteById('n1')!.content, 'hello');

      await tester.tap(find.byIcon(Icons.redo));
      await tester.pump(const Duration(milliseconds: 50));
      expect(store.noteById('n1')!.content, 'hello world');
      await flushTimers(tester);
    });

    testWidgets('undo reverts a checkbox toggle as its own step', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: [const ChecklistItem(id: 'a', text: 'Apples')],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byType(Checkbox).first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(store.noteById('n1')!.items.single.done, isTrue);

      await tester.tap(find.byIcon(Icons.undo));
      await tester.pump(const Duration(milliseconds: 300));
      expect(store.noteById('n1')!.items.single.done, isFalse);
      await flushTimers(tester);
    });

    testWidgets('find-in-note reports match count', (tester) async {
      api.notes['n1'] = serverNote(
        'n1',
        title: 'q',
        content: 'cat dog cat CAT',
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();
      await openFind(tester);
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, 'Find in note'),
        'cat',
      );
      await tester.pump();
      expect(find.text('3 found'), findsOneWidget);
      await flushTimers(tester);
    });

    testWidgets('reminder time picker follows the 12/24-hour setting', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', title: 'q', content: 'body');
      await store.load();
      final settings = SettingsStore(api: api)..setUse24hTime(true);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: store),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: const MaterialApp(
            home: Scaffold(body: EditorScreen(noteId: 'n1')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The clock is reached from inside the one reminder surface: quick
      // options, then the custom date and time.
      Future<void> openTheClock() async {
        await tester.tap(find.byIcon(Icons.notification_add_outlined));
        await tester.pumpAndSettle();
        const toggle = ValueKey('custom-reminder-toggle');
        await tester.ensureVisible(find.byKey(toggle));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(toggle));
        await tester.pumpAndSettle();
        const clock = ValueKey('custom-reminder-time');
        await tester.ensureVisible(find.byKey(clock));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(clock));
        await tester.pumpAndSettle();
      }

      // 24h setting: the dial shows no AM/PM period selector, regardless of
      // the ambient MediaQuery (which defaults to 12h in tests).
      await openTheClock();
      expect(find.text('Remind me at'), findsOneWidget);
      expect(find.text('AM'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // Flipping to 12h brings the AM/PM selector back.
      settings.setUse24hTime(false);
      await openTheClock();
      expect(find.text('AM'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });

    testWidgets(
      'the widget Add item row opens the note ready to type a new item',
      (tester) async {
        api.notes['n1'] = serverNote(
          'n1',
          kind: NoteKind.checklist,
          items: [const ChecklistItem(id: 'a', text: 'Milk')],
        );
        await store.load();
        await tester.pumpWidget(
          harness(
            store,
            const EditorScreen(noteId: 'n1', addChecklistItem: true),
          ),
        );
        await tester.pump();

        final addField = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextField, 'List item'),
            matching: find.byType(EditableText),
          ),
        );
        expect(addField.focusNode.hasFocus, isTrue);
        await flushTimers(tester);
      },
    );

    testWidgets('ticking the last item celebrates the finished list', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: [
          const ChecklistItem(id: 'a', text: 'Milk', done: true),
          const ChecklistItem(id: 'b', text: 'Eggs'),
        ],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      // A finished list that merely arrives finished never celebrates: only
      // the tick that finishes it does.
      expect(find.byType(AllDoneBurst), findsNothing);

      await tester.tap(find.byType(Checkbox).first); // the pending 'Eggs'
      await tester.pump();
      expect(find.byType(AllDoneBurst), findsOneWidget);

      // And it clears itself up afterwards.
      await tester.pump(Motion.celebration);
      await tester.pumpAndSettle();
      expect(find.byType(AllDoneBurst), findsNothing);
      await flushTimers(tester);
    });

    testWidgets('ticking an item with others still pending does not', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: [
          const ChecklistItem(id: 'a', text: 'Milk'),
          const ChecklistItem(id: 'b', text: 'Eggs'),
        ],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();
      expect(find.byType(AllDoneBurst), findsNothing);
      await flushTimers(tester);
    });

    testWidgets('unticking never celebrates, ticking it back again does', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        kind: NoteKind.checklist,
        items: [const ChecklistItem(id: 'a', text: 'Milk', done: true)],
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pump();

      // Checked items are folded away behind their header on open.
      await tester.tap(find.text('1 checked item'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(find.byType(AllDoneBurst), findsNothing);

      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(find.byType(AllDoneBurst), findsOneWidget);
      await tester.pump(Motion.celebration);
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });
  });

  group('MarkdownToolbar', () {
    Future<TextEditingController> pumpToolbar(
      WidgetTester tester,
      String text,
      TextSelection selection,
    ) async {
      final controller = TextEditingController(text: text)
        ..selection = selection;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MarkdownToolbar(controller: controller)),
        ),
      );
      return controller;
    }

    testWidgets('wraps the current selection in bold markers', (tester) async {
      final controller = await pumpToolbar(
        tester,
        'make me bold',
        const TextSelection(baseOffset: 8, extentOffset: 12),
      );
      await tester.tap(findAction('Bold'));
      await tester.pump();
      expect(controller.text, 'make me **bold**');
      // The wrapped word stays selected so it can be re-styled.
      expect(controller.selection.textInside(controller.text), 'bold');
      controller.dispose();
    });

    testWidgets('drops markers at the caret when nothing is selected', (
      tester,
    ) async {
      final controller = await pumpToolbar(
        tester,
        'x',
        const TextSelection.collapsed(offset: 1),
      );
      await tester.tap(findAction('Italic'));
      await tester.pump();
      expect(controller.text, 'x__');
      // Caret parked between the markers.
      expect(controller.selection.baseOffset, 2);
      controller.dispose();
    });

    testWidgets('sets and re-levels the heading on the caret line', (
      tester,
    ) async {
      final controller = await pumpToolbar(
        tester,
        'Groceries',
        const TextSelection.collapsed(offset: 3),
      );
      await tester.tap(findAction('Heading 2'));
      await tester.pump();
      expect(controller.text, '## Groceries');
      // Re-leveling replaces the marker instead of stacking it.
      await tester.tap(findAction('Heading 1'));
      await tester.pump();
      expect(controller.text, '# Groceries');
      controller.dispose();
    });

    testWidgets('inserts a link with the url placeholder selected', (
      tester,
    ) async {
      final controller = await pumpToolbar(
        tester,
        'see Flutter',
        const TextSelection(baseOffset: 4, extentOffset: 11),
      );
      await tester.tap(findAction('Link'));
      await tester.pump();
      expect(controller.text, 'see [Flutter](url)');
      expect(controller.selection.textInside(controller.text), 'url');
      controller.dispose();
    });
  });

  group('home screen layout', () {
    testWidgets('wide, the button beside the bar still holds every kind', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      expect(find.byTooltip('New drawing'), findsNothing);
      expect(find.byTooltip('New counter or habit'), findsNothing);

      // The bar has a "New note" button of its own; this is the corner one.
      await tester.tap(
        find.descendant(
          of: find.byType(NewNoteFabs),
          matching: find.byTooltip('New note'),
        ),
      );
      await tester.pumpAndSettle();
      Finder inMenu(String kind) => find
          .descendant(of: find.byType(NewNoteFabs), matching: find.text(kind))
          .hitTestable();
      for (final kind in [
        'Audio',
        'Tracker',
        'Drawing',
        'Markdown',
        'Checklist',
        'Note',
      ]) {
        expect(inMenu(kind), findsOneWidget, reason: kind);
      }
      await flushTimers(tester);
    });

    testWidgets('on a phone, with no bar, the button holds every kind', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.tap(findAction('New note'));
      await tester.pumpAndSettle();
      for (final kind in ['Note', 'Checklist', 'Markdown', 'Drawing']) {
        expect(
          find
              .descendant(
                of: find.byType(NewNoteFabs),
                matching: find.text(kind),
              )
              .hitTestable(),
          findsOneWidget,
          reason: kind,
        );
      }
      await flushTimers(tester);
    });

    testWidgets('phone users can reach and read a failed sync change', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'My note');
      await store.load();
      api.notes.remove('n1');
      store.setColor('n1', 'teal');
      await tester.pump();
      expect(store.syncStatus, SyncStatus.failed);

      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();
      final homeSemantics = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      homeSemantics.dispose();
      await tester.tap(findAction('Account, 1 change needs attention'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 change needs attention'));
      await tester.pumpAndSettle();
      expect(find.text('Sync status'), findsOneWidget);
      expect(find.text('My note'), findsWidgets);
      expect(find.text('Retry'), findsOneWidget);
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
      await flushTimers(tester);
    });

    testWidgets('a conflict compares both versions and keeps the chosen one', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'Original');
      await store.load();
      final original = api.notes['n1']!;
      api.notes['n1'] = original.copyWith(
        title: 'Other device',
        updatedAt: original.updatedAt.add(const Duration(seconds: 1)),
      );
      store.updateNoteContent('n1', title: 'My edit');
      await tester.pump(const Duration(milliseconds: 500));
      expect(store.syncIssues.single.isConflict, isTrue);

      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();
      await tester.tap(findAction('Account, 1 change needs attention'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 change needs attention'));
      await tester.pumpAndSettle();
      expect(find.text('Copy edit'), findsOneWidget);
      await tester.tap(find.text('Compare and choose'));
      await tester.pumpAndSettle();
      expect(find.textContaining('My edit'), findsWidgets);
      expect(find.textContaining('Other device'), findsWidgets);
      await tester.tap(find.text('Keep the other'));
      await tester.pumpAndSettle();
      expect(store.syncIssues, isEmpty);
      expect(store.noteById('n1')!.title, 'Other device');
      await flushTimers(tester);
    });

    testWidgets('desktop grid stays still when its notes fit in the viewport', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'Short note');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(scrollView.physics, isNull);

      final scrollable = Scrollable.of(tester.element(find.text('Short note')));
      expect(scrollable.position.maxScrollExtent, 0);
      await flushTimers(tester);
    });

    testWidgets('switching views starts the new view at the top', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      for (var i = 0; i < 60; i++) {
        api.notes['n$i'] = serverNote('n$i', title: 'Note $i');
        api.notes['a$i'] = serverNote('a$i', title: 'Old $i', archived: true);
      }
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      final grid = find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      );
      ScrollPosition position() =>
          tester.state<ScrollableState>(grid.first).position;
      position().jumpTo(1200);
      await tester.pump();
      expect(position().pixels, 1200);

      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Old '), findsWidgets);
      expect(position().pixels, 0);
      await flushTimers(tester);
    });

    testWidgets('selects multiple masonry notes and applies a label', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'First note');
      api.notes['n2'] = serverNote('n2', title: 'Second note');
      api.labels['l1'] = const Label(id: 'l1', name: 'work');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      expect(findAction('Select notes'), findsNothing);
      await tester.longPress(find.text('First note'));
      // Settle: the selection bar's actions drop in from above, so they only
      // sit under the taps below once that entrance has landed.
      await tester.pumpAndSettle();
      expect(findSelectionCount(1), findsOneWidget);
      expect(findAction('Archive selected notes'), findsOneWidget);

      await tester.tap(find.text('Second note'));
      await tester.pump();
      expect(findSelectionCount(2), findsOneWidget);

      await tester.tap(findAction('Pin selected notes'));
      await tester.pump();
      expect(store.noteById('n1')!.pinned, isTrue);
      expect(store.noteById('n2')!.pinned, isTrue);

      await tester.tap(findAction('Change selected note colors'));
      await tester.pumpAndSettle();
      await tester.tap(findAction('Red'));
      await tester.pump();
      expect(store.noteById('n1')!.color, 'red');
      expect(store.noteById('n2')!.color, 'red');
      await tester.tapAt(const Offset(8, 80));
      await tester.pumpAndSettle();

      await tester.tap(findAction('More selected-note actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(find.text('Share 2 notes'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'sam@example.test');
      await tester.tap(find.widgetWithText(FilledButton, 'Share'));
      await tester.pumpAndSettle();
      expect(store.noteById('n1')!.collaborators.single.name, 'sam');
      expect(store.noteById('n2')!.collaborators.single.name, 'sam');
      // The toast it raised rises over the pill rather than covering it.
      expect(
        tester
            .getRect(
              find
                  .descendant(
                    of: find.byType(SnackBar),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .bottom,
        lessThan(tester.getRect(find.byType(SelectionPill)).top),
      );

      await tester.tap(findAction('Add label to selected notes'));
      await tester.pumpAndSettle();
      expect(find.text('Add label to 2 notes'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'work'));
      await tester.pump();
      expect(store.noteById('n1')!.labelIds, contains('l1'));
      expect(store.noteById('n2')!.labelIds, contains('l1'));

      await tester.tapAt(const Offset(8, 80));
      await tester.pumpAndSettle();
      await tester.tap(findAction('Archive selected notes'));
      await tester.pump();
      expect(store.noteById('n1')!.archived, isTrue);
      expect(store.noteById('n2')!.archived, isTrue);
      // Let the selection bar's exit play out.
      await tester.pumpAndSettle();
      expect(findAction('Cancel selection'), findsNothing);
      await flushTimers(tester);
    });

    testWidgets(
      'dragging selected masonry cards onto a label applies it to both',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        api.notes['n1'] = serverNote(
          'n1',
          title: 'First note',
          workspaceId: 'w-default',
        );
        api.notes['n2'] = serverNote(
          'n2',
          title: 'Second note',
          workspaceId: 'w-default',
        );
        api.labels['l1'] = const Label(id: 'l1', name: 'work');
        await store.load();
        await tester.pumpWidget(homeApp(store));
        await tester.pumpAndSettle();

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.text('First note')),
        );
        await tester.pumpAndSettle();
        Finder badgeFor(String title) => find.descendant(
          of: find.ancestor(
            of: find.text(title),
            matching: find.byType(NoteTile),
          ),
          matching: findAction('Select note'),
        );
        await tester.tap(badgeFor('First note'));
        await tester.pumpAndSettle();
        expect(findSelectionCount(1), findsOneWidget);
        // A card left out shows its badge under the pointer.
        await mouse.moveTo(tester.getCenter(find.text('Second note')));
        await tester.pumpAndSettle();
        await tester.tap(badgeFor('Second note'));
        await tester.pumpAndSettle();
        expect(findSelectionCount(2), findsOneWidget);

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('First note')),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.moveBy(const Offset(-24, 0));
        await tester.pump();
        expect(find.text('Move 2 cards'), findsOneWidget);
        await gesture.moveTo(tester.getCenter(find.text('work')));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        expect(store.noteById('n1')!.labelIds, contains('l1'));
        expect(store.noteById('n2')!.labelIds, contains('l1'));
        await flushTimers(tester);
      },
    );

    testWidgets(
      'dragging the selection onto Archive leaves selection mode',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        api.notes['n1'] = serverNote('n1', title: 'First note');
        api.notes['n2'] = serverNote('n2', title: 'Second note');
        await store.load();
        await tester.pumpWidget(homeApp(store));
        await tester.pumpAndSettle();

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(
          location: tester.getCenter(find.text('First note')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.ancestor(
              of: find.text('First note'),
              matching: find.byType(NoteTile),
            ),
            matching: findAction('Select note'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Second note'));
        await tester.pumpAndSettle();
        expect(findSelectionCount(2), findsOneWidget);

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('First note')),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.moveBy(const Offset(-24, 0));
        await tester.pump();
        // The sidebar's Archive, not the selection pill's caption.
        await gesture.moveTo(
          tester.getCenter(
            find.descendant(
              of: find.byType(AppSidebar),
              matching: find.text('Archive'),
            ),
          ),
        );
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        expect(store.noteById('n1')!.archived, isTrue);
        expect(store.noteById('n2')!.archived, isTrue);
        expect(findAction('Cancel selection'), findsNothing);
        await flushTimers(tester);
      },
    );

    testWidgets('deselecting the last note leaves selection mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'First note');
      api.notes['n2'] = serverNote('n2', title: 'Second note');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('First note'));
      await tester.pump();
      await tester.tap(find.text('Second note'));
      await tester.pump();
      expect(findSelectionCount(2), findsOneWidget);

      // Tapping the selected notes again empties the selection, which is what
      // takes the screen back out of the mode, no Cancel needed.
      await tester.tap(find.text('Second note'));
      await tester.pump();
      expect(findSelectionCount(1), findsOneWidget);
      await tester.pumpAndSettle();
      await tester.tap(find.text('First note'));
      await tester.pump();

      // The bar retracts rather than vanishing: mid-exit its controls are
      // still on screen, and the browsing bar takes over once they leave.
      await tester.pump(const Duration(milliseconds: 60));
      expect(findAction('Cancel selection'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(findAction('Cancel selection'), findsNothing);
      expect(findSelectionCount(), findsNothing);
      await flushTimers(tester);
    });

    testWidgets('select all morphs its icon rather than swapping it', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'First note');
      api.notes['n2'] = serverNote('n2', title: 'Second note');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('First note'));
      await tester.pumpAndSettle();
      await tester.tap(findAction('Select all'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byIcon(Icons.select_all), findsOneWidget);
      expect(find.byIcon(Icons.deselect_outlined), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.select_all), findsNothing);
      expect(findAction('Deselect all'), findsOneWidget);
      await flushTimers(tester);
    });

    testWidgets('the view title rolls upward rather than cross-fading', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      Finder barTitle(String text) => find.descendant(
        of: find.byType(HomeTopBar),
        matching: find.text(text),
      );
      final from = tester.widget<Text>(
        find.descendant(
          of: find.byType(HomeTopBar),
          matching: find.byWidgetPredicate(
            (w) => w is Text && w.key is ValueKey,
          ),
        ),
      );
      final rest = tester.getCenter(barTitle(from.data!)).dy;

      await tester.tap(find.text('Archive').first);
      await tester.pump();

      // Sample the whole roll: the old title only ever rises off its line,
      // the new one only ever rises onto it, so they never cross.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        if (barTitle(from.data!).evaluate().isNotEmpty) {
          expect(
            tester.getCenter(barTitle(from.data!)).dy,
            lessThanOrEqualTo(rest),
          );
        }
        expect(
          tester.getCenter(barTitle('Archive')).dy,
          greaterThanOrEqualTo(rest),
        );
      }
      await tester.pumpAndSettle();
      expect(barTitle(from.data!), findsNothing);
      expect(tester.getCenter(barTitle('Archive')).dy, rest);
      await flushTimers(tester);
    });

    testWidgets('a phone copies the selected notes from the selection menu', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'First note', content: 'One');
      api.notes['n2'] = serverNote('n2', title: 'Second note', content: 'Two');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = call.arguments['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await tester.longPress(find.text('First note'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second note'));
      await tester.pumpAndSettle();
      await tester.tap(findAction('More selected-note actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy to clipboard'));
      await tester.pumpAndSettle();

      expect(copied, 'First note\n\nOne\n\nSecond note\n\nTwo');
      expect(find.text('2 notes copied'), findsOneWidget);
      await flushTimers(tester);
    });

    testWidgets('a phone moves the selected notes to another workspace', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'First note', content: 'One');
      api.notes['n2'] = serverNote('n2', title: 'Second note', content: 'Two');
      await store.load();
      store.createWorkspace('Other workspace');
      final other = store.activeWorkspaceId;
      store.setActiveWorkspace('w-default');
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('First note'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second note'));
      await tester.pumpAndSettle();
      await tester.tap(findAction('More selected-note actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to workspace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other workspace'));
      await tester.pumpAndSettle();

      expect(store.noteById('n1')!.workspaceId, other);
      expect(store.noteById('n2')!.workspaceId, other);
      expect(findAction('More selected-note actions'), findsNothing);
      await flushTimers(tester);
    });

    testWidgets('a wide window opens selection pickers over their button', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'First note');
      api.notes['n2'] = serverNote('n2', title: 'Second note');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('First note'));
      await tester.pumpAndSettle();
      final button = tester.getRect(findAction('Change selected note colors'));
      await tester.tap(findAction('Change selected note colors'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      final picker = tester.getRect(
        find
            .ancestor(
              of: find.text('Background'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(picker.bottom, lessThanOrEqualTo(button.top));
      expect(picker.left, lessThanOrEqualTo(button.center.dx));
      expect(picker.right, greaterThanOrEqualTo(button.center.dx));
      await tester.tapAt(const Offset(8, 80));
      await tester.pumpAndSettle();

      // The "more" menu's forms hang over its button too.
      final more = tester.getRect(findAction('More selected-note actions'));
      await tester.tap(findAction('More selected-note actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      final share = tester.getRect(
        find
            .ancestor(
              of: find.text('Share 1 note'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(share.bottom, lessThanOrEqualTo(more.top));
      await tester.tapAt(const Offset(8, 80));
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });

    testWidgets('Escape leaves selection mode', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'First note');
      api.notes['n2'] = serverNote('n2', title: 'Second note');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('First note'));
      await tester.pump();
      await tester.tap(find.text('Second note'));
      await tester.pump();
      expect(findSelectionCount(2), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(findAction('Cancel selection'), findsNothing);
      expect(findSelectionCount(), findsNothing);

      // With nothing selected, Escape goes back to being the search's.
      await tester.enterText(find.byType(TextField).first, 'First');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('First'), findsNothing);
      await flushTimers(tester);
    });

    testWidgets('sort control uses the themed top-bar icon color', (
      tester,
    ) async {
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pump();

      final sortButton = find.byWidgetPredicate(
        (widget) =>
            widget is PopupMenuButton<SortMode> && widget.tooltip == 'Sort by',
      );
      final popup = tester.widget<PopupMenuButton<SortMode>>(sortButton);
      final theme = Theme.of(tester.element(sortButton));
      final scheme = theme.colorScheme;

      expect(popup.iconColor, scheme.onSurfaceVariant);
      expect(popup.popUpAnimationStyle, Motion.menu);
      expect(
        theme.popupMenuTheme.menuPadding,
        const EdgeInsets.symmetric(vertical: 4),
      );
      final shape = theme.popupMenuTheme.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(kMenuRadius));
    });

    testWidgets('wide layout adds space above the top bar and quick add', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pump();

      final topBar = tester.getRect(find.byType(HomeTopBar));
      final quickAdd = tester.getRect(find.byType(QuickAddBar));
      expect(topBar.top, 6);
      expect(quickAdd.top - topBar.bottom, greaterThanOrEqualTo(32));
    });

    testWidgets(
      'note FABs stay out of the Scaffold slot so snackbars hug the bottom',
      (tester) async {
        await store.load();
        await tester.pumpWidget(homeApp(store));
        await tester.pump();

        // The tall note-creation FAB column must not sit in the Scaffold's
        // floatingActionButton slot: a floating SnackBar is laid out *above*
        // that slot, which used to shove notifications into the middle of the
        // screen. The FABs live in the body instead.
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(scaffold.floatingActionButton, isNull);
        expect(find.byIcon(Icons.add), findsWidgets); // FABs still rendered

        showAppSnack('saved');
        await tester.pump(); // build the snackbar
        await tester.pump(const Duration(milliseconds: 750)); // finish entrance

        final appHeight = tester.getSize(find.byType(MaterialApp)).height;
        final snackBottom = tester.getRect(find.byType(SnackBar)).bottom;
        expect(
          appHeight - snackBottom,
          lessThan(60),
          reason: 'snackbar should hug the bottom, not float above the FABs',
        );

        scaffoldMessengerKey.currentState!.clearSnackBars();
        await flushTimers(tester);
      },
    );

    testWidgets('notifications with actions still expire automatically', (
      tester,
    ) async {
      await store.load();
      await tester.pumpWidget(homeApp(store));

      showAppSnack('Note moved to Trash', actionLabel: 'Undo', onAction: () {});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final snack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snack.persist, isFalse);

      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('top-bar theme action cycles system, light, and dark', (
      tester,
    ) async {
      await store.load();
      await tester.pumpWidget(homeApp(store));

      expect(findAction('Theme: Auto, tap to change'), findsOneWidget);
      await tester.tap(findAction('Theme: Auto, tap to change'));
      await tester.pump();
      expect(findAction('Theme: Light, tap to change'), findsOneWidget);

      await tester.tap(findAction('Theme: Light, tap to change'));
      await tester.pump();
      expect(findAction('Theme: Dark, tap to change'), findsOneWidget);

      await tester.tap(findAction('Theme: Dark, tap to change'));
      await tester.pump();
      expect(findAction('Theme: Auto, tap to change'), findsOneWidget);
      await flushTimers(tester);
    });

    testWidgets('top bar and FABs respect device safe-area insets', (
      tester,
    ) async {
      // iPhone-style insets: 50px status bar/notch, 34px home indicator
      // (physical px at the test binding's 3.0 device pixel ratio).
      tester.view.padding = const FakeViewPadding(top: 150, bottom: 102);
      tester.view.viewPadding = const FakeViewPadding(top: 150, bottom: 102);
      addTearDown(tester.view.reset);

      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pump();

      // The top bar's content starts below the notch…
      final menuTop = tester.getTopLeft(find.byIcon(Icons.menu)).dy;
      expect(
        menuTop,
        greaterThanOrEqualTo(50),
        reason: 'top bar must sit below the status-bar inset',
      );

      // …and the note FABs sit above the home indicator.
      final appHeight = tester.getSize(find.byType(MaterialApp)).height;
      final fabBottom = tester.getRect(find.byIcon(Icons.add).last).bottom;
      expect(
        appHeight - fabBottom,
        greaterThanOrEqualTo(34),
        reason: 'FABs must stay above the home-indicator inset',
      );
    });

    testWidgets('phone width collapses the top bar into one search pill', (
      tester,
    ) async {
      // iPhone-sized logical viewport (402x874).
      tester.view.physicalSize = const Size(1206, 2622);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pump();

      // Branding, sort, and search filters leave the idle bar (drawer /
      // avatar menu and focused search carry them).
      expect(find.text('Skippy'), findsNothing);
      expect(find.byIcon(Icons.swap_vert), findsNothing);
      expect(find.byIcon(Icons.menu), findsOneWidget);
      expect(find.byIcon(Icons.tune), findsNothing);
      expect(find.byType(CircleAvatar), findsOneWidget);

      // Focusing the field collapses the trailing avatar into search mode,
      // even before anything is typed. Settle first: the
      // two control sets cross-fade, so the outgoing icons linger a few
      // frames.
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.tune), findsOneWidget);
      expect(find.byType(CircleAvatar), findsNothing);

      // Typing then shows the clear button.
      await tester.enterText(find.byType(TextField).first, 'milk');
      await tester.pump();
      expect(find.byIcon(Icons.close), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();

      // Dropping focus brings the avatar back and hides search controls.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.tune), findsNothing);

      // Sort now lives in the avatar menu, opening a bottom sheet.
      await tester.tap(find.byType(CircleAvatar).first);
      await tester.pumpAndSettle();
      expect(find.text('Sort by'), findsOneWidget);
      await tester.tap(find.text('Sort by'));
      await tester.pumpAndSettle();
      expect(find.text('Recently edited'), findsOneWidget);
      await tester.tap(find.text('Recently edited'));
      await tester.pumpAndSettle();
      expect(store.sortMode, SortMode.edited);

      // The pill's menu button opens the drawer (via the scaffold key, the
      // old Scaffold.of(context) lookup threw above the Scaffold).
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsOneWidget);
    });

    testWidgets('the wide bar names the open view and bounds search', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      final title = find.descendant(
        of: find.byType(HomeTopBar),
        matching: find.text(store.activeCollection!.name),
      );
      expect(title, findsOneWidget);

      // The pill is the nearest animated box around the search glyph.
      final pill = tester.getRect(
        find
            .ancestor(
              of: find.byIcon(Icons.search),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(pill.width, lessThanOrEqualTo(560));
      expect(pill.left, greaterThan(tester.getRect(title).right));
      expect(
        pill.right,
        lessThan(tester.getRect(find.byIcon(Icons.settings_outlined)).left),
      );
    });

    testWidgets('a phone\'s selection actions drop in from above the bar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'First note');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('First note'));
      await tester.pump();
      final bar = tester.getRect(find.byType(HomeTopBar));
      final entering = tester.getRect(findAction('Archive selected notes'));
      expect(
        entering.center.dy,
        lessThan(bar.top),
        reason: 'the actions start above the bar and fall into it',
      );

      await tester.pumpAndSettle();
      final landed = tester.getRect(findAction('Archive selected notes'));
      expect(bar.contains(landed.center), isTrue);
      expect(find.byType(SelectionPill), findsNothing);
    });

    testWidgets('a wide window floats the selection over the notes', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'First note');
      api.notes['n2'] = serverNote('n2', title: 'Second note');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('First note'));
      await tester.pump(const Duration(milliseconds: 16));
      final rising = tester.getRect(find.byType(SelectionPill));
      await tester.pumpAndSettle();
      final landed = tester.getRect(find.byType(SelectionPill));
      expect(rising.top, greaterThan(landed.top), reason: 'it rises');
      expect(landed.bottom, greaterThan(400), reason: 'at the bottom');

      // The top bar keeps searching.
      expect(findAction('Cancel selection'), findsOneWidget);
      expect(find.byType(TextField), findsWidgets);

      // The count chip is select all, then deselect all.
      await tester.tap(find.text(' of 2'));
      await tester.pumpAndSettle();
      expect(findSelectionCount(2), findsOneWidget);
      await tester.tap(find.text(' of 2'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectionPill), findsNothing);
    });
  });

  group('sidebar selection', () {
    Future<void> pumpSidebar(WidgetTester tester, ViewSelection initial) async {
      var selection = initial;
      final settings = SettingsStore(api: store.api);
      addTearDown(settings.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: store),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            home: Scaffold(
              body: Row(
                children: [
                  StatefulBuilder(
                    builder: (context, setState) => AppSidebar(
                      isOpen: true,
                      selection: selection,
                      onSelect: (next) => setState(() => selection = next),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder washes() => find.descendant(
      of: find.byType(AppSidebar),
      matching: find.byType(AnimatedPositioned),
    );

    Rect rowOf(WidgetTester tester, String name) => tester.getRect(
      find.ancestor(of: find.text(name), matching: find.byType(InkWell)),
    );

    testWidgets('the sidebar runs the full height of the window', (
      tester,
    ) async {
      await pumpSidebar(tester, ViewSelection.reminders);
      final screen = tester.getSize(find.byType(Scaffold));
      final sidebar = tester.getRect(find.byType(AppSidebar));
      expect(sidebar.top, 0);
      expect(sidebar.height, screen.height);
    });

    testWidgets('within a section the wash slides to the new row', (
      tester,
    ) async {
      await pumpSidebar(tester, ViewSelection.reminders);
      expect(washes(), findsOneWidget);
      final from = tester.getRect(washes()).top;

      await tester.tap(find.text('Trash'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final midway = tester.getRect(washes()).top;

      await tester.pumpAndSettle();
      final to = tester.getRect(washes()).top;
      expect(to, closeTo(rowOf(tester, 'Trash').top, 1));
      expect(midway, greaterThan(from));
      expect(midway, lessThan(to));
    });

    testWidgets('a wash never jumps into another section', (tester) async {
      store.createLabel('Work');
      await pumpSidebar(tester, ViewSelection.trash);
      final trash = tester.getRect(washes()).top;

      await tester.tap(find.text('Work'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      // Library's wash stays on Trash while it fades; the label section's
      // own wash is already on Work.
      final tops = [
        for (final element in washes().evaluate())
          tester.getRect(find.byWidget(element.widget)).top,
      ];
      expect(tops, contains(closeTo(trash, 1)));
      expect(tops, contains(closeTo(rowOf(tester, 'Work').top, 1)));
    });
  });

  group('theme switching', () {
    testWidgets('the sidebar changes colour in step with the app', (
      tester,
    ) async {
      var mode = ThemeMode.light;
      late StateSetter setMode;
      final settings = SettingsStore(api: store.api);
      addTearDown(settings.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: store),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: StatefulBuilder(
            builder: (context, setState) {
              setMode = setState;
              return MaterialApp(
                theme: buildTheme(Brightness.light),
                darkTheme: buildTheme(Brightness.dark),
                themeMode: mode,
                home: Scaffold(
                  body: AppSidebar(
                    isOpen: true,
                    selection: ViewSelection.notes,
                    onSelect: (_) {},
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      setMode(() => mode = ThemeMode.dark);
      await tester.pump();
      // Mid cross-fade: MaterialApp lerps the theme itself, so anything that
      // *also* animates its own colour is chasing a moving target and lands
      // late. The rail must paint exactly what the theme says, right now.
      await tester.pump(const Duration(milliseconds: 100));

      final scheme = Theme.of(
        tester.element(find.byType(AppSidebar)),
      ).colorScheme;
      final decoration =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(AppSidebar),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect(decoration.color, scheme.surface);
      // The trailing seam is painted from the same live scheme.
      expect((decoration.border! as Border).right.color, hairlineColor(scheme));
    });
  });

  group('semantic search', () {
    // A home harness whose SettingsStore reports semantic search as available,
    // so the ✨ toggle appears and the meaning-ranked path is reachable.
    Widget semanticHome(NotesStore store) {
      final settings = SettingsStore(api: store.api)
        ..semanticSearchCapable = true;
      addTearDown(settings.dispose);
      return MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: store),
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider(
            create: (_) => AuthStore(api: ApiClient(baseUrl: 'http://unused')),
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          scaffoldMessengerKey: scaffoldMessengerKey,
          home: const HomeScreen(),
        ),
      );
    }

    testWidgets('shows a loading skeleton until ranked results arrive', (
      tester,
    ) async {
      // Wide surface: clear of the known _TopBar overflow at 800px.
      tester.view.physicalSize = const Size(2400, 1800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      api.notes['a'] = serverNote('a', title: 'milk and bread');
      await store.load();
      await tester.pumpWidget(semanticHome(store));
      await tester.pump();
      expect(find.byType(NotesSkeleton), findsNothing); // idle: real notes

      // Turn semantic search on with a query in the box.
      await tester.enterText(find.byType(TextField).first, 'milk');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.auto_awesome));
      await tester.pump(); // busy is set synchronously on schedule

      // Loading is visible immediately: skeleton in the body, spinner in the
      // bar, before the debounce/fetch even runs.
      expect(find.byType(NotesSkeleton), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      // Debounce (350ms) + fetch resolve: results replace the skeleton.
      await tester.pumpAndSettle();
      expect(find.byType(NotesSkeleton), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('milk and bread'), findsOneWidget);
      expect(api.log, contains('semanticSearch:milk'));
    });
  });

  group('new note from outside the app', () {
    Future<ValueNotifier<LaunchNoteKind?>> pumpHome(
      WidgetTester tester, {
      LaunchNoteKind? pending,
      bool load = true,
    }) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final request = ValueNotifier<LaunchNoteKind?>(pending);
      addTearDown(request.dispose);
      if (load) {
        await store.load();
      }
      await tester.pumpWidget(homeApp(store, newNoteRequest: request));
      await tester.pump();
      return request;
    }

    testWidgets('a request that came before the screen opens on start', (
      tester,
    ) async {
      final request = await pumpHome(tester, pending: LaunchNoteKind.checklist);
      await tester.pumpAndSettle();

      expect(
        tester.widget<EditorScreen>(find.byType(EditorScreen)).kind,
        NoteKind.checklist,
      );
      expect(request.value, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });

    testWidgets('a request while running starts the default kind', (
      tester,
    ) async {
      final request = await pumpHome(tester);
      expect(find.byType(EditorScreen), findsNothing);

      request.value = LaunchNoteKind.preferred;
      await tester.pumpAndSettle();

      expect(
        tester.widget<EditorScreen>(find.byType(EditorScreen)).kind,
        NoteKind.text,
      );
      expect(request.value, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });

    testWidgets('waits for the first load before opening', (tester) async {
      final request = await pumpHome(
        tester,
        pending: LaunchNoteKind.checklist,
        load: false,
      );
      await tester.pump();
      expect(find.byType(EditorScreen), findsNothing);
      expect(request.value, LaunchNoteKind.checklist);

      await store.load();
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditorScreen>(find.byType(EditorScreen)).kind,
        NoteKind.checklist,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });
  });

  group('keyboard shortcuts', () {
    // 1200px: comfortably in the wide layout (quick add + modal editor), and
    // clear of the known _TopBar overflow at the default 800px test surface.
    Future<void> pumpHome(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pump();
    }

    bool editingText() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorStateOfType<EditableTextState>() !=
        null;

    testWidgets('n, l and m open the matching editor kind from idle', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsOneWidget);
      final title = tester.widget<EditableText>(
        find.descendant(
          of: find.widgetWithText(TextField, 'Title'),
          matching: find.byType(EditableText),
        ),
      );
      expect(title.focusNode.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape); // dismiss modal
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsNothing);

      // Focus returns to the page after the modal closes, so the next
      // shortcut works without clicking anywhere first.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedChecklist), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // The toolbar waits for the body; a new note opens on its title.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditorScreen>(find.byType(EditorScreen)).kind,
        NoteKind.markdown,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });

    testWidgets('n and the composer start the default note kind', (
      tester,
    ) async {
      final settings = SettingsStore(api: store.api)
        ..setDefaultNoteKind(NoteKind.checklist);
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await store.load();
      await tester.pumpWidget(homeApp(store, settings: settings));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditorScreen>(find.byType(EditorScreen)).kind,
        NoteKind.checklist,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // The bar opens as a checklist and offers a text note instead.
      expect(find.byTooltip('New checklist'), findsNothing);
      expect(find.byTooltip('New note'), findsWidgets);
      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedChecklist), findsOneWidget);
      await flushTimers(tester);
    });

    testWidgets('the note dialog fills the window and back', (tester) async {
      await pumpHome(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.pumpAndSettle();
      double width() => tester.getSize(find.byType(EditorScreen)).width;
      final floating = width();

      await tester.tap(find.byIcon(Icons.open_in_full));
      await tester.pumpAndSettle();
      expect(width(), greaterThan(floating));
      expect(
        tester.getSize(find.byType(EditorScreen)).height,
        greaterThan(700),
      );

      await tester.tap(find.byIcon(Icons.close_fullscreen));
      await tester.pumpAndSettle();
      expect(width(), floating);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await flushTimers(tester);
    });

    testWidgets('letters typed into the quick add stay in the field', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.tap(find.text('Take a note…'));
      await tester.pumpAndSettle();
      expect(editingText(), isTrue);

      // The reported bug: pressing "n" while composing opened a new-note
      // modal instead of typing an "n".
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.pump();
      expect(find.byType(EditorScreen), findsNothing);
      expect(find.text('Close'), findsOneWidget); // composer still open

      // Escape stays the quick add's own shortcut: save and collapse.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Close'), findsNothing);
      expect(find.byType(EditorScreen), findsNothing);
      await flushTimers(tester);
    });

    testWidgets('/ focuses search; keys there type instead of firing', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
      await tester.pump();
      expect(editingText(), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pump();
      expect(find.byType(EditorScreen), findsNothing);

      // Escape clears the query and hands focus back to the page.
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('zzz'), findsNothing);
      expect(editingText(), isFalse);
      await flushTimers(tester);
    });

    testWidgets('? opens the shortcut cheat sheet', (tester) async {
      await pumpHome(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.slash, character: '?');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
      await tester.pumpAndSettle();
      expect(find.text('Keyboard shortcuts'), findsOneWidget);
      expect(find.text('New checklist'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Keyboard shortcuts'), findsNothing);
    });

    testWidgets('Ctrl+G opens collection settings', (tester) async {
      await pumpHome(tester);

      expect(find.text('Collection settings'), findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.text('Collection settings'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });
  });

  group('NoteHistoryScreen', () {
    Widget historyHarness(NotesStore store) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: store),
          ChangeNotifierProvider(create: (_) => SettingsStore(api: store.api)),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => NoteHistoryScreen.open(context, 'n1'),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('lists versions, marks current, and restores', (tester) async {
      api.notes['n1'] = serverNote('n1', title: 'Plan', content: 'v3 body');
      api.versions['n1'] = [
        NoteVersion(
          id: 'v2',
          noteId: 'n1',
          title: 'Plan',
          content: 'v2 body',
          createdAt: DateTime(2026, 7, 15, 9),
        ),
        NoteVersion(
          id: 'v1',
          noteId: 'n1',
          title: 'Plan',
          content: 'v1 body',
          createdAt: DateTime(2026, 7, 14, 8),
        ),
      ];
      await store.load();
      await tester.pumpWidget(historyHarness(store));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // Current state sits on top; both past versions are listed with a
      // Restore action each (the current card has none).
      expect(find.text('Current'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Restore'), findsNWidgets(2));

      // Each card shows what it changed: its own line added, the previous
      // version's removed. The oldest has nothing to compare with.
      expect(find.text('v3 body'), findsOneWidget);
      expect(find.text('v2 body'), findsNWidgets(2));
      expect(find.text('v1 body'), findsNWidgets(2));
      expect(find.text('+'), findsNWidgets(2));
      expect(find.text('−'), findsNWidgets(2));

      // The oldest version's full text starts on the card's margin.
      expect(
        tester.getTopLeft(find.text('v1 body').last).dx,
        tester.getTopLeft(find.textContaining('14 Jul')).dx,
      );

      await tester.tap(find.text('Full version'));
      await tester.pumpAndSettle();
      expect(find.text('v2 body'), findsOneWidget);
      expect(find.text('v1 body'), findsOneWidget);
      expect(find.text('+'), findsNothing);

      // Restoring the oldest asks for confirmation, then rolls content back.
      await tester.tap(find.widgetWithText(TextButton, 'Restore').last);
      await tester.pumpAndSettle();
      expect(find.text('Restore this version?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
      await tester.pumpAndSettle();

      expect(api.log, contains('restoreVersion:n1:v1'));
      expect(store.noteById('n1')!.content, 'v1 body');
    });

    testWidgets('shows an empty state when there is no history', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', title: 'Fresh');
      api.versions['n1'] = const [];
      await store.load();
      await tester.pumpWidget(historyHarness(store));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Current'), findsOneWidget);
      expect(find.textContaining('No earlier versions yet'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Restore'), findsNothing);
    });
  });

  group('smart views', () {
    testWidgets(
      'a saved view filters the grid and narrows further as you type',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        api.notes['n1'] = serverNote(
          'n1',
          title: 'Pinned report',
          pinned: true,
        );
        api.notes['n2'] = serverNote(
          'n2',
          title: 'Pinned recipe',
          pinned: true,
        );
        api.notes['n3'] = serverNote('n3', title: 'Loose thought');
        await store.load();

        final settings = SettingsStore(api: api);
        addTearDown(settings.dispose);
        await settings.load();
        store.addSavedView(name: 'Pinned only', query: 'is:pinned');

        await tester.pumpWidget(homeApp(store, settings: settings));
        await tester.pumpAndSettle();
        expect(find.text('Loose thought'), findsOneWidget);

        await tester.tap(find.text('Pinned only'));
        await tester.pumpAndSettle();
        expect(find.text('Pinned report'), findsOneWidget);
        expect(find.text('Pinned recipe'), findsOneWidget);
        expect(find.text('Loose thought'), findsNothing);

        // Typing narrows the smart view instead of replacing it: 'recipe' is
        // ANDed with the saved is:pinned rather than searching everything.
        await tester.enterText(find.byType(TextField).first, 'recipe');
        await tester.pumpAndSettle();
        expect(find.text('Pinned recipe'), findsOneWidget);
        expect(find.text('Pinned report'), findsNothing);
        store.createWorkspace('Other workspace');
        await tester.pumpAndSettle();
        expect(find.text('Pinned only'), findsNothing);
        store.setActiveWorkspace('w-default');
        await tester.pumpAndSettle();
        expect(find.text('Pinned only'), findsWidgets);
        await flushTimers(tester);
      },
    );

    testWidgets('the filter sheet stays open and cycles a filter three ways', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'Pinned report', pinned: true);
      api.notes['n2'] = serverNote(
        'n2',
        title: 'Pinned list',
        pinned: true,
        kind: NoteKind.checklist,
        items: const [ChecklistItem(id: 'i1', text: 'Milk')],
      );
      api.notes['n3'] = serverNote('n3', title: 'Loose thought');
      await store.load();
      await tester.pumpWidget(homeApp(store));
      await tester.pumpAndSettle();

      await tester.tap(findAction('Search filters'));
      await tester.pumpAndSettle();

      Finder chip(String token) => find.widgetWithText(InkWell, token);
      bool selected(String token) => tester
          .widget<Semantics>(
            find
                .ancestor(
                  of: find.text(token),
                  matching: find.byWidgetPredicate(
                    (w) => w is Semantics && w.properties.selected != null,
                  ),
                )
                .first,
          )
          .properties
          .selected!;

      await tester.tap(chip('is:pinned'));
      await tester.pumpAndSettle();
      // The sheet is still up, so a second filter takes one tap, not a
      // reopen, and the chip shows what is already applied.
      expect(chip('is:open'), findsOneWidget);
      expect(selected('is:pinned'), isTrue);

      await tester.tap(chip('is:open'));
      await tester.pumpAndSettle();
      expect(selected('is:open'), isTrue);

      final field = find.byType(TextField).first;
      expect(
        tester.widget<TextField>(field).controller!.text,
        'is:pinned is:open',
      );

      // Tapping an applied filter turns it into an exclusion, and the chip
      // rewrites itself to the operator that says so.
      await tester.tap(chip('is:pinned'));
      await tester.pumpAndSettle();
      expect(selected('isnot:pinned'), isTrue);
      expect(
        tester.widget<TextField>(field).controller!.text,
        'isnot:pinned is:open',
      );

      // One more tap takes it back out entirely.
      await tester.tap(chip('isnot:pinned'));
      await tester.pumpAndSettle();
      expect(selected('is:pinned'), isFalse);
      expect(tester.widget<TextField>(field).controller!.text, 'is:open');

      // Close the sheet and the grid reflects what was built.
      await tester.tapAt(const Offset(600, 20));
      await tester.pumpAndSettle();
      expect(find.text('Pinned list'), findsOneWidget);
      expect(find.text('Pinned report'), findsNothing);
      expect(find.text('Loose thought'), findsNothing);
      await flushTimers(tester);
    });
  });

  group('semantic ranking with filters', () {
    /// A home harness whose settings report semantic search available and
    /// meaning-ranking on, the configuration that used to drop the filters.
    Widget semanticHomeApp(NotesStore store, SettingsStore settings) =>
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: store),
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(
              create: (_) =>
                  AuthStore(api: ApiClient(baseUrl: 'http://unused')),
            ),
          ],
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            scaffoldMessengerKey: scaffoldMessengerKey,
            home: const HomeScreen(),
          ),
        );

    testWidgets('a ranked result set is still narrowed by the filters', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      api.notes['n1'] = serverNote('n1', title: 'Wifi password', pinned: true);
      api.notes['n2'] = serverNote('n2', title: 'Router manual');
      // The server ranks both as relevant to the words; only one is pinned.
      api.semanticIds = ['n1', 'n2'];
      await store.load();

      final settings = SettingsStore(api: api)..semanticSearchCapable = true;
      addTearDown(settings.dispose);
      await settings.load();
      settings.setSemanticRanking(true);

      await tester.pumpWidget(semanticHomeApp(store, settings));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'internet access');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      // Ranking alone: both come back, including the one whose title shares no
      // word with the query. That is the point of meaning-ranking.
      expect(find.text('Wifi password'), findsOneWidget);
      expect(find.text('Router manual'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField).first,
        'internet access is:pinned',
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      // The filter applies on top of the ranking rather than being dropped,
      // and the words are NOT re-applied as a substring test (which would have
      // thrown out 'Wifi password' too).
      expect(find.text('Wifi password'), findsOneWidget);
      expect(find.text('Router manual'), findsNothing);
      // Only the words reach the embedder; the operator is not a search phrase.
      expect(api.semanticQueries.last, 'internet access');
      await flushTimers(tester);
    });
  });

  group('sidebar drag-and-drop', () {
    // A plain Draggable<String> stands in for a grid tile mid-drag; the
    // masonry carries the note id exactly this way.
    Widget dragHarness(
      NotesStore store, {
      Set<String> selectedNoteIds = const {},
    }) => harness(
      store,
      Row(
        children: [
          AppSidebar(
            isOpen: true,
            selection: ViewSelection.notes,
            selectedNoteIds: selectedNoteIds,
            onSelect: (_) {},
          ),
          const Expanded(
            child: Draggable<String>(
              data: 'n1',
              feedback: SizedBox(width: 80, height: 40),
              child: SizedBox(
                width: 120,
                height: 120,
                child: Center(child: Text('drag me')),
              ),
            ),
          ),
        ],
      ),
    );

    Future<void> dropOn(WidgetTester tester, Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('drag me')),
      );
      await tester.pump();
      await gesture.moveTo(tester.getCenter(target));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    }

    testWidgets('dropping a note on a collection moves it', (tester) async {
      api.notes['n1'] = serverNote('n1', title: 'a', workspaceId: 'w-default');
      await store.load();
      store.saveCollection(
        const NoteCollection(
          id: 'reading',
          workspaceId: 'w-default',
          name: 'Reading',
        ),
      );
      await tester.pumpWidget(dragHarness(store));
      await tester.pumpAndSettle();
      await dropOn(tester, find.text('Reading'));
      expect(store.noteById('n1')!.collectionId, 'reading');
      await flushTimers(tester);
    });

    for (final (place, archived, trashed) in [
      ('the archive', true, false),
      ('Trash', false, true),
    ]) {
      testWidgets('dropping a note from $place on a collection restores it', (
        tester,
      ) async {
        api.notes['n1'] = serverNote(
          'n1',
          title: 'a',
          workspaceId: 'w-default',
          archived: archived,
          trashed: trashed,
        );
        await store.load();
        store.saveCollection(
          const NoteCollection(
            id: 'reading',
            workspaceId: 'w-default',
            name: 'Reading',
          ),
        );
        await tester.pumpWidget(dragHarness(store));
        await tester.pumpAndSettle();

        await dropOn(tester, find.text('Reading'));

        final note = store.noteById('n1')!;
        expect(note.collectionId, 'reading');
        expect(note.archived, isFalse);
        expect(note.trashed, isFalse);
        await flushTimers(tester);
        expect(api.notes['n1']!.archived, isFalse);
        expect(api.notes['n1']!.trashed, isFalse);
        expect(api.notes['n1']!.collectionId, 'reading');
      });
    }

    testWidgets('Archive refuses a note in Trash', (tester) async {
      api.notes['n1'] = serverNote('n1', title: 'a', trashed: true);
      await store.load();
      await tester.pumpWidget(dragHarness(store));
      await tester.pumpAndSettle();

      await dropOn(tester, find.text('Archive'));

      expect(store.noteById('n1')!.archived, isFalse);
      expect(store.noteById('n1')!.trashed, isTrue);
      await flushTimers(tester);
    });

    testWidgets(
      'a card in Trash can be dragged onto a collection',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        api.notes['n1'] = serverNote(
          'n1',
          title: 'Binned note',
          workspaceId: 'w-default',
          trashed: true,
        );
        await store.load();
        store.saveCollection(
          const NoteCollection(
            id: 'reading',
            workspaceId: 'w-default',
            name: 'Reading',
          ),
        );
        await tester.pumpWidget(homeApp(store));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Trash'));
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Binned note')),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.moveBy(const Offset(-24, 0));
        await tester.pump();
        await gesture.moveTo(tester.getCenter(find.text('Reading')));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        expect(store.noteById('n1')!.trashed, isFalse);
        expect(store.noteById('n1')!.collectionId, 'reading');
        await flushTimers(tester);
      },
    );

    testWidgets('dropping a note on Archive archives it', (tester) async {
      api.notes['n1'] = serverNote('n1', title: 'a');
      await store.load();
      await tester.pumpWidget(dragHarness(store));
      await tester.pumpAndSettle();

      await dropOn(tester, find.text('Archive'));

      expect(store.noteById('n1')!.archived, isTrue);
      await flushTimers(tester);
    });

    testWidgets('dropping a selected note archives the selection', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', title: 'a');
      api.notes['n2'] = serverNote('n2', title: 'b');
      await store.load();
      await tester.pumpWidget(
        dragHarness(store, selectedNoteIds: {'n1', 'n2'}),
      );
      await tester.pumpAndSettle();

      await dropOn(tester, find.text('Archive'));

      expect(store.noteById('n1')!.archived, isTrue);
      expect(store.noteById('n2')!.archived, isTrue);
      await flushTimers(tester);
    });

    testWidgets('dropping a selected note trashes every owned note', (
      tester,
    ) async {
      api.notes['n1'] = serverNote('n1', title: 'a');
      api.notes['n2'] = serverNote('n2', title: 'b');
      await store.load();
      await tester.pumpWidget(
        dragHarness(store, selectedNoteIds: {'n1', 'n2'}),
      );
      await tester.pumpAndSettle();

      await dropOn(tester, find.text('Trash'));

      expect(store.noteById('n1')!.trashed, isTrue);
      expect(store.noteById('n2')!.trashed, isTrue);
      await flushTimers(tester);
    });

    testWidgets(
      'trashing a note removes its tile from the grid and shows an undo snack',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        api.notes['n1'] = serverNote('n1', title: 'AlphaNote');
        api.notes['n2'] = serverNote('n2', title: 'BetaNote');
        await store.load();
        await tester.pumpWidget(homeApp(store));
        await tester.pumpAndSettle();
        expect(find.text('AlphaNote'), findsOneWidget);

        // The card's own control isn't the point here; drive the same store
        // action the editor/drag paths use and confirm the grid updates.
        store.moveToTrash('n1');
        await tester.pump();
        showAppSnack(
          'Note moved to Trash',
          icon: Icons.delete_outline,
          actionLabel: 'Undo',
          onAction: () => store.restoreFromTrash('n1'),
        );
        await tester.pumpAndSettle();

        expect(find.text('AlphaNote'), findsNothing);
        expect(find.widgetWithText(SnackBarAction, 'Undo'), findsOneWidget);
        expect(find.byIcon(Icons.delete_outline), findsWidgets);
        // Even with an Undo action, a close button is present so any
        // notification can be dismissed outright.
        expect(find.byIcon(Icons.close), findsOneWidget);

        // Undo restores the note to the grid.
        await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
        await tester.pumpAndSettle();
        expect(find.text('AlphaNote'), findsOneWidget);
        await flushTimers(tester);
      },
    );

    testWidgets('Trash refuses a note you do not own', (tester) async {
      api.notes['n1'] = serverNote(
        'n1',
        title: 'a',
        owner: const UserRef(id: 'someone-else', name: 'x'),
      );
      await store.load();
      await tester.pumpWidget(dragHarness(store));
      await tester.pumpAndSettle();

      await dropOn(tester, find.text('Trash'));

      expect(store.noteById('n1')!.trashed, isFalse);
      await flushTimers(tester);
    });
  });

  group('AI rewrites', () {
    bool readOnly(WidgetTester tester, String text) =>
        tester.widget<TextField>(find.widgetWithText(TextField, text)).readOnly;

    testWidgets('the editor holds the note still while the AI rewrites it', (
      tester,
    ) async {
      api.notes['n1'] = serverNote(
        'n1',
        title: 'Groceries',
        content: 'buy milk',
      );
      await store.load();
      await tester.pumpWidget(harness(store, const EditorScreen(noteId: 'n1')));
      await tester.pumpAndSettle();
      expect(readOnly(tester, 'Groceries'), isFalse);
      expect(readOnly(tester, 'buy milk'), isFalse);

      // Typing now would be overwritten by the rewrite when it lands.
      api.rewriteGate = Completer<void>();
      final rewrite = store.rewriteNote('n1', kDefaultNoteRewriteTasks.first);
      await tester.pump();
      expect(readOnly(tester, 'Groceries'), isTrue);
      expect(readOnly(tester, 'buy milk'), isTrue);

      api.rewriteGate!.complete();
      await rewrite;
      await tester.pumpAndSettle();
      expect(readOnly(tester, 'Groceries'), isFalse);
      await flushTimers(tester);
    });

    for (final (failure, reason) in [
      (
        ApiException(502, '{"error":"the AI provider did not answer"}'),
        'The AI provider did not answer.',
      ),
      (TimeoutException('slow'), 'The AI took too long to answer.'),
    ]) {
      testWidgets('a failed rewrite says why: ${failure.runtimeType}', (
        tester,
      ) async {
        api.notes['n1'] = serverNote('n1', content: 'buy milk');
        await store.load();
        await tester.pumpWidget(
          MaterialApp(
            scaffoldMessengerKey: scaffoldMessengerKey,
            home: const Scaffold(),
          ),
        );
        api.failWith = failure;

        await rewriteWithAi(store, 'n1', kDefaultNoteRewriteTasks.first);
        await tester.pumpAndSettle();

        expect(find.text("Couldn't rewrite the note. $reason"), findsOneWidget);
        api.failWith = null;
        scaffoldMessengerKey.currentState!.clearSnackBars();
        await flushTimers(tester);
      });
    }
  });
}
