import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/account_service.dart';
import '../../models/note.dart';
import '../../models/workspace.dart';
import '../../screens/workspace_settings_screen.dart' show SectionHeader;
import '../../state/auth_store.dart';
import '../../state/notes_store.dart';
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../../util/app_fonts.dart';
import '../../util/app_version.dart';
import '../../util/platform.dart';
import '../../util/skippy_icons.dart';
import '../form_dialog.dart' show isNarrowScreen;
import '../page_header.dart';
import '../shortcut_help.dart';
import 'accent_color.dart';
import 'account_section.dart';
import 'ai_access_section.dart';
import 'device_notifications_tile.dart';
import 'embedding_section.dart';
import 'export_section.dart';
import 'grid_layout_section.dart';
import 'llm_section.dart';
import 'managed_note.dart';
import 'notify_section.dart';
import 'palette_section.dart';
import 'public_links_section.dart';
import 'saved_locations_section.dart';
import 'service_section.dart';

/// The account's settings, grouped by what someone comes looking for rather
/// than by what backs them. Workspace settings (members, collections, which
/// AI a workspace allows) live on each workspace's own page.
///
/// A page may hold a few of its own, one level down and no further: they name
/// it as their [parent] and stay out of the index.
enum SettingsPage {
  account(Icons.person_outline),
  appearance(Icons.palette_outlined),
  reminders(Icons.notifications_none),
  ai(Icons.auto_awesome_outlined),
  aiProvider(Icons.auto_awesome_outlined, parent: ai),
  aiSearch(Icons.manage_search, parent: ai),
  aiTranscription(Icons.mic_none, parent: ai),
  aiAssistants(Icons.smart_toy_outlined, parent: ai),
  sharing(Icons.link),
  data(Icons.inventory_2_outlined),
  about(Icons.info_outline);

  final IconData icon;

  /// The page this one opens from, or null for one the index lists.
  final SettingsPage? parent;

  const SettingsPage(this.icon, {this.parent});

  static final topLevel = [
    for (final page in values)
      if (page.parent == null) page,
  ];

  String get title {
    final l10n = L10n.current;
    return switch (this) {
      SettingsPage.account => l10n.settingsAccount,
      SettingsPage.appearance => l10n.settingsAppearance,
      SettingsPage.reminders => l10n.settingsReminders,
      SettingsPage.ai => l10n.settingsAi,
      SettingsPage.aiProvider => l10n.llmProvider,
      SettingsPage.aiSearch => l10n.settingsSemanticSearch,
      SettingsPage.aiTranscription => l10n.settingsVoiceTranscription,
      SettingsPage.aiAssistants => l10n.assistantAccess,
      SettingsPage.sharing => l10n.settingsSharing,
      SettingsPage.data => l10n.settingsData,
      SettingsPage.about => l10n.settingsAbout,
    };
  }

  /// One line on where things stand, shown under the page's name in the row
  /// that opens it.
  String summary(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final l10n = context.l10n;
    switch (this) {
      case SettingsPage.account:
        return context.watch<AuthStore?>()?.user?.email ??
            l10n.settingsAccountSummary;
      case SettingsPage.appearance:
        final theme = switch (settings.themeMode) {
          ThemeMode.system => l10n.settingsThemeAutomatic,
          ThemeMode.light => l10n.settingsThemeLight,
          ThemeMode.dark => l10n.settingsThemeDark,
        };
        return l10n.settingsAppearanceSummary(
          theme,
          settings.gridDensity.label,
        );
      case SettingsPage.reminders:
        final places = settings.savedLocations.length;
        final parts = [
          if (settings.deviceNotificationsEnabled) l10n.settingsOnThisDevice,
          if (settings.notifyConfigured &&
              settings.reminderNotificationsEnabled)
            l10n.settingsPush,
          if (places > 0) l10n.settingsPlacesCount(places),
        ];
        return parts.isEmpty
            ? l10n.settingsRemindersNowhere
            : parts.join(' · ');
      case SettingsPage.ai:
        return settings.llmConfigured
            ? l10n.settingsAiProvider(settings.llmModel)
            : l10n.settingsAiNoProvider;
      case SettingsPage.aiProvider:
        return llmSummary(settings) ?? l10n.serviceNotSetUp;
      case SettingsPage.aiSearch:
        final turnedOff =
            !settings.semanticSearchEnabled &&
            _reachable(context, AccountService.search, AiFeature.search);
        return turnedOff
            ? l10n.off
            : serviceSummary(context, AccountService.search);
      case SettingsPage.aiTranscription:
        return serviceSummary(context, AccountService.transcription);
      case SettingsPage.aiAssistants:
        return l10n.assistantAccessHint;
      case SettingsPage.sharing:
        return l10n.settingsSharingSummary;
      case SettingsPage.data:
        return l10n.settingsDataSummary;
      case SettingsPage.about:
        return l10n.settingsVersion(clientVersion);
    }
  }
}

