import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../l10n/l10n.dart';
import '../models/account_service.dart';
import '../models/note.dart';
import '../models/notify_channels.dart';
import '../models/saved_location.dart';
import '../models/workspace.dart';
import '../theme.dart';
import '../util/app_fonts.dart';

/// One entry in the user's note-color palette.
class PaletteEntry {
  final String key;
  final String name;
  final Color light;
  final Color dark;

  const PaletteEntry({
    required this.key,
    required this.name,
    required this.light,
    required this.dark,
  });

  PaletteEntry copyWith({String? name, Color? light, Color? dark}) =>
      PaletteEntry(
        key: key,
        name: name ?? this.name,
        light: light ?? this.light,
        dark: dark ?? this.dark,
      );

  static String colorToHex(Color c) {
    String channel(double v) =>
        (v * 255).round().toRadixString(16).padLeft(2, '0');
    return '#${channel(c.r)}${channel(c.g)}${channel(c.b)}'.toUpperCase();
  }

  static Color? hexToColor(String? hex) {
    if (hex == null) return null;
    final cleaned = hex.replaceFirst('#', '').trim();
    if (cleaned.length != 6) return null;
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return null;
    return Color(0xFF000000 | value);
  }

  /// The name to show: a stock colour still under its stock name is shown in
  /// the app's language, one the user renamed as they wrote it.
  String get label {
    for (final stock in kDefaultPalette) {
      if (stock.key == key && stock.name == name) {
        return L10n.current.colorName(key);
      }
    }
    return name;
  }

  /// The colour to draw this entry as in [brightness]. The stock colours are
  /// drawn softer than the Keep colours they are stored as (see
  /// [_kSoftFills]); a colour the user picked is drawn as picked, and the
  /// stored palette is never rewritten.
  Color fill(Brightness brightness) {
    final light = brightness == Brightness.light;
    final stored = light ? this.light : dark;
    final soft = _kSoftFills[key];
    if (soft == null) {
      return stored;
    }

    for (final stock in kDefaultPalette) {
      if (stock.key == key && (light ? stock.light : stock.dark) == stored) {
        return light ? soft.light : soft.dark;
      }
    }
    return stored;
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'name': name,
    'light': colorToHex(light),
    'dark': colorToHex(dark),
  };

  static PaletteEntry? fromJson(Map<String, dynamic> json) {
    final key = json['key'] as String?;
    final light = hexToColor(json['light'] as String?);
    final dark = hexToColor(json['dark'] as String?);
    if (key == null || key.isEmpty || light == null || dark == null) {
      return null;
    }
    return PaletteEntry(
      key: key,
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? (json['name'] as String).trim()
          : key,
      light: light,
      dark: dark,
    );
  }
}

/// How the stock palette is drawn: mid-depth tints in light, muted ones in dark,
/// instead of the saturated Keep colours it is stored as.
const Map<String, ({Color light, Color dark})> _kSoftFills = {
  'red': (light: Color(0xFFF4B9B3), dark: Color(0xFF3D2423)),
  'orange': (light: Color(0xFFF7C994), dark: Color(0xFF3D2C1C)),
  'yellow': (light: Color(0xFFF2DA7E), dark: Color(0xFF39321A)),
  'green': (light: Color(0xFFBBDFAA), dark: Color(0xFF213322)),
  'teal': (light: Color(0xFFA5DACF), dark: Color(0xFF1A3331)),
  'blue': (light: Color(0xFFB0CBF0), dark: Color(0xFF1D2B3D)),
  'gray': (light: Color(0xFFD6D4D0), dark: Color(0xFF2A2927)),
};

/// The default 8 colors, the palette users start from and can reset to.
const List<PaletteEntry> kDefaultPalette = [
  PaletteEntry(
    key: 'red',
    name: 'Red',
    light: Color(0xFFF28B82),
    dark: Color(0xFF5C2B29),
  ),
  PaletteEntry(
    key: 'orange',
    name: 'Orange',
    light: Color(0xFFFBBC04),
    dark: Color(0xFF614A19),
  ),
  PaletteEntry(
    key: 'yellow',
    name: 'Yellow',
    light: Color(0xFFFFF475),
    dark: Color(0xFF635D19),
  ),
  PaletteEntry(
    key: 'green',
    name: 'Green',
    light: Color(0xFFCCFF90),
    dark: Color(0xFF345920),
  ),
  PaletteEntry(
    key: 'teal',
    name: 'Teal',
    light: Color(0xFFA7FFEB),
    dark: Color(0xFF16504B),
  ),
  PaletteEntry(
    key: 'blue',
    name: 'Blue',
    light: Color(0xFFAECBFA),
    dark: Color(0xFF2D555E),
  ),
  PaletteEntry(
    key: 'gray',
    name: 'Gray',
    light: Color(0xFFE8EAED),
    dark: Color(0xFF3C3F43),
  ),
];

