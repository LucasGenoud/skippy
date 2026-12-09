import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/state/checklist_suggestions.dart';

void main() {
  const history = ['Milk', 'Almond milk', 'Eggs', 'Bread', 'Mint'];

  test('exact prefix and substring matches keep their order', () {
    expect(rankSuggestions(history, 'mi'), ['Milk', 'Mint', 'Almond milk']);
  });

  test('a query a letter or two off still finds the item', () {
    // Swapped, missing, and extra letters.
    expect(rankSuggestions(history, 'mlik'), contains('Milk'));
    expect(rankSuggestions(history, 'egs'), ['Eggs']);
    expect(rankSuggestions(history, 'breadd'), ['Bread']);
    // A word inside the item counts too.
    expect(rankSuggestions(history, 'almnd'), ['Almond milk']);
  });

  test('close matches rank after exact ones', () {
    expect(rankSuggestions(['Mint', 'Mind map'], 'mint'), ['Mint', 'Mind map']);
  });

  test('short or distant queries are not guessed at', () {
    expect(rankSuggestions(history, 'ml'), isEmpty);
    expect(rankSuggestions(history, 'xyzw'), isEmpty);
  });

  test('items already on the list are left out', () {
    expect(
      rankSuggestions(history, 'mlik', exclude: {'milk'}),
      isNot(contains('Milk')),
    );
  });

  test('a long row against a long history ranks within a keystroke', () {
    // Every keystroke in a row re-ranks the note's whole check-off history,
    // so the near-match pass must not grow with the square of the row.
    final longHistory = [
      for (var i = 0; i < 500; i++)
        'pick up the dry cleaning and the parcel from shop number $i today',
    ];
    final row =
        'remember to call the plumber about the kitchen sink leak '
        'before the weekend starts';
    final watch = Stopwatch()..start();
    for (var end = 1; end <= row.length; end++) {
      rankSuggestions(longHistory, row.substring(0, end));
    }
    // Typing the whole row, one ranking per character.
    expect(watch.elapsedMilliseconds, lessThan(500));
  });

  test('a long query still forgives two edits', () {
    expect(
      rankSuggestions([
        'Call the plumber about the sink',
      ], 'call the plubmer abuot'),
      ['Call the plumber about the sink'],
    );
  });
}