/// The rows of one [SettingsPage], as a scrolling sheet.
class SettingsPageBody extends StatelessWidget {
  final SettingsPage page;

  /// Opens with the page's name, for when no app bar carries it.
  final bool titled;

  /// Opens a page this one holds; completes once it closes.
  final Future<void> Function(SettingsPage page) onOpen;

  /// The way up, drawn before the title of a [titled] page inside another.
  final VoidCallback? onBack;

  const SettingsPageBody({
    super.key,
    required this.page,
    required this.onOpen,
    this.titled = false,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // Rows and group labels below sit [kSpaceLg] in; the header's own
        // inset is set for the card grid, [kSpaceSm] short of that.
        if (titled)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: kSpaceSm),
            child: PageHeader(
              title: page.title,
              leading: onBack == null ? null : BackButton(onPressed: onBack),
            ),
          ),
        ..._rows(context),
      ],
    );
  }

  List<Widget> _rows(BuildContext context) {
    return switch (page) {
      SettingsPage.account => _account(context),
      SettingsPage.appearance => _appearance(context),
      SettingsPage.reminders => _reminders(context),
      SettingsPage.ai => _ai(context),
      SettingsPage.aiProvider => _aiProvider(context),
      SettingsPage.aiSearch => _aiSearch(context),
      SettingsPage.aiTranscription => _aiTranscription(context),
      SettingsPage.aiAssistants => _aiAssistants(context),
      SettingsPage.sharing => _sharing(context),
      SettingsPage.data => const [ExportSection()],
      SettingsPage.about => _about(context),
    };
  }

  List<Widget> _account(BuildContext context) => [
    const AccountSection(),
    const _LanguageTile(),
    const Divider(height: 32),
    SectionHeader(context.l10n.settingsDangerZone),
    const DeleteAccountTile(),
  ];

  List<Widget> _appearance(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final now = DateTime.now();
    final l10n = context.l10n;
    return [
      SectionHeader(l10n.settingsTheme),
      ..._themeChoice(context, settings),
      const AccentColorTile(),
      const _FontField(),
      const Divider(height: 32),
      SectionHeader(l10n.settingsNotesGrid),
      const GridLayoutSection(),
      // Phones pick a kind from the new-note button every time.
      if (!isTouchPrimaryPlatform &&
          (settings.offersKind(NoteKind.checklist) ||
              settings.offersKind(NoteKind.markdown)))
        ListTile(
          leading: const Icon(Icons.note_add_outlined),
          title: Text(l10n.settingsNewNotesStartAs),
          subtitle: Text(l10n.settingsNewNotesStartAsHint),
          trailing: SegmentedButton<NoteKind>(
            segments: [
              ButtonSegment(
                value: NoteKind.text,
                label: Text(l10n.settingsKindText),
              ),
              if (settings.offersKind(NoteKind.checklist))
                ButtonSegment(
                  value: NoteKind.checklist,
                  label: Text(l10n.settingsKindList),
                ),
              if (settings.offersKind(NoteKind.markdown))
                ButtonSegment(
                  value: NoteKind.markdown,
                  label: Text(l10n.kindMarkdown),
                ),
            ],
            selected: {settings.defaultNoteKind},
            onSelectionChanged: (s) => settings.setDefaultNoteKind(s.first),
            showSelectedIcon: false,
          ),
        ),
      const Divider(height: 32),
      SectionHeader(l10n.settingsNewNoteTypes),
      _Hint(l10n.settingsNewNoteTypesHint),
      for (final (kind, icon, label) in _offerableKinds(l10n))
        CheckboxListTile(
          secondary: Icon(icon),
          title: Text(label),
          value: settings.offersKind(kind),
          onChanged: (on) => settings.setKindOffered(kind, on ?? true),
        ),
      const Divider(height: 32),
      SectionHeader(l10n.settingsNoteColors),
      _Hint(l10n.settingsNoteColorsHint),
      for (final entry in settings.palette)
        PaletteRow(key: ValueKey(entry.key), entry: entry),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        // A Wrap, so a language with longer words (French) moves the reset
        // to its own line on a phone instead of overflowing.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: Text(l10n.settingsAddColor),
              onPressed: () => PaletteEditDialog.show(context, null),
            ),
            TextButton(
              onPressed: settings.resetPalette,
              child: Text(l10n.settingsResetToDefaults),
            ),
          ],
        ),
      ),
      const Divider(height: 32),
      SectionHeader(l10n.settingsDateTime),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: DropdownButtonFormField<AppDateFormat>(
          initialValue: settings.dateFormat,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.settingsDateFormat,
            helperText: l10n.settingsDateToday(settings.formatDate(now)),
            prefixIcon: const Icon(Icons.calendar_today_outlined),
            border: kFieldBorder,
          ),
          onChanged: (format) {
            if (format != null) {
              settings.setDateFormat(format);
            }
          },
          items: [
            for (final format in AppDateFormat.values)
              DropdownMenuItem(
                value: format,
                child: Text('${format.label} (${format.example})'),
              ),
          ],
        ),
      ),
      ListTile(
        leading: const Icon(Icons.schedule_outlined),
        title: Text(l10n.settingsTimeFormat),
        subtitle: Text(l10n.settingsTimeNow(settings.formatClock(now))),
        trailing: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('12h')),
            ButtonSegment(value: true, label: Text('24h')),
          ],
          selected: {settings.use24hTime},
          onSelectionChanged: (s) => settings.setUse24hTime(s.first),
          showSelectedIcon: false,
        ),
      ),
    ];
  }

  /// The theme row. Beside its title where there is room; under it on a
  /// phone, where three segments would squeeze the title to a letter a line
  /// in a longer language (French "Thème | Auto Clair Sombre").
  List<Widget> _themeChoice(BuildContext context, SettingsStore settings) {
    final l10n = context.l10n;
    final choice = SegmentedButton<ThemeMode>(
      segments: [
        ButtonSegment(
          value: ThemeMode.system,
          label: Text(l10n.settingsThemeAuto),
        ),
        ButtonSegment(
          value: ThemeMode.light,
          label: Text(l10n.settingsThemeLight),
        ),
        ButtonSegment(
          value: ThemeMode.dark,
          label: Text(l10n.settingsThemeDark),
        ),
      ],
      selected: {settings.themeMode},
      onSelectionChanged: (s) => settings.setThemeMode(s.first),
      showSelectedIcon: false,
    );
    final narrow = isNarrowScreen(context);
    return [
      ListTile(
        leading: const Icon(Icons.brightness_6_outlined),
        title: Text(l10n.settingsTheme),
        trailing: narrow ? null : choice,
      ),
      if (narrow)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: choice,
        ),
    ];
  }

  List<Widget> _reminders(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final l10n = context.l10n;
    return [
      SectionHeader(l10n.settingsOnThisDevice),
      const DeviceNotificationsTile(),
      const Divider(height: 32),
      SectionHeader(l10n.settingsPushNotifications),
      const NotifyConfigTile(),
      SwitchListTile(
        secondary: const Icon(Icons.notifications_active_outlined),
        title: Text(l10n.settingsReminderNotifications),
        subtitle: Text(
          settings.notifyConfigured
              ? l10n.settingsReminderNotificationsHint
              : l10n.settingsConfigureChannelFirst,
        ),
        value:
            settings.notifyConfigured && settings.reminderNotificationsEnabled,
        onChanged: settings.notifyConfigured
            ? settings.setReminderNotificationsEnabled
            : null,
      ),
      const Divider(height: 32),
      SectionHeader(l10n.settingsSavedPlaces),
      const SavedLocationsSection(),
    ];
  }

  /// One row per feature, saying where it stands; each opens a page with all
  /// of that feature's settings. Text recognition has only its service to set
  /// up, so its row opens that form directly.
  List<Widget> _ai(BuildContext context) => [
    for (final page in const [
      SettingsPage.aiProvider,
      SettingsPage.aiSearch,
      SettingsPage.aiTranscription,
    ])
      _PageTile(page: page, onOpen: onOpen),
    ServiceConfigTile(
      service: AccountService.imageText,
      icon: Icons.image_search_outlined,
      title: context.l10n.settingsTextInImages,
    ),
    AiAccessTile(
      icon: SettingsPage.aiAssistants.icon,
      onOpen: () => onOpen(SettingsPage.aiAssistants),
    ),
  ];

  List<Widget> _aiProvider(BuildContext context) => [
    _Hint(context.l10n.settingsYourAiProviderHint),
    const LlmConfigTile(),
    const LlmBehaviorTile(),
    const LlmRewriteTasksTile(),
  ];

  List<Widget> _aiSearch(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final l10n = context.l10n;
    return [
      _FeatureToggle(
        icon: Icons.manage_search,
        title: l10n.settingsSemanticSearch,
        available: l10n.settingsSemanticSearchHint,
        capable: _reachable(context, AccountService.search, AiFeature.search),
        value: settings.semanticSearchEnabled,
        onChanged: settings.setSemanticSearchEnabled,
      ),
      const ServiceConfigTile(
        service: AccountService.search,
        icon: Icons.hub_outlined,
      ),
      if (settings.serverHas(AccountService.search) ||
          AccountService.search.configuredIn(settings.serviceValues))
        // A new service has its own index to describe.
        EmbeddingStatsTile(
          key: ValueKey(
            '${settings.serviceValues['embed_url']} '
            '${settings.serviceValues['embed_model']}',
          ),
        ),
    ];
  }

  List<Widget> _aiTranscription(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final l10n = context.l10n;
    final transcribes = _reachable(
      context,
      AccountService.transcription,
      AiFeature.transcription,
    );
    return [
      _FeatureToggle(
        icon: Icons.mic_none,
        title: l10n.settingsTranscribeRecordings,
        available: l10n.settingsTranscribeRecordingsHint,
        capable: transcribes,
        value: settings.transcribeAudio,
        onChanged: settings.setTranscribeAudio,
      ),
      const ServiceConfigTile(
        service: AccountService.transcription,
        icon: Icons.graphic_eq,
      ),
      if (transcribes) const LlmTranscriptTaskTile(),
    ];
  }

  List<Widget> _aiAssistants(BuildContext context) => [
    const AiAccessSection(),
    _Hint(context.l10n.settingsAssistantAccessHint),
  ];

  List<Widget> _sharing(BuildContext context) => [const PublicLinksSection()];

  List<Widget> _about(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final l10n = context.l10n;
    String server(bool capable, String yes) =>
        capable ? yes : l10n.settingsNotSetUpHere;
    return [
      ListTile(
        leading: const Icon(Icons.phone_android_outlined),
        title: Text(l10n.settingsClientVersion),
        subtitle: const Text(clientVersion),
      ),
      ListTile(
        leading: const Icon(Icons.dns_outlined),
        title: Text(l10n.settingsServerVersion),
        subtitle: Text(settings.serverVersion ?? l10n.settingsUnavailable),
      ),
      const Divider(height: 32),
      SectionHeader(l10n.settingsThisServer),
      ListTile(
        leading: const Icon(Icons.manage_search),
        title: Text(l10n.settingsSemanticSearch),
        subtitle: Text(
          server(settings.semanticSearchCapable, l10n.settingsFindsByMeaning),
        ),
      ),
      ListTile(
        leading: const Icon(Icons.mic_none),
        title: Text(l10n.settingsVoiceTranscription),
        subtitle: Text(
          settings.audioTranscriptionCapable
              ? l10n.settingsWhisperTranscribes
              : l10n.settingsNoTranscription,
        ),
      ),
      ListTile(
        leading: const Icon(Icons.image_search_outlined),
        title: Text(l10n.settingsTextInImages),
        subtitle: Text(
          server(settings.imageOcrCapable, l10n.settingsTextInImagesHint),
        ),
      ),
      const Divider(height: 32),
      ListTile(
        leading: const Icon(Icons.keyboard_outlined),
        title: Text(l10n.settingsKeyboardShortcuts),
        subtitle: Text(l10n.settingsKeyboardShortcutsHint),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showShortcutHelp(context),
      ),
    ];
  }
}

