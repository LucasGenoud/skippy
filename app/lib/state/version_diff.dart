import 'dart:math';
import 'dart:typed_data';

import '../models/note.dart';

/// What changed between two states of a note, for the version history. Ported
/// from the web client's `lib/state/version-diff.ts`; keep the two in step.
///
///     before        after           rows
///     milk          milk            = milk
///     eggs, 6       eggs, 12        - eggs, [6]
///                   bread           + eggs, [12]
///                                   + bread
///
/// Lines are matched first, then the words inside a line that was reworded.
typedef VersionContent = ({
  NoteKind kind,
  String title,
  String content,
  List<ChecklistItem> items,
});

enum NoteLineType { title, text, item }

/// One line of a note. [done] and [depth] are for checklist rows only.
typedef NoteLine = ({NoteLineType type, String text, bool done, int depth});

enum DiffTone { same, added, removed }

/// A stretch of a line; [changed] when it is part of the rewording rather
/// than of the line around it.
typedef DiffSpan = ({String text, bool changed});

sealed class DiffEntry {
  const DiffEntry();
}

class DiffRow extends DiffEntry {
  final DiffTone tone;
  final NoteLine line;
  final List<DiffSpan> spans;

  const DiffRow({required this.tone, required this.line, required this.spans});
}

/// Unchanged lines left out between two changes.
class DiffGap extends DiffEntry {
  final int count;

  const DiffGap(this.count);
}

/// Unchanged lines kept on each side of a change.
const int _contextLines = 1;

/// Past this many comparisons the middle reads as replaced outright.
const int _maxCells = 250000;

/// Lines sharing less than this read as two lines, not one reworded.
const double _minSimilarity = 0.4;

final RegExp _words = RegExp(
  r'\s+|[\p{L}\p{N}_]+|[^\s\p{L}\p{N}_]',
  unicode: true,
);
final RegExp _spaces = RegExp(r'\s');

/// A drawing's or tracker's content is data, so its lines mean nothing.
bool canDiff(VersionContent before, VersionContent after) =>
    !before.kind.holdsData && !after.kind.holdsData;

/// The changed lines of [after] against [before], or empty when none did.
List<DiffEntry> diffVersions(VersionContent before, VersionContent after) {
  final rows = _pairWords(_align<NoteLine>(_linesOf(before), _linesOf(after)));
  return rows.any((row) => row.tone != DiffTone.same)
      ? _foldUnchanged(rows)
      : const [];
}

List<NoteLine> _linesOf(VersionContent version) => [
  if (version.title.trim().isNotEmpty)
    (type: NoteLineType.title, text: version.title, done: false, depth: 0),
  if (version.kind == NoteKind.checklist)
    for (final item in version.items)
      (
        type: NoteLineType.item,
        text: item.text,
        done: item.done,
        depth: item.depth,
      )
  else if (version.content.isNotEmpty)
    for (final text in version.content.split('\n'))
      (type: NoteLineType.text, text: text, done: false, depth: 0),
];

typedef _Step<T> = ({DiffTone tone, T value});

/// The shortest edit from [a] to [b], removals before additions in each
/// change.
List<_Step<T>> _align<T>(List<T> a, List<T> b) {
  var start = 0;
  while (start < a.length && start < b.length && a[start] == b[start]) {
    start++;
  }
  var tail = 0;
  while (tail < a.length - start &&
      tail < b.length - start &&
      a[a.length - 1 - tail] == b[b.length - 1 - tail]) {
    tail++;
  }

  _Step<T> keep(T value) => (tone: DiffTone.same, value: value);
  return [
    ...b.take(start).map(keep),
    ..._alignMiddle(
      a.sublist(start, a.length - tail),
      b.sublist(start, b.length - tail),
    ),
    ...b.skip(b.length - tail).map(keep),
  ];
}

