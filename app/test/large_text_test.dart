import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/screens/editor_screen.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/theme.dart';
import 'package:skippy/widgets/home_top_bar.dart';
import 'package:skippy/widgets/note_card.dart';

import 'fake_api.dart';
import 'notes_store_test.dart' show serverNote;
import 'widget_test.dart' show flushTimers, harness, homeApp;

/// What a phone's own text size and status bar ask of the main screens.
void main() {
  late FakeApi api;
  late NotesStore store;

  setUp(() async {
    api = FakeApi();
    api.notes['n1'] = serverNote('n1', title: 'First');
    api.notes['n2'] = serverNote('n2', title: 'Second');
    store = NotesStore(api: api, currentUserId: 'u-me');
    await store.load();
  });
  tearDown(() => store.dispose());

  void phone(WidgetTester tester, {double textScale = 1}) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  double left(WidgetTester tester, int card) =>
      tester.getTopLeft(find.byType(NoteTile).at(card)).dx;

  testWidgets('the search hint stays inside the bar at a large text size', (
    tester,
  ) async {
    phone(tester, textScale: 1.8);
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();

    final bar = tester.getRect(find.byType(HomeTopBar));
    final hint = tester.getRect(find.text('Search your notes'));
    expect(hint.top, greaterThanOrEqualTo(bar.top));
    expect(hint.bottom, lessThanOrEqualTo(bar.bottom));
    expect(hint.center.dy, moreOrLessEquals(bar.center.dy, epsilon: 2));
    await flushTimers(tester);
  });

  testWidgets('a phone shows one column once large text needs the width', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    expect(left(tester, 0), isNot(left(tester, 1)));

    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    await tester.pumpAndSettle();
    expect(left(tester, 0), left(tester, 1));
    await flushTimers(tester);
  });

  for (final brightness in Brightness.values) {
    testWidgets('the editor keeps the status bar legible in $brightness', (
      tester,
    ) async {
      phone(tester);
      await tester.pumpWidget(
        Theme(
          data: buildTheme(brightness),
          child: harness(
            store,
            Theme(
              data: buildTheme(brightness),
              child: const EditorScreen(noteId: 'n1'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final style = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find
                .descendant(
                  of: find.byType(AppBar),
                  matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
                )
                .first,
          )
          .value;
      // iOS names the bar's own brightness, Android its icons'.
      expect(style.statusBarBrightness, brightness);
      expect(style.statusBarIconBrightness, isNot(brightness));
      await flushTimers(tester);
    });
  }
}
