import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skippy/api/api_client.dart';
import 'package:skippy/models/api_token.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/screens/settings_screen.dart';
import 'package:skippy/screens/workspace_settings_screen.dart';
import 'package:skippy/state/auth_store.dart';
import 'package:skippy/state/local_cache.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/settings_store.dart';
import 'package:skippy/util/app_fonts.dart';
import 'package:skippy/util/app_version.dart';
import 'package:skippy/util/backup.dart';
import 'package:skippy/widgets/settings/export_section.dart';
import 'package:skippy/widgets/settings/location_map_picker.dart';

import 'fake_api.dart';

/// Pump the Settings screen with a loaded settings store (its managed map is
/// whatever the FakeApi returns) and the notes store the export section needs.
/// Phone width, so [page] opens alone and no page means the index.
Future<SettingsStore> pumpSettings(
  WidgetTester tester,
  FakeApi api, {
  SettingsPage? page,
  AuthStore? authStore,
  Size size = const Size(500, 3000),
  bool loadNotes = false,
}) async {
  // Tall surface so the whole page builds (no lazy off-screen tiles).
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final settings = SettingsStore(api: api);
  await settings.load();
  final notes = NotesStore(api: api, currentUserId: 'u-me');
  if (loadNotes) {
    await notes.load();
  }
  final auth =
      authStore ??
      (AuthStore(api: ApiClient(baseUrl: 'http://unused'))..user = api.account);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: notes),
        ChangeNotifierProvider.value(value: auth),
      ],
      child: MaterialApp(home: SettingsScreen(page: page)),
    ),
  );
  await tester.pumpAndSettle();
  return settings;
}