enum AppDateFormat {
  monthFirst,
  dayFirst,
  numericUS,
  numericEU,
  iso;

  String get label {
    final l10n = L10n.current;
    return switch (this) {
      AppDateFormat.monthFirst => l10n.dateFormatMonthFirst,
      AppDateFormat.dayFirst => l10n.dateFormatDayFirst,
      AppDateFormat.numericUS => l10n.dateFormatNumericUs,
      AppDateFormat.numericEU => l10n.dateFormatNumericEu,
      AppDateFormat.iso => l10n.dateFormatIso,
    };
  }

  String get example {
    final jul = L10n.current.monthShortNames[6];
    return switch (this) {
      AppDateFormat.monthFirst => '$jul 15, 2026',
      AppDateFormat.dayFirst => '15 $jul 2026',
      AppDateFormat.numericUS => '07/15/2026',
      AppDateFormat.numericEU => '15.07.2026',
      AppDateFormat.iso => '2026-07-15',
    };
  }
}

/// How tightly the note grid packs cards. Drives the auto-column layout in the
/// home grid: [targetWidth] is the ideal card width the layout aims for and
/// [maxColumns] caps how many fit. It's paired with a [GridWidth], which caps
/// how wide the whole centered grid may grow. Comfortable + [GridWidth.medium]
/// reproduces the app's original layout, so nothing changes until a preset is
/// picked.
enum GridDensity {
  compact(targetWidth: 200, maxColumns: 8),
  comfortable(targetWidth: 250, maxColumns: 6),
  spacious(targetWidth: 320, maxColumns: 5);

  final double targetWidth;
  final int maxColumns;

  String get label {
    final l10n = L10n.current;
    return switch (this) {
      GridDensity.compact => l10n.gridCompact,
      GridDensity.comfortable => l10n.gridComfortable,
      GridDensity.spacious => l10n.gridSpacious,
    };
  }

  String get blurb {
    final l10n = L10n.current;
    return switch (this) {
      GridDensity.compact => l10n.gridCompactHint,
      GridDensity.comfortable => l10n.gridComfortableHint,
      GridDensity.spacious => l10n.gridSpaciousHint,
    };
  }

  const GridDensity({required this.targetWidth, required this.maxColumns});
}

/// How wide the centered note grid is allowed to grow on large displays. The
/// grid always stays centered; this only caps its maximum width. [Full] removes
/// the cap so the grid spreads edge-to-edge. [medium] (1400px) matches the
/// app's original fixed width.
enum GridWidth {
  narrow(maxWidth: 1100),
  medium(maxWidth: 1400),
  wide(maxWidth: 1800),
  full(maxWidth: double.infinity);

  final double maxWidth;
  const GridWidth({required this.maxWidth});

  String get label {
    final l10n = L10n.current;
    return switch (this) {
      GridWidth.narrow => l10n.gridNarrow,
      GridWidth.medium => l10n.gridMedium,
      GridWidth.wide => l10n.gridWide,
      GridWidth.full => l10n.gridFull,
    };
  }
}

/// Per-user preferences, synced to the server as an opaque JSON document so
/// they follow the user across devices. All reads are safe against missing
/// or malformed fields (unknown values fall back to defaults).
class SettingsStore extends ChangeNotifier {
  final Api api;

  ThemeMode themeMode = ThemeMode.system;
  Color accentColor = kDefaultAccent;
  AppFont font = AppFont.system;

  /// The language the app is shown in, the device's by default.
  AppLanguage language = AppLanguage.system;

  AppDateFormat dateFormat = AppDateFormat.dayFirst;

  /// The day calendars open their weeks on. Countries that write the month
  /// first also start the week on Sunday.
  int get firstWeekday =>
      dateFormat == AppDateFormat.monthFirst ||
          dateFormat == AppDateFormat.numericUS
      ? DateTime.sunday
      : DateTime.monday;

  bool use24hTime = true;
  bool defaultListMode = false;
  GridDensity gridDensity = GridDensity.comfortable;
  GridWidth gridWidth = GridWidth.medium;

  /// The kind a new note starts as from the desktop composer and the `n`
  /// shortcut. Audio is never a default: it needs a recording first.
  NoteKind defaultNoteKind = NoteKind.text;

  /// Kinds left out of the new-note buttons and shortcuts. Stored as the
  /// hidden ones, so a kind added later shows up until someone hides it.
  /// Text is always offered: it is what everything else falls back to.
  /// Replaced, never changed in place, so a widget can select it by identity.
  Set<NoteKind> hiddenNoteKinds = const {};

  /// Whether the new-note buttons and shortcuts offer [kind].
  bool offersKind(NoteKind kind) => !hiddenNoteKinds.contains(kind);