/// Whether any workspace this person is in can use [service]: someone else's
/// may have what this account does not.
bool _reachable(
  BuildContext context,
  AccountService service,
  AiFeature feature,
) {
  final settings = context.watch<SettingsStore>();
  final workspaces = context.watch<NotesStore?>()?.workspaces ?? const [];
  return settings.serverHas(service) ||
      service.configuredIn(settings.serviceValues) ||
      workspaces.any((workspace) => workspace.ai.ready(feature));
}

/// The row that opens a page from the one holding it.
class _PageTile extends StatelessWidget {
  final SettingsPage page;
  final Future<void> Function(SettingsPage page) onOpen;

  const _PageTile({required this.page, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final managed =
        page == SettingsPage.aiProvider &&
        llmManaged(context.watch<SettingsStore>());
    return ListTile(
      leading: Icon(page.icon),
      title: Text(page.title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(page.summary(context)),
          if (managed) const ManagedNote(),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => onOpen(page),
    );
  }
}

/// A quiet line explaining the rows under a section header.
/// Picks the typeface the whole app is set in. Each option is drawn in its
/// own face, so opening the list starts loading every one.
class _FontField extends StatelessWidget {
  const _FontField();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();

    // The family a theme without one falls back to, so "System default"
    // previews the platform font even while another face is in use.
    final platformFamily = Theme.of(
      context,
    ).typography.black.bodyMedium?.fontFamily;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: DropdownButtonFormField<AppFont>(
        initialValue: settings.font,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: context.l10n.settingsFont,
          prefixIcon: const Icon(Icons.text_fields),
          border: kFieldBorder,
        ),
        onTap: () {
          for (final font in AppFont.values) {
            unawaited(AppFontLoader.instance.load(font));
          }
        },
        onChanged: (font) {
          if (font != null) {
            settings.setFont(font);
          }
        },
        items: [
          for (final font in AppFont.values)
            DropdownMenuItem(
              value: font,
              child: Text(
                font.label,
                style: TextStyle(fontFamily: font.family ?? platformFamily),
              ),
            ),
        ],
      ),
    );
  }
}

