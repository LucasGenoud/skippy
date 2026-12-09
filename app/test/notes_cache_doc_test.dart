import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/note_collection.dart';
import 'package:skippy/state/notes_cache_doc.dart';
import 'package:skippy/state/pending_operation.dart';
import 'package:skippy/state/sync_issue.dart';

void main() {
  test('a snapshot survives a JSON round trip', () {
    final now = DateTime.utc(2026, 10, 2);
    final doc = NotesCacheDoc(
      notes: [Note(id: 'n', title: 'Hello', createdAt: now, updatedAt: now)],
      labels: const [Label(id: 'l', name: 'Work')],
      stages: const [Stage(id: 's', name: 'Todo', collectionId: 'c')],
      checklistHistory: const {
        'n': ['milk'],
      },
      queue: const [
        PendingOp(PendingOpKind.patch, id: 'n', data: {'title': 'Hello'}),
      ],
      syncIssues: const [
        SyncIssue(PendingOp(PendingOpKind.delete, id: 'x'), 'gone', 404, null),
      ],
      serverUpdatedAt: const {'n': '2026-10-02T00:00:00.000Z'},
    );

    final json = jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>;
    final read = NotesCacheDoc.fromJson(json);

    expect(read.notes.single.title, 'Hello');
    expect(read.labels.single.name, 'Work');
    expect(read.stages.single.collectionId, 'c');
    expect(read.checklistHistory['n'], ['milk']);
    expect(read.queue.single.data, {'title': 'Hello'});
    expect(read.syncIssues.single.statusCode, 404);
    expect(read.serverUpdatedAt, {'n': '2026-10-02T00:00:00.000Z'});
  });

  group('encoding', () {
    final now = DateTime.utc(2026, 11, 29);
    List<Note> notebook(int count) => [
      for (var i = 0; i < count; i++)
        Note(
          id: 'n$i',
          title: 'Note $i',
          content: 'A short note with enough text to resemble a real card.',
          kind: i.isEven ? NoteKind.text : NoteKind.checklist,
          items: [
            if (i.isOdd)
              for (var j = 0; j < 8; j++)
                ChecklistItem(id: 'i$i-$j', text: 'item $j', depth: j % 2),
          ],
          labelIds: {'l'},
          createdAt: now,
          updatedAt: now,
        ),
    ];

    test('writes the same JSON as the document', () {
      final notes = notebook(20);
      final doc = NotesCacheDoc(
        notes: notes,
        labels: const [Label(id: 'l', name: 'Work "quoted"')],
        checklistHistory: const {
          'n1': ['milk', 'bread'],
        },
        queue: const [
          PendingOp(PendingOpKind.patch, id: 'n', data: {'title': 'Hi'}),
        ],
        serverUpdatedAt: const {'n1': '2026-11-29T00:00:00.000Z'},
      );

      expect(doc.encode(), jsonEncode(doc.toJson()));
      // A second encode reuses what the first one wrote.
      expect(doc.encode(), jsonEncode(doc.toJson()));
    });

    test('an edited note is the only one encoded again', () {
      // Typing saves the snapshot about once a second; re-encoding every
      // unchanged note each time is what made large notebooks hitch.
      final notes = notebook(5000);
      NotesCacheDoc(notes: notes).encode();

      final edited = [...notes];
      edited[2500] = notes[2500].copyWith(content: 'Changed');
      final full = Stopwatch()..start();
      jsonEncode(NotesCacheDoc(notes: edited).toJson());
      full.stop();
      final incremental = Stopwatch()..start();
      final json = NotesCacheDoc(notes: edited).encode();
      incremental.stop();

      expect(json, contains('"content":"Changed"'));
      expect(
        incremental.elapsedMicroseconds,
        lessThan(full.elapsedMicroseconds ~/ 4),
      );
    });
  });

  test('an empty document reads as empty', () {
    final read = NotesCacheDoc.fromJson(const {});

    expect(read.notes, isEmpty);
    expect(read.queue, isEmpty);
  });

  test('navigation survives a JSON round trip', () {
    const doc = NavigationCacheDoc(
      activeWorkspaceId: 'w',
      collectionChoices: {'w': 'c'},
      workspaceViews: {'w': ViewSelection(NoteView.label, 'l')},
    );

    final json = jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>;
    final read = NavigationCacheDoc.fromJson(json);

    expect(read.activeWorkspaceId, 'w');
    expect(read.collectionChoices, {'w': 'c'});
    expect(read.workspaceViews['w']!.view, NoteView.label);
    expect(read.workspaceViews['w']!.labelId, 'l');
  });

  test('an unusable remembered view is dropped', () {
    final read = NavigationCacheDoc.fromJson({
      'workspace_views': {
        'w': {'view': 'label'},
        'v': {'view': 'no-such-view'},
      },
    });

    // A label view without a label, or an unknown view, is dropped.
    expect(read.workspaceViews, isEmpty);
  });
}