  /// Personal board exits, keyed by collection id. They change how this user
  /// sees the board, not the workspace's shared stage taxonomy.
  Map<String, Set<String>> boardExitColumns = {};
  List<PaletteEntry> palette = List.of(kDefaultPalette);
  bool loaded = false;

  /// Whether the server's document was ever read. [loaded] alone may mean
  /// offline with the defaults, which say nothing about what the user chose.
  bool fetched = false;

  // Services this server provides to every workspace. An account can bring
  // its own instead ([serviceValues]), so what a workspace really has is on
  // its [WorkspaceAi].
  bool semanticSearchCapable = false;
  bool audioTranscriptionCapable = false;
  bool imageOcrCapable = false;
  String? serverVersion;
  bool semanticSearchEnabled = true;

  // Whether the in-search "rank by meaning" (✨) toggle is on. Unlike the
  // feature toggle above this is the user's live search-mode preference, and
  // it's persisted so it survives closing the app. Defaults off (keyword
  // search) to match the plain-search-first behavior.
  bool semanticRanking = false;

  /// Whether a checklist opens with its checked items shown: the last choice
  /// made in any checklist, so folding the section away keeps it folded.
  bool showCheckedItems = false;

  /// The account's own services, by settings-document key.
  Map<String, String> serviceValues = {};

  bool serverHas(AccountService service) => switch (service) {
    AccountService.search => semanticSearchCapable,
    AccountService.transcription => audioTranscriptionCapable,
    AccountService.imageText => imageOcrCapable,
  };

  /// Whether a workspace with [ai] is searched by meaning. A server older
  /// than per-account services only reports what it provides itself.
  bool searchReadyIn(WorkspaceAi ai) =>
      ai.switches.search && (ai.searchReady || semanticSearchCapable);

  bool transcriptionReadyIn(WorkspaceAi ai) =>
      ai.switches.transcription &&
      (ai.transcriptionReady || audioTranscriptionCapable);

  bool semanticSearchIn(WorkspaceAi ai) =>
      semanticSearchEnabled && searchReadyIn(ai);

  /// Whether a new recording is transcribed without asking. Read by the
  /// server from `transcribe_audio`; retrying a clip still transcribes it.
  bool transcribeAudio = true;
  bool transcribesAudioIn(WorkspaceAi ai) =>
      transcribeAudio && transcriptionReadyIn(ai);

  // LLM integration (OpenAI-compatible endpoint; Ollama works via its /v1
  // API). Unlike the features above there is no server capability: each user
  // brings their own endpoint/key/model, and the backend reads these same
  // llm_* keys out of the settings document to run AI in the workspaces the
  // user owns. Which features run is each workspace's switches, not here.
  String llmBaseUrl = '';
  String llmApiKey = '';
  String llmModel = '';
  String llmPrompt = '';
  bool autoSummarizeLinks = false;
  UrlSummaryLength linkSummaryLength = UrlSummaryLength.short;
  List<NoteRewriteTask> llmRewriteTasks = kDefaultNoteRewriteTasks;

  /// Id of the rewrite task the server runs on each new audio transcript in
  /// the workspaces this user owns; empty leaves transcripts as heard.
  String llmTranscriptTask = '';
  bool llmChatCreateEnabled = true;
  bool llmChatEditEnabled = true;
  bool llmChatOrganizeEnabled = true;

  /// The chat screen's own switch: answer only, never change notes. Personal,
  /// unlike the workspace owner's create/edit/organize permissions above.
  bool chatReadOnly = false;

  // Settings keys the self-hoster pinned via server env vars (backend
  // `config.rs`). A present key is locked in the UI and its value is
  // authoritative; secret keys carry no value. Fetched from
  // /api/managed-settings, not persisted. See [_applyManaged].
  Map<String, ManagedSetting> managed = {};

  /// Is this settings-document key server-managed (and thus locked)?
  bool isManaged(String key) => managed.containsKey(key);

  /// What the user's own settings document held for each manageable key,
  /// snapshotted before [_applyManaged] overlays the server's values on top.
  /// [toJson] re-emits these for managed keys: the fields carry the server's
  /// values so the UI can show what will actually be used, but a save from this
  /// device must not overwrite the configuration the user chose for themselves.
  /// Without it, an env-pinned key would quietly erase their own on the next
  /// save of any unrelated setting, and only surface once the server stopped
  /// managing it. Covers the notification keys as well as the LLM ones: a
  /// deployment can pin its mail server the same way it pins a provider.
  Map<String, Object?> _ownManagedValues = {};

  bool get llmConfigured => llmBaseUrl.isNotEmpty && llmModel.isNotEmpty;

  // Reminder notifications (ntfy, Telegram, …). Like the LLM config there is
  // no server capability: the channels in [kNotifyChannels] describe which
  // settings keys each one needs, the backend's connectors read those same
  // keys when a reminder comes due, and this map holds their values.
  Map<String, String> notifyValues = {};
  bool reminderNotificationsEnabled = true;

