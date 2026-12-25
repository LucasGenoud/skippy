import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/version_diff.dart';

VersionContent _text(String content, {String title = ''}) =>
    (kind: NoteKind.text, title: title, content: content, items: const []);

VersionContent _list(List<(String, bool)> rows) => (
  kind: NoteKind.checklist,
  title: '',
  content: '',
  items: [
    for (final (i, (text, done)) in rows.indexed)
      ChecklistItem(id: '$i', text: text, done: done),
  ],
);

/// "+ eggs, [12]": the tone, then the line with its reworded words bracketed.
List<String> _show(List<DiffEntry> entries) => [
  for (final entry in entries)
    switch (entry) {
      DiffGap(:final count) => '@$count',
      DiffRow(:final tone, :final spans) =>
        '${switch (tone) {
          DiffTone.same => ' ',
          DiffTone.added => '+',
          DiffTone.removed => '-',
        }} ${spans.map((s) => s.changed ? '[${s.text}]' : s.text).join()}',
    },
];

// The same cases as the web client's `version-diff.test.ts`.
void main() {
  test('marks added and removed lines, and the words that changed', () {
    expect(
      _show(
        diffVersions(
          _text('milk\neggs, 6\nsalt'),
          _text('milk\neggs, 12\nsalt\nbread'),
        ),
      ),
      ['  milk', '- eggs, [6]', '+ eggs, [12]', '  salt', '+ bread'],
    );
  });

  test('treats lines with little in common as two lines', () {
    expect(_show(diffVersions(_text('call the bank'), _text('water plants'))), [
      '- call the bank',
      '+ water plants',
    ]);
  });

  test('folds long unchanged stretches down to a line of context', () {
    expect(
      _show(diffVersions(_text('a\nb\nc\nd\ne'), _text('a\nb\nc\nd\ne\nf'))),
      ['@4', '  e', '+ f'],
    );
    expect(_show(diffVersions(_text('one\nb\nc\nd\ntwo'), _text('b\nc\nd'))), [
      '- one',
      '  b',
      '  c',
      '  d',
      '- two',
    ]);
  });

  test('shows a ticked item as its old and new state', () {
    final entries = diffVersions(
      _list([('milk', false), ('eggs', false)]),
      _list([('milk', true), ('eggs', false)]),
    );
    expect(_show(entries), ['- milk', '+ milk', '  eggs']);
    expect((entries[1] as DiffRow).line.done, isTrue);
  });

  test('covers the title and a note that was emptied', () {
    expect(
      _show(
        diffVersions(_text('x', title: 'Trip'), _text('x', title: 'Trip plan')),
      ),
      ['- Trip', '+ Trip[ plan]', '  x'],
    );
    expect(_show(diffVersions(_text('gone'), _text(''))), ['- gone']);
  });

  test('is empty when nothing in the text changed', () {
    expect(
      diffVersions(_text('a', title: 't'), _text('a', title: 't')),
      isEmpty,
    );
  });

  test('gives up on matching a huge rewrite rather than stalling', () {
    VersionContent many(String prefix) =>
        _text(List.generate(2000, (i) => '$prefix$i').join('\n'));
    expect(diffVersions(many('a'), many('b')), hasLength(4000));
  });

  test('never reads a drawing as text', () {
    const drawing = (
      kind: NoteKind.drawing,
      title: '',
      content: '{}',
      items: <ChecklistItem>[],
    );
    expect(canDiff(_text('a'), drawing), isFalse);
    expect(canDiff(_text('a'), _list([])), isTrue);
  });
}