List<_Step<T>> _alignMiddle<T>(List<T> a, List<T> b) {
  _Step<T> removed(T value) => (tone: DiffTone.removed, value: value);
  _Step<T> added(T value) => (tone: DiffTone.added, value: value);
  if (a.isEmpty || b.isEmpty || a.length * b.length > _maxCells) {
    return [...a.map(removed), ...b.map(added)];
  }

  // common[i][j]: the longest common run of a[i..] and b[j..], flattened.
  final width = b.length + 1;
  final common = Uint32List((a.length + 1) * width);
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      common[i * width + j] = a[i] == b[j]
          ? common[(i + 1) * width + j + 1] + 1
          : max(common[(i + 1) * width + j], common[i * width + j + 1]);
    }
  }

  final steps = <_Step<T>>[];
  final pending = <_Step<T>>[];
  var i = 0;
  var j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && a[i] == b[j]) {
      steps
        ..addAll(pending)
        ..add((tone: DiffTone.same, value: b[j]));
      pending.clear();
      i++;
      j++;
    } else if (j == b.length ||
        (i < a.length &&
            common[(i + 1) * width + j] >= common[i * width + j + 1])) {
      steps.add(removed(a[i]));
      i++;
    } else {
      pending.add(added(b[j]));
      j++;
    }
  }
  return [...steps, ...pending];
}

/// Marks the reworded words where a run of removals meets its additions.
List<DiffRow> _pairWords(List<_Step<NoteLine>> steps) {
  final rows = [
    for (final (:tone, :value) in steps)
      DiffRow(
        tone: tone,
        line: value,
        spans: [(text: value.text, changed: false)],
      ),
  ];
  var at = 0;
  while (at < rows.length) {
    final removed = _runLength(rows, at, DiffTone.removed);
    final added = _runLength(rows, at + removed, DiffTone.added);
    for (var k = 0; k < min(removed, added); k++) {
      final before = rows[at + k];
      final after = rows[at + removed + k];
      if (before.line.type != after.line.type) {
        continue;
      }
      final words = _diffWords(before.line.text, after.line.text);
      if (words == null) {
        continue;
      }
      rows[at + k] = DiffRow(
        tone: before.tone,
        line: before.line,
        spans: words.before,
      );
      rows[at + removed + k] = DiffRow(
        tone: after.tone,
        line: after.line,
        spans: words.after,
      );
    }
    at += max(removed + added, 1);
  }
  return rows;
}

int _runLength(List<DiffRow> rows, int from, DiffTone tone) {
  var end = from;
  while (end < rows.length && rows[end].tone == tone) {
    end++;
  }
  return end - from;
}

/// Null when the lines share too little to be one line reworded.
({List<DiffSpan> before, List<DiffSpan> after})? _diffWords(
  String before,
  String after,
) {
  List<String> words(String text) => [
    for (final match in _words.allMatches(text)) match[0]!,
  ];
  int letters(String text) => text.replaceAll(_spaces, '').length;

  final steps = _align(words(before), words(after));
  final shared = steps
      .where((step) => step.tone == DiffTone.same)
      .fold(0, (sum, step) => sum + step.value.trim().length);
  final longest = max(letters(before), letters(after));
  if (longest == 0 || shared / longest < _minSimilarity) {
    return null;
  }
  return (
    before: _spansWithout(steps, DiffTone.added),
    after: _spansWithout(steps, DiffTone.removed),
  );
}

List<DiffSpan> _spansWithout(List<_Step<String>> steps, DiffTone dropped) {
  final spans = <DiffSpan>[];
  for (final (:tone, :value) in steps) {
    if (tone == dropped) {
      continue;
    }
    final changed = tone != DiffTone.same;
    if (spans.isNotEmpty && spans.last.changed == changed) {
      spans.last = (text: spans.last.text + value, changed: changed);
    } else {
      spans.add((text: value, changed: changed));
    }
  }
  return spans;
}

List<DiffEntry> _foldUnchanged(List<DiffRow> rows) {
  final out = <DiffEntry>[];
  var at = 0;
  while (at < rows.length) {
    final run = _runLength(rows, at, DiffTone.same);
    if (run == 0) {
      out.add(rows[at]);
      at++;
      continue;
    }
    final head = at == 0 ? 0 : _contextLines;
    final foot = at + run == rows.length ? 0 : _contextLines;
    final hidden = run - head - foot;
    // Folding a single line would only trade it for a line saying so.
    if (hidden > 1) {
      out
        ..addAll(rows.getRange(at, at + head))
        ..add(DiffGap(hidden))
        ..addAll(rows.getRange(at + run - foot, at + run));
    } else {
      out.addAll(rows.getRange(at, at + run));
    }
    at += run;
  }
  return out;
}