  // Reminders scheduled with the OS on this device instead of pushed by the
  // server, so they fire offline and without a channel. Opt-in (unlike the
  // toggles above) because switching it on asks for a system permission, and
  // because it only covers notes this device has already synced, see the
  // disclaimer in Settings → Notifications.
  bool deviceNotificationsEnabled = false;

  /// Personal places and note-to-place reminders. These are settings rather
  /// than shared note fields so collaborators never receive the coordinates.
  List<SavedLocation> savedLocations = [];
  List<LocationReminder> locationReminders = [];

  SavedLocation? savedLocationById(String? id) {
    for (final location in savedLocations) {
      if (location.id == id) return location;
    }
    return null;
  }

  LocationReminder? locationReminderForNote(String? noteId) {
    for (final reminder in locationReminders) {
      if (reminder.noteId == noteId) return reminder;
    }
    return null;
  }

  bool get notifyConfigured =>
      kNotifyChannels.any((c) => c.configuredIn(notifyValues));

  /// Display names of the channels that are fully configured.
  List<String> get configuredNotifyChannels => [
    for (final channel in kNotifyChannels)
      if (channel.configuredIn(notifyValues)) channel.label,
  ];

  Timer? _saveDebounce;
  bool _savePending = false;
  int _saveAttempt = 0;
  bool _disposed = false;
  int _customCounter = 0;

  SettingsStore({required this.api});

  /// Everything listeners can observe, serialized. [load] uses it to skip
  /// the notification when a refetch changed nothing: load() runs after
  /// every WS change nudge, including the echo of our own edits, and an
  /// unconditional notify would rebuild MaterialApp (fresh themes) and
  /// every note card each time.
  String _fingerprint() => jsonEncode({
    'doc': toJson(),
    'caps': [
      semanticSearchCapable,
      audioTranscriptionCapable,
      imageOcrCapable,
      serverVersion,
    ],
    // Managed values never reach [toJson] (see [_ownManagedValues]), so they need
    // their own entry here or a change to what the server pins would not
    // rebuild the settings UI.
    'managed': {
      for (final e in managed.entries) e.key: [e.value.secret, e.value.value],
    },
  });

  Future<void> load() async {
    if (_disposed) return;
    final before = loaded ? _fingerprint() : null;
    // Server capabilities are independent of the (debounced) settings save, so
    // refresh them even while a local edit is still pending.
    try {
      final caps = await api.fetchCapabilities();
      if (_disposed) return;
      semanticSearchCapable = caps.semanticSearch;
      audioTranscriptionCapable = caps.audioTranscription;
      imageOcrCapable = caps.imageOcr;
      serverVersion = caps.serverVersion;
    } catch (_) {
      if (_disposed) return;
      // Unreachable: leave capabilities as they were (default off).
    }
    // Server-managed overrides are independent of the pending local save too.
    try {
      final nextManaged = await api.fetchManagedSettings();
      if (_disposed) return;
      managed = nextManaged;
    } catch (_) {
      if (_disposed) return;
      // Unreachable: leave as-is (default: nothing managed).
    }
    // Never clobber local edits that haven't reached the server yet.
    if (!_savePending) {
      try {
        final nextSettings = await api.fetchSettings();
        if (_disposed) return;
        _applyJson(nextSettings);
        fetched = true;
      } catch (_) {
        if (_disposed) return;
        // Offline: defaults (or last applied values) stay in effect.
      }
    }
    // Managed values win over whatever the user's document carried.
    _applyManaged();
    loaded = true;
    if (before == null || _fingerprint() != before) notifyListeners();
  }

  /// Overlay the server-managed values onto the local fields, so the UI shows
  /// (and the store reports as "configured") what the server will actually use.
  /// Secret keys are blanked, the server never sends their value, and the
  /// client must never hold it.
  void _applyManaged() {
    String? text(String key) {
      final m = managed[key];
      if (m == null) return null;
      return m.secret ? '' : (m.value as String? ?? '');
    }

    llmBaseUrl = text('llm_base_url') ?? llmBaseUrl;
    llmApiKey = text('llm_api_key') ?? llmApiKey;
    llmModel = text('llm_model') ?? llmModel;
    // Notification keys are managed the same way (a deployment's own SMTP
    // server), so the dialog shows what will really be used and
    // [notifyConfigured] counts a channel the server completes.
    for (final key in kNotifyFieldKeys) {
      if (text(key) case final String value) notifyValues[key] = value;
    }
  }

