import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:skippy/models/chat.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/models/workspace.dart';
import 'package:skippy/screens/chat_screen.dart';
import 'package:skippy/screens/settings_screen.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/settings_store.dart';

import 'fake_api.dart';
import 'finders.dart';

void main() {
  group('ChatEvent.fromJson', () {
    test('parses every frame type and ignores unknown ones', () {
      final sources = ChatEvent.fromJson({
        'type': 'sources',
        'notes': [
          {'id': 'n1', 'title': 'Groceries'},
          {'id': 'n2'}, // title may be absent
        ],
      });
      expect(sources, isA<ChatSourcesEvent>());
      final list = (sources as ChatSourcesEvent).notes;
      expect(list.length, 2);
      expect(list[0].id, 'n1');
      expect(list[0].title, 'Groceries');
      expect(list[1].title, '');

      final delta = ChatEvent.fromJson({'type': 'delta', 'text': 'hi'});
      expect((delta as ChatDeltaEvent).text, 'hi');

      expect(ChatEvent.fromJson({'type': 'done'}), isA<ChatDoneEvent>());

      final error = ChatEvent.fromJson({'type': 'error', 'message': 'boom'});
      expect((error as ChatErrorEvent).message, 'boom');

      final created = ChatEvent.fromJson({
        'type': 'created',
        'action': 'append',
        'note': {'id': 'n3', 'title': 'Groceries'},
        'undo': {'title': 'Before'},
      });
      expect(created, isA<ChatCreatedEvent>());
      expect((created as ChatCreatedEvent).action, 'append');
      expect(created.note.id, 'n3');
      expect(created.undo['title'], 'Before');
      // A created frame without a note object is ignored, not a crash.
      expect(ChatEvent.fromJson({'type': 'created'}), isNull);

      // Forward compatibility: unknown frames are skipped, not crashes.
      expect(ChatEvent.fromJson({'type': 'telemetry'}), isNull);
      expect(ChatEvent.fromJson({}), isNull);
    });
  });

  group('ChatScreen', () {
    late FakeApi api;
    late NotesStore store;
    late SettingsStore settings;

    setUp(() {
      api = FakeApi();
      store = NotesStore(api: api, currentUserId: 'u-me');
      settings = SettingsStore(api: api);
    });

    tearDown(() {
      store.dispose();
      settings.dispose();
    });

    Widget harness(Widget child) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider.value(value: settings),
      ],
      child: MaterialApp(home: child),
    );

    FilledButton sendButton(WidgetTester tester) => tester.widget<FilledButton>(
      find.ancestor(
        of: find.byIcon(Icons.arrow_upward),
        matching: find.byType(FilledButton),
      ),
    );

    testWidgets('a turn streams deltas into one bubble with source chips', (
      tester,
    ) async {
      api.chatScript = const [
        ChatSourcesEvent([ChatSource(id: 'n1', title: 'Groceries')]),
        ChatDeltaEvent('You need '),
        ChatDeltaEvent('milk.'),
        ChatDoneEvent(),
      ];
      await tester.pumpWidget(harness(const ChatScreen()));

      await tester.enterText(find.byType(TextField), 'what do I need?');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();

      expect(api.log, contains('chat:what do I need?'));
      expect(find.text('what do I need?'), findsOneWidget); // user bubble
      expect(find.text('You need milk.'), findsOneWidget); // merged deltas
      expect(find.text('Groceries'), findsOneWidget); // source chip
      // Turn finished: sending unlocks again (the composer itself is never
      // disabled).
      expect(sendButton(tester).onPressed, isNotNull);
    });

    testWidgets('read-only is remembered and sent with the open collection', (
      tester,
    ) async {
      api.chatScript = const [ChatDeltaEvent('Read only.'), ChatDoneEvent()];
      await tester.pumpWidget(harness(const ChatScreen()));

      await tester.tap(findAction('Read-only'));
      await tester.pump();
      expect(settings.chatReadOnly, isTrue);

      await tester.enterText(find.byType(TextField), 'archive it');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();

      expect(api.lastChatReadOnly, isTrue);
      expect(api.lastChatCollectionId, store.activeCollection?.id);
    });

    testWidgets('reads the open workspace until told to read them all', (
      tester,
    ) async {
      api.workspaces['w-work'] = const Workspace(id: 'w-work', name: 'Work');
      await store.load();
      api.chatScript = const [
        ChatSourcesEvent([ChatSource(id: 'n1', title: 'Groceries')]),
        ChatDeltaEvent('Milk.'),
        ChatDoneEvent(),
      ];
      await tester.pumpWidget(harness(const ChatScreen()));

      Future<void> ask() async {
        await tester.enterText(find.byType(TextField), 'what do I need?');
        await tester.tap(findAction('Send'));
        await tester.pumpAndSettle();
      }

      await ask();
      expect(api.lastChatWorkspaceId, store.activeWorkspaceId);

      await tester.tap(find.byKey(const Key('chat-reach')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All workspaces'));
      await tester.pumpAndSettle();
      await ask();
      expect(api.lastChatWorkspaceId, isNull);
      expect(find.text('Searched: All workspaces'), findsOneWidget);
    });

    // The question sits on the accent fill, so it takes the accent's own
    // foreground; the default ink is white in dark mode, unreadable on it.
    testWidgets('the question is legible on its bubble in dark mode', (
      tester,
    ) async {
      api.chatScript = const [ChatDeltaEvent('Yes.'), ChatDoneEvent()];
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: store),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: MaterialApp(theme: ThemeData.dark(), home: const ChatScreen()),
        ),
      );

      await tester.enterText(find.byType(TextField), 'is it legible?');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();

      final scheme = Theme.of(
        tester.element(find.byType(ChatScreen)),
      ).colorScheme;
      final text = tester.widget<RichText>(
        find.descendant(
          of: find.text('is it legible?'),
          matching: find.byType(RichText),
        ),
      );
      expect(text.text.style?.color, scheme.onPrimaryContainer);
    });

    testWidgets('a write turn shows a chip that opens the created note', (
      tester,
    ) async {
      api.chatScript = const [
        ChatCreatedEvent(
          action: 'create',
          note: ChatSource(id: 'n9', title: 'Groceries'),
        ),
        ChatDeltaEvent('Created a checklist "Groceries" with 2 items.'),
        ChatDoneEvent(),
      ];
      await tester.pumpWidget(harness(const ChatScreen()));

      await tester.enterText(find.byType(TextField), 'make a grocery list');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();

      // The confirmation text and a "Created: Groceries" chip both render.
      expect(
        find.text('Created a checklist "Groceries" with 2 items.'),
        findsOneWidget,
      );
      expect(find.textContaining('Created: Groceries'), findsOneWidget);
      // The write turn also refreshes the local note store.
      expect(api.log, contains('fetchNotes'));
    });

    testWidgets('an agent change can be undone from its chat turn', (
      tester,
    ) async {
      api.notes['n9'] = Note(
        id: 'n9',
        title: 'Changed',
        content: 'New text',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      await store.load();
      api.chatScript = const [
        ChatCreatedEvent(
          action: 'update',
          note: ChatSource(id: 'n9', title: 'Changed'),
          undo: {'title': 'Original', 'content': 'Old text'},
        ),
        ChatDeltaEvent('Updated the note.'),
        ChatDoneEvent(),
      ];
      await tester.pumpWidget(harness(const ChatScreen()));

      await tester.enterText(find.byType(TextField), 'rewrite it');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Undo'));
      await tester.pumpAndSettle();

      expect(api.notes['n9']!.title, 'Original');
      expect(api.notes['n9']!.content, 'Old text');
      expect(find.text('Undone'), findsOneWidget);
    });

    testWidgets('assistant responses render Markdown formatting', (
      tester,
    ) async {
      api.chatScript = const [
        ChatDeltaEvent('**Important**\n\n- Milk\n- Eggs'),
        ChatDoneEvent(),
      ];
      await tester.pumpWidget(harness(const ChatScreen()));

      await tester.enterText(find.byType(TextField), 'show my groceries');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();

      expect(find.byType(MarkdownBody), findsOneWidget);
      expect(find.text('Important'), findsOneWidget);
      expect(find.text('Milk'), findsOneWidget);
      // The user's own message remains literal plain text.
      expect(find.text('show my groceries'), findsOneWidget);
    });

    testWidgets('the composer stays focused through a turn, ready for the '
        'follow-up', (tester) async {
      await tester.pumpWidget(harness(const ChatScreen()));
      await tester.pump(); // autofocus lands

      // First question, submitted with the keyboard like a real user.
      await tester.enterText(find.byType(TextField), 'first question');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(find.text('Hello there.'), findsOneWidget); // default script

      // The reported bug: disabling the field while the answer streamed tore
      // down the platform text input, and (on Firefox) the composer never
      // came back to life. The field must still own focus once the reply is
      // done so the user can just keep typing.
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.enabled, isNot(false)); // never disabled, even mid-turn
      expect(field.focusNode!.hasFocus, isTrue);

      // And a second turn round-trips.
      await tester.enterText(find.byType(TextField), 'second question');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(api.log.where((e) => e.startsWith('chat:')).length, 2);
      expect(find.text('second question'), findsOneWidget);
    });

    testWidgets('new conversation clears the turns and the sent history', (
      tester,
    ) async {
      await tester.pumpWidget(harness(const ChatScreen()));

      // No conversation yet: nothing to clear.
      final newConv = findAction('New conversation');
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(of: newConv, matching: find.byType(IconButton)),
            )
            .onPressed,
        isNull,
      );

      // Two turns build up history.
      await tester.enterText(find.byType(TextField), 'first');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'second');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();
      expect(api.lastChatHistory, hasLength(2)); // first turn's user+assistant

      await tester.tap(newConv);
      await tester.pumpAndSettle();

      // Conversation gone, empty hint back.
      expect(find.text('first'), findsNothing);
      expect(find.textContaining('answers cite the notes'), findsOneWidget);

      // The next turn starts from scratch.
      await tester.enterText(find.byType(TextField), 'fresh start');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();
      expect(api.lastChatHistory, isEmpty);
      expect(find.text('fresh start'), findsOneWidget);
    });

    testWidgets('a server error before any text becomes an error bubble', (
      tester,
    ) async {
      api.chatScript = const [
        ChatSourcesEvent([]),
        ChatErrorEvent('configure an AI provider in Settings to use chat'),
      ];
      await tester.pumpWidget(harness(const ChatScreen()));

      await tester.enterText(find.byType(TextField), 'hello?');
      await tester.tap(findAction('Send'));
      await tester.pumpAndSettle();

      expect(
        find.text('configure an AI provider in Settings to use chat'),
        findsOneWidget,
      );
      // Sending recovers so the user can retry.
      expect(sendButton(tester).onPressed, isNotNull);
    });
  });

  group('Settings AI page', () {
    late FakeApi api;
    late NotesStore store;
    late SettingsStore settings;

    setUp(() {
      api = FakeApi();
      store = NotesStore(api: api, currentUserId: 'u-me');
      settings = SettingsStore(api: api);
    });

    tearDown(() {
      store.dispose();
      settings.dispose();
    });

    Widget harness() => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider.value(value: settings),
      ],
      child: const MaterialApp(
        home: SettingsScreen(page: SettingsPage.aiProvider),
      ),
    );

    testWidgets('provider dialog saves the config', (tester) async {
      await tester.pumpWidget(harness());
      await tester.scrollUntilVisible(find.text('Server and model'), 200);
      await tester.ensureVisible(find.text('Server and model'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Server and model'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Server URL'),
        'https://api.openai.com/v1',
      );
      await tester.enterText(find.widgetWithText(TextField, 'API key'), 'sk-x');
      await tester.enterText(
        find.widgetWithText(TextField, 'Model'),
        'gpt-5-mini',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(settings.llmBaseUrl, 'https://api.openai.com/v1');
      expect(settings.llmApiKey, 'sk-x');
      expect(settings.llmModel, 'gpt-5-mini');
      expect(settings.llmConfigured, isTrue);
      await tester.pump(const Duration(milliseconds: 700));
    });

    testWidgets('behavior dialog saves the prompt and change permissions', (
      tester,
    ) async {
      await tester.pumpWidget(harness());
      await tester.scrollUntilVisible(find.text('AI behavior'), 200);
      await tester.tap(find.text('AI behavior'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Custom instructions'),
        'Reply in French',
      );
      await tester.tap(find.text('Create notes'));
      await tester.ensureVisible(find.text('Organize notes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Organize notes'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(settings.llmPrompt, 'Reply in French');
      expect(settings.llmChatCreateEnabled, isFalse);
      expect(settings.llmChatEditEnabled, isTrue);
      expect(settings.llmChatOrganizeEnabled, isFalse);
      await tester.pump(const Duration(milliseconds: 700));
    });

    testWidgets('rewrite tasks can be edited, removed, and added', (
      tester,
    ) async {
      await tester.pumpWidget(harness());
      await tester.scrollUntilVisible(find.text('AI rewrite tasks'), 200);
      await tester.tap(find.text('AI rewrite tasks'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Clean up this note'), findsOneWidget);
      await tester.tap(find.text('Make concise'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Task name'),
        'Shorten',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Prompt'),
        'Keep only the essentials.',
      );
      await tester.tap(find.text('Save').last);
      await tester.pumpAndSettle();

      await tester.tap(findAction('Remove Fix grammar'));
      await tester.tap(find.text('Add task'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Task name'),
        'Friendlier',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Prompt'),
        'Use a warmer tone.',
      );
      await tester.tap(find.text('Save').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(settings.llmRewriteTasks.map((task) => task.name), [
        'Shorten',
        'Friendlier',
      ]);
      expect(settings.llmRewriteTasks.first.id, 'concise');
      await tester.pump(const Duration(milliseconds: 700));
    });
  });
}
