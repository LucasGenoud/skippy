import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/util/label_style.dart';
import 'package:skippy/widgets/glyph_picker.dart';

/// Keys labels, collections and views stored before the set grew. Renaming
/// one would orphan whatever references it.
const _storedKeys = [
  'star', 'flag', 'favorite', 'bookmark', 'work', 'home', 'person', 'group', //
  'school', 'shopping', 'restaurant', 'travel', 'fitness', 'health', 'money',
  'idea', 'code', 'bug', 'book', 'music', 'movie', 'photo', 'game', 'pets',
  'nature', 'gift', 'event', 'call', 'mail', 'priority', 'bolt',
];

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 420, child: child)),
  ),
);

void main() {
  group('glyph catalogue', () {
    test('keys are unique and keep every stored key', () {
      final keys = [for (final glyph in kGlyphs) glyph.key];
      expect(keys.toSet(), hasLength(keys.length));
      expect(keys, containsAll(_storedKeys));
      expect(keys.take(_storedKeys.length), _storedKeys);
    });

    test('every category has icons', () {
      for (final category in GlyphCategory.values) {
        expect(kGlyphs.where((g) => g.category == category), isNotEmpty);
      }
    });

    test('search matches word starts in the key and keywords', () {
      Glyph of(String key) => kGlyphs.firstWhere((g) => g.key == key);
      expect(of('travel').matches('plane'), isTrue);
      expect(of('heart_rate').matches('heart'), isTrue);
      expect(of('heart_rate').matches('RATE'), isTrue);
      expect(of('travel').matches('lane'), isFalse);
      expect(of('coffee').matches('coffee mug'), isTrue);
      expect(of('heart_rate').name, 'Heart rate');
    });

    test('an unknown key falls back to the default glyph', () {
      expect(labelIconFor('no-such-icon'), kDefaultLabelIcon);
      expect(filledLabelIconFor('coffee'), Icons.coffee);
    });
  });

  group('IconGrid', () {
    testWidgets('shows two rows inline and opens the full set', (tester) async {
      String? picked = 'work';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => IconGrid(
              selected: picked,
              tint: Colors.teal,
              onSelect: (key) => setState(() => picked = key),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.coffee_outlined), findsNothing);
      final firstCell = tester.getTopLeft(find.byIcon(kDefaultLabelIcon));
      final allIcons = tester.getTopLeft(find.byTooltip('All icons'));
      expect(allIcons.dy, greaterThan(firstCell.dy));

      await tester.tap(find.byTooltip('All icons'));
      await tester.pumpAndSettle();
      expect(find.text('Choose an icon'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'mug');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.coffee_outlined));
      await tester.pumpAndSettle();

      expect(picked, 'coffee');
      expect(find.text('Choose an icon'), findsNothing);
      // The pick takes the slot before "All icons", so it stays in sight.
      expect(find.byIcon(Icons.coffee_outlined), findsOneWidget);
      expect(
        tester.getTopLeft(find.byIcon(Icons.coffee_outlined)).dy,
        tester.getTopLeft(find.byTooltip('All icons')).dy,
      );
    });

    testWidgets('the browser filters by category and says when nothing '
        'matches', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  IconBrowser.show(context, selected: null, tint: Colors.teal),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(GlyphCategory.food.label));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.local_pizza_outlined), findsOneWidget);
      expect(find.byIcon(Icons.laptop_outlined), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();
      expect(find.text('No icons match "zzzz"'), findsOneWidget);
    });
  });
}