  void _applyJson(Map<String, dynamic> json) {
    themeMode = switch (json['theme']) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    accentColor =
        PaletteEntry.hexToColor(json['accent'] as String?) ?? kDefaultAccent;
    font = AppFont.values.asNameMap()[json['font']] ?? AppFont.system;
    language =
        AppLanguage.values.asNameMap()[json['language']] ?? AppLanguage.system;
    dateFormat =
        AppDateFormat.values.asNameMap()[json['date_format']] ??
        AppDateFormat.dayFirst;
    use24hTime = json['time_format'] != '12h';
    defaultListMode = json['default_view'] == 'list';
    gridDensity =
        GridDensity.values.asNameMap()[json['grid_density']] ??
        GridDensity.comfortable;
    gridWidth =
        GridWidth.values.asNameMap()[json['grid_width']] ?? GridWidth.medium;
    final kind = NoteKind.values.asNameMap()[json['default_note_kind']];
    defaultNoteKind = kind == null || kind == NoteKind.audio
        ? NoteKind.text
        : kind;
    final rawHidden = json['hidden_note_kinds'];
    hiddenNoteKinds = Set.unmodifiable({
      if (rawHidden is List)
        for (final name in rawHidden)
          if (NoteKind.values.asNameMap()[name] case final kind?)
            if (kind != NoteKind.text) kind,
    });
    if (hiddenNoteKinds.contains(defaultNoteKind)) {
      defaultNoteKind = NoteKind.text;
    }
    final rawBoardExits = json['board_exit_columns'];
    boardExitColumns = rawBoardExits is Map
        ? {
            for (final entry in rawBoardExits.entries)
              if (entry.key is String && entry.value is List)
                entry.key as String: {
                  for (final value in entry.value as List)
                    if (value == 'archive' || value == 'trash') value as String,
                },
          }
        : {};
    // Feature toggles default ON when absent (they only take effect when the
    // server also advertises the capability).
    semanticSearchEnabled = json['semantic_search'] != false;
    semanticRanking = json['semantic_ranking'] == true;
    showCheckedItems = json['show_checked_items'] == true;
    transcribeAudio = json['transcribe_audio'] != false;
    llmBaseUrl = ((json['llm_base_url'] as String?) ?? '').trim();
    llmApiKey = ((json['llm_api_key'] as String?) ?? '').trim();
    llmModel = ((json['llm_model'] as String?) ?? '').trim();
    llmPrompt = ((json['llm_prompt'] as String?) ?? '').trim();
    autoSummarizeLinks = json['auto_summarize_links'] == true;
    linkSummaryLength = switch (json['link_summary_length']) {
      'medium' => UrlSummaryLength.medium,
      'long' => UrlSummaryLength.long,
      _ => UrlSummaryLength.short,
    };
    final rawRewriteTasks = json['llm_rewrite_tasks'];
    llmRewriteTasks = rawRewriteTasks is! List
        ? kDefaultNoteRewriteTasks
        : [
            for (final entry in rawRewriteTasks)
              if (entry is Map<String, dynamic>)
                if (NoteRewriteTask.fromJson(entry)
                    case final NoteRewriteTask task)
                  task,
          ];
    final transcriptTask = json['llm_transcript_task'];
    llmTranscriptTask = transcriptTask is String ? transcriptTask : '';
    llmChatCreateEnabled = json['llm_chat_create'] != false;
    llmChatEditEnabled = json['llm_chat_edit'] != false;
    llmChatOrganizeEnabled = json['llm_chat_organize'] != false;
    chatReadOnly = json['chat_read_only'] == true;
    // Taken here rather than in [_applyManaged], which also runs on a load that
    // skipped this method (a local save still in flight) and would then snapshot
    // the previous overlay instead of the user's own values.
    notifyValues = {
      for (final key in kNotifyFieldKeys)
        key: ((json[key] as String?) ?? '').trim(),
    };
    serviceValues = {
      for (final key in AccountService.settingsKeys)
        key: ((json[key] as String?) ?? '').trim(),
    };
    _ownManagedValues = {
      'llm_base_url': llmBaseUrl,
      'llm_api_key': llmApiKey,
      'llm_model': llmModel,
      for (final key in kNotifyFieldKeys) key: notifyValues[key],
    };
    reminderNotificationsEnabled = json['reminder_notifications'] != false;
    deviceNotificationsEnabled = json['device_notifications'] == true;
    final rawLocations = json['saved_locations'];
    savedLocations = rawLocations is! List
        ? []
        : [
            for (final entry in rawLocations)
              if (entry is Map<String, dynamic>)
                if (SavedLocation.fromJson(entry) case final SavedLocation l) l,
          ];
    final locationIds = {for (final location in savedLocations) location.id};
    final rawLocationReminders = json['location_reminders'];
    locationReminders = rawLocationReminders is! List
        ? []
        : [
            for (final entry in rawLocationReminders)
              if (entry is Map<String, dynamic>)
                if (LocationReminder.fromJson(entry)
                    case final LocationReminder reminder)
                  if (locationIds.contains(reminder.locationId)) reminder,
          ];
    final rawPalette = json['palette'];
    if (rawPalette is List) {
      final parsed = [
        for (final entry in rawPalette)
          if (entry is Map<String, dynamic>)
            if (PaletteEntry.fromJson(entry) case final PaletteEntry e) e,
      ];
      if (parsed.isNotEmpty) palette = parsed;
    }
  }

