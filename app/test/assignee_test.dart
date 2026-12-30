import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/models/workspace.dart';
import 'package:skippy/state/note_availability.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/util/search_query.dart';
import 'package:skippy/widgets/assignee.dart';

import 'fake_api.dart';
import 'finders.dart';
import 'notes_store_test.dart' show serverNote;
import 'widget_test.dart' show homeApp;

const _me = UserRef(id: 'u-me', name: 'Ada');
const _bob = UserRef(id: 'u-bob', name: 'Bob');
const _zoe = UserRef(id: 'u-zoe', name: 'Zoe');

void main() {
  late FakeApi api;
  late NotesStore store;

  setUp(() {
    api = FakeApi();
    final home = api.workspaces['w-default']!;
    api.workspaces['w-default'] = Workspace(
      id: home.id,
      name: home.name,
      collections: home.collections,
      isDefault: true,
      owner: _me,
      members: const [_zoe, _bob],
    );
    api.workspaces['w-solo'] = Workspace(
      id: 'w-solo',
      name: 'Solo',
      collections: const [
        NoteCollection(id: 'solo', workspaceId: 'w-solo', name: 'General'),
      ],
      owner: _me,
    );
    api.notes['n1'] = serverNote(
      'n1',
      title: 'Groceries',
      workspaceId: 'w-default',
    );
    store = NotesStore(api: api, currentUserId: 'u-me');
  });

  tearDown(() => store.dispose());

  test('a note goes to someone at once, and reaches the server', () async {
    await store.load();
    store.assignNote('n1', _bob);
    expect(store.noteById('n1')!.assignee?.name, 'Bob');
    await pumpEventQueue();
    expect(api.notes['n1']!.assignee?.id, 'u-bob');

    store.assignNote('n1', null);
    expect(store.noteById('n1')!.assignee, isNull);
    await pumpEventQueue();
    expect(api.notes['n1']!.assignee, isNull);
  });

  test('people are listed with the user first, then by name', () async {
    await store.load();
    final people = store.peopleOn(store.noteById('n1')!);
    expect(people.map((p) => p.name), ['Ada', 'Bob', 'Zoe']);
  });

  test('a note nobody else can open is not assignable', () async {
    api.notes['alone'] = serverNote('alone').copyWith(workspaceId: 'w-solo');
    await store.load();
    bool canAssign(String id) =>
        NoteAvailability(store, store.noteById(id)).canAssign;
    expect(canAssign('n1'), isTrue);
    expect(canAssign('alone'), isFalse);
  });

  test('losing access clears the assignee', () async {
    await store.load();
    store.assignNote('n1', _bob);
    store.removeWorkspaceMember('w-default', 'u-bob');
    expect(store.noteById('n1')!.assignee, isNull);

    store.assignNote('n1', _zoe);
    store.moveNoteToWorkspace('n1', 'w-solo');
    expect(store.noteById('n1')!.assignee, isNull);
  });

  test('the assignee survives the offline cache', () {
    final note = serverNote('n1').copyWith(assignee: _bob);
    expect(Note.fromJson(note.toJson()).assignee?.name, 'Bob');
  });

  test('assignee: finds me, no one, anyone, and people by name', () {
    final mine = serverNote('mine').copyWith(assignee: _me);
    final bobs = serverNote('bobs').copyWith(
      assignee: const UserRef(id: 'u-bob', name: 'Bob Ray'),
    );
    final free = serverNote('free');
    List<String> found(String query, {String user = 'u-me'}) {
      final context = SearchContext(const [], currentUserId: user);
      final parsed = parseSearchQuery(query);
      return [
        for (final note in [mine, bobs, free])
          if (parsed.matches(note, context)) note.id,
      ];
    }

    expect(found('assignee:me'), ['mine']);
    expect(found('assignee:me', user: 'u-bob'), ['bobs']);
    expect(found('assignee:none'), ['free']);
    expect(found('assignee:any'), ['mine', 'bobs']);
    expect(found('assignee:"bob ray"'), ['bobs']);
    expect(found('notassignee:me'), ['bobs', 'free']);
  });

  testWidgets('the picker assigns, and the card shows who has it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    expect(find.byType(PersonAvatar), findsNothing);

    final context = tester.element(find.text('Groceries'));
    AssigneeSheet.show(context, ['n1']);
    await tester.pumpAndSettle();
    expect(find.text('Ada (you)'), findsOneWidget);
    await tester.tap(find.text('Bob'));
    await tester.pumpAndSettle();

    expect(store.noteById('n1')!.assignee?.id, 'u-bob');
    expect(find.byType(PersonAvatar), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the open note\'s menu assigns, and names who has it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('note-action-assign'));
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bob'));
    await tester.pumpAndSettle();
    expect(store.noteById('n1')!.assignee?.id, 'u-bob');

    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: row, matching: find.text('Bob')),
      findsOneWidget,
    );
  });

  testWidgets('a picker left without a choice goes back to the note menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    await tester.tap(findAction('Note actions'));
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('note-action-assign'));
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Bob'), findsOneWidget);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.text('Bob'), findsNothing);
    expect(row, findsOneWidget);

    // A choice is the end of the errand, so the menu goes too.
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bob'));
    await tester.pumpAndSettle();
    expect(row, findsNothing);
  });
}
