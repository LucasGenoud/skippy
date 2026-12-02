import 'dart:math' as math;

/// Shortest query worth correcting: below this a single edit matches almost
/// anything.
const int _kMinFuzzyLength = 3;

/// Query length from which two edits are forgiven instead of one.
const int _kTwoEditLength = 6;

/// Checklist typing suggestions from [history], best first.
///
/// Prefix matches come first, then substring matches, then near matches: an
/// item a word of which starts with something a letter or two away from the
/// query, so "mlik" still offers "Milk". [history] is most-used first and
/// keeps that order within each tier. An empty query offers everything.
List<String> rankSuggestions(
  List<String> history,
  String query, {
  Set<String> exclude = const {},
}) {
  final q = query.trim().toLowerCase();
  final excluded = {for (final e in exclude) e.trim().toLowerCase()};
  final allowed = _allowedEdits(q.length);
  final prefix = <String>[];
  final contains = <String>[];
  final near = <({String text, int distance})>[];

  for (final text in history) {
    final lower = text.toLowerCase();
    if (excluded.contains(lower)) {
      continue;
    }

    if (q.isEmpty || lower.startsWith(q)) {
      prefix.add(text);
      continue;
    }
    if (lower.contains(q)) {
      contains.add(text);
      continue;
    }
    if (allowed == 0) {
      continue;
    }

    final distance = _wordPrefixDistance(lower, q, allowed);
    if (distance <= allowed) {
      near.add((text: text, distance: distance));
    }
  }

  // Stable: equal distances keep history order.
  final ranked = [for (var i = 0; i < near.length; i++) (i: i, hit: near[i])]
    ..sort((a, b) {
      final byDistance = a.hit.distance.compareTo(b.hit.distance);
      return byDistance != 0 ? byDistance : a.i.compareTo(b.i);
    });
  return [...prefix, ...contains, for (final r in ranked) r.hit.text];
}

int _allowedEdits(int length) {
  if (length < _kMinFuzzyLength) {
    return 0;
  }
  return length >= _kTwoEditLength ? 2 : 1;
}

/// The fewest edits turning [query] into the start of any word in [text].
///
/// "almnd" against "almond milk" compares it with "almo", "almon",
/// "almond", ... and with "milk": the best is one edit.
int _wordPrefixDistance(String text, String query, int allowed) {
  var best = allowed + 1;
  for (var start = 0; start < text.length; start++) {
    final isWordStart = start == 0 || text[start - 1] == ' ';
    if (!isWordStart || text[start] == ' ') {
      continue;
    }

    best = math.min(best, _prefixDistance(query, text, start, allowed));
    if (best == 0) {
      return 0;
    }
  }
  return best;
}

/// The fewest edits turning [query] into some prefix of [text] from [start],
/// or `allowed + 1` when none is within [allowed].
///
/// Optimal string alignment (insert, delete, substitute, swap two
/// neighbours), computed once for every prefix length at the same time and
/// only within [allowed] of the diagonal, so a long row costs a few cells
/// per character rather than a table per prefix. Gives up as soon as a
/// whole row of the table is over budget.
int _prefixDistance(String query, String text, int start, int allowed) {
  final over = allowed + 1;
  final n = query.length;
  final m = math.min(text.length - start, n + allowed);
  final minEnd = math.max(1, n - allowed);
  if (m < minEnd) {
    return over;
  }

  // Three rows: the swap reaches two rows back.
  var twoBack = List<int>.filled(m + 1, over);
  var previous = List<int>.generate(m + 1, (j) => math.min(j, over));
  var current = List<int>.filled(m + 1, over);
  for (var i = 1; i <= n; i++) {
    current.fillRange(0, m + 1, over);
    current[0] = math.min(i, over);
    var rowMin = current[0];
    final a = query.codeUnitAt(i - 1);
    final to = math.min(m, i + allowed);
    for (var j = math.max(1, i - allowed); j <= to; j++) {
      final b = text.codeUnitAt(start + j - 1);
      var d = math.min(
        math.min(previous[j] + 1, current[j - 1] + 1),
        previous[j - 1] + (a == b ? 0 : 1),
      );
      final swapped =
          i > 1 &&
          j > 1 &&
          a == text.codeUnitAt(start + j - 2) &&
          query.codeUnitAt(i - 2) == b;
      if (swapped) {
        d = math.min(d, twoBack[j - 2] + 1);
      }
      current[j] = math.min(d, over);
      rowMin = math.min(rowMin, current[j]);
    }
    if (rowMin > allowed) {
      return over;
    }

    final spare = twoBack;
    twoBack = previous;
    previous = current;
    current = spare;
  }

  var best = over;
  for (var j = minEnd; j <= m; j++) {
    best = math.min(best, previous[j]);
  }
  return best;
}