  Map<String, dynamic> toJson() => {
    ..._doc(),
    // Managed keys belong to the server, which overlays them again on every
    // read. Persist what the user configured instead, so un-pinning an env var
    // hands them their own provider back rather than a copy of the server's.
    for (final key in managed.keys)
      if (_ownManagedValues.containsKey(key)) key: _ownManagedValues[key],
  };

  Map<String, dynamic> _doc() => {
    'theme': switch (themeMode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    },
    'accent': PaletteEntry.colorToHex(accentColor),
    'font': font.name,
    'language': language.name,
    'date_format': dateFormat.name,
    'time_format': use24hTime ? '24h' : '12h',
    'default_view': defaultListMode ? 'list' : 'grid',
    'grid_density': gridDensity.name,
    'grid_width': gridWidth.name,
    'default_note_kind': defaultNoteKind.name,
    'hidden_note_kinds': [for (final kind in hiddenNoteKinds) kind.name],
    'board_exit_columns': {
      for (final entry in boardExitColumns.entries)
        entry.key: entry.value.toList(),
    },
    'semantic_search': semanticSearchEnabled,
    'semantic_ranking': semanticRanking,
    'show_checked_items': showCheckedItems,
    'transcribe_audio': transcribeAudio,
    'llm_base_url': llmBaseUrl,
    'llm_api_key': llmApiKey,
    'llm_model': llmModel,
    'llm_prompt': llmPrompt,
    'auto_summarize_links': autoSummarizeLinks,
    'link_summary_length': linkSummaryLength.name,
    'llm_rewrite_tasks': [for (final task in llmRewriteTasks) task.toJson()],
    'llm_transcript_task': llmTranscriptTask,
    'llm_chat_create': llmChatCreateEnabled,
    'llm_chat_edit': llmChatEditEnabled,
    'llm_chat_organize': llmChatOrganizeEnabled,
    'chat_read_only': chatReadOnly,
    for (final key in AccountService.settingsKeys)
      key: serviceValues[key] ?? '',
    // toJson rebuilds the whole settings document, so every notify key must
    // appear here or a save from this device would erase it.
    for (final key in kNotifyFieldKeys) key: notifyValues[key] ?? '',
    'reminder_notifications': reminderNotificationsEnabled,
    'device_notifications': deviceNotificationsEnabled,
    'saved_locations': [
      for (final location in savedLocations) location.toJson(),
    ],
    'location_reminders': [
      for (final reminder in locationReminders) reminder.toJson(),
    ],
    'palette': [for (final entry in palette) entry.toJson()],
  };

  void _mutate(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
    _savePending = true;
    _saveAttempt = 0;
    _scheduleSave(const Duration(milliseconds: 600));
  }

  /// Write the document, and keep trying until it lands.
  ///
  /// A save that failed used to wait for the user's next settings edit, which
  /// left [_savePending] set — and a pending save makes [load] skip the
  /// server's document, so one failed write (a phone that saved a setting on a
  /// dead train) stopped that device from ever seeing a place reminder added
  /// on another one, right up until the next write went out and overwrote it.
  void _scheduleSave(Duration delay) {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(delay, () async {
      if (_disposed) return;
      try {
        await api.putSettings(toJson());
        if (_disposed) return;
        _savePending = false;
        _saveAttempt = 0;
      } catch (_) {
        if (_disposed) return;
        _saveAttempt++;
        _scheduleSave(_saveRetryDelay(_saveAttempt));
      }
    });
  }

  /// Backs off to a minute, which is where it stays: an unreachable server is
  /// worth asking again occasionally, not every five seconds all day.
  static Duration _saveRetryDelay(int attempt) {
    final seconds = 5 * (1 << (attempt - 1).clamp(0, 4));
    return Duration(seconds: seconds > 60 ? 60 : seconds);
  }

  void setThemeMode(ThemeMode mode) => _mutate(() => themeMode = mode);
  void setAccentColor(Color color) => _mutate(() => accentColor = color);
  void setFont(AppFont value) => _mutate(() => font = value);
  void setLanguage(AppLanguage value) => _mutate(() => language = value);

