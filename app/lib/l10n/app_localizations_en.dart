// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsReminders => 'Reminders';

  @override
  String get settingsAi => 'AI & search';

  @override
  String get settingsSharing => 'Sharing & access';

  @override
  String get settingsData => 'Backup & import';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsAccountSummary => 'Your name, email, and password';

  @override
  String get settingsThemeAutomatic => 'Automatic';

  @override
  String get settingsThemeAuto => 'Auto';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String settingsAppearanceSummary(String theme, String density) {
    return '$theme theme · $density grid';
  }

  @override
  String get settingsOnThisDevice => 'On this device';

  @override
  String get settingsPush => 'Push';

  @override
  String settingsPlacesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get settingsRemindersNowhere => 'No notification channel configured';

  @override
  String settingsAiProvider(String model) {
    return 'Provider: $model';
  }

  @override
  String get settingsAiNoProvider => 'No AI provider yet';

  @override
  String get settingsSharingSummary => 'Public links';

  @override
  String get settingsDataSummary => 'Backup, restore, Google Keep, export';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsDangerZone => 'Danger zone';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsNotesGrid => 'Notes grid';

  @override
  String get settingsNewNotesStartAs => 'New notes start as';

  @override
  String get settingsNewNotesStartAsHint => 'The composer and the N shortcut';

  @override
  String get settingsKindText => 'Text';

  @override
  String get settingsKindList => 'List';

  @override
  String get kindMarkdown => 'Markdown';

  @override
  String get kindChecklist => 'Checklist';

  @override
  String get noteTypeChecklist => 'Checklist';

  @override
  String get kindAudio => 'Audio';

  @override
  String get kindDrawing => 'Drawing';

  @override
  String get kindTracker => 'Counter or habit';

  @override
  String get settingsNewNoteTypes => 'New note types';

  @override
  String get settingsNewNoteTypesHint =>
      'Choose which kinds of note the new-note buttons offer. Notes you already have are not affected.';

  @override
  String get settingsNoteColors => 'Note colors';

  @override
  String get settingsNoteColorsHint =>
      'Personalize the colors available for your notes. Each color has a light-theme and a dark-theme shade.';

  @override
  String get settingsAddColor => 'Add color';

  @override
  String get settingsResetToDefaults => 'Reset to defaults';

  @override
  String get settingsDateTime => 'Date & time';

  @override
  String get settingsDateFormat => 'Date format';

  @override
  String settingsDateToday(String date) {
    return 'Today: $date';
  }

  @override
  String get settingsTimeFormat => 'Time format';

  @override
  String settingsTimeNow(String time) {
    return 'Now: $time';
  }

  @override
  String get settingsPushNotifications => 'Push notifications';

  @override
  String get settingsReminderNotifications => 'Reminder notifications';

  @override
  String get settingsReminderNotificationsHint =>
      'Send a push when a note\'s reminder comes due';

  @override
  String get settingsConfigureChannelFirst => 'Configure a channel first';

  @override
  String get settingsSavedPlaces => 'Saved places';

  @override
  String get settingsSearch => 'Search';

  @override
  String get settingsSemanticSearch => 'Semantic search';

  @override
  String get settingsSemanticSearchHint =>
      'Search notes by meaning as well as by keyword';

  @override
  String get settingsTranscribeRecordings => 'Automatic transcription';

  @override
  String get settingsTranscribeRecordingsHint =>
      'Transcribe new audio notes automatically';

  @override
  String get settingsYourAiProviderHint =>
      'Used for labeling, chat and editing in all workspaces you own. These features can be turned off in each workspace\'s settings.';

  @override
  String get settingsAssistantAccessHint =>
      'Assistant access is controlled by the owner of each workspace.';

  @override
  String get settingsNotSetUpHere => 'Not configured on this server';

  @override
  String get settingsClientVersion => 'Client version';

  @override
  String get settingsServerVersion => 'Server version';

  @override
  String get settingsUnavailable => 'Unavailable';

  @override
  String get settingsThisServer => 'This server';

  @override
  String get settingsFindsByMeaning => 'Search notes by meaning';

  @override
  String get settingsVoiceTranscription => 'Voice transcription';

  @override
  String get settingsWhisperTranscribes => 'Transcribe audio notes';

  @override
  String get settingsNoTranscription => 'Not configured on this server';

  @override
  String get settingsTextInImages => 'Text recognition (OCR)';

  @override
  String get settingsTextInImagesHint =>
      'Include text from images in search results';

  @override
  String get settingsKeyboardShortcuts => 'Keyboard shortcuts';

  @override
  String get settingsKeyboardShortcutsHint =>
      'Also opens with ? on the notes screen';

  @override
  String get settingsFont => 'Font';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageDevice => 'Device language';

  @override
  String get settingsWorkspaces => 'Workspaces';

  @override
  String get aiAndServices => 'AI and services';

  @override
  String get aiAllFeaturesOn => 'All features allowed';

  @override
  String aiFeaturesOn(int on, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      on,
      locale: localeName,
      other: '$on of $total features allowed',
      one: '1 of $total features allowed',
      zero: 'No features allowed',
    );
    return '$_temp0';
  }

  @override
  String get serviceSearch => 'Embedding service';

  @override
  String get serviceTranscription => 'Transcription service';

  @override
  String get serviceImageText => 'OCR service';

  @override
  String serviceYours(String host) {
    return 'Custom service ($host)';
  }

  @override
  String get serviceFromServer => 'Provided by the server';

  @override
  String get serviceNotSetUp => 'Not configured';

  @override
  String get serviceIntro =>
      'This service is used in all workspaces you own. Its URL and API key are not visible to members.';

  @override
  String get serviceIntroServer =>
      'The server provides a default service. Enter a URL to use a different one in the workspaces you own.';

  @override
  String get serviceOpenAi => 'OpenAI-compatible';

  @override
  String get serviceApiKeyHint => 'Optional';

  @override
  String get serviceSearchModelHint =>
      'Default: bge-m3. Changing the model re-indexes all notes.';

  @override
  String get serviceSpeechUrlHint =>
      'OpenAI-compatible transcription endpoint, including /v1';

  @override
  String get serviceWhisperUrlHint => 'Whisper ASR web service URL';

  @override
  String get serviceImageTextUrlHint => 'Tesseract server URL';

  @override
  String get serviceLanguages => 'Languages';

  @override
  String get serviceLanguagesHint =>
      'Tesseract language codes separated by +. Example: eng+fra';

  @override
  String get serviceNeeded => 'No service configured';

  @override
  String workspaceNoService(String owner) {
    return 'Not configured by $owner';
  }

  @override
  String get workspaceNoServiceYours =>
      'Not configured. Go to Settings > AI & search.';

  @override
  String colorName(String key) {
    String _temp0 = intl.Intl.selectLogic(key, {
      'red': 'Red',
      'orange': 'Orange',
      'yellow': 'Yellow',
      'green': 'Green',
      'teal': 'Teal',
      'blue': 'Blue',
      'purple': 'Purple',
      'pink': 'Pink',
      'gray': 'Gray',
      'other': 'Color',
    });
    return '$_temp0';
  }

  @override
  String get colorCustom => 'Custom';

  @override
  String get dateFormatMonthFirst => 'Month day year';

  @override
  String get dateFormatDayFirst => 'Day month year';

  @override
  String get dateFormatNumericUs => 'Month/day/year';

  @override
  String get dateFormatNumericEu => 'Day.month.year';

  @override
  String get dateFormatIso => 'Year-month-day';

  @override
  String get monthsShort => 'Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec';

  @override
  String get monthsLong =>
      'January,February,March,April,May,June,July,August,September,October,November,December';

  @override
  String get weekdaysShort => 'Mon,Tue,Wed,Thu,Fri,Sat,Sun';

  @override
  String get weekdaysLong =>
      'Monday,Tuesday,Wednesday,Thursday,Friday,Saturday,Sunday';

  @override
  String get gridCompact => 'Compact';

  @override
  String get gridComfortable => 'Comfortable';

  @override
  String get gridSpacious => 'Spacious';

  @override
  String get gridCompactHint => 'More, smaller cards';

  @override
  String get gridComfortableHint => 'The default balance';

  @override
  String get gridSpaciousHint => 'Fewer, larger cards';

  @override
  String get gridNarrow => 'Narrow';

  @override
  String get gridMedium => 'Medium';

  @override
  String get gridWide => 'Wide';

  @override
  String get gridFull => 'Full';

  @override
  String whenToday(String time) {
    return 'Today $time';
  }

  @override
  String whenTomorrow(String time) {
    return 'Tomorrow $time';
  }

  @override
  String whenYesterday(String time) {
    return 'Yesterday $time';
  }

  @override
  String get editedJustNow => 'just now';

  @override
  String editedMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String get fontSystemDefault => 'System default';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get discard => 'Discard';

  @override
  String get discardChangesTitle => 'Discard changes?';

  @override
  String discardChangesBody(String name) {
    return 'Your changes to $name have not been saved.';
  }

  @override
  String get collectionGoneUnsaved =>
      'This collection was deleted, so your changes were not saved.';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get showPasswords => 'Show passwords';

  @override
  String get hidePasswords => 'Hide passwords';

  @override
  String get enterValidEmail => 'Enter a valid email address';

  @override
  String get passwordTooShort => 'Password must be at least 6 characters';

  @override
  String get passwordsDontMatch => 'Passwords don\'t match';

  @override
  String get accountPicture => 'Picture';

  @override
  String get accountAddPicture => 'Add a picture';

  @override
  String get accountChangePicture => 'Change your picture';

  @override
  String get accountRemovePicture => 'Remove picture';

  @override
  String get accountName => 'Name';

  @override
  String get accountEmail => 'Email';

  @override
  String get accountPassword => 'Password';

  @override
  String get accountPasswordHint => 'Change your sign-in password';

  @override
  String get accountPictureUnreadable => 'That picture couldn\'t be read';

  @override
  String get accountPictureSaveFailed => 'Couldn\'t save the picture';

  @override
  String get accountPictureRemoveFailed => 'Couldn\'t remove the picture';

  @override
  String get accountDelete => 'Delete account';

  @override
  String get accountDeleteHint => 'Permanently delete your notes and account';

  @override
  String get accountEnterCurrentPassword => 'Enter your current password';

  @override
  String get accountCurrentPasswordWrong => 'Current password is incorrect';

  @override
  String get accountDeleteFailed => 'Couldn\'t delete your account';

  @override
  String get accountDeleteTitle => 'Delete account?';

  @override
  String get accountDeleteBody =>
      'This permanently deletes your account, every workspace you own, and every note inside those workspaces, including notes created by other people. Your other notes, attachments, settings, and sessions are also deleted. This cannot be undone.';

  @override
  String get accountCurrentPassword => 'Current password';

  @override
  String get accountChangeName => 'Change name';

  @override
  String get accountChangeEmail => 'Change email';

  @override
  String get accountChangePassword => 'Change password';

  @override
  String get accountEnterFullName => 'Enter your full name';

  @override
  String get accountUpdateFailed => 'Couldn\'t update your account';

  @override
  String get accountFullName => 'Full name';

  @override
  String get accountNewEmail => 'New email';

  @override
  String get accountNewPassword => 'New password';

  @override
  String get accountConfirmNewPassword => 'Confirm new password';

  @override
  String get accentColor => 'Accent color';

  @override
  String get accentCustomEllipsis => 'Custom…';

  @override
  String get accentCustom => 'Custom accent';

  @override
  String get accentPreview => 'Preview of the accent this seed produces.';

  @override
  String get accentUseColor => 'Use color';

  @override
  String get gridDensity => 'Grid density';

  @override
  String get gridContentWidth => 'Content width';

  @override
  String get gridContentWidthHint => 'How wide the grid grows on large screens';

  @override
  String get paletteEditColor => 'Edit color';

  @override
  String get paletteRemoveColor => 'Remove color';

  @override
  String get paletteName => 'Name';

  @override
  String get paletteLightShade => 'Light theme shade';

  @override
  String get paletteDarkShade => 'Dark theme shade';

  @override
  String get probeUnreachable => 'could not reach the server';

  @override
  String get probeFailed => 'Test failed';

  @override
  String probeFailedWith(String error) {
    return 'Test failed: $error';
  }

  @override
  String get managedByServer => 'Managed by the server';

  @override
  String get mapZoomIn => 'Zoom in';

  @override
  String get mapZoomOut => 'Zoom out';

  @override
  String get embedNothing => 'No notes to re-embed';

  @override
  String embedDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Re-embedded $count notes',
      one: 'Re-embedded 1 note',
    );
    return '$_temp0';
  }

  @override
  String get embedFailed => 'Could not re-embed';

  @override
  String get embedLoading => 'Loading index stats…';

  @override
  String get embedUnreachable =>
      'Could not connect to the embedding service. Check its configuration.';

  @override
  String get embedUnavailable => 'Index diagnostics are unavailable.';

  @override
  String get embedModel => 'Model';

  @override
  String get embedDimensions => 'Dimensions';

  @override
  String get embedNotesEmbedded => 'Notes embedded';

  @override
  String get embedIncomplete => 'some notes are not indexed yet';

  @override
  String get embedRunning => 'Re-embedding…';

  @override
  String get embedRerun => 'Re-run embeddings';

  @override
  String get embedIndex => 'Embedding index';

  @override
  String embedProgress(int done, int total) {
    return '$done / $total embedded';
  }

  @override
  String get deviceNotificationsBlocked =>
      'Notifications are blocked for Skippy. Allow them in your system settings, then try again.';

  @override
  String get deviceReminders => 'Reminders on this device';

  @override
  String get deviceRemindersInexact =>
      'On, may be delayed a few minutes until exact alarms are allowed in system settings';

  @override
  String get deviceRemindersOn => 'On, fires without a network or a channel';

  @override
  String get deviceRemindersOff =>
      'Let this device raise the notification itself, no channel needed';

  @override
  String get deviceRemindersCaveat =>
      'This device can only ring for reminders it already knows about. A reminder you set on another device arrives the next time Skippy syncs here, so if this app stays closed until after it was due, it will not ring. Add a notification channel above for delivery that does not depend on this device.';

  @override
  String get llmNotConfigured =>
      'Not configured. Supports Ollama and OpenAI-compatible APIs.';

  @override
  String get llmProvider => 'AI provider';

  @override
  String get llmConnection => 'Server and model';

  @override
  String get llmBehavior => 'AI behavior';

  @override
  String get llmBehaviorDefault => 'Default instructions and allowed changes';

  @override
  String get llmBehaviorCustom => 'Custom instructions and allowed changes';

  @override
  String get llmRewriteTasks => 'AI rewrite tasks';

  @override
  String get llmTranscriptTask => 'Transcript formatting';

  @override
  String get llmTranscriptTaskHint => 'Rewrite task applied to new recordings';

  @override
  String get llmTranscriptTaskOff => 'Off';

  @override
  String llmTaskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
    );
    return '$_temp0';
  }

  @override
  String get llmRewriteTasksHint =>
      'These actions appear in each note menu. Language, note format, and response-safety instructions are added automatically.';

  @override
  String llmRemoveTask(String name) {
    return 'Remove $name';
  }

  @override
  String get llmAddTask => 'Add task';

  @override
  String get llmAddRewriteTask => 'Add rewrite task';

  @override
  String get llmEditRewriteTask => 'Edit rewrite task';

  @override
  String get llmTaskName => 'Task name';

  @override
  String get llmPrompt => 'Prompt';

  @override
  String get llmCustomInstructions => 'Custom instructions';

  @override
  String get llmCustomInstructionsExample =>
      'Example: Reply in French and keep notes concise.';

  @override
  String get llmCustomInstructionsHint =>
      'Used by chat, labeling, note editing, and summaries.';

  @override
  String get llmSummarizeLinks => 'Automatically summarize new links';

  @override
  String get llmSummarizeLinksHint => 'In text and Markdown notes';

  @override
  String get llmSummaryLength => 'Link summary length';

  @override
  String get llmSummaryBrief => 'Brief';

  @override
  String get llmSummaryStandard => 'Standard';

  @override
  String get llmSummaryDetailed => 'Detailed';

  @override
  String get llmCreateNotes => 'Create notes';

  @override
  String get llmEditContent => 'Edit note content';

  @override
  String get llmOrganize => 'Organize notes';

  @override
  String get llmOrganizeHint => 'Pin, archive, trash, color, and reminders';

  @override
  String get llmServerUrl => 'Server URL';

  @override
  String get setByServer => 'Set by the server';

  @override
  String get llmServerUrlHint =>
      'OpenAI-compatible endpoint, including /v1 (Ollama, OpenAI, LM Studio, …)';

  @override
  String get llmApiKey => 'API key';

  @override
  String get llmApiKeyManaged => '•••••• (set by the server)';

  @override
  String get llmApiKeyHint => 'Leave empty for Ollama';

  @override
  String get testConnection => 'Test connection';

  @override
  String get connected => 'Connected';

  @override
  String notesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String workspacesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workspaces',
      one: '1 workspace',
    );
    return '$_temp0';
  }

  @override
  String labelsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count labels',
      one: '1 label',
    );
    return '$_temp0';
  }

  @override
  String columnsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columns',
      one: '1 column',
    );
    return '$_temp0';
  }

  @override
  String get exportNothing => 'No notes to export';

  @override
  String exportDone(int count, String format) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Exported $count notes as $format',
      one: 'Exported 1 note as $format',
    );
    return '$_temp0';
  }

  @override
  String get backupAttachmentFailed => 'Couldn\'t download an attachment';

  @override
  String backupFileFailed(String filename) {
    return 'Couldn\'t download $filename';
  }

  @override
  String get backupNothing => 'Nothing to back up';

  @override
  String get backupPreparing => 'Preparing backup…';

  @override
  String backupAddingFiles(int done, int total) {
    return 'Adding files… $done of $total';
  }

  @override
  String get backupSaving => 'Saving backup…';

  @override
  String backupCreated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Backup created with $count notes',
      one: 'Backup created with 1 note',
    );
    return '$_temp0';
  }

  @override
  String get backupFailed => 'Couldn\'t create the backup';

  @override
  String get restoreRunning => 'Restoring backup…';

  @override
  String restoreProgress(int done, int total) {
    return 'Restoring… $done of $total';
  }

  @override
  String restoreDone(String notes, String files, String workspaces) {
    return 'Restored $notes and $files across $workspaces';
  }

  @override
  String restorePartial(String message, int count) {
    return '$message. $count notes were restored before it stopped.';
  }

  @override
  String get keepImporting => 'Importing from Google Keep…';

  @override
  String keepProgress(int done, int total) {
    return 'Importing… $done of $total';
  }

  @override
  String keepDone(String notes, String files) {
    return 'Imported $notes and $files from Google Keep';
  }

  @override
  String keepPartial(String message, int count) {
    return '$message. $count notes were imported before it stopped.';
  }

  @override
  String get backupCreate => 'Create backup';

  @override
  String get backupCreateHint =>
      'A zip of every workspace you own: notes, labels, board columns, reminders, trash, and attached files';

  @override
  String get restoreBackup => 'Restore backup';

  @override
  String get restoreBackupHint =>
      'Replaces the workspaces you pick with their backed-up copy';

  @override
  String get keepImport => 'Import from Google Keep';

  @override
  String get keepImportHint =>
      'Adds the notes from a Google Takeout export, replacing nothing';

  @override
  String get exportNotes => 'Export notes';

  @override
  String get exportNotesHint =>
      'A readable copy, without trash or attached files';

  @override
  String get restoreChooseWorkspaces => 'Choose workspaces to restore';

  @override
  String get restoreChooseHint =>
      'Restoring replaces all notes, labels, and board columns in the workspaces you own. Workspaces shared with you are not changed. Only the selected backup workspaces are recreated.';

  @override
  String get restoreIrreversible =>
      'This cannot be undone. Create a fresh backup first if you might need the current data.';

  @override
  String get restoreReplace => 'Replace and restore';

  @override
  String keepWillAdd(String notes, String files) {
    return '$notes and $files will be added. Existing notes are not changed, and labels with the same name are shared.';
  }

  @override
  String keepMissingFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count attached files are missing from the export or larger than 25 MB, and will be skipped.',
      one:
          '1 attached file is missing from the export or larger than 25 MB, and will be skipped.',
    );
    return '$_temp0';
  }

  @override
  String get workspace => 'Workspace';

  @override
  String get collection => 'Collection';

  @override
  String keepAlsoTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Also import $count notes from Keep\'s trash',
      one: 'Also import 1 note from Keep\'s trash',
    );
    return '$_temp0';
  }

  @override
  String get keepAlsoTrashHint => 'They go to the trash here too';

  @override
  String get keepImportButton => 'Import';

  @override
  String get serverUnreachableNow => 'Can\'t reach the server right now';

  @override
  String get tokenCreateFailed => 'Couldn\'t create the token';

  @override
  String tokenRevokeTitle(String name) {
    return 'Revoke \"$name\"?';
  }

  @override
  String get tokenRevokeBody =>
      'Any assistant using this token loses access to your notes immediately.';

  @override
  String get revoke => 'Revoke';

  @override
  String get tokenRevoked => 'Token revoked';

  @override
  String get tokenRevokeFailed => 'Couldn\'t revoke the token';

  @override
  String get assistantAccess => 'Assistant access (MCP)';

  @override
  String get loading => 'Loading…';

  @override
  String get tryAgain => 'Try again';

  @override
  String get assistantAccessHint =>
      'Allow AI assistants such as Claude to access your notes';

  @override
  String tokensLive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tokens can reach your notes',
      one: '1 token can reach your notes',
    );
    return '$_temp0';
  }

  @override
  String get tokenNew => 'New token';

  @override
  String tokenOnly(String workspace) {
    return 'Only $workspace';
  }

  @override
  String get tokenOneWorkspace => 'one workspace';

  @override
  String get tokenNeverUsed => 'never used';

  @override
  String tokenLastUsed(String date) {
    return 'last used $date';
  }

  @override
  String get tokenRevoke => 'Revoke token';

  @override
  String get tokenEveryWorkspace => 'every workspace you belong to';

  @override
  String get tokenNewTitle => 'New assistant token';

  @override
  String get tokenNameExample => 'Claude on my laptop';

  @override
  String get tokenWhatItMayDo => 'Permissions';

  @override
  String get tokenWhere => 'Workspaces';

  @override
  String get allWorkspaces => 'All workspaces';

  @override
  String tokenReadHint(String where) {
    return 'Search, list and read notes in $where.';
  }

  @override
  String get tokenWriteHint =>
      'Read access, plus creating and editing notes. Archiving, moving and deleting are not allowed.';

  @override
  String get create => 'Create';

  @override
  String get tokenCreated => 'Token created';

  @override
  String get tokenCopyNow =>
      'Copy this token now. It will not be shown again. If it is lost, revoke it and create a new one.';

  @override
  String get token => 'Token';

  @override
  String get tokenOtherClients =>
      'Other MCP clients: add a Streamable HTTP server at the URL above, with the header Authorization: Bearer followed by the token.';

  @override
  String get done => 'Done';

  @override
  String copyThing(String thing) {
    return 'Copy $thing';
  }

  @override
  String thingCopied(String thing) {
    return '$thing copied';
  }

  @override
  String get tokenScopeRead => 'Read only';

  @override
  String get tokenScopeWrite => 'Read and write';

  @override
  String get tokenScopeManage => 'Full control';

  @override
  String get tokenManageHint =>
      'Read and write access, plus archiving, moving, deleting and restoring notes. Deleted notes are moved to the trash.';

  @override
  String get tokenChangeScope => 'Change access';

  @override
  String get tokenUpdated => 'Token updated';

  @override
  String get tokenUpdateFailed => 'Couldn\'t update the token';

  @override
  String get copyFailed =>
      'Couldn\'t copy. Select the text and copy it instead.';

  @override
  String get shareTargetNote => 'Note';

  @override
  String get shareTargetNotes => 'Notes';

  @override
  String get shareTargetBoard => 'Board';

  @override
  String get shareTargetLabel => 'Label';

  @override
  String get placesHint =>
      'Save personal places such as Home or Work, then attach an arrival or departure reminder to any note. Coordinates are private to your account and are not shared with collaborators.';

  @override
  String placeRadius(int meters) {
    return '$meters m radius';
  }

  @override
  String deleteThing(String name) {
    return 'Delete $name';
  }

  @override
  String get placeAdd => 'Add saved location';

  @override
  String get placesMobileOnly =>
      'Location reminders are monitored by the iOS or Android app.';

  @override
  String enterValueBetween(num min, num max) {
    return 'Enter a value from $min to $max';
  }

  @override
  String get locationUnavailable =>
      'Location is unavailable. Check the system location permission.';

  @override
  String get locationUnknown => 'Could not determine the current location.';

  @override
  String get placeEdit => 'Edit location';

  @override
  String get placeNameExample => 'Home, Work, School…';

  @override
  String get enterName => 'Enter a name';

  @override
  String get placeDragHint =>
      'Drag the map to put the pin on the place. The circle is how close you have to be.';

  @override
  String get placeUseCurrent => 'Use current location';

  @override
  String get latitude => 'Latitude';

  @override
  String get longitude => 'Longitude';

  @override
  String get placeRadiusLabel => 'Radius in metres';

  @override
  String get placeRadiusHint => '100–150 m is usually reliable outdoors';

  @override
  String get placeRadiusInvalid => 'Enter a radius from 50 to 5000 metres';

  @override
  String linkRevokeTitle(String title) {
    return 'Revoke the link to \"$title\"?';
  }

  @override
  String get linkRevokeBody =>
      'The page stops working immediately for everyone holding it. Nothing else about the notes changes.';

  @override
  String get linkRevoked => 'Public link revoked';

  @override
  String get linkRevokeFailed => 'Couldn\'t revoke the link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get publicLinks => 'Public links';

  @override
  String get publicLinksNone =>
      'Nothing is shared publicly. Share a note or a view to create one.';

  @override
  String get refresh => 'Refresh';

  @override
  String publicLinksLive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count links are readable by anyone holding the URL',
      one: '1 link is readable by anyone holding the URL',
    );
    return '$_temp0';
  }

  @override
  String linkShared(String date) {
    return 'shared $date';
  }

  @override
  String linkExpires(String date) {
    return 'expires $date';
  }

  @override
  String get copyLink => 'Copy link';

  @override
  String get linkRevoke => 'Revoke link';

  @override
  String notifyNotConfigured(String channels) {
    return 'Not configured, get reminders via $channels';
  }

  @override
  String get notifyChannels => 'Notification channels';

  @override
  String orPair(String first, String second) {
    return '$first or $second';
  }

  @override
  String orList(String items, String last) {
    return '$items, or $last';
  }

  @override
  String optionalField(String label) {
    return '$label (optional)';
  }

  @override
  String get notifySendTest => 'Send test';

  @override
  String get notifyTestSent => 'Sent, check your device';

  @override
  String get ntfyBlurb =>
      'Subscribe to the same topic in the ntfy app (ntfy.sh or self-hosted).';

  @override
  String get ntfyTopicUrl => 'Topic URL';

  @override
  String get ntfyAccessToken => 'Access token';

  @override
  String get ntfyAccessTokenHint => 'Only needed for protected topics';

  @override
  String get telegramBlurb =>
      'Create a bot with @BotFather and send it /start so it can message you.';

  @override
  String get telegramBotToken => 'Bot token';

  @override
  String get telegramChatId => 'Chat ID';

  @override
  String get telegramChatIdHint =>
      'Your numeric id (ask @userinfobot) or a @channelname';

  @override
  String get emailBlurb =>
      'Send reminders through an SMTP account. Your server may already provide one, in which case only the address below is yours to fill in.';

  @override
  String get smtpServer => 'SMTP server';

  @override
  String get smtpSecurity => 'Security';

  @override
  String get smtpNone => 'None (port 25)';

  @override
  String get smtpPort => 'Port';

  @override
  String get smtpPortHint =>
      'Leave empty to use the standard port for the security above';

  @override
  String get smtpUsername => 'Username';

  @override
  String get smtpUsernameHint => 'Usually the full email address';

  @override
  String get smtpFrom => 'From address';

  @override
  String get smtpFromHint => 'Defaults to the username';

  @override
  String get smtpTo => 'Send to';

  @override
  String get smtpToHint => 'Where your reminders arrive';

  @override
  String get emailConfirmNeeded =>
      'No reminder is sent here until you confirm this address.';

  @override
  String get emailSendCode => 'Send code';

  @override
  String get emailResendCode => 'Send a new code';

  @override
  String emailCodeSent(String address) {
    return 'Enter the code sent to $address.';
  }

  @override
  String get emailCode => 'Confirmation code';

  @override
  String get emailConfirm => 'Confirm';

  @override
  String get emailConfirmed => 'Address confirmed';

  @override
  String get emailCodeWrong => 'This code is incorrect or has expired.';

  @override
  String get colorDefault => 'Default';

  @override
  String get noteColor => 'Note color';

  @override
  String get noteBackground => 'Background';

  @override
  String get notePattern => 'Pattern';

  @override
  String get loginEnterName => 'Enter your name';

  @override
  String get loginEnterEmail => 'Enter your email';

  @override
  String get loginEnterPassword => 'Enter your password';

  @override
  String get signIn => 'Sign in';

  @override
  String get createAccount => 'Create account';

  @override
  String get show => 'Show';

  @override
  String get hide => 'Hide';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get loginDemoItems => 'Fill with demo items';

  @override
  String get loginDemoItemsHint =>
      'Adds a Demo workspace with examples of every feature';

  @override
  String ssoHint(String provider) {
    return 'Sign in with your $provider account.';
  }

  @override
  String ssoContinue(String provider) {
    return 'Continue with $provider';
  }

  @override
  String get or => 'or';

  @override
  String get resetPassword => 'Reset password';

  @override
  String get resetCheckEmail => 'Check your email';

  @override
  String get resetSendLink => 'Send link';

  @override
  String get resetIntro => 'We\'ll email you a link to choose a new password.';

  @override
  String resetSent(String email) {
    return 'If $email has an account here, a link to choose a new password is on its way. It works once and expires in an hour.';
  }

  @override
  String get add => 'Add';

  @override
  String get edit => 'Edit';

  @override
  String get remove => 'Remove';

  @override
  String get resetChoosePassword => 'Choose a password';

  @override
  String get resetTooShort => 'Use at least 6 characters';

  @override
  String get resetChooseNew => 'Choose a new password';

  @override
  String get resetSetNew => 'Set new password';

  @override
  String get resetBackToSignIn => 'Back to sign in';

  @override
  String get resetUpdated => 'Password updated';

  @override
  String resetUpdatedHint(String email) {
    return 'Sign in as $email with your new password. Any devices that were already signed in will need it too.';
  }

  @override
  String get shareUnavailable => 'This link is not available';

  @override
  String get shareUnavailableHint =>
      'It may have been revoked or expired. Ask whoever shared it for a new one.';

  @override
  String get sharedWithYou => 'Shared with you';

  @override
  String sharedBy(String name) {
    return 'Shared by $name';
  }

  @override
  String get shareNoteEmpty => 'This note is empty';

  @override
  String get shareEmpty => 'Nothing has been added here yet';

  @override
  String get unassigned => 'Unassigned';

  @override
  String moreCount(int count) {
    return '+$count more';
  }

  @override
  String get settings => 'Settings';

  @override
  String get recordingSaveFailed => 'Couldn\'t save the recording';

  @override
  String get semanticSearchDisabled =>
      'Semantic search is not configured for this workspace';

  @override
  String publicScopeNotes(String name) {
    return 'Anyone with the link can read every live note in \"$name\", including notes other members wrote. Archived and trashed notes stay private.';
  }

  @override
  String boardOf(String name) {
    return '$name board';
  }

  @override
  String publicScopeBoard(String name) {
    return 'Anyone with the link can read the board of \"$name\": its columns and the cards in them, including cards other members wrote.';
  }

  @override
  String publicScopeLabel(String name) {
    return 'Anyone with the link can read every live note labelled \"$name\" in this collection, including notes other members wrote.';
  }

  @override
  String get smartViewSaved => 'Smart view saved';

  @override
  String get collections => 'Collections';

  @override
  String get archive => 'Archive';

  @override
  String get trash => 'Trash';

  @override
  String get smartView => 'Smart view';

  @override
  String get dropUploadFailed => 'Couldn\'t upload the dropped files';

  @override
  String get emptyTrashTitle => 'Empty trash?';

  @override
  String get emptyTrashBody =>
      'All notes in Trash will be permanently deleted.';

  @override
  String get emptyTrash => 'Empty trash';

  @override
  String get trashEmptied => 'Trash emptied';

  @override
  String get dropFilesHint => 'Drop files to create a note';

  @override
  String get createCollection => 'Create a collection';

  @override
  String get pinned => 'Pinned';

  @override
  String get others => 'Others';

  @override
  String get noMatchingNotes => 'No matching notes';

  @override
  String get emptyNotes => 'Notes you add appear here';

  @override
  String get emptyReminders => 'Notes with reminders appear here';

  @override
  String get emptyArchive => 'Your archived notes appear here';

  @override
  String get emptyTrashView => 'No notes in Trash';

  @override
  String get emptyLabel => 'No notes with this label yet';

  @override
  String get emptySmartView => 'No notes match this smart view';

  @override
  String get browseNotes => 'Browse notes';

  @override
  String get createNote => 'Create note';

  @override
  String moveCards(int count) {
    return 'Move $count cards';
  }

  @override
  String get trashAutoDelete => 'Notes in Trash are deleted after 7 days';

  @override
  String get offlineBanner =>
      'Can\'t reach the server, showing your saved notes. Changes sync when the connection is back.';

  @override
  String movedToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes moved to Trash',
      one: '1 note moved to Trash',
    );
    return '$_temp0';
  }

  @override
  String movedToTrashSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes moved to Trash; shared notes were skipped',
      one: '1 note moved to Trash; shared notes were skipped',
    );
    return '$_temp0';
  }

  @override
  String get undo => 'Undo';

  @override
  String get trashOwnersOnly => 'Only note owners can move notes to Trash';

  @override
  String get workspaceGone => 'This workspace is gone.';

  @override
  String get general => 'General';

  @override
  String get ownedByYou => 'Owned by you';

  @override
  String ownedBy(String name) {
    return 'Owned by $name';
  }

  @override
  String get someoneElse => 'someone else';

  @override
  String get renameWorkspace => 'Rename workspace';

  @override
  String get layoutBoard => 'Board';

  @override
  String get layoutCalendar => 'Calendar';

  @override
  String get layoutList => 'List';

  @override
  String get layoutMasonry => 'Masonry';

  @override
  String get newCollection => 'New collection';

  @override
  String get duplicateWorkspace => 'Duplicate workspace';

  @override
  String get duplicateWorkspaceHint => 'Copy structure, or structure and notes';

  @override
  String get statistics => 'Statistics';

  @override
  String get people => 'People';

  @override
  String get ai => 'AI';

  @override
  String get you => 'You';

  @override
  String get owner => 'Owner';

  @override
  String nameYou(String name) {
    return '$name (you)';
  }

  @override
  String get member => 'Member';

  @override
  String get leaveWorkspace => 'Leave workspace';

  @override
  String get inviteByEmail => 'Invite people by email';

  @override
  String get invite => 'Invite';

  @override
  String get membersHint =>
      'Everyone here can see and edit this workspace\'s notes and labels.';

  @override
  String get membersHintNotOwner =>
      'Everyone here can see and edit this workspace\'s notes and labels. Only the owner can invite people.';

  @override
  String get deleteWorkspaceHint =>
      'Permanently removes its notes, labels, and board columns.';

  @override
  String get deleteWorkspace => 'Delete workspace';

  @override
  String get leaveWorkspaceHint => 'Its notes stay with everyone else';

  @override
  String get defaultWorkspace => 'Default workspace';

  @override
  String get defaultWorkspaceHint => 'Cannot be deleted';

  @override
  String deletedThing(String name) {
    return 'Deleted \"$name\"';
  }

  @override
  String deleteWorkspaceBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count notes and all their attachments will be permanently deleted. This can\'t be undone.',
      one:
          '1 note and all its attachments will be permanently deleted. This can\'t be undone.',
      zero: 'Its labels and board columns are removed. This can\'t be undone.',
    );
    return '$_temp0';
  }

  @override
  String deleteThingTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get typeToConfirmBefore => 'Type';

  @override
  String get copyWorkspaceName => 'Copy workspace name';

  @override
  String get typeToConfirmAfter => 'to confirm.';

  @override
  String get delete => 'Delete';

  @override
  String get statsNothing => 'Nothing to count yet. Add a note and come back.';

  @override
  String get statsContent => 'Content';

  @override
  String get statsChecklists => 'Checklists';

  @override
  String get statsActivity => 'Activity';

  @override
  String get labels => 'Labels';

  @override
  String get attachments => 'Attachments';

  @override
  String get statsArchived => 'Archived';

  @override
  String get statsInTrash => 'In trash';

  @override
  String get statsDrawings => 'Drawings';

  @override
  String get statsTrackers => 'Trackers';

  @override
  String statsItemsTicked(int done, int total) {
    return '$done of $total items ticked';
  }

  @override
  String get statsNoListFinished => 'No list is finished yet';

  @override
  String statsListsFinished(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lists are fully ticked off',
      one: '1 list is fully ticked off',
    );
    return '$_temp0';
  }

  @override
  String get statsPerMonth => 'Notes created each month';

  @override
  String get statsFirstNote => 'First note';

  @override
  String get statsLastEdited => 'Last edited';

  @override
  String statsLabelsAllUsed(String labels) {
    return '$labels, all in use';
  }

  @override
  String statsLabelsUnused(String labels, int unused) {
    return '$labels, $unused on no note';
  }

  @override
  String get statsNotesWritten => 'notes written';

  @override
  String get statsFiles => 'Files';

  @override
  String get statsPictures => 'Pictures';

  @override
  String get statsRecordings => 'Recordings';

  @override
  String get statsDocuments => 'Documents';

  @override
  String get historyRestoreTitle => 'Restore this version?';

  @override
  String historyRestoreBody(String date) {
    return 'The note will roll back to how it was on $date. The current version is saved to history first, so you can undo this.';
  }

  @override
  String get restore => 'Restore';

  @override
  String historyRestored(String date) {
    return 'Restored version from $date';
  }

  @override
  String get historyRestoreFailed => 'Couldn\'t restore this version';

  @override
  String get versionHistory => 'Version history';

  @override
  String get historyLoadFailed => 'Couldn\'t load history';

  @override
  String get historyEmpty =>
      'No earlier versions yet.\nEdits you make from now on are saved here automatically.';

  @override
  String get historyCurrent => 'Current';

  @override
  String get emptyNote => 'Empty note';

  @override
  String get closeNote => 'Close note';

  @override
  String get findInNote => 'Find in note';

  @override
  String matchesFound(int count) {
    return '$count found';
  }

  @override
  String get closeSearch => 'Close search';

  @override
  String get pin => 'Pin';

  @override
  String get unpin => 'Unpin';

  @override
  String get deleteForever => 'Delete forever';

  @override
  String get noteDeletedForever => 'Note deleted forever';

  @override
  String get dropFilesAttach => 'Drop files to attach';

  @override
  String get cantEditInTrash => 'Can\'t edit in Trash, restore the note first';

  @override
  String get title => 'Title';

  @override
  String editedStamp(String when) {
    return 'Edited $when';
  }

  @override
  String get nothingToPreview => 'Nothing to preview';

  @override
  String get exitFullScreen => 'Exit full screen';

  @override
  String get fullScreen => 'Full screen';

  @override
  String get editMarkdown => 'Edit markdown';

  @override
  String get preview => 'Preview';

  @override
  String get chatUndoFailed => 'Could not undo change';

  @override
  String get chatTitle => 'Chat with your notes';

  @override
  String get readOnly => 'Read-only';

  @override
  String get chatNew => 'New conversation';

  @override
  String get chatHintReadOnly => 'Ask about your notes (read-only)…';

  @override
  String get chatHint => 'Ask about your notes…';

  @override
  String get send => 'Send';

  @override
  String get chatIntro =>
      'Ask about your notes, answers cite the notes they came from. You can also ask to create, edit, or organize them.';

  @override
  String get untitled => 'Untitled';

  @override
  String chatInterrupted(String error) {
    return 'Interrupted: $error';
  }

  @override
  String chatCreated(String title) {
    return 'Created: $title';
  }

  @override
  String chatUpdated(String title) {
    return 'Updated: $title';
  }

  @override
  String get undone => 'Undone';

  @override
  String get uploadImageFailed => 'Couldn\'t upload the image';

  @override
  String get uploadFileFailed => 'Couldn\'t upload the file';

  @override
  String get pasteUploadFailed => 'Couldn\'t upload the pasted files';

  @override
  String duplicatedEditing(String title) {
    return 'Duplicated. You are now editing “$title”';
  }

  @override
  String get pageSummaryAdded => 'Page summary added';

  @override
  String get pageSummaryFailed => 'Couldn\'t summarize page';

  @override
  String get chooseNote => 'Choose a note';

  @override
  String get searchYourNotes => 'Search your notes';

  @override
  String get noNotesYet => 'No notes to show yet.';

  @override
  String checklistAllDone(int count) {
    return 'All $count done';
  }

  @override
  String checklistLeft(int pending, int total) {
    return '$pending of $total left';
  }

  @override
  String get mainMenu => 'Main menu';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get shareThisView => 'Share this view';

  @override
  String themeTapToChange(String theme) {
    return 'Theme: $theme, tap to change';
  }

  @override
  String get searchFilters => 'Search filters';

  @override
  String get semanticOn => 'Semantic search on, results ranked by meaning';

  @override
  String get searchByMeaning => 'Search by meaning';

  @override
  String get selectNotes => 'Select notes';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String selectedOfTotal(int count, int total) {
    return '$count of $total';
  }

  @override
  String get deselectAll => 'Deselect all';

  @override
  String get selectAll => 'Select all';

  @override
  String get moreSelectionActions => 'More selected-note actions';

  @override
  String get moveToColumn => 'Move to column';

  @override
  String get addLabel => 'Add label';

  @override
  String get share => 'Share';

  @override
  String get copyToClipboard => 'Copy to clipboard';

  @override
  String get changeColor => 'Change color';

  @override
  String get pinNotes => 'Pin notes';

  @override
  String get unpinNotes => 'Unpin notes';

  @override
  String get moveSelectedToColumn => 'Move selected notes to a column';

  @override
  String get labelSelected => 'Add label to selected notes';

  @override
  String get colorSelected => 'Change selected note colors';

  @override
  String get pinSelected => 'Pin selected notes';

  @override
  String get unpinSelected => 'Unpin selected notes';

  @override
  String get archiveSelected => 'Archive selected notes';

  @override
  String get unarchiveSelected => 'Unarchive selected notes';

  @override
  String get restoreSelected => 'Restore selected notes';

  @override
  String get trashSelected => 'Move selected notes to Trash';

  @override
  String get cancelSelection => 'Cancel selection';

  @override
  String changesNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes need attention',
      one: '1 change needs attention',
    );
    return '$_temp0';
  }

  @override
  String get offlineStorageAttentionLower => 'offline storage needs attention';

  @override
  String get offlineStorageAttention => 'Offline storage needs attention';

  @override
  String syncStatusName(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'offline': 'offline',
      'failed': 'failed',
      'connecting': 'connecting',
      'syncing': 'syncing',
      'synced': 'synced',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String syncStatusLine(String status) {
    return 'Sync status: $status';
  }

  @override
  String get settingsMenuHint => 'Account, theme, AI';

  @override
  String get asPublicLink => 'As a public link';

  @override
  String get sortBy => 'Sort by';

  @override
  String get sortByHint => 'Order of the notes';

  @override
  String themeIs(String theme) {
    return 'Theme: $theme';
  }

  @override
  String get signOut => 'Sign out';

  @override
  String get syncStatus => 'Sync status';

  @override
  String get offlineCopyFailedHint =>
      'This device could not save its offline copy. Keep the app open until changes reach the server.';

  @override
  String get retryOfflineSave => 'Retry offline save';

  @override
  String get offlineCopyFailed => 'Offline copy was not saved';

  @override
  String get offlineWillSync =>
      'Offline. Changes will sync when you reconnect.';

  @override
  String get allChangesSaved => 'All changes saved';

  @override
  String pendingChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pending changes',
      one: '1 pending change',
    );
    return '$_temp0';
  }

  @override
  String get untitledNote => 'Untitled note';

  @override
  String get editCopied => 'Edit copied';

  @override
  String get copyEdit => 'Copy edit';

  @override
  String get retry => 'Retry';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get offlineWillSyncShort =>
      'Offline, changes will sync when you reconnect';

  @override
  String get changesNeedAttentionShort => 'Changes need attention';

  @override
  String get connecting => 'Connecting to the server…';

  @override
  String get syncing => 'Syncing changes…';

  @override
  String get sortCustom => 'Custom order';

  @override
  String get sortEdited => 'Recently edited';

  @override
  String get sortNewest => 'Recently added';

  @override
  String get sortOldest => 'Oldest first';

  @override
  String get sortReminder => 'Next reminder';

  @override
  String get manageCollections => 'Manage collections';

  @override
  String get createLabels => 'Create labels';

  @override
  String get manageLabels => 'Manage labels';

  @override
  String get smartViews => 'Smart views';

  @override
  String get createSmartView => 'Create a smart view';

  @override
  String get manageSmartViews => 'Manage smart views';

  @override
  String get library => 'Library';

  @override
  String get kindTrackerShort => 'Tracker';

  @override
  String get close => 'Close';

  @override
  String get newNote => 'New note';

  @override
  String get sortNewestFirst => 'Newest first';

  @override
  String get newShort => 'New';

  @override
  String get enterCollectionName => 'Enter a collection name';

  @override
  String deleteThingTitleBare(String name) {
    return 'Delete $name?';
  }

  @override
  String deleteCollectionBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count notes will move to workspace trash. You can restore them to another collection for 7 days.',
      one:
          '1 note will move to workspace trash. You can restore them to another collection for 7 days.',
    );
    return '$_temp0';
  }

  @override
  String get deleteCollection => 'Delete collection';

  @override
  String get layout => 'Layout';

  @override
  String get sharedWithWorkspace => 'Shared with everyone in the workspace.';

  @override
  String get sortNotesBy => 'Sort notes by';

  @override
  String get color => 'Color';

  @override
  String get customColor => 'Custom color';

  @override
  String get themeDefault => 'Theme default';

  @override
  String get icon => 'Icon';

  @override
  String get nameTheCollection => 'Name the collection';

  @override
  String get collectionSettings => 'Collection settings';

  @override
  String get chooseCollection => 'Choose a collection';

  @override
  String get createCollectionFirst =>
      'Create a collection in this workspace first.';

  @override
  String labelNotesCount(int count) {
    return 'Add label to $count notes';
  }

  @override
  String get labelNote => 'Label note';

  @override
  String get enterLabelName => 'Enter label name';

  @override
  String createQuoted(String name) {
    return 'Create \"$name\"';
  }

  @override
  String get noLabelsYet => 'No labels yet, type a name to create one.';

  @override
  String get labelUnused => 'No notes carry this label.';

  @override
  String labelDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'It comes off $count notes, for everyone in this workspace. The notes stay.',
      one:
          'It comes off 1 note, for everyone in this workspace. The notes stay.',
    );
    return '$_temp0';
  }

  @override
  String get deleteLabel => 'Delete label';

  @override
  String get thisCollection => 'this collection';

  @override
  String labelLimitTitle(String label, String collection) {
    return 'Limit $label to $collection?';
  }

  @override
  String labelLimitBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'It comes off $count notes in other collections, for everyone in this workspace.',
      one:
          'It comes off 1 note in other collections, for everyone in this workspace.',
    );
    return '$_temp0';
  }

  @override
  String get limitLabel => 'Limit label';

  @override
  String get editLabels => 'Edit labels';

  @override
  String get createNewLabel => 'Create new label';

  @override
  String onlyIn(String collection) {
    return 'Only in $collection';
  }

  @override
  String labelExists(String name) {
    return 'A label named \"$name\" already exists';
  }

  @override
  String get newLabel => 'New label';

  @override
  String get editLabel => 'Edit label';

  @override
  String get customHex => 'Custom hex';

  @override
  String get onlyInHint => 'Otherwise offered in every collection';

  @override
  String get copy => 'Copy';

  @override
  String get find => 'Find';

  @override
  String get collaborators => 'Collaborators';

  @override
  String get unarchive => 'Unarchive';

  @override
  String get unarchiveHint => 'Back to your notes';

  @override
  String get archiveAction => 'Archive';

  @override
  String get archiveHint => 'Out of the way, kept';

  @override
  String get moveToTrash => 'Move to trash';

  @override
  String get transcribeAgain => 'Transcribe again';

  @override
  String get transcribeAgainHint => 'Replaces the transcript';

  @override
  String moveToTarget(String target) {
    String _temp0 = intl.Intl.selectLogic(target, {
      'stage': 'Move to column',
      'collection': 'Move to collection',
      'workspace': 'Move to workspace',
      'other': 'Move',
    });
    return '$_temp0';
  }

  @override
  String get moveToEllipsis => 'Move to…';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get addToHomeScreen => 'Add to Home Screen';

  @override
  String get noteActions => 'Note actions';

  @override
  String get noteType => 'Type';

  @override
  String get rewriteWithAi => 'Rewrite with AI';

  @override
  String get rewriteCustom => 'Custom…';

  @override
  String get rewriteCustomDone => 'Custom edit';

  @override
  String get rewriteInstruction => 'What should the AI do?';

  @override
  String get rewriteInstructionHint =>
      'For example: make it friendlier, or translate it into English';

  @override
  String get rewriteAction => 'Rewrite';

  @override
  String get cardWidth => 'Card width';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get previousMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String journalWritten(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count written',
      zero: 'Nothing written',
    );
    return '$_temp0';
  }

  @override
  String journalEdited(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count edited',
      zero: 'Nothing edited',
    );
    return '$_temp0';
  }

  @override
  String journalStreak(int days) {
    return '$days-day streak';
  }

  @override
  String notesCountLower(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
      zero: 'no notes',
    );
    return '$_temp0';
  }

  @override
  String allOfMonth(String month) {
    return 'All of $month';
  }

  @override
  String journalNoMatches(String month) {
    return 'No matching notes in $month';
  }

  @override
  String get journalNothingThisMonth => 'Nothing written yet this month';

  @override
  String journalNothingIn(String month) {
    return 'Nothing written in $month';
  }

  @override
  String goTo(String target) {
    return 'Go to $target';
  }

  @override
  String get journalTimeline => 'Timeline';

  @override
  String get hideCalendar => 'Hide calendar';

  @override
  String get showCalendar => 'Show calendar';

  @override
  String get journalNothingThisDay => 'Nothing written on this day';

  @override
  String get onThisDay => 'On this day';

  @override
  String onThisDayHint(String date) {
    return '$date in earlier years';
  }

  @override
  String yearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years ago',
      one: '1 year ago',
    );
    return '$_temp0';
  }

  @override
  String movedToDate(String date) {
    return 'Moved to $date';
  }

  @override
  String clearedPastReminders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cleared $count past reminders',
      one: 'Cleared 1 past reminder',
    );
    return '$_temp0';
  }

  @override
  String laterToday(int count) {
    return '$count later today';
  }

  @override
  String upcomingCount(int count) {
    return '$count upcoming';
  }

  @override
  String atPlacesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count at places',
      one: '1 at a place',
    );
    return '$_temp0';
  }

  @override
  String get nothingComingUp => 'Nothing coming up';

  @override
  String get noMatchingReminders => 'No matching reminders';

  @override
  String get nothingScheduled => 'Nothing scheduled for a time';

  @override
  String get earlier => 'Earlier';

  @override
  String get agenda => 'Agenda';

  @override
  String get allReminders => 'All reminders';

  @override
  String get noRemindersThisDay => 'No reminders on this day';

  @override
  String get atAPlace => 'At a place';

  @override
  String get arrivesOnPhone => 'Arrives on your phone';

  @override
  String get clearAll => 'Clear all';

  @override
  String get hideEarlier => 'Hide earlier';

  @override
  String get showEarlier => 'Show earlier';

  @override
  String get editReminder => 'Edit reminder';

  @override
  String get removeReminder => 'Remove reminder';

  @override
  String get reminderOptions => 'Reminder options';

  @override
  String get markDone => 'Mark done';

  @override
  String locationReminderCap(int max) {
    return 'You can have up to $max active location reminders.';
  }

  @override
  String get reminderRemoved => 'Reminder removed';

  @override
  String checkedOff(String title) {
    return 'Checked off “$title”';
  }

  @override
  String remindersCountLower(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reminders',
      one: '1 reminder',
      zero: 'no reminders',
    );
    return '$_temp0';
  }

  @override
  String patternName(String name) {
    String _temp0 = intl.Intl.selectLogic(name, {
      'none': 'Plain',
      'dots': 'Dots',
      'grid': 'Grid',
      'lines': 'Lines',
      'diagonal': 'Diagonal',
      'checks': 'Checks',
      'airplanes': 'Airplanes',
      'cars': 'Cars',
      'notes': 'Notes',
      'ideas': 'Ideas',
      'hearts': 'Hearts',
      'stars': 'Stars',
      'coffee': 'Coffee',
      'leaves': 'Leaves',
      'weather': 'Weather',
      'music': 'Music',
      'paws': 'Paws',
      'space': 'Space',
      'sea': 'Sea',
      'food': 'Food',
      'other': '$name',
    });
    return '$_temp0';
  }

  @override
  String repeatName(String repeat) {
    String _temp0 = intl.Intl.selectLogic(repeat, {
      'daily': 'Every day',
      'weekly': 'Every week',
      'monthly': 'Every month',
      'yearly': 'Every year',
      'weekdays': 'Every weekday',
      'other': '$repeat',
    });
    return '$_temp0';
  }

  @override
  String placeTrigger(String trigger) {
    String _temp0 = intl.Intl.selectLogic(trigger, {
      'arrive': 'When I arrive',
      'leave': 'When I leave',
      'other': '$trigger',
    });
    return '$_temp0';
  }

  @override
  String placeTriggerEvery(String trigger) {
    String _temp0 = intl.Intl.selectLogic(trigger, {
      'arrive': 'Every time I arrive',
      'leave': 'Every time I leave',
      'other': '$trigger',
    });
    return '$_temp0';
  }

  @override
  String get presetTomorrowMorning => 'Tomorrow morning';

  @override
  String get presetTomorrowNoon => 'Tomorrow at noon';

  @override
  String get presetTomorrowEvening => 'Tomorrow evening';

  @override
  String get presetNextWeek => 'Next week';

  @override
  String get presetInSevenDays => 'In 7 days';

  @override
  String currentlyPlace(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'arrive': 'Currently when you arrive',
      'leave': 'Currently when you leave',
      'arriveEvery': 'Currently every time you arrive',
      'leaveEvery': 'Currently every time you leave',
      'other': 'Currently at a place',
    });
    return '$_temp0';
  }

  @override
  String currentlyPlaceAt(String kind, String place) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'arrive': 'Currently when you arrive at $place',
      'leave': 'Currently when you leave at $place',
      'arriveEvery': 'Currently every time you arrive at $place',
      'leaveEvery': 'Currently every time you leave at $place',
      'other': 'Currently at $place',
    });
    return '$_temp0';
  }

  @override
  String currentlyAt(String when) {
    return 'Currently $when';
  }

  @override
  String get remindMeAt => 'Remind me at';

  @override
  String get atATime => 'At a time';

  @override
  String get repeat => 'Repeat';

  @override
  String get doesNotRepeat => 'Does not repeat';

  @override
  String atTime(String time) {
    return 'At $time';
  }

  @override
  String get quickReminderOptions => 'Quick reminder options';

  @override
  String get quickAdd => 'Quick add';

  @override
  String get customDateTime => 'Custom date & time';

  @override
  String get once => 'Once';

  @override
  String get everyTime => 'Every time';

  @override
  String get placeRepeatsHint =>
      'Stays on the note and reminds you on every visit.';

  @override
  String get placeOnceHint => 'Comes off the note once it has reminded you.';

  @override
  String get placeWatchedOnPhone =>
      'Watched for by Skippy on your phone, so the reminder arrives there.';

  @override
  String get saveLocationReminder => 'Save location reminder';

  @override
  String get saveReminder => 'Save reminder';

  @override
  String get setReminder => 'Set reminder';

  @override
  String get newChecklist => 'New checklist';

  @override
  String get newMarkdownNote => 'New markdown note';

  @override
  String uploadNamedFailed(String name) {
    return 'Couldn\'t upload $name';
  }

  @override
  String get addImageFailed => 'Couldn\'t add the image';

  @override
  String get addFileFailed => 'Couldn\'t add the file';

  @override
  String get addContentBeforeSharing => 'Add some content before sharing';

  @override
  String get takeANote => 'Take a note…';

  @override
  String get newNoteWithImage => 'New note with image';

  @override
  String get markdownEllipsis => 'Markdown…';

  @override
  String removeThing(String name) {
    return 'Remove $name';
  }

  @override
  String get remindMe => 'Remind me';

  @override
  String get addImage => 'Add image';

  @override
  String get attachFile => 'Attach file';

  @override
  String get more => 'More';

  @override
  String get discardNote => 'Discard note';

  @override
  String get convertToText => 'Convert to text note';

  @override
  String get convertToChecklist => 'Convert to checklist';

  @override
  String get convertToMarkdown => 'Convert to markdown note';

  @override
  String get thisNote => 'this note';

  @override
  String get publicScopeNote =>
      'Anyone with the link can read this note and open its images. They cannot edit it, and they never see who else it is shared with.';

  @override
  String get untilIRevoke => 'Until I revoke it';

  @override
  String daysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get publicLinkCreated => 'Public link created and copied';

  @override
  String get revokeThisLink => 'Revoke this link?';

  @override
  String get worksUntilRevoked => 'Works until you revoke it';

  @override
  String stopsWorkingOn(String date) {
    return 'Stops working on $date';
  }

  @override
  String sharingThing(String title) {
    return 'Sharing $title';
  }

  @override
  String get linkLasts => 'Link lasts';

  @override
  String get publicLink => 'Public link';

  @override
  String get createLink => 'Create link';

  @override
  String get smartViewGone => 'This smart view is no longer available';

  @override
  String get enterSearch => 'Enter a search';

  @override
  String smartViewExists(String name) {
    return 'A smart view named \"$name\" already exists';
  }

  @override
  String noSuchFilter(String filters) {
    return 'No such filter: $filters';
  }

  @override
  String get smartViewDeleteBody =>
      'The smart view goes away. The notes it showed are untouched.';

  @override
  String get newSmartView => 'New smart view';

  @override
  String get editSmartView => 'Edit smart view';

  @override
  String get sameFiltersAsSearch => 'Same filters as the search box';

  @override
  String get editSmartViews => 'Edit smart views';

  @override
  String get createNewSmartView => 'Create new smart view';

  @override
  String get deleteSmartView => 'Delete smart view';

  @override
  String get shortcutsNotesScreen => 'Notes screen';

  @override
  String get newDrawing => 'New drawing';

  @override
  String get newTracker => 'New counter or habit';

  @override
  String get shortcutsExitSelection => 'Exit selection / clear search';

  @override
  String get shortcutsShowHelp => 'Show this help';

  @override
  String get shortcutsEditor => 'Editor';

  @override
  String get redo => 'Redo';

  @override
  String get closeAndSave => 'Close and save';

  @override
  String get saveAndClose => 'Save and close';

  @override
  String get noteGone => 'Note is gone.';

  @override
  String get leaveNote => 'Leave note';

  @override
  String get addPeopleByEmail => 'Add people by email';

  @override
  String get publicLinkHint => 'Read-only, for people without an account';

  @override
  String get everyoneCanEdit => 'Everyone here can edit this note.';

  @override
  String notesShared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes shared',
      one: '1 note shared',
    );
    return '$_temp0';
  }

  @override
  String shareNotesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Share $count notes',
      one: 'Share 1 note',
    );
    return '$_temp0';
  }

  @override
  String get everyoneAddedCanEdit => 'Everyone you add can edit these notes.';

  @override
  String sharedNotesExcluded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shared notes are excluded because only owners can share.',
      one: '1 shared note is excluded because only owners can share.',
    );
    return '$_temp0';
  }

  @override
  String get addPersonByEmail => 'Add person by email';

  @override
  String get theOwner => 'The owner';

  @override
  String get aiRunsOnYours => 'Uses your AI provider for all members';

  @override
  String aiRunsOnOwners(String owner) {
    return 'Runs on $owner\'s AI provider';
  }

  @override
  String get aiNeedsYours => 'No AI provider configured';

  @override
  String aiOwnerNoProvider(String owner) {
    return 'No AI provider configured by $owner';
  }

  @override
  String get aiInThisWorkspace => 'AI in this workspace';

  @override
  String get aiSetUpProvider => 'Configure AI provider';

  @override
  String get aiAutoLabeling => 'Automatic labeling';

  @override
  String get aiAutoLabelingHint =>
      'Apply workspace labels to new and edited notes';

  @override
  String get aiNotesChat => 'Notes chat';

  @override
  String get aiNotesChatHint =>
      'Ask questions about the notes in this workspace';

  @override
  String get aiNeedsSemantic => 'Requires semantic search';

  @override
  String get aiNoteEditing => 'AI note editing';

  @override
  String get aiNoteEditingHint =>
      'Correction and rewrite actions in the note menu';

  @override
  String get aiAssistantHint => 'Allow access tokens to read and edit notes';

  @override
  String get aiAppliesToEveryone =>
      'These settings apply to all workspace members.';

  @override
  String aiOnlyOwnerChanges(String owner) {
    return 'Only $owner can change these settings.';
  }

  @override
  String get on => 'On';

  @override
  String get off => 'Off';

  @override
  String get addNote => 'Add note';

  @override
  String allCountClear(int count) {
    return 'All $count · Clear';
  }

  @override
  String selectCount(int count) {
    return 'Select $count';
  }

  @override
  String deselectAllIn(String title) {
    return 'Deselect all in $title';
  }

  @override
  String selectAllIn(String title) {
    return 'Select all in $title';
  }

  @override
  String collapseThing(String title) {
    return 'Collapse $title';
  }

  @override
  String thingOptions(String title) {
    return '$title options';
  }

  @override
  String get selectAllCards => 'Select all cards';

  @override
  String get renameColumn => 'Rename column';

  @override
  String get deleteColumn => 'Delete column';

  @override
  String get deleteColumnHint => 'Its notes go back to Unassigned';

  @override
  String expandThing(String title) {
    return 'Expand $title';
  }

  @override
  String get expand => 'Expand';

  @override
  String get unplacedNotesHere => 'Notes you have not placed yet appear here';

  @override
  String get dropNotesHere => 'Drop notes here';

  @override
  String showMore(int count) {
    return 'Show $count more';
  }

  @override
  String get searchFiltersHint =>
      'Tap to match, again to exclude, again to clear. Every filter you pick narrows the search further, and typing words narrows it more.';

  @override
  String get filterState => 'State';

  @override
  String get filterContents => 'Contents';

  @override
  String get filterKind => 'Kind';

  @override
  String get buildSearchToSave => 'Build a search to save it as a smart view';

  @override
  String get saveAsSmartView => 'Save as smart view';

  @override
  String excludingThing(String token) {
    return 'Excluding $token';
  }

  @override
  String matchThing(String token) {
    return 'Match $token';
  }

  @override
  String get excludeInstead => 'Exclude instead';

  @override
  String get clear => 'Clear';

  @override
  String get mdBold => 'Bold';

  @override
  String get mdItalic => 'Italic';

  @override
  String get mdStrike => 'Strikethrough';

  @override
  String get mdInlineCode => 'Inline code';

  @override
  String get mdCodeBlock => 'Code block';

  @override
  String get mdBullets => 'Bulleted list';

  @override
  String get mdTask => 'Task';

  @override
  String get mdNumbered => 'Numbered list';

  @override
  String get mdQuote => 'Quote';

  @override
  String get mdLink => 'Link';

  @override
  String get mdTextColor => 'Text color';

  @override
  String get mdTextBackground => 'Background color';

  @override
  String get mdNoColor => 'No color';

  @override
  String mdHeading(int level) {
    return 'Heading $level';
  }

  @override
  String get addReminder => 'Add reminder';

  @override
  String get unarchiveNote => 'Unarchive note';

  @override
  String get archiveNote => 'Archive note';

  @override
  String get moreNoteOptions => 'More note options';

  @override
  String get aiEdit => 'AI edit';

  @override
  String get moveToCollection => 'Move to collection';

  @override
  String get moveToWorkspace => 'Move to workspace';

  @override
  String get moveToTrashCap => 'Move to Trash';

  @override
  String get onlyOwnerCanDelete => 'Only the owner can delete';

  @override
  String copyOf(String name) {
    return '$name copy';
  }

  @override
  String get duplicateFailed =>
      'Could not duplicate workspace. Check your connection and try again.';

  @override
  String get include => 'Include';

  @override
  String get structureOnly => 'Structure only';

  @override
  String get structureOnlyHint =>
      'Collections, layouts, columns, labels, smart views and templates.';

  @override
  String get structureAndNotes => 'Structure and notes';

  @override
  String get structureAndNotesHint =>
      'Also includes archived notes and attachments.';

  @override
  String get copyReminders => 'Copy reminders';

  @override
  String get copyRemindersHint =>
      'Keep scheduled reminders in the copied notes.';

  @override
  String get duplicateFootnote =>
      'You own the copy. Sharing, trash and version history stay in the original workspace.';

  @override
  String get duplicating => 'Duplicating…';

  @override
  String get editColumns => 'Edit columns';

  @override
  String get addColumn => 'Add column';

  @override
  String get showAsDropColumn => 'Show as a board drop column';

  @override
  String get nameAColumn => 'Name a column';

  @override
  String get columnExists => 'That column already exists';

  @override
  String get editColumn => 'Edit column';

  @override
  String get switchWorkspace => 'Switch workspace';

  @override
  String get newWorkspace => 'New workspace';

  @override
  String get workspaceSettings => 'Workspace settings';

  @override
  String get workspaceName => 'Workspace name';

  @override
  String get rename => 'Rename';

  @override
  String peopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get noteUnarchived => 'Note unarchived';

  @override
  String get noteArchived => 'Note archived';

  @override
  String get noteMovedToTrash => 'Note moved to Trash';

  @override
  String get nothingToCopy => 'Nothing to copy';

  @override
  String notesCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes copied',
      one: 'Note copied',
    );
    return '$_temp0';
  }

  @override
  String labelsDroppedOnMove(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count labels were removed when moving the note',
      one: '1 label was removed when moving the note',
    );
    return '$_temp0';
  }

  @override
  String rewriteFailed(String reason) {
    return 'Couldn\'t rewrite the note. $reason';
  }

  @override
  String taskComplete(String task) {
    return '$task complete';
  }

  @override
  String get aiTooSlow => 'the AI took too long to answer';

  @override
  String get serverNotReached => 'the server could not be reached';

  @override
  String filesLimited(int mb) {
    return 'Files are limited to $mb MB';
  }

  @override
  String get allIcons => 'All icons';

  @override
  String get chooseIcon => 'Choose an icon';

  @override
  String iconsCount(int count) {
    return '$count icons';
  }

  @override
  String get searchIcons => 'Search icons';

  @override
  String get all => 'All';

  @override
  String noIconsMatch(String query) {
    return 'No icons match \"$query\"';
  }

  @override
  String get addToNote => 'Add to note';

  @override
  String plusMore(int count) {
    return '+ $count more';
  }

  @override
  String plusFiles(int count) {
    return '+$count files';
  }

  @override
  String sharedWithNames(String names) {
    return 'Shared with $names';
  }

  @override
  String imagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images',
      one: '1 image',
    );
    return '$_temp0';
  }

  @override
  String get fileWord => 'file';

  @override
  String get imageWord => 'image';

  @override
  String tasksDone(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$done of $total tasks done',
      one: '$done of 1 task done',
    );
    return '$_temp0';
  }

  @override
  String get imageCopied => 'Image copied';

  @override
  String get imageCopyFailed => 'Couldn\'t copy the image';

  @override
  String viewThing(String name) {
    return 'View $name';
  }

  @override
  String get copyImage => 'Copy image';

  @override
  String get downloadImage => 'Download image';

  @override
  String get removeImage => 'Remove image';

  @override
  String uploading(String size) {
    return 'Uploading… $size';
  }

  @override
  String get removeFile => 'Remove file';

  @override
  String get addColumnsToBuild =>
      'Add columns to build a board\nfor this workspace';

  @override
  String get addAColumn => 'Add a column';

  @override
  String countToday(int count) {
    return '$count today';
  }

  @override
  String get takeOneOff => 'Take one off today';

  @override
  String get addOne => 'Add one';

  @override
  String get dayStreak => 'day streak';

  @override
  String get daysThisMonth => 'days this month';

  @override
  String get doneToday => 'Done today';

  @override
  String get markTodayDone => 'Mark today done';

  @override
  String get remindAboutItem => 'Remind me about this item';

  @override
  String get removeItem => 'Remove item';

  @override
  String get listItem => 'List item';

  @override
  String get closeKeyboard => 'Close keyboard';

  @override
  String checkedItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count checked items',
      one: '1 checked item',
    );
    return '$_temp0';
  }

  @override
  String get clearChecked => 'Clear checked';

  @override
  String get widgetStep1 => 'Touch and hold an empty area of your Home Screen.';

  @override
  String get widgetStep2 => 'Tap the + button in the corner.';

  @override
  String get widgetStep3 => 'Search for Skippy and pick a widget size.';

  @override
  String get addSkippyWidget => 'Add a Skippy widget';

  @override
  String widgetChooseNote(String title) {
    return 'Touch and hold the new widget, tap Edit Widget, then choose \"$title\".';
  }

  @override
  String get widgetTickItems =>
      'Checklist items can be ticked straight from the widget.';

  @override
  String get gotIt => 'Got it';

  @override
  String get closeImage => 'Close image';

  @override
  String imageOf(int index, int total) {
    return 'Image $index of $total';
  }

  @override
  String get previousImage => 'Previous image';

  @override
  String get nextImage => 'Next image';

  @override
  String get recordingUnsupported =>
      'Audio recording isn\'t supported on this device.';

  @override
  String get microphoneFailed =>
      'Couldn\'t access the microphone. Check your microphone permissions and try again.';

  @override
  String get recording => 'Recording';

  @override
  String get waitingMicrophone => 'Waiting for microphone…';

  @override
  String get saving => 'Saving…';

  @override
  String get stop => 'Stop';

  @override
  String get copyCode => 'Copy code';

  @override
  String get codeCopied => 'Code copied';

  @override
  String duplicatedAs(String title) {
    return 'Duplicated as “$title”';
  }

  @override
  String get open => 'Open';

  @override
  String cardSemantics(String action, String title) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'pick': 'Select',
      'unpick': 'Deselect',
      'other': 'Open',
    });
    return '$_temp0 $title';
  }

  @override
  String get untitledNoteLower => 'untitled note';

  @override
  String get unpinNote => 'Unpin note';

  @override
  String get pinNote => 'Pin note';

  @override
  String get deselectNote => 'Deselect note';

  @override
  String get selectNote => 'Select note';

  @override
  String get aiEditingNote => 'AI editing note';

  @override
  String get column => 'Column';

  @override
  String get moveTo => 'Move to';

  @override
  String get drawingFull => 'This drawing is full. Start another note.';

  @override
  String penSize(int size) {
    return 'Pen size $size';
  }

  @override
  String get eraser => 'Eraser';

  @override
  String get ink => 'Ink';

  @override
  String get pastedImageUnreadable => 'Couldn\'t read the pasted image';

  @override
  String get stopSummarizing => 'Stop summarizing';

  @override
  String get summarizePage => 'Summarize page';

  @override
  String get openLink => 'Open link';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get chooseFromLibrary => 'Choose from library';

  @override
  String get chooseFromGallery => 'Choose from gallery';

  @override
  String get noNotesToLink => 'No notes to link to';

  @override
  String noNotesMatch(String query) {
    return 'No notes match \"$query\"';
  }

  @override
  String get links => 'Links';

  @override
  String get linkedFrom => 'Linked from';

  @override
  String get audioPlay => 'Play';

  @override
  String get audioPause => 'Pause';

  @override
  String get playbackSpeed => 'Playback speed';

  @override
  String get audioPosition => 'Audio playback position';

  @override
  String secondsOf(int position, int duration) {
    return '$position of $duration seconds';
  }

  @override
  String get audioLoading => 'Audio is loading';

  @override
  String get transcribing => 'Transcribing…';

  @override
  String get transcribeFailed => 'Couldn\'t transcribe this recording';

  @override
  String get summarizingLink => 'Summarizing link';

  @override
  String get summarizingLinkEllipsis => 'Summarizing link…';

  @override
  String moveNotesToColumn(int count) {
    return 'Move $count notes to column';
  }

  @override
  String get playbackUnsupported =>
      'Playback is not supported on this platform yet. The recording is saved and plays on the phone, macOS and web apps.';

  @override
  String get audioFailed =>
      'Couldn\'t play this recording. This device may not support its format.';

  @override
  String get skippyLogo => 'Skippy logo';

  @override
  String get allDone => 'All done';

  @override
  String get somethingWentWrong =>
      'Something went wrong. Try again in a moment.';

  @override
  String netTimeout(String host) {
    return '$host did not respond in time. It may be starting up, or unreachable from this network.';
  }

  @override
  String netLookup(String host) {
    return 'Can\'t find $host. Check the address for typos, and that this device can resolve it.';
  }

  @override
  String netRefused(String host) {
    return 'Nothing is answering at $host. Check the port, and that the server is running.';
  }

  @override
  String netTls(String host) {
    return 'Couldn\'t open a secure connection to $host. Its HTTPS certificate was rejected — a self-signed one has to be trusted on this device first.';
  }

  @override
  String netUnreachable(String host) {
    return 'Couldn\'t reach $host. Check this device\'s connection, and that the server is reachable from it.';
  }

  @override
  String netBrowser(String host) {
    return 'The browser couldn\'t reach $host. It may be offline, using an untrusted certificate, or refusing this origin.';
  }

  @override
  String get netBadAddress =>
      'That server address is not valid. It has to start with http:// or https://.';

  @override
  String netGeneric(String host) {
    return 'Can\'t reach $host. Check the server address and this device\'s connection.';
  }

  @override
  String get theServer => 'the server';

  @override
  String get http400 => 'The server rejected the request (400).';

  @override
  String get http401 => 'Not signed in, or the session has expired (401).';

  @override
  String get http403 => 'You don\'t have access to that (403).';

  @override
  String httpNotSkippy(int code) {
    return 'That address didn\'t answer like a Skippy server ($code). Check the server URL.';
  }

  @override
  String get http408 => 'The server gave up waiting for the request (408).';

  @override
  String get http409 => 'That conflicts with something already saved (409).';

  @override
  String get http413 => 'That is larger than this server accepts (413).';

  @override
  String get http429 =>
      'Too many requests — wait a moment and try again (429).';

  @override
  String httpUnavailable(int code) {
    return 'The server is unavailable right now ($code). It may be restarting, or behind a proxy that cannot reach it.';
  }

  @override
  String httpServerError(int code) {
    return 'The server ran into an error ($code).';
  }

  @override
  String httpRefused(int code) {
    return 'The server refused the request ($code).';
  }

  @override
  String get chatSignIn => 'sign in to use chat';

  @override
  String get connectionLost => 'connection lost';

  @override
  String get unknownError => 'unknown error';

  @override
  String get wrongCredentials => 'Wrong email or password';

  @override
  String get emailTaken => 'That email is already registered';

  @override
  String get signInExpired => 'This sign-in expired. Try again.';

  @override
  String get signInUnfinished => 'sign-in did not finish';

  @override
  String get changeRejected => 'Change was rejected';

  @override
  String get chooseWorkspaceToRestore =>
      'Choose at least one workspace to restore';

  @override
  String get connectBeforeRestore =>
      'Connect to the server before restoring a backup';

  @override
  String get connectBeforeImport => 'Connect to the server before importing';

  @override
  String get connectForDemo => 'Connect to the server to add the demo';

  @override
  String get connectBeforeDuplicate =>
      'Connect and finish syncing before duplicating a workspace';

  @override
  String get restoreIncomplete => 'Restore could not be completed';

  @override
  String get importIncomplete => 'Import could not be completed';

  @override
  String get unknownPlace => 'Unknown place';

  @override
  String get inOneHour => 'In 1 hour';

  @override
  String get sharedTextNote => 'Created a note from shared text';

  @override
  String sharedFilesNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Created a note from shared files',
      one: 'Created a note from shared file',
    );
    return '$_temp0';
  }

  @override
  String saveFile(String name) {
    return 'Save $name';
  }

  @override
  String get remindersChannelHint => 'Note reminders scheduled on this device';

  @override
  String get savedPlace => 'saved place';

  @override
  String arrivedAt(String place) {
    return 'Arrived at $place';
  }

  @override
  String leftPlace(String place) {
    return 'Left $place';
  }

  @override
  String get reminder => 'Reminder';

  @override
  String get locationReminders => 'Location reminders';

  @override
  String get locationRemindersHint =>
      'Note reminders triggered at saved places';

  @override
  String get locationGrantsNeeded =>
      'Allow notifications and “all the time” location access so this reminder can fire while Skippy is closed.';

  @override
  String get openSystemSettings => 'Settings';

  @override
  String get keepTooLarge => 'The export must be a zip under 512 MB';

  @override
  String get notAZip => 'This file is not a readable zip';

  @override
  String get keepUnpackedTooLarge =>
      'The unpacked export is larger than 512 MB';

  @override
  String get keepTooManyNotes => 'The export has more than 10,000 notes';

  @override
  String get keepNoNotes => 'No Google Keep notes were found in this zip';

  @override
  String get backupTooLarge => 'Backup must be a non-empty zip under 512 MB';

  @override
  String get backupUnreadable => 'This file is not a readable Skippy backup';

  @override
  String get backupUnsupported => 'Unsupported Skippy backup version';

  @override
  String get myNotes => 'My notes';

  @override
  String get plainText => 'Plain text';

  @override
  String rewriteTaskName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'concise': 'Make concise',
      'grammar': 'Fix grammar',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String get starterWelcomeTitle => 'Welcome to Skippy';

  @override
  String get starterChecklistTitle => 'Try a checklist';

  @override
  String get starterGuideTitle => 'Ways to organize';

  @override
  String starterWelcomeBody(String checklist, String guide) {
    return 'These notes will get you started. Change or delete them whenever you like.\n\n- $checklist shows how tasks and subtasks work.\n- $guide explains collections, boards, labels, and smart views.\n\n**Things to try**\n\n- Type `[[` in a note to link to another one.\n- Keep writing offline. Your edits sync when you reconnect.\n- Share a note, or invite someone to a workspace, to work on it together.';
  }

  @override
  String get starterGuideBody =>
      '**Collections** keep related notes together. Each one has its own layout.\n\n**Boards** are a collection layout. Drag notes between columns.\n\n**Labels** cut across collections. Everyone in a workspace shares them.\n\n**Smart views** save a search, so it stays one click away.';

  @override
  String get starterItemTick => 'Tick this box';

  @override
  String get starterItemPlan => 'Plan a weekend away';

  @override
  String get starterItemTrain => 'Book the train';

  @override
  String get starterItemStay => 'Find somewhere to stay';

  @override
  String get dragToReorder => 'Drag to reorder';

  @override
  String get suggestions => 'Suggestions';

  @override
  String get checkOff => 'Check off';

  @override
  String get formatting => 'Formatting';

  @override
  String get trackerCount => 'Count';

  @override
  String get trackerHabit => 'Habit';

  @override
  String get back => 'Back';

  @override
  String get recordHint =>
      'Speak, then press Stop to save the recording as a note.';

  @override
  String get noteRestored => 'Note restored';

  @override
  String get restoreTo => 'Restore to…';

  @override
  String get restoreHint => 'Back to its collection';

  @override
  String get cannotBeUndone => 'Cannot be undone';

  @override
  String get deleteForeverTitle => 'Delete forever?';

  @override
  String get deleteForeverBody =>
      'This note and its files will be permanently deleted.';

  @override
  String get working => 'Working…';

  @override
  String get markNotDone => 'Mark not done';

  @override
  String get newListItem => 'New list item';

  @override
  String get findOrCreateLabel => 'Find or create a label';

  @override
  String get typeToCreateLabel => 'Type a name to create a label';

  @override
  String get copyCodeFailed => 'Couldn\'t copy the code';

  @override
  String get copyNoteFailed => 'Couldn\'t copy the note';

  @override
  String get llmChatMay => 'Chat may';

  @override
  String get keepImportFailed => 'Couldn\'t import from Google Keep';

  @override
  String get savedServers => 'Saved servers';

  @override
  String serverUseThis(String url) {
    return 'Use $url';
  }

  @override
  String get serverChecking => 'Checking';

  @override
  String get serverAddAnyway => 'Add anyway';

  @override
  String get serverUrlInvalid =>
      'Enter an address like https://notes.example.com';

  @override
  String get serverSigningInTo => 'Signing in to';

  @override
  String get serverChange => 'Change';

  @override
  String serverCantReach(String host) {
    return 'Can\'t reach $host';
  }

  @override
  String get serverCantReachHint => 'It may be down, or you may be offline.';

  @override
  String get serverChangeServer => 'Change server';

  @override
  String get serverStepTitle => 'Where are your notes?';

  @override
  String get serverAddLabel => 'Add a server';

  @override
  String get serverAddressHint =>
      'http:// or https://, the domain, and the port if there is one.';

  @override
  String serverFound(String host) {
    return 'Found Skippy at $host';
  }

  @override
  String get serverNoSkippy => 'No Skippy server answers there.';

  @override
  String serverClosed(String host) {
    return 'This page can\'t check $host. Open it to sign in there.';
  }

  @override
  String serverOpen(String host) {
    return 'Open $host';
  }

  @override
  String get placeholderName => 'Jane Doe';

  @override
  String get placeholderEmail => 'name@example.com';

  @override
  String get placeholderPassword => 'Your password';

  @override
  String get placeholderNewPassword => 'At least 6 characters';

  @override
  String get placeholderConfirmPassword => 'Repeat the password';

  @override
  String get serverUseThisServer => 'Use this server';

  @override
  String get resetExpired => 'This link has expired';

  @override
  String get resetExpiredHint =>
      'Reset links work once and expire after an hour. Ask for a new one from the sign-in page.';

  @override
  String get chatSources => 'Sources';

  @override
  String get chatStopped => 'Stopped';

  @override
  String get chatThinking => 'Thinking';

  @override
  String get chatMessage => 'Message';

  @override
  String get chatConversation => 'Conversation';

  @override
  String get chatNoSearch =>
      'Chat requires semantic search, which is not configured for this workspace.';

  @override
  String get chatOffOwner => 'AI chat is turned off in this workspace.';

  @override
  String get chatOffMember =>
      'The owner of this workspace has turned AI chat off.';

  @override
  String get chatNoProviderOwner =>
      'Connect an AI provider to chat with your notes.';

  @override
  String get chatNoProviderMember =>
      'This workspace\'s owner hasn\'t connected an AI provider yet.';

  @override
  String get chatSetUpAi => 'Set up AI';

  @override
  String get itemDonePrefix => 'Done:';

  @override
  String get itemToDoPrefix => 'To do:';

  @override
  String get historyChanges => 'Changes';

  @override
  String get historyFullVersion => 'Full version';

  @override
  String get historyNoTextChanges => 'No text changes';

  @override
  String historyUnchangedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unchanged lines',
      one: '1 unchanged line',
    );
    return '$_temp0';
  }

  @override
  String get historyLineAdded => 'Added:';

  @override
  String get historyLineRemoved => 'Removed:';

  @override
  String chatReads(String place) {
    return 'Reads: $place';
  }

  @override
  String get chatReadsHint => 'Choose which notes chat can read';

  @override
  String get chatReadsTitle => 'Notes chat can read';

  @override
  String get chatThisCollection => 'This collection';

  @override
  String get chatThisWorkspace => 'This workspace';

  @override
  String get chatAllWorkspacesHint => 'And notes shared with you';

  @override
  String chatNotRead(String names) {
    return 'Not read, AI chat is off: $names';
  }

  @override
  String chatNewNotesIn(String place) {
    return 'New notes go to $place';
  }

  @override
  String chatSearched(String place) {
    return 'Searched: $place';
  }

  @override
  String get tokenAllWorkspacesHint => 'Includes workspaces you join later';

  @override
  String get tokenPickWorkspace => 'Select at least one workspace.';

  @override
  String tokenWorkspaceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workspaces',
      one: '1 workspace',
    );
    return '$_temp0';
  }

  @override
  String repeatEvery(String unit, int count) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'daily': 'Every $count days',
      'weekly': 'Every $count weeks',
      'monthly': 'Every $count months',
      'other': 'Every $count years',
    });
    return '$_temp0';
  }

  @override
  String repeatSpan(String unit, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years',
      one: '1 year',
    );
    String _temp4 = intl.Intl.selectLogic(unit, {
      'daily': '$_temp0',
      'weekly': '$_temp1',
      'monthly': '$_temp2',
      'other': '$_temp3',
    });
    return '$_temp4';
  }

  @override
  String repeatUnit(String unit, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'weeks',
      one: 'week',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'months',
      one: 'month',
    );
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'years',
      one: 'year',
    );
    String _temp4 = intl.Intl.selectLogic(unit, {
      'daily': '$_temp0',
      'weekly': '$_temp1',
      'monthly': '$_temp2',
      'other': '$_temp3',
    });
    return '$_temp4';
  }

  @override
  String repeatAfterDone(String span) {
    return '$span after done';
  }

  @override
  String get repeatCustom => 'Custom…';

  @override
  String get repeatInterval => 'Every';

  @override
  String get repeatStartsFrom => 'Next one counts from';

  @override
  String get repeatFromDate => 'The date';

  @override
  String get repeatFromDone => 'When I\'m done';

  @override
  String get repeatFromDateHint => 'Comes back on time, finished or not.';

  @override
  String repeatFromDoneHint(String span) {
    return 'Comes back $span after you mark it done.';
  }

  @override
  String get intervalDecrease => 'Shorter interval';

  @override
  String get intervalIncrease => 'Longer interval';

  @override
  String doneNextReminder(String when) {
    return 'Done. Next reminder: $when';
  }

  @override
  String get notifyDone => 'Done';

  @override
  String get notifySnoozeHour => 'Snooze 1 hour';

  @override
  String get allNotes => 'All notes';

  @override
  String get inOtherCollections => 'In other collections';

  @override
  String matchesElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches in other collections',
      one: '1 match in other collections',
    );
    return '$_temp0';
  }

  @override
  String get showMatches => 'Show';

  @override
  String get conflictHint =>
      'This note was changed in two places. Choose what to keep.';

  @override
  String get conflictTitle => 'Which version do you want?';

  @override
  String get conflictMine => 'Your version';

  @override
  String get conflictTheirs => 'The other version';

  @override
  String get conflictMineHint => 'Edited on this device';

  @override
  String get conflictReview => 'Compare and choose';

  @override
  String get conflictKeepMine => 'Keep mine';

  @override
  String get conflictKeepTheirs => 'Keep the other';

  @override
  String get conflictKeepBoth => 'Keep both';

  @override
  String get conflictKeepBothHint =>
      'Keeping both saves yours as a separate note.';

  @override
  String conflictCopyTitle(String title) {
    return '$title (my version)';
  }

  @override
  String get conflictUnavailable =>
      'Couldn\'t load the other version. Check your connection and try again.';

  @override
  String noMatchesIn(String collection) {
    return 'No matches in $collection';
  }

  @override
  String get assignee => 'Assignee';

  @override
  String get assign => 'Assign';

  @override
  String get assignTo => 'Assign to';

  @override
  String assignedTo(String name) {
    return 'Assigned to $name';
  }

  @override
  String get noAssignee => 'No one';

  @override
  String get templates => 'Templates';

  @override
  String get template => 'Template';

  @override
  String get newTemplate => 'New template';

  @override
  String get saveAsTemplate => 'Save as template';

  @override
  String get savedAsTemplate => 'Saved to Templates';

  @override
  String get useTemplate => 'Use template';

  @override
  String get newFromTemplate => 'New from template';

  @override
  String get startedFromTemplate => 'New note started from the template';

  @override
  String get emptyTemplates =>
      'Save a note as a template to start new notes from it';
}