void main() {
  testWidgets('the index names every page and says where each stands', (
    tester,
  ) async {
    final api = FakeApi();
    api.settings = {'llm_base_url': 'http://x/v1', 'llm_model': 'llama3.1'};
    await pumpSettings(tester, api);

    expect(find.text('Me Example'), findsOneWidget);
    expect(find.text('me@example.test'), findsOneWidget);
    for (final page in SettingsPage.topLevel.skip(1)) {
      expect(find.text(page.title), findsOneWidget, reason: page.title);
    }
    expect(find.text('Provider: llama3.1'), findsOneWidget);
    expect(find.text('Automatic theme · Comfortable grid'), findsOneWidget);

    await tester.tap(find.text('Reminders'));
    await tester.pumpAndSettle();
    expect(find.text('Reminders on this device'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Me Example'));
    await tester.pumpAndSettle();
    expect(find.text('Change your sign-in password'), findsOneWidget);
  });

  testWidgets('a phone goes into a feature and back up a page at a time', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpSettings(tester, api);
    await tester.tap(find.text('AI & search'));
    await tester.pumpAndSettle();
    expect(find.byType(Switch), findsNothing);
    expect(
      find.text('Allow AI assistants such as Claude to access your notes'),
      findsOneWidget,
    );

    await tester.tap(find.text('Assistant access (MCP)'));
    await tester.pumpAndSettle();
    await api.createApiToken('Agent', (
      scope: TokenScope.read,
      workspaceIds: null,
    ));
    await tester.pageBack();
    await tester.pumpAndSettle();
    // Counted again on the way back.
    expect(find.text('1 token can reach your notes'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Me Example'), findsOneWidget);
  });

  testWidgets('a wide window opens a feature in place, one step deeper', (
    tester,
  ) async {
    await pumpSettings(
      tester,
      FakeApi(),
      page: SettingsPage.ai,
      size: const Size(1200, 1600),
    );
    await tester.tap(find.text('Voice transcription'));
    await tester.pumpAndSettle();
    expect(find.text('Automatic transcription'), findsOneWidget);
    // Still in the split view, under the same index row.
    expect(find.text('Backup & import'), findsOneWidget);
    expect(find.text('AI & search'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Automatic transcription'), findsNothing);
    expect(find.text('Text recognition (OCR)'), findsOneWidget);

    // The system's back takes the same step.
    await tester.tap(find.text('Voice transcription'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Text recognition (OCR)'), findsOneWidget);
  });

  testWidgets('the index lists each workspace and opens its settings', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpSettings(tester, api, loadNotes: true);
    await tester.tap(find.text(api.workspaces['w-default']!.name));
    await tester.pumpAndSettle();
    expect(find.byType(WorkspaceSettingsScreen), findsOneWidget);
    await tester.tap(find.text('AI and services'));
    await tester.pumpAndSettle();
    expect(find.text('AI in this workspace'), findsOneWidget);
  });

  testWidgets('a wide window keeps the index beside the open page', (
    tester,
  ) async {
    await pumpSettings(tester, FakeApi(), size: const Size(1200, 1600));

    // Account opens first, next to the index.
    expect(find.text('Change your sign-in password'), findsOneWidget);
    expect(find.text('Backup & import'), findsOneWidget);

    await tester.tap(find.text('Backup & import'));
    await tester.pumpAndSettle();
    expect(find.text('Create backup'), findsOneWidget);
    expect(find.text('Change your sign-in password'), findsNothing);
    // Still one route: the page swapped in place.
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  // Choosing a page moves the selection the way choosing a collection does
  // in the sidebar: one wash slides from the old row to the new one.
  testWidgets('a wide window slides the selection to the chosen page', (
    tester,
  ) async {
    await pumpSettings(tester, FakeApi(), size: const Size(1200, 1600));
    final index = find.byType(ListView).first;
    Finder washes() =>
        find.descendant(of: index, matching: find.byType(AnimatedPositioned));
    Rect rowOf(String name) => tester.getRect(
      find.ancestor(
        of: find.descendant(of: index, matching: find.text(name)),
        matching: find.byType(InkWell),
      ),
    );

    expect(washes(), findsOneWidget);
    final from = tester.getRect(washes()).top;
    expect(from, closeTo(rowOf('Account').top, 1));

    await tester.tap(find.text('Backup & import'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final midway = tester.getRect(washes()).top;

    await tester.pumpAndSettle();
    final to = tester.getRect(washes()).top;
    expect(to, closeTo(rowOf('Backup & import').top, 1));
    expect(midway, greaterThan(from));
    expect(midway, lessThan(to));
  });

  // The open page's title starts where its group labels do, not 8px left
  // of everything under it.
  testWidgets('a wide window lines the page title up with its content', (
    tester,
  ) async {
    await pumpSettings(tester, FakeApi(), size: const Size(1200, 1600));

    final title = tester.getTopLeft(find.text('Account').last).dx;
    final group = tester.getTopLeft(find.text('Danger zone')).dx;
    expect(title, moreOrLessEquals(group, epsilon: 1));
  });

  testWidgets('settings shows client and server build versions', (
    tester,
  ) async {
    await pumpSettings(tester, FakeApi(), page: SettingsPage.about);

    expect(find.text('Client version'), findsOneWidget);
    expect(find.text(clientVersion), findsOneWidget);
    expect(find.text('Server version'), findsOneWidget);
    expect(find.text('test-server'), findsOneWidget);
  });

  testWidgets('backup and restore actions are available in settings', (
    tester,
  ) async {
    await pumpSettings(tester, FakeApi(), page: SettingsPage.data);

    expect(find.text('Create backup'), findsOneWidget);
    expect(find.text('Restore backup'), findsOneWidget);
  });

  testWidgets(
    'restore dialog lists backup workspaces and requires a selection',
    (tester) async {
      const backup = BackupBundle(
        workspaces: [
          BackupWorkspace(
            id: 'w-home',
            name: 'Home',
            isDefault: true,
            labels: [],
            stages: [],
            notes: [],
          ),
          BackupWorkspace(
            id: 'w-work',
            name: 'Work',
            isDefault: false,
            labels: [BackupLabel(id: 'l-work', name: 'Urgent')],
            stages: [BackupStage(id: 's-doing', name: 'Doing')],
            notes: [],
          ),
        ],
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: RestoreBackupDialog(backup: backup)),
        ),
      );

      expect(find.text('Choose workspaces to restore'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Replace and restore'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNWidgets(2));

      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();
      await tester.tap(find.byType(Checkbox).last);
      await tester.pump();
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Replace and restore'),
      );
      expect(button.onPressed, isNull);
    },
  );

  testWidgets('account settings expose name, email, and password editors', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpSettings(tester, api, page: SettingsPage.account);

    expect(find.text('Me Example'), findsOneWidget);
    expect(find.text('me@example.test'), findsOneWidget);
    expect(find.text('Change your sign-in password'), findsOneWidget);
    expect(find.text('Delete account'), findsOneWidget);
    expect(find.text('Danger zone'), findsOneWidget);
    // Deleting the account sits with the account, last.
    expect(
      tester.getTopLeft(find.text('Delete account')).dy,
      greaterThan(tester.getTopLeft(find.text('Password')).dy),
    );

    await tester.tap(find.text('Email').first);
    await tester.pumpAndSettle();
    expect(find.text('Change email'), findsOneWidget);
    expect(find.text('Current password'), findsOneWidget);
    expect(find.text('New email'), findsOneWidget);
  });

  testWidgets('account deletion requires a password and clears local state', (
    tester,
  ) async {
    late http.Request deletion;
    final client = MockClient((request) async {
      deletion = request;
      return http.Response('', 204, request: request);
    });
    final apiClient = ApiClient(
      baseUrl: 'http://server.example',
      httpClient: client,
    )..token = 'session-token';
    final auth = AuthStore(api: apiClient)
      ..user = const AuthUser(
        id: 'u-me',
        name: 'Me Example',
        email: 'me@example.test',
      )
      ..status = AuthStatus.signedIn;
    final cacheKey = notesCacheKey(apiClient.baseUrl, 'u-me');
    SharedPreferences.setMockInitialValues({
      'notes_cache_$cacheKey': '{"notes":[]}',
    });
    await pumpSettings(
      tester,
      FakeApi(),
      page: SettingsPage.account,
      authStore: auth,
    );

    await tester.tap(find.text('Delete account').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete account?'), findsOneWidget);
    expect(find.textContaining('cannot be undone'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Current password'),
      'hunter22',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Delete account'));
    await tester.pumpAndSettle();

    expect(deletion.method, 'DELETE');
    expect(deletion.url.path, '/api/auth/me');
    expect(deletion.headers['authorization'], 'Bearer session-token');
    expect(deletion.body, '{"current_password":"hunter22"}');
    expect(auth.status, AuthStatus.signedOut);
    expect(auth.user, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('notes_cache_$cacheKey'), isNull);
  });

  testWidgets('server-managed LLM fields are locked in the dialog', (
    tester,
  ) async {
    final api = FakeApi();
    api.managedSettings = {
      'llm_base_url': const ManagedSetting(
        secret: false,
        value: 'http://managed/v1',
      ),
      'llm_api_key': const ManagedSetting(secret: true),
    };
    await pumpSettings(tester, api, page: SettingsPage.aiProvider);

    // The AI provider row flags that something is server-managed.
    expect(find.text('Managed by the server'), findsWidgets);

    // Open the config dialog.
    await tester.ensureVisible(find.text('Server and model'));
    await tester.tap(find.text('Server and model'));
    await tester.pumpAndSettle();

    // The managed endpoint field is disabled; the untouched model field is not.
    final url = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Server URL').first,
    );
    expect(url.enabled, isFalse);
    final model = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Model').first,
    );
    expect(model.enabled, isNot(false));

    // The secret key field is masked and locked, never carrying a value.
    expect(find.text('•••••• (set by the server)'), findsOneWidget);
    expect(find.text('Set by the server'), findsWidgets);
  });

  testWidgets('with nothing managed, all LLM fields are editable', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpSettings(tester, api, page: SettingsPage.aiProvider);
    expect(find.text('Managed by the server'), findsNothing);

    await tester.ensureVisible(find.text('Server and model'));
    await tester.tap(find.text('Server and model'));
    await tester.pumpAndSettle();
    for (final label in const ['Server URL', 'API key', 'Model']) {
      final field = tester.widget<TextField>(
        find.widgetWithText(TextField, label).first,
      );
      expect(field.enabled, isNot(false), reason: '$label should be editable');
    }
  });

  testWidgets('embedding stats tile shows diagnostics and triggers a reindex', (
    tester,
  ) async {
    final api = FakeApi();
    final now = DateTime.utc(2026);
    api.notes['a'] = Note(id: 'a', createdAt: now, updatedAt: now);
    api.notes['b'] = Note(id: 'b', createdAt: now, updatedAt: now);
    await pumpSettings(tester, api, page: SettingsPage.aiSearch);

    // Diagnostics from the (fake) index are rendered.
    expect(find.text('Embedding index'), findsOneWidget);
    expect(find.text('fake-embedder'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);

    // The button re-embeds every note and shows a progress bar.
    api.reindexStatus = (running: false, done: 2, total: 2);
    await tester.ensureVisible(find.text('Re-run embeddings'));
    await tester.tap(find.text('Re-run embeddings'));
    await tester.pump(); // reindexEmbeddings resolves, progress starts
    expect(api.log, contains('reindexEmbeddings'));
    expect(api.reindexedCount, 2);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('0 / 2 embedded'), findsOneWidget);

    // The poll reports completion; the bar then clears and stats refresh.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(api.log, contains('fetchReindexStatus'));
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('embedding stats tile is hidden when search is unavailable', (
    tester,
  ) async {
    final api = FakeApi();
    api.capabilities = (
      semanticSearch: false,
      audioTranscription: false,
      imageOcr: false,
      passwordReset: false,
      ssoName: null,
      passwordLogin: true,
      registration: true,
      serverVersion: 'test-server',
    );
    await pumpSettings(tester, api, page: SettingsPage.aiSearch);
    expect(find.text('Embedding index'), findsNothing);
  });

  testWidgets('grid layout controls render and update the store', (
    tester,
  ) async {
    final api = FakeApi();
    final settings = await pumpSettings(
      tester,
      api,
      page: SettingsPage.appearance,
    );
    expect(settings.gridDensity, GridDensity.comfortable);
    expect(settings.gridWidth, GridWidth.medium);

    // Both control's presets are offered.
    for (final density in GridDensity.values) {
      expect(find.text(density.label), findsOneWidget);
    }
    for (final width in GridWidth.values) {
      expect(find.text(width.label), findsOneWidget);
    }
    expect(find.text(GridDensity.comfortable.blurb), findsOneWidget);

    await tester.ensureVisible(find.text('Compact'));
    await tester.tap(find.text('Compact'));
    await tester.pumpAndSettle();
    expect(settings.gridDensity, GridDensity.compact);

    await tester.ensureVisible(find.text('Full'));
    await tester.tap(find.text('Full'));
    await tester.pumpAndSettle();
    expect(settings.gridWidth, GridWidth.full);
  });

  testWidgets('date format uses the standard form dropdown', (tester) async {
    final api = FakeApi();
    final settings = await pumpSettings(
      tester,
      api,
      page: SettingsPage.appearance,
    );

    expect(settings.dateFormat, AppDateFormat.dayFirst);
    expect(settings.use24hTime, isTrue);

    final picker = find.byType(DropdownButtonFormField<AppDateFormat>);
    await tester.ensureVisible(picker);
    await tester.tap(picker);
    await tester.pumpAndSettle();

    expect(find.text('Day.month.year (15.07.2026)'), findsOneWidget);

    await tester.tap(find.text('Day.month.year (15.07.2026)'));
    await tester.pumpAndSettle();
    expect(settings.dateFormat, AppDateFormat.numericEU);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('the font dropdown sets the app typeface', (tester) async {
    final settings = await pumpSettings(
      tester,
      FakeApi(),
      page: SettingsPage.appearance,
    );
    expect(settings.font, AppFont.system);

    final picker = find.byType(DropdownButtonFormField<AppFont>);
    await tester.ensureVisible(picker);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lora').last);
    await tester.pumpAndSettle();

    expect(settings.font, AppFont.lora);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('saved locations can be created in settings', (tester) async {
    final settings = await pumpSettings(
      tester,
      FakeApi(),
      page: SettingsPage.reminders,
    );

    await tester.ensureVisible(find.text('Add saved location'));
    await tester.tap(find.text('Add saved location'));
    await tester.pumpAndSettle();

    // The place is picked on a map; the coordinate fields are the precise
    // way to say the same thing.
    expect(find.byType(LocationMapPicker), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Home');
    await tester.enterText(
      find.widgetWithText(TextField, 'Latitude'),
      '46.948',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Longitude'),
      '7.4474',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(settings.savedLocations.single.name, 'Home');
    expect(find.text('Home'), findsOneWidget);
    expect(find.textContaining('150 m radius'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a speech service is tested, then saved', (tester) async {
    final api = FakeApi();
    final settings = await pumpSettings(
      tester,
      api,
      page: SettingsPage.aiTranscription,
    );
    await tester.scrollUntilVisible(
      find.text('Transcription service'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Transcription service'));
    await tester.pumpAndSettle();

    FilledButton save() =>
        tester.widget(find.widgetWithText(FilledButton, 'Save'));
    Finder field(String label) => find.widgetWithText(TextField, label);
    await tester.enterText(field('Server URL'), 'http://speech/v1');
    await tester.pump();
    expect(save().onPressed, isNull, reason: 'it needs a model');

    // Whisper has neither a key nor a model.
    await tester.tap(find.text('Whisper'));
    await tester.pumpAndSettle();
    expect(field('Model'), findsNothing);
    expect(save().onPressed, isNotNull);

    await tester.tap(find.text('Test connection'));
    await tester.pumpAndSettle();
    expect(find.text('Connected'), findsOneWidget);
    expect(api.lastServiceTest!.$2['transcribe_url'], 'http://speech/v1');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(settings.serviceValues['transcribe_type'], 'whisper');
    expect(find.text('Custom service (speech)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}
