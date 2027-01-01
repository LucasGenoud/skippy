import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:skippy/api/api_client.dart';
import 'package:skippy/l10n/app_localizations.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/models/saved_location.dart';
import 'package:skippy/models/workspace.dart';
import 'package:skippy/screens/editor_screen.dart';
import 'package:skippy/screens/settings_screen.dart';
import 'package:skippy/state/auth_store.dart';
import 'package:skippy/state/inline_images.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/settings_store.dart';
import 'package:skippy/theme.dart';
import 'package:skippy/widgets/app_drawer.dart';
import 'package:skippy/widgets/home_fabs.dart';
import 'package:skippy/widgets/home_top_bar.dart';
import 'package:skippy/widgets/labels_sheet.dart';
import 'package:skippy/widgets/note_card.dart';
import 'package:skippy/widgets/reminder_picker.dart';
import 'package:skippy/widgets/reminders/reminder_tiles.dart';
import 'package:skippy/widgets/settings/account_section.dart';
import 'package:skippy/widgets/user_avatar.dart';

import 'fake_api.dart';
import 'notes_store_test.dart' show serverNote;
import 'widget_test.dart' show flushTimers, harness, homeApp;

/// Small promises of the interface: what lines up, what fits, what moves.
void main() {
  late FakeApi api;
  late NotesStore store;

  // The test font is far wider than a real one, and what fits is the point.
  setUpAll(() async {
    final loader = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Inter/Inter-Regular.ttf'));
    await loader.load();
  });

  setUp(() {
    api = FakeApi();
    store = NotesStore(api: api, currentUserId: 'u-me');
  });
  tearDown(() => store.dispose());

  void viewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  RenderParagraph paragraph(WidgetTester tester, String text) =>
      tester.renderObject(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );

  /// The style [text] is drawn in, wherever it sits in a rich paragraph.
  TextStyle? styleOf(WidgetTester tester, String text) {
    TextStyle? style;
    for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
      void visit(InlineSpan span, TextStyle? inherited) {
        if (span is! TextSpan) {
          return;
        }
        final own = inherited?.merge(span.style) ?? span.style;
        if (span.text == text) {
          style = own;
        }
        for (final child in span.children ?? const <InlineSpan>[]) {
          visit(child, own);
        }
      }

      visit(rich.text, null);
    }
    return style;
  }

  testWidgets('a right click on a card opens its menu', (tester) async {
    viewport(tester, const Size(1200, 900));
    api.notes['n1'] = serverNote('n1', title: 'Card');
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();

    final at = tester.getCenter(find.text('Card'));
    await tester.tapAt(
      at,
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    final entry = find.text('Copy to clipboard');
    expect(entry, findsOneWidget);
    // Under the pointer, not at the card's own button.
    expect((tester.getTopLeft(entry).dx - at.dx).abs(), lessThan(80));

    await tester.tapAt(const Offset(1190, 890));
    await tester.pumpAndSettle();
    expect(entry, findsNothing);
    await flushTimers(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('the macOS Preferences menu item opens Settings once', (
    tester,
  ) async {
    viewport(tester, const Size(1200, 900));
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();

    for (var press = 0; press < 2; press++) {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'skippy/menu',
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('openSettings'),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
    }
    expect(find.byType(SettingsScreen, skipOffstage: false), findsOneWidget);
    await flushTimers(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('Back on Android undoes the open menu, selection or search', (
    tester,
  ) async {
    viewport(tester, const Size(390, 844));
    // What the system asks before it closes the app on Back.
    bool? takesBack;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          takesBack = call.arguments as bool;
        }
        return null;
      },
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    api.notes['n1'] = serverNote('n1', title: 'Card');
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    expect(takesBack, isNot(true));

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(takesBack, isTrue, reason: 'side menu');
    await back();
    expect(find.byType(AppDrawer), findsNothing);
    expect(takesBack, isFalse);

    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();
    expect(takesBack, isTrue, reason: 'new note menu');
    await back();
    expect(takesBack, isFalse);

    await tester.longPress(find.text('Card'));
    await tester.pumpAndSettle();
    expect(takesBack, isTrue, reason: 'selection');
    await back();
    expect(takesBack, isFalse);

    await tester.enterText(find.byType(TextField).first, 'zebra');
    await tester.pumpAndSettle();
    expect(takesBack, isTrue, reason: 'search');
    await back();
    expect(find.text('Card'), findsOneWidget);
    expect(takesBack, isFalse);
    await flushTimers(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('the new note menu stays below the top bar on a phone held '
      'sideways', (tester) async {
    viewport(tester, const Size(844, 390));
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();

    final bar = tester.getRect(find.byType(HomeTopBar));
    for (final kind in ['Note', 'Checklist', 'Markdown', 'Drawing', 'Audio']) {
      final entry = find
          .descendant(of: find.byType(NewNoteFabs), matching: find.text(kind))
          .hitTestable();
      expect(entry, findsOneWidget, reason: kind);
      expect(tester.getRect(entry).top, greaterThan(bar.bottom), reason: kind);
    }
    await flushTimers(tester);
  });

  testWidgets('keys typed fast open one editor, not one over the other', (
    tester,
  ) async {
    viewport(tester, const Size(1200, 900));
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyN, character: 'n');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyT, character: 't');
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen, skipOffstage: false), findsOneWidget);
    await flushTimers(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Ctrl+K reaches search after an editor closes', (tester) async {
    viewport(tester, const Size(1200, 900));
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC, character: 'c');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Hello');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(focused.findAncestorWidgetOfExactType<HomeTopBar>(), isNotNull);
    expect(focused.findAncestorStateOfType<EditableTextState>(), isNotNull);
    await flushTimers(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    'a card heading stays under the title and links take the accent',
    (tester) async {
      viewport(tester, const Size(400, 800));
      api.notes['n1'] = serverNote(
        'n1',
        title: 'Title',
        kind: NoteKind.markdown,
        content: '# Heading\n\n[site](https://example.com) text',
      );
      await store.load();
      await tester.pumpWidget(
        Theme(
          data: buildTheme(Brightness.light),
          child: harness(store, NoteTile(note: store.noteById('n1')!)),
        ),
      );
      await tester.pumpAndSettle();

      final title = styleOf(tester, 'Title')!.fontSize!;
      expect(styleOf(tester, 'Heading')!.fontSize, lessThanOrEqualTo(title));
      final scheme = Theme.of(
        tester.element(find.byType(NoteTile)),
      ).colorScheme;
      expect(styleOf(tester, 'site')!.color, scheme.primary);
      await flushTimers(tester);
    },
  );

  testWidgets(
    'a place reminder too long for its card is cut with an ellipsis',
    (tester) async {
      viewport(tester, const Size(200, 800));
      api.notes['n1'] = serverNote('n1', title: 'Water the plants');
      await store.load();
      final settings = SettingsStore(api: api);
      final place = settings.addSavedLocation(
        name: 'The house by the lake with a very long name',
        latitude: 46.2,
        longitude: 6.1,
        radiusMeters: 150,
      );
      settings.setLocationReminder(
        'n1',
        place.id,
        LocationReminderTrigger.arrive,
      );
      await tester.pumpWidget(
        harness(
          store,
          NoteTile(note: store.noteById('n1')!),
          settings: settings,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Chip), findsNothing);
      final label = tester.widget<Text>(find.textContaining('The house by'));
      expect(label.overflow, TextOverflow.ellipsis);
      await flushTimers(tester);
    },
  );

  testWidgets('the account menu shows its hints in full on a phone', (
    tester,
  ) async {
    viewport(tester, const Size(390, 844));
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(UserAvatar).first);
    await tester.pumpAndSettle();

    expect(paragraph(tester, 'Account, theme, AI').didExceedMaxLines, isFalse);
    expect(paragraph(tester, 'Order of the notes').didExceedMaxLines, isFalse);
    await flushTimers(tester);
  });

  testWidgets('the label field lines up with the label rows', (tester) async {
    viewport(tester, const Size(390, 844));
    api.notes['n1'] = serverNote('n1', title: 'Note');
    api.labels['l1'] = const Label(id: 'l1', name: 'Work');
    await store.load();
    await tester.pumpWidget(
      harness(
        store,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => LabelsSheet.show(context, 'n1'),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Enter label name')).dx,
      moreOrLessEquals(tester.getTopLeft(find.text('Work')).dx, epsilon: 0.5),
    );
    await flushTimers(tester);
  });

  testWidgets('a group header centres its button on the title', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: ReminderGroupHeader(
              title: 'Earlier',
              count: 3,
              trailing: IconButton(
                onPressed: () {},
                icon: const Icon(Icons.expand_more),
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getCenter(find.byType(Icon)).dy,
      moreOrLessEquals(tester.getCenter(find.text('Earlier')).dy, epsilon: 1.5),
    );
  });

  for (final (firstWeekday, initial) in [
    (DateTime.monday, 'M'),
    (DateTime.sunday, 'S'),
  ]) {
    testWidgets('the reminder calendar opens its weeks on day $firstWeekday', (
      tester,
    ) async {
      viewport(tester, const Size(1200, 900));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => ReminderPicker.show(
                  context,
                  current: null,
                  use24hTime: true,
                  firstWeekday: firstWeekday,
                  clock: () => DateTime(2026, 7, 28, 14, 23),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Custom'));
      await tester.pumpAndSettle();

      final initials =
          find
              .descendant(
                of: find.byType(CalendarDatePicker),
                matching: find.byWidgetPredicate(
                  (w) => w is Text && 'MTWFS'.contains(w.data ?? '?'),
                ),
              )
              .evaluate()
              .toList()
            ..sort(
              (a, b) => (a.renderObject! as RenderBox)
                  .localToGlobal(Offset.zero)
                  .dx
                  .compareTo(
                    (b.renderObject! as RenderBox)
                        .localToGlobal(Offset.zero)
                        .dx,
                  ),
            );
      expect((initials.first.widget as Text).data, initial);
    });
  }

  testWidgets('notes scroll under the home indicator and clear it', (
    tester,
  ) async {
    viewport(tester, const Size(390, 844));
    const indicator = 34.0;
    tester.view.padding = const FakeViewPadding(top: 47, bottom: indicator);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: indicator);
    for (var i = 0; i < 40; i++) {
      api.notes['n$i'] = serverNote('n$i', title: 'Card $i');
    }
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();

    final grid = tester.getRect(find.byType(CustomScrollView));
    expect(grid.bottom, 844);
    // The buttons still keep off it.
    final add = tester.getRect(find.byIcon(Icons.add).last);
    expect(add.bottom, lessThan(844 - indicator));
    await flushTimers(tester);
  });

  test('a board column fades between themes with the canvas', () {
    final light = buildTheme(Brightness.light);
    final dark = buildTheme(Brightness.dark);
    double lightness(double t) => HSLColor.fromColor(
      boardColumnColor(ThemeData.lerp(light, dark, t).colorScheme),
    ).lightness;

    // No frame of the cross-fade jumps.
    for (var i = 0; i < 20; i++) {
      final step = lightness(i / 20) - lightness((i + 1) / 20);
      expect(step.abs(), lessThan(0.1), reason: 'frame $i');
    }
  });

  test('a picture on its own line does not indent the text after it', () {
    const picture = '![shot](attachment:abc-1)';
    expect(separateInlineImages('$picture\nAfter'), '$picture\n\nAfter');
    expect(separateInlineImages('$picture\n\nAfter'), '$picture\n\nAfter');
    expect(separateInlineImages('see $picture\nAfter'), 'see $picture\nAfter');
  });

  testWidgets('the offline banner keeps clear of search results', (
    tester,
  ) async {
    viewport(tester, const Size(1024, 720));
    api.notes['n1'] = serverNote('n1', title: 'Dentist');
    store.dispose();
    store = NotesStore(
      api: api,
      currentUserId: 'u-me',
      offlineGrace: Duration.zero,
    );
    await store.load();
    api.failWith = Exception('connection refused');
    await store.refresh();
    await tester.pumpWidget(homeApp(store));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).first, 'dentist');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    final banner = find.ancestor(
      of: find.text('Retry'),
      matching: find.byWidgetPredicate(
        (w) => w is DecoratedBox && w.decoration is BoxDecoration,
      ),
    );
    expect(
      tester.getTopLeft(find.byType(NoteTile)).dy -
          tester.getBottomLeft(banner.first).dy,
      greaterThanOrEqualTo(kSpaceSm),
    );

    // Back online, so no reconnect attempt outlives the test.
    api.failWith = null;
    await store.retryNow();
    await flushTimers(tester);
  });

  testWidgets('the picture row lines up with the rows under it', (
    tester,
  ) async {
    final auth = AuthStore(api: ApiClient(baseUrl: 'http://unused'))
      ..user = const AuthUser(id: 'u-me', email: 'a@example.com', name: 'Ana');
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(home: Scaffold(body: AccountSection())),
      ),
    );
    expect(
      tester.getTopLeft(find.text('Picture')).dx,
      tester.getTopLeft(find.text('Name')).dx,
    );
    expect(
      tester.getTopLeft(find.text('Picture')).dx -
          tester.getTopRight(find.byType(UserAvatar)).dx,
      greaterThanOrEqualTo(kSpaceSm),
    );
  });

  // The two sets of icons hold one to three each, so their widths differ.
  for (final chat in [false, true]) {
    testWidgets('the phone search bar swaps its icons without moving them '
        '(${chat ? 'with' : 'without'} chat)', (tester) async {
      viewport(tester, const Size(402, 874));
      api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
        ai: WorkspaceAi(providerReady: chat, searchReady: true),
      );
      final settings = SettingsStore(api: api);
      await settings.load();
      await store.load();
      await tester.pumpWidget(homeApp(store, settings: settings));
      await tester.pumpAndSettle();

      final icons = {
        'avatar': find.byType(UserAvatar),
        'chat': find.byIcon(Icons.forum_outlined),
        'filters': find.byIcon(Icons.tune),
        'meaning': find.byIcon(Icons.auto_awesome),
      };
      Map<String, double> places() => {
        for (final MapEntry(:key, :value) in icons.entries)
          if (value.evaluate().isNotEmpty) key: tester.getCenter(value).dx,
      };

      final idle = places();
      final frames = <Map<String, double>>[];
      Future<void> watchSwap() async {
        await tester.pump();
        for (var elapsed = 0; elapsed < 240; elapsed += 16) {
          frames.add(places());
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byType(TextField).first);
      await watchSwap();
      final searching = places();
      FocusManager.instance.primaryFocus?.unfocus();
      await watchSwap();

      expect(idle.keys, chat ? ['avatar', 'chat'] : ['avatar']);
      expect(searching.keys, ['filters', 'meaning']);
      final settled = {...idle, ...searching};
      for (final frame in frames) {
        for (final MapEntry(:key, :value) in frame.entries) {
          expect(value, moreOrLessEquals(settled[key]!), reason: key);
        }
      }
      await flushTimers(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('the phone search bar never draws two sets of icons at once', (
    tester,
  ) async {
    viewport(tester, const Size(402, 874));
    api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
      ai: const WorkspaceAi(providerReady: true, searchReady: true),
    );
    final settings = SettingsStore(api: api);
    await settings.load();
    await store.load();
    await tester.pumpWidget(homeApp(store, settings: settings));
    await tester.pumpAndSettle();

    double shown(IconData icon) {
      final found = find.byIcon(icon);
      if (found.evaluate().isEmpty) {
        return 0;
      }
      return tester
          .widgetList<FadeTransition>(
            find.ancestor(of: found, matching: find.byType(FadeTransition)),
          )
          .fold(1, (opacity, fade) => opacity * fade.opacity.value);
    }

    Future<void> watchSwap() async {
      await tester.pump();
      for (var elapsed = 0; elapsed < 256; elapsed += 16) {
        final idle = shown(Icons.forum_outlined);
        final searching = shown(Icons.tune);
        expect(
          idle < searching ? idle : searching,
          lessThan(0.01),
          reason: 'at ${elapsed}ms: idle $idle, searching $searching',
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byType(TextField).first);
    await watchSwap();
    expect(shown(Icons.tune), 1);
    FocusManager.instance.primaryFocus?.unfocus();
    await watchSwap();
    expect(shown(Icons.forum_outlined), 1);
    await flushTimers(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