  /// Cycle every top-bar theme option, including following the host system.
  void cycleThemeMode() => _mutate(() {
    themeMode = switch (themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
  });

  void setDateFormat(AppDateFormat format) =>
      _mutate(() => dateFormat = format);
  void setUse24hTime(bool value) => _mutate(() => use24hTime = value);
  void setDefaultListMode(bool value) => _mutate(() => defaultListMode = value);
  void setGridDensity(GridDensity value) => _mutate(() => gridDensity = value);
  void setGridWidth(GridWidth value) => _mutate(() => gridWidth = value);
  void setDefaultNoteKind(NoteKind kind) =>
      _mutate(() => defaultNoteKind = kind);

  /// Shows or hides [kind] among the new-note buttons. Hiding the default
  /// kind makes text the default again.
  void setKindOffered(NoteKind kind, bool offered) {
    if (kind == NoteKind.text) {
      return;
    }
    _mutate(() {
      hiddenNoteKinds = Set.unmodifiable(
        offered
            ? hiddenNoteKinds.difference({kind})
            : hiddenNoteKinds.union({kind}),
      );
      if (!offered && defaultNoteKind == kind) {
        defaultNoteKind = NoteKind.text;
      }
    });
  }

  Set<String> boardExitsFor(String? collectionId) =>
      boardExitColumns[collectionId] ?? const {};

  void setBoardExitColumn(String? collectionId, String exit, bool visible) {
    if (collectionId == null || (exit != 'archive' && exit != 'trash')) return;
    _mutate(() {
      final next = {...boardExitsFor(collectionId)};
      if (visible) {
        next.add(exit);
      } else {
        next.remove(exit);
      }
      if (next.isEmpty) {
        boardExitColumns.remove(collectionId);
      } else {
        boardExitColumns[collectionId] = next;
      }
    });
  }

  void setSemanticSearchEnabled(bool value) =>
      _mutate(() => semanticSearchEnabled = value);
  void setSemanticRanking(bool value) => _mutate(() => semanticRanking = value);
  void setShowCheckedItems(bool value) =>
      _mutate(() => showCheckedItems = value);
  void setTranscribeAudio(bool value) => _mutate(() => transcribeAudio = value);

  void setLlmConfig({
    required String baseUrl,
    required String apiKey,
    required String model,
  }) => _mutate(() {
    llmBaseUrl = baseUrl.trim();
    llmApiKey = apiKey.trim();
    llmModel = model.trim();
  });

  /// Change one service's keys, leaving the others' alone.
  void setServiceValues(Map<String, String> values) => _mutate(
    () => serviceValues = {
      ...serviceValues,
      for (final entry in values.entries) entry.key: entry.value.trim(),
    },
  );

  void setLinkSummarySettings({
    required bool automatically,
    required UrlSummaryLength length,
  }) => _mutate(() {
    autoSummarizeLinks = automatically;
    linkSummaryLength = length;
  });
  void setLlmRewriteTasks(List<NoteRewriteTask> tasks) =>
      _mutate(() => llmRewriteTasks = List.unmodifiable(tasks));
  void setLlmTranscriptTask(String taskId) =>
      _mutate(() => llmTranscriptTask = taskId);
  void setLlmBehavior({
    required String prompt,
    required bool create,
    required bool edit,
    required bool organize,
  }) => _mutate(() {
    llmPrompt = prompt.trim();
    llmChatCreateEnabled = create;
    llmChatEditEnabled = edit;
    llmChatOrganizeEnabled = organize;
  });

  void setChatReadOnly(bool value) => _mutate(() => chatReadOnly = value);

  void setNotifyValues(Map<String, String> values) => _mutate(() {
    notifyValues = {
      for (final key in kNotifyFieldKeys) key: (values[key] ?? '').trim(),
    };
  });
  void setReminderNotificationsEnabled(bool value) =>
      _mutate(() => reminderNotificationsEnabled = value);
  void setDeviceNotificationsEnabled(bool value) =>
      _mutate(() => deviceNotificationsEnabled = value);

  // -- saved locations and personal location reminders ----------------------

  SavedLocation addSavedLocation({
    required String name,
    required double latitude,
    required double longitude,
    required double radiusMeters,
  }) {
    final location = SavedLocation(
      id: 'location-${DateTime.now().millisecondsSinceEpoch}-${_customCounter++}',
      name: name.trim(),
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
    );
    if (!location.isValid) {
      throw ArgumentError.value(location, 'location', 'Invalid saved location');
    }
    _mutate(() => savedLocations = [...savedLocations, location]);
    return location;
  }

  void updateSavedLocation(
    String id, {
    required String name,
    required double latitude,
    required double longitude,
    required double radiusMeters,
  }) {
    final existing = savedLocationById(id);
    if (existing == null) return;
    final updated = existing.copyWith(
      name: name.trim(),
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
    );
    if (!updated.isValid) {
      throw ArgumentError.value(updated, 'location', 'Invalid saved location');
    }
    _mutate(() {
      savedLocations = [
        for (final location in savedLocations)
          if (location.id == id) updated else location,
      ];
    });
  }

  void removeSavedLocation(String id) => _mutate(() {
    savedLocations = savedLocations.where((l) => l.id != id).toList();
    locationReminders = locationReminders
        .where((reminder) => reminder.locationId != id)
        .toList();
  });

  /// iOS can monitor at most 20 regions for one app. Returning false lets the
  /// caller explain the limit without silently dropping an older reminder.
  bool setLocationReminder(
    String noteId,
    String locationId,
    LocationReminderTrigger trigger, {
    bool repeats = false,
  }) {
    if (savedLocationById(locationId) == null) return false;
    final replacing = locationReminderForNote(noteId) != null;
    if (!replacing && locationReminders.length >= 20) return false;
    _mutate(() {
      locationReminders = [
        for (final reminder in locationReminders)
          if (reminder.noteId != noteId) reminder,
        LocationReminder(
          noteId: noteId,
          locationId: locationId,
          trigger: trigger,
          repeats: repeats,
        ),
      ];
    });
    return true;
  }

  void removeLocationReminder(String noteId) =>
      removeLocationReminders({noteId});

  void removeLocationReminders(Set<String> noteIds) {
    if (!locationReminders.any((r) => noteIds.contains(r.noteId))) return;
    _mutate(() {
      locationReminders = locationReminders
          .where((reminder) => !noteIds.contains(reminder.noteId))
          .toList();
    });
  }

  // -- palette ---------------------------------------------------------------

  void addPaletteColor(String name, Color light, Color dark) => _mutate(() {
    final key =
        'custom-${DateTime.now().millisecondsSinceEpoch}-${_customCounter++}';
    palette = [
      ...palette,
      PaletteEntry(
        key: key,
        name: name.trim().isEmpty ? L10n.current.colorCustom : name.trim(),
        light: light,
        dark: dark,
      ),
    ];
  });

  void updatePaletteColor(
    String key, {
    String? name,
    Color? light,
    Color? dark,
  }) => _mutate(() {
    palette = [
      for (final entry in palette)
        entry.key == key
            ? entry.copyWith(name: name, light: light, dark: dark)
            : entry,
    ];
  });

  void removePaletteColor(String key) => _mutate(() {
    palette = palette.where((e) => e.key != key).toList();
  });

  void resetPalette() => _mutate(() => palette = List.of(kDefaultPalette));

  /// Resolved fill for a note color key; null means plain surface (default).
  /// Notes keep working if their color was removed from the palette: legacy
  /// default keys resolve from [kDefaultPalette], unknown keys fall back to
  /// the plain surface.
  Color? resolveColor(String key, Brightness brightness) {
    if (key == 'default') return null;
    for (final entry in palette) {
      if (entry.key == key) {
        return entry.fill(brightness);
      }
    }
    for (final entry in kDefaultPalette) {
      if (entry.key == key) {
        return entry.fill(brightness);
      }
    }
    return null;
  }

  // -- date & time formatting -------------------------------------------------

  /// Abbreviated month names in the app's language, January first.
  static List<String> get _months => L10n.current.monthShortNames;

  String formatClock(DateTime t) {
    final m = t.minute.toString().padLeft(2, '0');
    if (use24hTime) return '${t.hour.toString().padLeft(2, '0')}:$m';
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:$m ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  String formatDate(DateTime d, {bool withYear = true}) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return switch (dateFormat) {
      AppDateFormat.monthFirst =>
        '${_months[d.month - 1]} ${d.day}${withYear ? ', ${d.year}' : ''}',
      AppDateFormat.dayFirst =>
        '${d.day} ${_months[d.month - 1]}${withYear ? ' ${d.year}' : ''}',
      AppDateFormat.numericUS => '$mm/$dd/${d.year}',
      AppDateFormat.numericEU => '$dd.$mm.${d.year}',
      AppDateFormat.iso => '${d.year}-$mm-$dd',
    };
  }

  /// "Today 9:00 AM", "Tomorrow 18:30", "Jul 24, 2026, 9:00 AM", chips.
  String reminderLabel(DateTime t) {
    final now = DateTime.now();
    final day = DateTime(t.year, t.month, t.day);
    final today = DateTime(now.year, now.month, now.day);
    final delta = day.difference(today).inDays;
    final l10n = L10n.current;
    if (delta == 0) return l10n.whenToday(formatClock(t));
    if (delta == 1) return l10n.whenTomorrow(formatClock(t));
    if (delta == -1) return l10n.whenYesterday(formatClock(t));
    return '${formatDate(t, withYear: t.year != now.year)}, ${formatClock(t)}';
  }

  /// Relative stamp for "Edited …".
  String editedLabel(DateTime t) {
    final now = DateTime.now();
    final diff = now.difference(t);
    if (diff.inSeconds < 60) return L10n.current.editedJustNow;
    if (diff.inMinutes < 60) {
      return L10n.current.editedMinutesAgo(diff.inMinutes);
    }
    if (diff.inHours < 24 && now.day == t.day) return formatClock(t);
    return formatDate(t, withYear: t.year != now.year);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _saveDebounce?.cancel();
    super.dispose();
  }
}