/// The kinds a person may leave out of the new-note buttons. Text is not
/// among them: it is always offered.
List<(NoteKind, IconData, String)> _offerableKinds(AppLocalizations l10n) => [
  (NoteKind.checklist, Icons.check_box_outlined, l10n.kindChecklist),
  (NoteKind.markdown, SkippyIcons.markdown, l10n.kindMarkdown),
  (NoteKind.audio, Icons.mic_none, l10n.kindAudio),
  (NoteKind.drawing, Icons.draw_outlined, l10n.kindDrawing),
  (NoteKind.tracker, Icons.track_changes_outlined, l10n.kindTracker),
];

/// The language the app is shown in. Each language is named in itself, so
/// someone who switched by mistake can still find their way back.
class _LanguageTile extends StatelessWidget {
  const _LanguageTile();

  static const _endonyms = {
    AppLanguage.english: 'English',
    AppLanguage.french: 'Français',
  };

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final l10n = context.l10n;
    return ListTile(
      leading: const Icon(Icons.translate),
      title: Text(l10n.settingsLanguage),
      trailing: DropdownButton<AppLanguage>(
        value: settings.language,
        underline: const SizedBox.shrink(),
        onChanged: (language) {
          if (language != null) {
            settings.setLanguage(language);
          }
        },
        items: [
          for (final language in AppLanguage.values)
            DropdownMenuItem(
              value: language,
              child: Text(_endonyms[language] ?? l10n.settingsLanguageDevice),
            ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final String text;

  const _Hint(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A toggle for an optional, service-backed feature. When the server doesn't
/// advertise the capability the switch is disabled and explains why, so the
/// preference is still visible but clearly inert.
class _FeatureToggle extends StatelessWidget {
  final IconData icon;
  final String title;

  /// Subtitle shown when the backing service is running.
  final String available;
  final bool capable;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _FeatureToggle({
    required this.icon,
    required this.title,
    required this.available,
    required this.capable,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      secondary: Icon(icon),
      title: Text(title),
      subtitle: Text(capable ? available : context.l10n.serviceNeeded),
      // Off and inert when the service isn't running.
      value: capable && value,
      onChanged: capable ? onChanged : null,
    );
  }
}
