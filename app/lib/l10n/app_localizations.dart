import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @settingsReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get settingsReminders;

  /// No description provided for @settingsAi.
  ///
  /// In en, this message translates to:
  /// **'AI & search'**
  String get settingsAi;

  /// No description provided for @settingsSharing.
  ///
  /// In en, this message translates to:
  /// **'Sharing & access'**
  String get settingsSharing;

  /// No description provided for @settingsData.
  ///
  /// In en, this message translates to:
  /// **'Backup & import'**
  String get settingsData;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsAccountSummary.
  ///
  /// In en, this message translates to:
  /// **'Your name, email, and password'**
  String get settingsAccountSummary;

  /// No description provided for @settingsThemeAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get settingsThemeAutomatic;

  /// No description provided for @settingsThemeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get settingsThemeAuto;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsAppearanceSummary.
  ///
  /// In en, this message translates to:
  /// **'{theme} theme · {density} grid'**
  String settingsAppearanceSummary(String theme, String density);

  /// No description provided for @settingsOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get settingsOnThisDevice;

  /// No description provided for @settingsPush.
  ///
  /// In en, this message translates to:
  /// **'Push'**
  String get settingsPush;

  /// No description provided for @settingsPlacesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 place} other{{count} places}}'**
  String settingsPlacesCount(int count);

  /// No description provided for @settingsRemindersNowhere.
  ///
  /// In en, this message translates to:
  /// **'No notification channel configured'**
  String get settingsRemindersNowhere;

  /// No description provided for @settingsAiProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider: {model}'**
  String settingsAiProvider(String model);

  /// No description provided for @settingsAiNoProvider.
  ///
  /// In en, this message translates to:
  /// **'No AI provider yet'**
  String get settingsAiNoProvider;

  /// No description provided for @settingsSharingSummary.
  ///
  /// In en, this message translates to:
  /// **'Public links'**
  String get settingsSharingSummary;

  /// No description provided for @settingsDataSummary.
  ///
  /// In en, this message translates to:
  /// **'Backup, restore, Google Keep, export'**
  String get settingsDataSummary;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String settingsVersion(String version);

  /// No description provided for @settingsDangerZone.
  ///
  /// In en, this message translates to:
  /// **'Danger zone'**
  String get settingsDangerZone;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsNotesGrid.
  ///
  /// In en, this message translates to:
  /// **'Notes grid'**
  String get settingsNotesGrid;

  /// No description provided for @settingsNewNotesStartAs.
  ///
  /// In en, this message translates to:
  /// **'New notes start as'**
  String get settingsNewNotesStartAs;

  /// No description provided for @settingsNewNotesStartAsHint.
  ///
  /// In en, this message translates to:
  /// **'The composer and the N shortcut'**
  String get settingsNewNotesStartAsHint;

  /// No description provided for @settingsKindText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get settingsKindText;

  /// No description provided for @settingsKindList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get settingsKindList;

  /// No description provided for @kindMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Markdown'**
  String get kindMarkdown;

  /// No description provided for @kindChecklist.
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get kindChecklist;

  /// Checklist as one choice of the note type picker, kept short to fit beside two others on a phone.
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get noteTypeChecklist;

  /// No description provided for @kindAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get kindAudio;

  /// No description provided for @kindDrawing.
  ///
  /// In en, this message translates to:
  /// **'Drawing'**
  String get kindDrawing;

  /// No description provided for @kindTracker.
  ///
  /// In en, this message translates to:
  /// **'Counter or habit'**
  String get kindTracker;

  /// No description provided for @settingsNewNoteTypes.
  ///
  /// In en, this message translates to:
  /// **'New note types'**
  String get settingsNewNoteTypes;

  /// No description provided for @settingsNewNoteTypesHint.
  ///
  /// In en, this message translates to:
  /// **'Choose which kinds of note the new-note buttons offer. Notes you already have are not affected.'**
  String get settingsNewNoteTypesHint;

  /// No description provided for @settingsNoteColors.
  ///
  /// In en, this message translates to:
  /// **'Note colors'**
  String get settingsNoteColors;

  /// No description provided for @settingsNoteColorsHint.
  ///
  /// In en, this message translates to:
  /// **'Personalize the colors available for your notes. Each color has a light-theme and a dark-theme shade.'**
  String get settingsNoteColorsHint;

  /// No description provided for @settingsAddColor.
  ///
  /// In en, this message translates to:
  /// **'Add color'**
  String get settingsAddColor;

  /// No description provided for @settingsResetToDefaults.
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get settingsResetToDefaults;

  /// No description provided for @settingsDateTime.
  ///
  /// In en, this message translates to:
  /// **'Date & time'**
  String get settingsDateTime;

  /// No description provided for @settingsDateFormat.
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get settingsDateFormat;

  /// No description provided for @settingsDateToday.
  ///
  /// In en, this message translates to:
  /// **'Today: {date}'**
  String settingsDateToday(String date);

  /// No description provided for @settingsTimeFormat.
  ///
  /// In en, this message translates to:
  /// **'Time format'**
  String get settingsTimeFormat;

  /// No description provided for @settingsTimeNow.
  ///
  /// In en, this message translates to:
  /// **'Now: {time}'**
  String settingsTimeNow(String time);

  /// No description provided for @settingsPushNotifications.
  ///
  /// In en, this message translates to:
  /// **'Push notifications'**
  String get settingsPushNotifications;

  /// No description provided for @settingsReminderNotifications.
  ///
  /// In en, this message translates to:
  /// **'Reminder notifications'**
  String get settingsReminderNotifications;

  /// No description provided for @settingsReminderNotificationsHint.
  ///
  /// In en, this message translates to:
  /// **'Send a push when a note\'s reminder comes due'**
  String get settingsReminderNotificationsHint;

  /// No description provided for @settingsConfigureChannelFirst.
  ///
  /// In en, this message translates to:
  /// **'Configure a channel first'**
  String get settingsConfigureChannelFirst;

  /// No description provided for @settingsSavedPlaces.
  ///
  /// In en, this message translates to:
  /// **'Saved places'**
  String get settingsSavedPlaces;

  /// No description provided for @settingsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get settingsSearch;

  /// No description provided for @settingsSemanticSearch.
  ///
  /// In en, this message translates to:
  /// **'Semantic search'**
  String get settingsSemanticSearch;

  /// No description provided for @settingsSemanticSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search notes by meaning as well as by keyword'**
  String get settingsSemanticSearchHint;

  /// No description provided for @settingsTranscribeRecordings.
  ///
  /// In en, this message translates to:
  /// **'Automatic transcription'**
  String get settingsTranscribeRecordings;

  /// No description provided for @settingsTranscribeRecordingsHint.
  ///
  /// In en, this message translates to:
  /// **'Transcribe new audio notes automatically'**
  String get settingsTranscribeRecordingsHint;

  /// No description provided for @settingsYourAiProviderHint.
  ///
  /// In en, this message translates to:
  /// **'Used for labeling, chat and editing in all workspaces you own. These features can be turned off in each workspace\'s settings.'**
  String get settingsYourAiProviderHint;

  /// No description provided for @settingsAssistantAccessHint.
  ///
  /// In en, this message translates to:
  /// **'Assistant access is controlled by the owner of each workspace.'**
  String get settingsAssistantAccessHint;

  /// No description provided for @settingsNotSetUpHere.
  ///
  /// In en, this message translates to:
  /// **'Not configured on this server'**
  String get settingsNotSetUpHere;

  /// No description provided for @settingsClientVersion.
  ///
  /// In en, this message translates to:
  /// **'Client version'**
  String get settingsClientVersion;

  /// No description provided for @settingsServerVersion.
  ///
  /// In en, this message translates to:
  /// **'Server version'**
  String get settingsServerVersion;

  /// No description provided for @settingsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get settingsUnavailable;

  /// No description provided for @settingsThisServer.
  ///
  /// In en, this message translates to:
  /// **'This server'**
  String get settingsThisServer;

  /// No description provided for @settingsFindsByMeaning.
  ///
  /// In en, this message translates to:
  /// **'Search notes by meaning'**
  String get settingsFindsByMeaning;

  /// No description provided for @settingsVoiceTranscription.
  ///
  /// In en, this message translates to:
  /// **'Voice transcription'**
  String get settingsVoiceTranscription;

  /// No description provided for @settingsWhisperTranscribes.
  ///
  /// In en, this message translates to:
  /// **'Transcribe audio notes'**
  String get settingsWhisperTranscribes;

  /// No description provided for @settingsNoTranscription.
  ///
  /// In en, this message translates to:
  /// **'Not configured on this server'**
  String get settingsNoTranscription;

  /// No description provided for @settingsTextInImages.
  ///
  /// In en, this message translates to:
  /// **'Text recognition (OCR)'**
  String get settingsTextInImages;

  /// No description provided for @settingsTextInImagesHint.
  ///
  /// In en, this message translates to:
  /// **'Include text from images in search results'**
  String get settingsTextInImagesHint;

  /// No description provided for @settingsKeyboardShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get settingsKeyboardShortcuts;

  /// No description provided for @settingsKeyboardShortcutsHint.
  ///
  /// In en, this message translates to:
  /// **'Also opens with ? on the notes screen'**
  String get settingsKeyboardShortcutsHint;

  /// No description provided for @settingsFont.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get settingsFont;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageDevice.
  ///
  /// In en, this message translates to:
  /// **'Device language'**
  String get settingsLanguageDevice;

  /// No description provided for @settingsWorkspaces.
  ///
  /// In en, this message translates to:
  /// **'Workspaces'**
  String get settingsWorkspaces;

  /// No description provided for @aiAndServices.
  ///
  /// In en, this message translates to:
  /// **'AI and services'**
  String get aiAndServices;

  /// No description provided for @aiAllFeaturesOn.
  ///
  /// In en, this message translates to:
  /// **'All features allowed'**
  String get aiAllFeaturesOn;

  /// No description provided for @aiFeaturesOn.
  ///
  /// In en, this message translates to:
  /// **'{on, plural, =0{No features allowed} =1{1 of {total} features allowed} other{{on} of {total} features allowed}}'**
  String aiFeaturesOn(int on, int total);

  /// No description provided for @serviceSearch.
  ///
  /// In en, this message translates to:
  /// **'Embedding service'**
  String get serviceSearch;

  /// No description provided for @serviceTranscription.
  ///
  /// In en, this message translates to:
  /// **'Transcription service'**
  String get serviceTranscription;

  /// No description provided for @serviceImageText.
  ///
  /// In en, this message translates to:
  /// **'OCR service'**
  String get serviceImageText;

  /// No description provided for @serviceYours.
  ///
  /// In en, this message translates to:
  /// **'Custom service ({host})'**
  String serviceYours(String host);

  /// No description provided for @serviceFromServer.
  ///
  /// In en, this message translates to:
  /// **'Provided by the server'**
  String get serviceFromServer;

  /// No description provided for @serviceNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get serviceNotSetUp;

  /// No description provided for @serviceIntro.
  ///
  /// In en, this message translates to:
  /// **'This service is used in all workspaces you own. Its URL and API key are not visible to members.'**
  String get serviceIntro;

  /// No description provided for @serviceIntroServer.
  ///
  /// In en, this message translates to:
  /// **'The server provides a default service. Enter a URL to use a different one in the workspaces you own.'**
  String get serviceIntroServer;

  /// No description provided for @serviceOpenAi.
  ///
  /// In en, this message translates to:
  /// **'OpenAI-compatible'**
  String get serviceOpenAi;

  /// No description provided for @serviceApiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get serviceApiKeyHint;

  /// No description provided for @serviceSearchModelHint.
  ///
  /// In en, this message translates to:
  /// **'Default: bge-m3. Changing the model re-indexes all notes.'**
  String get serviceSearchModelHint;

  /// No description provided for @serviceSpeechUrlHint.
  ///
  /// In en, this message translates to:
  /// **'OpenAI-compatible transcription endpoint, including /v1'**
  String get serviceSpeechUrlHint;

  /// No description provided for @serviceWhisperUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Whisper ASR web service URL'**
  String get serviceWhisperUrlHint;

  /// No description provided for @serviceImageTextUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Tesseract server URL'**
  String get serviceImageTextUrlHint;

  /// No description provided for @serviceLanguages.
  ///
  /// In en, this message translates to:
  /// **'Languages'**
  String get serviceLanguages;

  /// No description provided for @serviceLanguagesHint.
  ///
  /// In en, this message translates to:
  /// **'Tesseract language codes separated by +. Example: eng+fra'**
  String get serviceLanguagesHint;

  /// No description provided for @serviceNeeded.
  ///
  /// In en, this message translates to:
  /// **'No service configured'**
  String get serviceNeeded;

  /// No description provided for @workspaceNoService.
  ///
  /// In en, this message translates to:
  /// **'Not configured by {owner}'**
  String workspaceNoService(String owner);

  /// No description provided for @workspaceNoServiceYours.
  ///
  /// In en, this message translates to:
  /// **'Not configured. Go to Settings > AI & search.'**
  String get workspaceNoServiceYours;

  /// No description provided for @colorName.
  ///
  /// In en, this message translates to:
  /// **'{key, select, red{Red} orange{Orange} yellow{Yellow} green{Green} teal{Teal} blue{Blue} purple{Purple} pink{Pink} gray{Gray} other{Color}}'**
  String colorName(String key);

  /// No description provided for @colorCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get colorCustom;

  /// No description provided for @dateFormatMonthFirst.
  ///
  /// In en, this message translates to:
  /// **'Month day year'**
  String get dateFormatMonthFirst;

  /// No description provided for @dateFormatDayFirst.
  ///
  /// In en, this message translates to:
  /// **'Day month year'**
  String get dateFormatDayFirst;

  /// No description provided for @dateFormatNumericUs.
  ///
  /// In en, this message translates to:
  /// **'Month/day/year'**
  String get dateFormatNumericUs;

  /// No description provided for @dateFormatNumericEu.
  ///
  /// In en, this message translates to:
  /// **'Day.month.year'**
  String get dateFormatNumericEu;

  /// No description provided for @dateFormatIso.
  ///
  /// In en, this message translates to:
  /// **'Year-month-day'**
  String get dateFormatIso;

  /// No description provided for @monthsShort.
  ///
  /// In en, this message translates to:
  /// **'Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec'**
  String get monthsShort;

  /// No description provided for @monthsLong.
  ///
  /// In en, this message translates to:
  /// **'January,February,March,April,May,June,July,August,September,October,November,December'**
  String get monthsLong;

  /// No description provided for @weekdaysShort.
  ///
  /// In en, this message translates to:
  /// **'Mon,Tue,Wed,Thu,Fri,Sat,Sun'**
  String get weekdaysShort;

  /// No description provided for @weekdaysLong.
  ///
  /// In en, this message translates to:
  /// **'Monday,Tuesday,Wednesday,Thursday,Friday,Saturday,Sunday'**
  String get weekdaysLong;

  /// No description provided for @gridCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get gridCompact;

  /// No description provided for @gridComfortable.
  ///
  /// In en, this message translates to:
  /// **'Comfortable'**
  String get gridComfortable;

  /// No description provided for @gridSpacious.
  ///
  /// In en, this message translates to:
  /// **'Spacious'**
  String get gridSpacious;

  /// No description provided for @gridCompactHint.
  ///
  /// In en, this message translates to:
  /// **'More, smaller cards'**
  String get gridCompactHint;

  /// No description provided for @gridComfortableHint.
  ///
  /// In en, this message translates to:
  /// **'The default balance'**
  String get gridComfortableHint;

  /// No description provided for @gridSpaciousHint.
  ///
  /// In en, this message translates to:
  /// **'Fewer, larger cards'**
  String get gridSpaciousHint;

  /// No description provided for @gridNarrow.
  ///
  /// In en, this message translates to:
  /// **'Narrow'**
  String get gridNarrow;

  /// No description provided for @gridMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get gridMedium;

  /// No description provided for @gridWide.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get gridWide;

  /// No description provided for @gridFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get gridFull;

  /// No description provided for @whenToday.
  ///
  /// In en, this message translates to:
  /// **'Today {time}'**
  String whenToday(String time);

  /// No description provided for @whenTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow {time}'**
  String whenTomorrow(String time);

  /// No description provided for @whenYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday {time}'**
  String whenYesterday(String time);

  /// No description provided for @editedJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get editedJustNow;

  /// No description provided for @editedMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String editedMinutesAgo(int minutes);

  /// No description provided for @fontSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get fontSystemDefault;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @discardChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardChangesTitle;

  /// No description provided for @discardChangesBody.
  ///
  /// In en, this message translates to:
  /// **'Your changes to {name} have not been saved.'**
  String discardChangesBody(String name);

  /// No description provided for @collectionGoneUnsaved.
  ///
  /// In en, this message translates to:
  /// **'This collection was deleted, so your changes were not saved.'**
  String get collectionGoneUnsaved;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @showPasswords.
  ///
  /// In en, this message translates to:
  /// **'Show passwords'**
  String get showPasswords;

  /// No description provided for @hidePasswords.
  ///
  /// In en, this message translates to:
  /// **'Hide passwords'**
  String get hidePasswords;

  /// No description provided for @enterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get enterValidEmail;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get passwordTooShort;

  /// No description provided for @passwordsDontMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords don\'t match'**
  String get passwordsDontMatch;

  /// No description provided for @accountPicture.
  ///
  /// In en, this message translates to:
  /// **'Picture'**
  String get accountPicture;

  /// No description provided for @accountAddPicture.
  ///
  /// In en, this message translates to:
  /// **'Add a picture'**
  String get accountAddPicture;

  /// No description provided for @accountChangePicture.
  ///
  /// In en, this message translates to:
  /// **'Change your picture'**
  String get accountChangePicture;

  /// No description provided for @accountRemovePicture.
  ///
  /// In en, this message translates to:
  /// **'Remove picture'**
  String get accountRemovePicture;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get accountName;

  /// No description provided for @accountEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get accountEmail;

  /// No description provided for @accountPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get accountPassword;

  /// No description provided for @accountPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Change your sign-in password'**
  String get accountPasswordHint;

  /// No description provided for @accountPictureUnreadable.
  ///
  /// In en, this message translates to:
  /// **'That picture couldn\'t be read'**
  String get accountPictureUnreadable;

  /// No description provided for @accountPictureSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the picture'**
  String get accountPictureSaveFailed;

  /// No description provided for @accountPictureRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t remove the picture'**
  String get accountPictureRemoveFailed;

  /// No description provided for @accountDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get accountDelete;

  /// No description provided for @accountDeleteHint.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete your notes and account'**
  String get accountDeleteHint;

  /// No description provided for @accountEnterCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your current password'**
  String get accountEnterCurrentPassword;

  /// No description provided for @accountCurrentPasswordWrong.
  ///
  /// In en, this message translates to:
  /// **'Current password is incorrect'**
  String get accountCurrentPasswordWrong;

  /// No description provided for @accountDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete your account'**
  String get accountDeleteFailed;

  /// No description provided for @accountDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get accountDeleteTitle;

  /// No description provided for @accountDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account, every workspace you own, and every note inside those workspaces, including notes created by other people. Your other notes, attachments, settings, and sessions are also deleted. This cannot be undone.'**
  String get accountDeleteBody;

  /// No description provided for @accountCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get accountCurrentPassword;

  /// No description provided for @accountChangeName.
  ///
  /// In en, this message translates to:
  /// **'Change name'**
  String get accountChangeName;

  /// No description provided for @accountChangeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get accountChangeEmail;

  /// No description provided for @accountChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get accountChangePassword;

  /// No description provided for @accountEnterFullName.
  ///
  /// In en, this message translates to:
  /// **'Enter your full name'**
  String get accountEnterFullName;

  /// No description provided for @accountUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update your account'**
  String get accountUpdateFailed;

  /// No description provided for @accountFullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get accountFullName;

  /// No description provided for @accountNewEmail.
  ///
  /// In en, this message translates to:
  /// **'New email'**
  String get accountNewEmail;

  /// No description provided for @accountNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get accountNewPassword;

  /// No description provided for @accountConfirmNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get accountConfirmNewPassword;

  /// No description provided for @accentColor.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get accentColor;

  /// No description provided for @accentCustomEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Custom…'**
  String get accentCustomEllipsis;

  /// No description provided for @accentCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom accent'**
  String get accentCustom;

  /// No description provided for @accentPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview of the accent this seed produces.'**
  String get accentPreview;

  /// No description provided for @accentUseColor.
  ///
  /// In en, this message translates to:
  /// **'Use color'**
  String get accentUseColor;

  /// No description provided for @gridDensity.
  ///
  /// In en, this message translates to:
  /// **'Grid density'**
  String get gridDensity;

  /// No description provided for @gridContentWidth.
  ///
  /// In en, this message translates to:
  /// **'Content width'**
  String get gridContentWidth;

  /// No description provided for @gridContentWidthHint.
  ///
  /// In en, this message translates to:
  /// **'How wide the grid grows on large screens'**
  String get gridContentWidthHint;

  /// No description provided for @paletteEditColor.
  ///
  /// In en, this message translates to:
  /// **'Edit color'**
  String get paletteEditColor;

  /// No description provided for @paletteRemoveColor.
  ///
  /// In en, this message translates to:
  /// **'Remove color'**
  String get paletteRemoveColor;

  /// No description provided for @paletteName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get paletteName;

  /// No description provided for @paletteLightShade.
  ///
  /// In en, this message translates to:
  /// **'Light theme shade'**
  String get paletteLightShade;

  /// No description provided for @paletteDarkShade.
  ///
  /// In en, this message translates to:
  /// **'Dark theme shade'**
  String get paletteDarkShade;

  /// No description provided for @probeUnreachable.
  ///
  /// In en, this message translates to:
  /// **'could not reach the server'**
  String get probeUnreachable;

  /// No description provided for @probeFailed.
  ///
  /// In en, this message translates to:
  /// **'Test failed'**
  String get probeFailed;

  /// No description provided for @probeFailedWith.
  ///
  /// In en, this message translates to:
  /// **'Test failed: {error}'**
  String probeFailedWith(String error);

  /// No description provided for @managedByServer.
  ///
  /// In en, this message translates to:
  /// **'Managed by the server'**
  String get managedByServer;

  /// No description provided for @mapZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get mapZoomIn;

  /// No description provided for @mapZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get mapZoomOut;

  /// No description provided for @embedNothing.
  ///
  /// In en, this message translates to:
  /// **'No notes to re-embed'**
  String get embedNothing;

  /// No description provided for @embedDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Re-embedded 1 note} other{Re-embedded {count} notes}}'**
  String embedDone(int count);

  /// No description provided for @embedFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not re-embed'**
  String get embedFailed;

  /// No description provided for @embedLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading index stats…'**
  String get embedLoading;

  /// No description provided for @embedUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to the embedding service. Check its configuration.'**
  String get embedUnreachable;

  /// No description provided for @embedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Index diagnostics are unavailable.'**
  String get embedUnavailable;

  /// No description provided for @embedModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get embedModel;

  /// No description provided for @embedDimensions.
  ///
  /// In en, this message translates to:
  /// **'Dimensions'**
  String get embedDimensions;

  /// No description provided for @embedNotesEmbedded.
  ///
  /// In en, this message translates to:
  /// **'Notes embedded'**
  String get embedNotesEmbedded;

  /// No description provided for @embedIncomplete.
  ///
  /// In en, this message translates to:
  /// **'some notes are not indexed yet'**
  String get embedIncomplete;

  /// No description provided for @embedRunning.
  ///
  /// In en, this message translates to:
  /// **'Re-embedding…'**
  String get embedRunning;

  /// No description provided for @embedRerun.
  ///
  /// In en, this message translates to:
  /// **'Re-run embeddings'**
  String get embedRerun;

  /// No description provided for @embedIndex.
  ///
  /// In en, this message translates to:
  /// **'Embedding index'**
  String get embedIndex;

  /// No description provided for @embedProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} embedded'**
  String embedProgress(int done, int total);

  /// No description provided for @deviceNotificationsBlocked.
  ///
  /// In en, this message translates to:
  /// **'Notifications are blocked for Skippy. Allow them in your system settings, then try again.'**
  String get deviceNotificationsBlocked;

  /// No description provided for @deviceReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders on this device'**
  String get deviceReminders;

  /// No description provided for @deviceRemindersInexact.
  ///
  /// In en, this message translates to:
  /// **'On, may be delayed a few minutes until exact alarms are allowed in system settings'**
  String get deviceRemindersInexact;

  /// No description provided for @deviceRemindersOn.
  ///
  /// In en, this message translates to:
  /// **'On, fires without a network or a channel'**
  String get deviceRemindersOn;

  /// No description provided for @deviceRemindersOff.
  ///
  /// In en, this message translates to:
  /// **'Let this device raise the notification itself, no channel needed'**
  String get deviceRemindersOff;

  /// No description provided for @deviceRemindersCaveat.
  ///
  /// In en, this message translates to:
  /// **'This device can only ring for reminders it already knows about. A reminder you set on another device arrives the next time Skippy syncs here, so if this app stays closed until after it was due, it will not ring. Add a notification channel above for delivery that does not depend on this device.'**
  String get deviceRemindersCaveat;

  /// No description provided for @llmNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured. Supports Ollama and OpenAI-compatible APIs.'**
  String get llmNotConfigured;

  /// No description provided for @llmProvider.
  ///
  /// In en, this message translates to:
  /// **'AI provider'**
  String get llmProvider;

  /// No description provided for @llmConnection.
  ///
  /// In en, this message translates to:
  /// **'Server and model'**
  String get llmConnection;

  /// No description provided for @llmBehavior.
  ///
  /// In en, this message translates to:
  /// **'AI behavior'**
  String get llmBehavior;

  /// No description provided for @llmBehaviorDefault.
  ///
  /// In en, this message translates to:
  /// **'Default instructions and allowed changes'**
  String get llmBehaviorDefault;

  /// No description provided for @llmBehaviorCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom instructions and allowed changes'**
  String get llmBehaviorCustom;

  /// No description provided for @llmRewriteTasks.
  ///
  /// In en, this message translates to:
  /// **'AI rewrite tasks'**
  String get llmRewriteTasks;

  /// No description provided for @llmTranscriptTask.
  ///
  /// In en, this message translates to:
  /// **'Transcript formatting'**
  String get llmTranscriptTask;

  /// No description provided for @llmTranscriptTaskHint.
  ///
  /// In en, this message translates to:
  /// **'Rewrite task applied to new recordings'**
  String get llmTranscriptTaskHint;

  /// No description provided for @llmTranscriptTaskOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get llmTranscriptTaskOff;

  /// No description provided for @llmTaskCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 task} other{{count} tasks}}'**
  String llmTaskCount(int count);

  /// No description provided for @llmRewriteTasksHint.
  ///
  /// In en, this message translates to:
  /// **'These actions appear in each note menu. Language, note format, and response-safety instructions are added automatically.'**
  String get llmRewriteTasksHint;

  /// No description provided for @llmRemoveTask.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String llmRemoveTask(String name);

  /// No description provided for @llmAddTask.
  ///
  /// In en, this message translates to:
  /// **'Add task'**
  String get llmAddTask;

  /// No description provided for @llmAddRewriteTask.
  ///
  /// In en, this message translates to:
  /// **'Add rewrite task'**
  String get llmAddRewriteTask;

  /// No description provided for @llmEditRewriteTask.
  ///
  /// In en, this message translates to:
  /// **'Edit rewrite task'**
  String get llmEditRewriteTask;

  /// No description provided for @llmTaskName.
  ///
  /// In en, this message translates to:
  /// **'Task name'**
  String get llmTaskName;

  /// No description provided for @llmPrompt.
  ///
  /// In en, this message translates to:
  /// **'Prompt'**
  String get llmPrompt;

  /// No description provided for @llmCustomInstructions.
  ///
  /// In en, this message translates to:
  /// **'Custom instructions'**
  String get llmCustomInstructions;

  /// No description provided for @llmCustomInstructionsExample.
  ///
  /// In en, this message translates to:
  /// **'Example: Reply in French and keep notes concise.'**
  String get llmCustomInstructionsExample;

  /// No description provided for @llmCustomInstructionsHint.
  ///
  /// In en, this message translates to:
  /// **'Used by chat, labeling, note editing, and summaries.'**
  String get llmCustomInstructionsHint;

  /// No description provided for @llmSummarizeLinks.
  ///
  /// In en, this message translates to:
  /// **'Automatically summarize new links'**
  String get llmSummarizeLinks;

  /// No description provided for @llmSummarizeLinksHint.
  ///
  /// In en, this message translates to:
  /// **'In text and Markdown notes'**
  String get llmSummarizeLinksHint;

  /// No description provided for @llmSummaryLength.
  ///
  /// In en, this message translates to:
  /// **'Link summary length'**
  String get llmSummaryLength;

  /// No description provided for @llmSummaryBrief.
  ///
  /// In en, this message translates to:
  /// **'Brief'**
  String get llmSummaryBrief;

  /// No description provided for @llmSummaryStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get llmSummaryStandard;

  /// No description provided for @llmSummaryDetailed.
  ///
  /// In en, this message translates to:
  /// **'Detailed'**
  String get llmSummaryDetailed;

  /// No description provided for @llmCreateNotes.
  ///
  /// In en, this message translates to:
  /// **'Create notes'**
  String get llmCreateNotes;

  /// No description provided for @llmEditContent.
  ///
  /// In en, this message translates to:
  /// **'Edit note content'**
  String get llmEditContent;

  /// No description provided for @llmOrganize.
  ///
  /// In en, this message translates to:
  /// **'Organize notes'**
  String get llmOrganize;

  /// No description provided for @llmOrganizeHint.
  ///
  /// In en, this message translates to:
  /// **'Pin, archive, trash, color, and reminders'**
  String get llmOrganizeHint;

  /// No description provided for @llmServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get llmServerUrl;

  /// No description provided for @setByServer.
  ///
  /// In en, this message translates to:
  /// **'Set by the server'**
  String get setByServer;

  /// No description provided for @llmServerUrlHint.
  ///
  /// In en, this message translates to:
  /// **'OpenAI-compatible endpoint, including /v1 (Ollama, OpenAI, LM Studio, …)'**
  String get llmServerUrlHint;

  /// No description provided for @llmApiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get llmApiKey;

  /// No description provided for @llmApiKeyManaged.
  ///
  /// In en, this message translates to:
  /// **'•••••• (set by the server)'**
  String get llmApiKeyManaged;

  /// No description provided for @llmApiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for Ollama'**
  String get llmApiKeyHint;

  /// No description provided for @testConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get testConnection;

  /// No description provided for @connected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connected;

  /// No description provided for @notesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note} other{{count} notes}}'**
  String notesCount(int count);

  /// No description provided for @filesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String filesCount(int count);

  /// No description provided for @workspacesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 workspace} other{{count} workspaces}}'**
  String workspacesCount(int count);

  /// No description provided for @labelsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 label} other{{count} labels}}'**
  String labelsCount(int count);

  /// No description provided for @columnsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 column} other{{count} columns}}'**
  String columnsCount(int count);

  /// No description provided for @exportNothing.
  ///
  /// In en, this message translates to:
  /// **'No notes to export'**
  String get exportNothing;

  /// No description provided for @exportDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Exported 1 note as {format}} other{Exported {count} notes as {format}}}'**
  String exportDone(int count, String format);

  /// No description provided for @backupAttachmentFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download an attachment'**
  String get backupAttachmentFailed;

  /// No description provided for @backupFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download {filename}'**
  String backupFileFailed(String filename);

  /// No description provided for @backupNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to back up'**
  String get backupNothing;

  /// No description provided for @backupPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing backup…'**
  String get backupPreparing;

  /// No description provided for @backupAddingFiles.
  ///
  /// In en, this message translates to:
  /// **'Adding files… {done} of {total}'**
  String backupAddingFiles(int done, int total);

  /// No description provided for @backupSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving backup…'**
  String get backupSaving;

  /// No description provided for @backupCreated.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Backup created with 1 note} other{Backup created with {count} notes}}'**
  String backupCreated(int count);

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the backup'**
  String get backupFailed;

  /// No description provided for @restoreRunning.
  ///
  /// In en, this message translates to:
  /// **'Restoring backup…'**
  String get restoreRunning;

  /// No description provided for @restoreProgress.
  ///
  /// In en, this message translates to:
  /// **'Restoring… {done} of {total}'**
  String restoreProgress(int done, int total);

  /// No description provided for @restoreDone.
  ///
  /// In en, this message translates to:
  /// **'Restored {notes} and {files} across {workspaces}'**
  String restoreDone(String notes, String files, String workspaces);

  /// No description provided for @restorePartial.
  ///
  /// In en, this message translates to:
  /// **'{message}. {count} notes were restored before it stopped.'**
  String restorePartial(String message, int count);

  /// No description provided for @keepImporting.
  ///
  /// In en, this message translates to:
  /// **'Importing from Google Keep…'**
  String get keepImporting;

  /// No description provided for @keepProgress.
  ///
  /// In en, this message translates to:
  /// **'Importing… {done} of {total}'**
  String keepProgress(int done, int total);

  /// No description provided for @keepDone.
  ///
  /// In en, this message translates to:
  /// **'Imported {notes} and {files} from Google Keep'**
  String keepDone(String notes, String files);

  /// No description provided for @keepPartial.
  ///
  /// In en, this message translates to:
  /// **'{message}. {count} notes were imported before it stopped.'**
  String keepPartial(String message, int count);

  /// No description provided for @backupCreate.
  ///
  /// In en, this message translates to:
  /// **'Create backup'**
  String get backupCreate;

  /// No description provided for @backupCreateHint.
  ///
  /// In en, this message translates to:
  /// **'A zip of every workspace you own: notes, labels, board columns, reminders, trash, and attached files'**
  String get backupCreateHint;

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore backup'**
  String get restoreBackup;

  /// No description provided for @restoreBackupHint.
  ///
  /// In en, this message translates to:
  /// **'Replaces the workspaces you pick with their backed-up copy'**
  String get restoreBackupHint;

  /// No description provided for @keepImport.
  ///
  /// In en, this message translates to:
  /// **'Import from Google Keep'**
  String get keepImport;

  /// No description provided for @keepImportHint.
  ///
  /// In en, this message translates to:
  /// **'Adds the notes from a Google Takeout export, replacing nothing'**
  String get keepImportHint;

  /// No description provided for @exportNotes.
  ///
  /// In en, this message translates to:
  /// **'Export notes'**
  String get exportNotes;

  /// No description provided for @exportNotesHint.
  ///
  /// In en, this message translates to:
  /// **'A readable copy, without trash or attached files'**
  String get exportNotesHint;

  /// No description provided for @restoreChooseWorkspaces.
  ///
  /// In en, this message translates to:
  /// **'Choose workspaces to restore'**
  String get restoreChooseWorkspaces;

  /// No description provided for @restoreChooseHint.
  ///
  /// In en, this message translates to:
  /// **'Restoring replaces all notes, labels, and board columns in the workspaces you own. Workspaces shared with you are not changed. Only the selected backup workspaces are recreated.'**
  String get restoreChooseHint;

  /// No description provided for @restoreIrreversible.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone. Create a fresh backup first if you might need the current data.'**
  String get restoreIrreversible;

  /// No description provided for @restoreReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace and restore'**
  String get restoreReplace;

  /// No description provided for @keepWillAdd.
  ///
  /// In en, this message translates to:
  /// **'{notes} and {files} will be added. Existing notes are not changed, and labels with the same name are shared.'**
  String keepWillAdd(String notes, String files);

  /// No description provided for @keepMissingFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 attached file is missing from the export or larger than 25 MB, and will be skipped.} other{{count} attached files are missing from the export or larger than 25 MB, and will be skipped.}}'**
  String keepMissingFiles(int count);

  /// No description provided for @workspace.
  ///
  /// In en, this message translates to:
  /// **'Workspace'**
  String get workspace;

  /// No description provided for @collection.
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get collection;

  /// No description provided for @keepAlsoTrash.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Also import 1 note from Keep\'s trash} other{Also import {count} notes from Keep\'s trash}}'**
  String keepAlsoTrash(int count);

  /// No description provided for @keepAlsoTrashHint.
  ///
  /// In en, this message translates to:
  /// **'They go to the trash here too'**
  String get keepAlsoTrashHint;

  /// No description provided for @keepImportButton.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get keepImportButton;

  /// No description provided for @serverUnreachableNow.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server right now'**
  String get serverUnreachableNow;

  /// No description provided for @tokenCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the token'**
  String get tokenCreateFailed;

  /// No description provided for @tokenRevokeTitle.
  ///
  /// In en, this message translates to:
  /// **'Revoke \"{name}\"?'**
  String tokenRevokeTitle(String name);

  /// No description provided for @tokenRevokeBody.
  ///
  /// In en, this message translates to:
  /// **'Any assistant using this token loses access to your notes immediately.'**
  String get tokenRevokeBody;

  /// No description provided for @revoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get revoke;

  /// No description provided for @tokenRevoked.
  ///
  /// In en, this message translates to:
  /// **'Token revoked'**
  String get tokenRevoked;

  /// No description provided for @tokenRevokeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t revoke the token'**
  String get tokenRevokeFailed;

  /// No description provided for @assistantAccess.
  ///
  /// In en, this message translates to:
  /// **'Assistant access (MCP)'**
  String get assistantAccess;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @assistantAccessHint.
  ///
  /// In en, this message translates to:
  /// **'Allow AI assistants such as Claude to access your notes'**
  String get assistantAccessHint;

  /// No description provided for @tokensLive.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 token can reach your notes} other{{count} tokens can reach your notes}}'**
  String tokensLive(int count);

  /// No description provided for @tokenNew.
  ///
  /// In en, this message translates to:
  /// **'New token'**
  String get tokenNew;

  /// No description provided for @tokenOnly.
  ///
  /// In en, this message translates to:
  /// **'Only {workspace}'**
  String tokenOnly(String workspace);

  /// No description provided for @tokenOneWorkspace.
  ///
  /// In en, this message translates to:
  /// **'one workspace'**
  String get tokenOneWorkspace;

  /// No description provided for @tokenNeverUsed.
  ///
  /// In en, this message translates to:
  /// **'never used'**
  String get tokenNeverUsed;

  /// No description provided for @tokenLastUsed.
  ///
  /// In en, this message translates to:
  /// **'last used {date}'**
  String tokenLastUsed(String date);

  /// No description provided for @tokenRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke token'**
  String get tokenRevoke;

  /// No description provided for @tokenEveryWorkspace.
  ///
  /// In en, this message translates to:
  /// **'every workspace you belong to'**
  String get tokenEveryWorkspace;

  /// No description provided for @tokenNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New assistant token'**
  String get tokenNewTitle;

  /// No description provided for @tokenNameExample.
  ///
  /// In en, this message translates to:
  /// **'Claude on my laptop'**
  String get tokenNameExample;

  /// No description provided for @tokenWhatItMayDo.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get tokenWhatItMayDo;

  /// No description provided for @tokenWhere.
  ///
  /// In en, this message translates to:
  /// **'Workspaces'**
  String get tokenWhere;

  /// No description provided for @allWorkspaces.
  ///
  /// In en, this message translates to:
  /// **'All workspaces'**
  String get allWorkspaces;

  /// No description provided for @tokenReadHint.
  ///
  /// In en, this message translates to:
  /// **'Search, list and read notes in {where}.'**
  String tokenReadHint(String where);

  /// No description provided for @tokenWriteHint.
  ///
  /// In en, this message translates to:
  /// **'Read access, plus creating and editing notes. Archiving, moving and deleting are not allowed.'**
  String get tokenWriteHint;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @tokenCreated.
  ///
  /// In en, this message translates to:
  /// **'Token created'**
  String get tokenCreated;

  /// No description provided for @tokenCopyNow.
  ///
  /// In en, this message translates to:
  /// **'Copy this token now. It will not be shown again. If it is lost, revoke it and create a new one.'**
  String get tokenCopyNow;

  /// No description provided for @token.
  ///
  /// In en, this message translates to:
  /// **'Token'**
  String get token;

  /// No description provided for @tokenOtherClients.
  ///
  /// In en, this message translates to:
  /// **'Other MCP clients: add a Streamable HTTP server at the URL above, with the header Authorization: Bearer followed by the token.'**
  String get tokenOtherClients;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @copyThing.
  ///
  /// In en, this message translates to:
  /// **'Copy {thing}'**
  String copyThing(String thing);

  /// No description provided for @thingCopied.
  ///
  /// In en, this message translates to:
  /// **'{thing} copied'**
  String thingCopied(String thing);

  /// No description provided for @tokenScopeRead.
  ///
  /// In en, this message translates to:
  /// **'Read only'**
  String get tokenScopeRead;

  /// No description provided for @tokenScopeWrite.
  ///
  /// In en, this message translates to:
  /// **'Read and write'**
  String get tokenScopeWrite;

  /// No description provided for @tokenScopeManage.
  ///
  /// In en, this message translates to:
  /// **'Full control'**
  String get tokenScopeManage;

  /// No description provided for @tokenManageHint.
  ///
  /// In en, this message translates to:
  /// **'Read and write access, plus archiving, moving, deleting and restoring notes. Deleted notes are moved to the trash.'**
  String get tokenManageHint;

  /// No description provided for @tokenChangeScope.
  ///
  /// In en, this message translates to:
  /// **'Change access'**
  String get tokenChangeScope;

  /// No description provided for @tokenUpdated.
  ///
  /// In en, this message translates to:
  /// **'Token updated'**
  String get tokenUpdated;

  /// No description provided for @tokenUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update the token'**
  String get tokenUpdateFailed;

  /// No description provided for @copyFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy. Select the text and copy it instead.'**
  String get copyFailed;

  /// No description provided for @shareTargetNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get shareTargetNote;

  /// No description provided for @shareTargetNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get shareTargetNotes;

  /// No description provided for @shareTargetBoard.
  ///
  /// In en, this message translates to:
  /// **'Board'**
  String get shareTargetBoard;

  /// No description provided for @shareTargetLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get shareTargetLabel;

  /// No description provided for @placesHint.
  ///
  /// In en, this message translates to:
  /// **'Save personal places such as Home or Work, then attach an arrival or departure reminder to any note. Coordinates are private to your account and are not shared with collaborators.'**
  String get placesHint;

  /// No description provided for @placeRadius.
  ///
  /// In en, this message translates to:
  /// **'{meters} m radius'**
  String placeRadius(int meters);

  /// No description provided for @deleteThing.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String deleteThing(String name);

  /// No description provided for @placeAdd.
  ///
  /// In en, this message translates to:
  /// **'Add saved location'**
  String get placeAdd;

  /// No description provided for @placesMobileOnly.
  ///
  /// In en, this message translates to:
  /// **'Location reminders are monitored by the iOS or Android app.'**
  String get placesMobileOnly;

  /// No description provided for @enterValueBetween.
  ///
  /// In en, this message translates to:
  /// **'Enter a value from {min} to {max}'**
  String enterValueBetween(num min, num max);

  /// No description provided for @locationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Location is unavailable. Check the system location permission.'**
  String get locationUnavailable;

  /// No description provided for @locationUnknown.
  ///
  /// In en, this message translates to:
  /// **'Could not determine the current location.'**
  String get locationUnknown;

  /// No description provided for @placeEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit location'**
  String get placeEdit;

  /// No description provided for @placeNameExample.
  ///
  /// In en, this message translates to:
  /// **'Home, Work, School…'**
  String get placeNameExample;

  /// No description provided for @enterName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get enterName;

  /// No description provided for @placeDragHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the map to put the pin on the place. The circle is how close you have to be.'**
  String get placeDragHint;

  /// No description provided for @placeUseCurrent.
  ///
  /// In en, this message translates to:
  /// **'Use current location'**
  String get placeUseCurrent;

  /// No description provided for @latitude.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get latitude;

  /// No description provided for @longitude.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get longitude;

  /// No description provided for @placeRadiusLabel.
  ///
  /// In en, this message translates to:
  /// **'Radius in metres'**
  String get placeRadiusLabel;

  /// No description provided for @placeRadiusHint.
  ///
  /// In en, this message translates to:
  /// **'100–150 m is usually reliable outdoors'**
  String get placeRadiusHint;

  /// No description provided for @placeRadiusInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a radius from 50 to 5000 metres'**
  String get placeRadiusInvalid;

  /// No description provided for @linkRevokeTitle.
  ///
  /// In en, this message translates to:
  /// **'Revoke the link to \"{title}\"?'**
  String linkRevokeTitle(String title);

  /// No description provided for @linkRevokeBody.
  ///
  /// In en, this message translates to:
  /// **'The page stops working immediately for everyone holding it. Nothing else about the notes changes.'**
  String get linkRevokeBody;

  /// No description provided for @linkRevoked.
  ///
  /// In en, this message translates to:
  /// **'Public link revoked'**
  String get linkRevoked;

  /// No description provided for @linkRevokeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t revoke the link'**
  String get linkRevokeFailed;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @publicLinks.
  ///
  /// In en, this message translates to:
  /// **'Public links'**
  String get publicLinks;

  /// No description provided for @publicLinksNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing is shared publicly. Share a note or a view to create one.'**
  String get publicLinksNone;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @publicLinksLive.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 link is readable by anyone holding the URL} other{{count} links are readable by anyone holding the URL}}'**
  String publicLinksLive(int count);

  /// No description provided for @linkShared.
  ///
  /// In en, this message translates to:
  /// **'shared {date}'**
  String linkShared(String date);

  /// No description provided for @linkExpires.
  ///
  /// In en, this message translates to:
  /// **'expires {date}'**
  String linkExpires(String date);

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @linkRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke link'**
  String get linkRevoke;

  /// No description provided for @notifyNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured, get reminders via {channels}'**
  String notifyNotConfigured(String channels);

  /// No description provided for @notifyChannels.
  ///
  /// In en, this message translates to:
  /// **'Notification channels'**
  String get notifyChannels;

  /// No description provided for @orPair.
  ///
  /// In en, this message translates to:
  /// **'{first} or {second}'**
  String orPair(String first, String second);

  /// No description provided for @orList.
  ///
  /// In en, this message translates to:
  /// **'{items}, or {last}'**
  String orList(String items, String last);

  /// No description provided for @optionalField.
  ///
  /// In en, this message translates to:
  /// **'{label} (optional)'**
  String optionalField(String label);

  /// No description provided for @notifySendTest.
  ///
  /// In en, this message translates to:
  /// **'Send test'**
  String get notifySendTest;

  /// No description provided for @notifyTestSent.
  ///
  /// In en, this message translates to:
  /// **'Sent, check your device'**
  String get notifyTestSent;

  /// No description provided for @ntfyBlurb.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to the same topic in the ntfy app (ntfy.sh or self-hosted).'**
  String get ntfyBlurb;

  /// No description provided for @ntfyTopicUrl.
  ///
  /// In en, this message translates to:
  /// **'Topic URL'**
  String get ntfyTopicUrl;

  /// No description provided for @ntfyAccessToken.
  ///
  /// In en, this message translates to:
  /// **'Access token'**
  String get ntfyAccessToken;

  /// No description provided for @ntfyAccessTokenHint.
  ///
  /// In en, this message translates to:
  /// **'Only needed for protected topics'**
  String get ntfyAccessTokenHint;

  /// No description provided for @telegramBlurb.
  ///
  /// In en, this message translates to:
  /// **'Create a bot with @BotFather and send it /start so it can message you.'**
  String get telegramBlurb;

  /// No description provided for @telegramBotToken.
  ///
  /// In en, this message translates to:
  /// **'Bot token'**
  String get telegramBotToken;

  /// No description provided for @telegramChatId.
  ///
  /// In en, this message translates to:
  /// **'Chat ID'**
  String get telegramChatId;

  /// No description provided for @telegramChatIdHint.
  ///
  /// In en, this message translates to:
  /// **'Your numeric id (ask @userinfobot) or a @channelname'**
  String get telegramChatIdHint;

  /// No description provided for @emailBlurb.
  ///
  /// In en, this message translates to:
  /// **'Send reminders through an SMTP account. Your server may already provide one, in which case only the address below is yours to fill in.'**
  String get emailBlurb;

  /// No description provided for @smtpServer.
  ///
  /// In en, this message translates to:
  /// **'SMTP server'**
  String get smtpServer;

  /// No description provided for @smtpSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get smtpSecurity;

  /// No description provided for @smtpNone.
  ///
  /// In en, this message translates to:
  /// **'None (port 25)'**
  String get smtpNone;

  /// No description provided for @smtpPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get smtpPort;

  /// No description provided for @smtpPortHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to use the standard port for the security above'**
  String get smtpPortHint;

  /// No description provided for @smtpUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get smtpUsername;

  /// No description provided for @smtpUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'Usually the full email address'**
  String get smtpUsernameHint;

  /// No description provided for @smtpFrom.
  ///
  /// In en, this message translates to:
  /// **'From address'**
  String get smtpFrom;

  /// No description provided for @smtpFromHint.
  ///
  /// In en, this message translates to:
  /// **'Defaults to the username'**
  String get smtpFromHint;

  /// No description provided for @smtpTo.
  ///
  /// In en, this message translates to:
  /// **'Send to'**
  String get smtpTo;

  /// No description provided for @smtpToHint.
  ///
  /// In en, this message translates to:
  /// **'Where your reminders arrive'**
  String get smtpToHint;

  /// No description provided for @emailConfirmNeeded.
  ///
  /// In en, this message translates to:
  /// **'No reminder is sent here until you confirm this address.'**
  String get emailConfirmNeeded;

  /// No description provided for @emailSendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get emailSendCode;

  /// No description provided for @emailResendCode.
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get emailResendCode;

  /// No description provided for @emailCodeSent.
  ///
  /// In en, this message translates to:
  /// **'Enter the code sent to {address}.'**
  String emailCodeSent(String address);

  /// No description provided for @emailCode.
  ///
  /// In en, this message translates to:
  /// **'Confirmation code'**
  String get emailCode;

  /// No description provided for @emailConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get emailConfirm;

  /// No description provided for @emailConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Address confirmed'**
  String get emailConfirmed;

  /// No description provided for @emailCodeWrong.
  ///
  /// In en, this message translates to:
  /// **'This code is incorrect or has expired.'**
  String get emailCodeWrong;

  /// No description provided for @colorDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get colorDefault;

  /// No description provided for @noteColor.
  ///
  /// In en, this message translates to:
  /// **'Note color'**
  String get noteColor;

  /// No description provided for @noteBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get noteBackground;

  /// No description provided for @notePattern.
  ///
  /// In en, this message translates to:
  /// **'Pattern'**
  String get notePattern;

  /// No description provided for @loginEnterName.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get loginEnterName;

  /// No description provided for @loginEnterEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get loginEnterEmail;

  /// No description provided for @loginEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get loginEnterPassword;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @show.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get show;

  /// No description provided for @hide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get hide;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// No description provided for @loginDemoItems.
  ///
  /// In en, this message translates to:
  /// **'Fill with demo items'**
  String get loginDemoItems;

  /// No description provided for @loginDemoItemsHint.
  ///
  /// In en, this message translates to:
  /// **'Adds a Demo workspace with examples of every feature'**
  String get loginDemoItemsHint;

  /// No description provided for @ssoHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your {provider} account.'**
  String ssoHint(String provider);

  /// No description provided for @ssoContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue with {provider}'**
  String ssoContinue(String provider);

  /// No description provided for @or.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get or;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetPassword;

  /// No description provided for @resetCheckEmail.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get resetCheckEmail;

  /// No description provided for @resetSendLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get resetSendLink;

  /// No description provided for @resetIntro.
  ///
  /// In en, this message translates to:
  /// **'We\'ll email you a link to choose a new password.'**
  String get resetIntro;

  /// No description provided for @resetSent.
  ///
  /// In en, this message translates to:
  /// **'If {email} has an account here, a link to choose a new password is on its way. It works once and expires in an hour.'**
  String resetSent(String email);

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @resetChoosePassword.
  ///
  /// In en, this message translates to:
  /// **'Choose a password'**
  String get resetChoosePassword;

  /// No description provided for @resetTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 6 characters'**
  String get resetTooShort;

  /// No description provided for @resetChooseNew.
  ///
  /// In en, this message translates to:
  /// **'Choose a new password'**
  String get resetChooseNew;

  /// No description provided for @resetSetNew.
  ///
  /// In en, this message translates to:
  /// **'Set new password'**
  String get resetSetNew;

  /// No description provided for @resetBackToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get resetBackToSignIn;

  /// No description provided for @resetUpdated.
  ///
  /// In en, this message translates to:
  /// **'Password updated'**
  String get resetUpdated;

  /// No description provided for @resetUpdatedHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in as {email} with your new password. Any devices that were already signed in will need it too.'**
  String resetUpdatedHint(String email);

  /// No description provided for @shareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This link is not available'**
  String get shareUnavailable;

  /// No description provided for @shareUnavailableHint.
  ///
  /// In en, this message translates to:
  /// **'It may have been revoked or expired. Ask whoever shared it for a new one.'**
  String get shareUnavailableHint;

  /// No description provided for @sharedWithYou.
  ///
  /// In en, this message translates to:
  /// **'Shared with you'**
  String get sharedWithYou;

  /// No description provided for @sharedBy.
  ///
  /// In en, this message translates to:
  /// **'Shared by {name}'**
  String sharedBy(String name);

  /// No description provided for @shareNoteEmpty.
  ///
  /// In en, this message translates to:
  /// **'This note is empty'**
  String get shareNoteEmpty;

  /// No description provided for @shareEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing has been added here yet'**
  String get shareEmpty;

  /// No description provided for @unassigned.
  ///
  /// In en, this message translates to:
  /// **'Unassigned'**
  String get unassigned;

  /// No description provided for @moreCount.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String moreCount(int count);

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @recordingSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the recording'**
  String get recordingSaveFailed;

  /// No description provided for @semanticSearchDisabled.
  ///
  /// In en, this message translates to:
  /// **'Semantic search is not configured for this workspace'**
  String get semanticSearchDisabled;

  /// No description provided for @publicScopeNotes.
  ///
  /// In en, this message translates to:
  /// **'Anyone with the link can read every live note in \"{name}\", including notes other members wrote. Archived and trashed notes stay private.'**
  String publicScopeNotes(String name);

  /// No description provided for @boardOf.
  ///
  /// In en, this message translates to:
  /// **'{name} board'**
  String boardOf(String name);

  /// No description provided for @publicScopeBoard.
  ///
  /// In en, this message translates to:
  /// **'Anyone with the link can read the board of \"{name}\": its columns and the cards in them, including cards other members wrote.'**
  String publicScopeBoard(String name);

  /// No description provided for @publicScopeLabel.
  ///
  /// In en, this message translates to:
  /// **'Anyone with the link can read every live note labelled \"{name}\" in this collection, including notes other members wrote.'**
  String publicScopeLabel(String name);

  /// No description provided for @smartViewSaved.
  ///
  /// In en, this message translates to:
  /// **'Smart view saved'**
  String get smartViewSaved;

  /// No description provided for @collections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get collections;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @trash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get trash;

  /// No description provided for @smartView.
  ///
  /// In en, this message translates to:
  /// **'Smart view'**
  String get smartView;

  /// No description provided for @dropUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload the dropped files'**
  String get dropUploadFailed;

  /// No description provided for @emptyTrashTitle.
  ///
  /// In en, this message translates to:
  /// **'Empty trash?'**
  String get emptyTrashTitle;

  /// No description provided for @emptyTrashBody.
  ///
  /// In en, this message translates to:
  /// **'All notes in Trash will be permanently deleted.'**
  String get emptyTrashBody;

  /// No description provided for @emptyTrash.
  ///
  /// In en, this message translates to:
  /// **'Empty trash'**
  String get emptyTrash;

  /// No description provided for @trashEmptied.
  ///
  /// In en, this message translates to:
  /// **'Trash emptied'**
  String get trashEmptied;

  /// No description provided for @dropFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Drop files to create a note'**
  String get dropFilesHint;

  /// No description provided for @createCollection.
  ///
  /// In en, this message translates to:
  /// **'Create a collection'**
  String get createCollection;

  /// No description provided for @pinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get pinned;

  /// No description provided for @others.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get others;

  /// No description provided for @noMatchingNotes.
  ///
  /// In en, this message translates to:
  /// **'No matching notes'**
  String get noMatchingNotes;

  /// No description provided for @emptyNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes you add appear here'**
  String get emptyNotes;

  /// No description provided for @emptyReminders.
  ///
  /// In en, this message translates to:
  /// **'Notes with reminders appear here'**
  String get emptyReminders;

  /// No description provided for @emptyArchive.
  ///
  /// In en, this message translates to:
  /// **'Your archived notes appear here'**
  String get emptyArchive;

  /// No description provided for @emptyTrashView.
  ///
  /// In en, this message translates to:
  /// **'No notes in Trash'**
  String get emptyTrashView;

  /// No description provided for @emptyLabel.
  ///
  /// In en, this message translates to:
  /// **'No notes with this label yet'**
  String get emptyLabel;

  /// No description provided for @emptySmartView.
  ///
  /// In en, this message translates to:
  /// **'No notes match this smart view'**
  String get emptySmartView;

  /// No description provided for @browseNotes.
  ///
  /// In en, this message translates to:
  /// **'Browse notes'**
  String get browseNotes;

  /// No description provided for @createNote.
  ///
  /// In en, this message translates to:
  /// **'Create note'**
  String get createNote;

  /// No description provided for @moveCards.
  ///
  /// In en, this message translates to:
  /// **'Move {count} cards'**
  String moveCards(int count);

  /// No description provided for @trashAutoDelete.
  ///
  /// In en, this message translates to:
  /// **'Notes in Trash are deleted after 7 days'**
  String get trashAutoDelete;

  /// No description provided for @offlineBanner.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server, showing your saved notes. Changes sync when the connection is back.'**
  String get offlineBanner;

  /// No description provided for @movedToTrash.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note moved to Trash} other{{count} notes moved to Trash}}'**
  String movedToTrash(int count);

  /// No description provided for @movedToTrashSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note moved to Trash; shared notes were skipped} other{{count} notes moved to Trash; shared notes were skipped}}'**
  String movedToTrashSkipped(int count);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @trashOwnersOnly.
  ///
  /// In en, this message translates to:
  /// **'Only note owners can move notes to Trash'**
  String get trashOwnersOnly;

  /// No description provided for @workspaceGone.
  ///
  /// In en, this message translates to:
  /// **'This workspace is gone.'**
  String get workspaceGone;

  /// No description provided for @general.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get general;

  /// No description provided for @ownedByYou.
  ///
  /// In en, this message translates to:
  /// **'Owned by you'**
  String get ownedByYou;

  /// No description provided for @ownedBy.
  ///
  /// In en, this message translates to:
  /// **'Owned by {name}'**
  String ownedBy(String name);

  /// No description provided for @someoneElse.
  ///
  /// In en, this message translates to:
  /// **'someone else'**
  String get someoneElse;

  /// No description provided for @renameWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Rename workspace'**
  String get renameWorkspace;

  /// No description provided for @layoutBoard.
  ///
  /// In en, this message translates to:
  /// **'Board'**
  String get layoutBoard;

  /// No description provided for @layoutCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get layoutCalendar;

  /// No description provided for @layoutList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get layoutList;

  /// No description provided for @layoutMasonry.
  ///
  /// In en, this message translates to:
  /// **'Masonry'**
  String get layoutMasonry;

  /// No description provided for @newCollection.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get newCollection;

  /// No description provided for @duplicateWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Duplicate workspace'**
  String get duplicateWorkspace;

  /// No description provided for @duplicateWorkspaceHint.
  ///
  /// In en, this message translates to:
  /// **'Copy structure, or structure and notes'**
  String get duplicateWorkspaceHint;

  /// No description provided for @statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statistics;

  /// No description provided for @people.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get people;

  /// No description provided for @ai.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get ai;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @owner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get owner;

  /// No description provided for @nameYou.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String nameYou(String name);

  /// No description provided for @member.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get member;

  /// No description provided for @leaveWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Leave workspace'**
  String get leaveWorkspace;

  /// No description provided for @inviteByEmail.
  ///
  /// In en, this message translates to:
  /// **'Invite people by email'**
  String get inviteByEmail;

  /// No description provided for @invite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get invite;

  /// No description provided for @membersHint.
  ///
  /// In en, this message translates to:
  /// **'Everyone here can see and edit this workspace\'s notes and labels.'**
  String get membersHint;

  /// No description provided for @membersHintNotOwner.
  ///
  /// In en, this message translates to:
  /// **'Everyone here can see and edit this workspace\'s notes and labels. Only the owner can invite people.'**
  String get membersHintNotOwner;

  /// No description provided for @deleteWorkspaceHint.
  ///
  /// In en, this message translates to:
  /// **'Permanently removes its notes, labels, and board columns.'**
  String get deleteWorkspaceHint;

  /// No description provided for @deleteWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Delete workspace'**
  String get deleteWorkspace;

  /// No description provided for @leaveWorkspaceHint.
  ///
  /// In en, this message translates to:
  /// **'Its notes stay with everyone else'**
  String get leaveWorkspaceHint;

  /// No description provided for @defaultWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Default workspace'**
  String get defaultWorkspace;

  /// No description provided for @defaultWorkspaceHint.
  ///
  /// In en, this message translates to:
  /// **'Cannot be deleted'**
  String get defaultWorkspaceHint;

  /// No description provided for @deletedThing.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\"'**
  String deletedThing(String name);

  /// No description provided for @deleteWorkspaceBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Its labels and board columns are removed. This can\'t be undone.} =1{1 note and all its attachments will be permanently deleted. This can\'t be undone.} other{{count} notes and all their attachments will be permanently deleted. This can\'t be undone.}}'**
  String deleteWorkspaceBody(int count);

  /// No description provided for @deleteThingTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String deleteThingTitle(String name);

  /// No description provided for @typeToConfirmBefore.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get typeToConfirmBefore;

  /// No description provided for @copyWorkspaceName.
  ///
  /// In en, this message translates to:
  /// **'Copy workspace name'**
  String get copyWorkspaceName;

  /// No description provided for @typeToConfirmAfter.
  ///
  /// In en, this message translates to:
  /// **'to confirm.'**
  String get typeToConfirmAfter;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @statsNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to count yet. Add a note and come back.'**
  String get statsNothing;

  /// No description provided for @statsContent.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get statsContent;

  /// No description provided for @statsChecklists.
  ///
  /// In en, this message translates to:
  /// **'Checklists'**
  String get statsChecklists;

  /// No description provided for @statsActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get statsActivity;

  /// No description provided for @labels.
  ///
  /// In en, this message translates to:
  /// **'Labels'**
  String get labels;

  /// No description provided for @attachments.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get attachments;

  /// No description provided for @statsArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get statsArchived;

  /// No description provided for @statsInTrash.
  ///
  /// In en, this message translates to:
  /// **'In trash'**
  String get statsInTrash;

  /// No description provided for @statsDrawings.
  ///
  /// In en, this message translates to:
  /// **'Drawings'**
  String get statsDrawings;

  /// No description provided for @statsTrackers.
  ///
  /// In en, this message translates to:
  /// **'Trackers'**
  String get statsTrackers;

  /// No description provided for @statsItemsTicked.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} items ticked'**
  String statsItemsTicked(int done, int total);

  /// No description provided for @statsNoListFinished.
  ///
  /// In en, this message translates to:
  /// **'No list is finished yet'**
  String get statsNoListFinished;

  /// No description provided for @statsListsFinished.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 list is fully ticked off} other{{count} lists are fully ticked off}}'**
  String statsListsFinished(int count);

  /// No description provided for @statsPerMonth.
  ///
  /// In en, this message translates to:
  /// **'Notes created each month'**
  String get statsPerMonth;

  /// No description provided for @statsFirstNote.
  ///
  /// In en, this message translates to:
  /// **'First note'**
  String get statsFirstNote;

  /// No description provided for @statsLastEdited.
  ///
  /// In en, this message translates to:
  /// **'Last edited'**
  String get statsLastEdited;

  /// No description provided for @statsLabelsAllUsed.
  ///
  /// In en, this message translates to:
  /// **'{labels}, all in use'**
  String statsLabelsAllUsed(String labels);

  /// No description provided for @statsLabelsUnused.
  ///
  /// In en, this message translates to:
  /// **'{labels}, {unused} on no note'**
  String statsLabelsUnused(String labels, int unused);

  /// No description provided for @statsNotesWritten.
  ///
  /// In en, this message translates to:
  /// **'notes written'**
  String get statsNotesWritten;

  /// No description provided for @statsFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get statsFiles;

  /// No description provided for @statsPictures.
  ///
  /// In en, this message translates to:
  /// **'Pictures'**
  String get statsPictures;

  /// No description provided for @statsRecordings.
  ///
  /// In en, this message translates to:
  /// **'Recordings'**
  String get statsRecordings;

  /// No description provided for @statsDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get statsDocuments;

  /// No description provided for @historyRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore this version?'**
  String get historyRestoreTitle;

  /// No description provided for @historyRestoreBody.
  ///
  /// In en, this message translates to:
  /// **'The note will roll back to how it was on {date}. The current version is saved to history first, so you can undo this.'**
  String historyRestoreBody(String date);

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @historyRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored version from {date}'**
  String historyRestored(String date);

  /// No description provided for @historyRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t restore this version'**
  String get historyRestoreFailed;

  /// No description provided for @versionHistory.
  ///
  /// In en, this message translates to:
  /// **'Version history'**
  String get versionHistory;

  /// No description provided for @historyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load history'**
  String get historyLoadFailed;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No earlier versions yet.\nEdits you make from now on are saved here automatically.'**
  String get historyEmpty;

  /// No description provided for @historyCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get historyCurrent;

  /// No description provided for @emptyNote.
  ///
  /// In en, this message translates to:
  /// **'Empty note'**
  String get emptyNote;

  /// No description provided for @closeNote.
  ///
  /// In en, this message translates to:
  /// **'Close note'**
  String get closeNote;

  /// No description provided for @findInNote.
  ///
  /// In en, this message translates to:
  /// **'Find in note'**
  String get findInNote;

  /// No description provided for @matchesFound.
  ///
  /// In en, this message translates to:
  /// **'{count} found'**
  String matchesFound(int count);

  /// No description provided for @closeSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get closeSearch;

  /// No description provided for @pin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get pin;

  /// No description provided for @unpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpin;

  /// No description provided for @deleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete forever'**
  String get deleteForever;

  /// No description provided for @noteDeletedForever.
  ///
  /// In en, this message translates to:
  /// **'Note deleted forever'**
  String get noteDeletedForever;

  /// No description provided for @dropFilesAttach.
  ///
  /// In en, this message translates to:
  /// **'Drop files to attach'**
  String get dropFilesAttach;

  /// No description provided for @cantEditInTrash.
  ///
  /// In en, this message translates to:
  /// **'Can\'t edit in Trash, restore the note first'**
  String get cantEditInTrash;

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @editedStamp.
  ///
  /// In en, this message translates to:
  /// **'Edited {when}'**
  String editedStamp(String when);

  /// No description provided for @nothingToPreview.
  ///
  /// In en, this message translates to:
  /// **'Nothing to preview'**
  String get nothingToPreview;

  /// No description provided for @exitFullScreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get exitFullScreen;

  /// No description provided for @fullScreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get fullScreen;

  /// No description provided for @editMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Edit markdown'**
  String get editMarkdown;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// No description provided for @chatUndoFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not undo change'**
  String get chatUndoFailed;

  /// No description provided for @chatTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat with your notes'**
  String get chatTitle;

  /// No description provided for @readOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-only'**
  String get readOnly;

  /// No description provided for @chatNew.
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get chatNew;

  /// No description provided for @chatHintReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Ask about your notes (read-only)…'**
  String get chatHintReadOnly;

  /// No description provided for @chatHint.
  ///
  /// In en, this message translates to:
  /// **'Ask about your notes…'**
  String get chatHint;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @chatIntro.
  ///
  /// In en, this message translates to:
  /// **'Ask about your notes, answers cite the notes they came from. You can also ask to create, edit, or organize them.'**
  String get chatIntro;

  /// No description provided for @untitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get untitled;

  /// No description provided for @chatInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Interrupted: {error}'**
  String chatInterrupted(String error);

  /// No description provided for @chatCreated.
  ///
  /// In en, this message translates to:
  /// **'Created: {title}'**
  String chatCreated(String title);

  /// No description provided for @chatUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated: {title}'**
  String chatUpdated(String title);

  /// No description provided for @undone.
  ///
  /// In en, this message translates to:
  /// **'Undone'**
  String get undone;

  /// No description provided for @uploadImageFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload the image'**
  String get uploadImageFailed;

  /// No description provided for @uploadFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload the file'**
  String get uploadFileFailed;

  /// No description provided for @pasteUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload the pasted files'**
  String get pasteUploadFailed;

  /// No description provided for @duplicatedEditing.
  ///
  /// In en, this message translates to:
  /// **'Duplicated. You are now editing “{title}”'**
  String duplicatedEditing(String title);

  /// No description provided for @pageSummaryAdded.
  ///
  /// In en, this message translates to:
  /// **'Page summary added'**
  String get pageSummaryAdded;

  /// No description provided for @pageSummaryFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t summarize page'**
  String get pageSummaryFailed;

  /// No description provided for @chooseNote.
  ///
  /// In en, this message translates to:
  /// **'Choose a note'**
  String get chooseNote;

  /// No description provided for @searchYourNotes.
  ///
  /// In en, this message translates to:
  /// **'Search your notes'**
  String get searchYourNotes;

  /// No description provided for @noNotesYet.
  ///
  /// In en, this message translates to:
  /// **'No notes to show yet.'**
  String get noNotesYet;

  /// No description provided for @checklistAllDone.
  ///
  /// In en, this message translates to:
  /// **'All {count} done'**
  String checklistAllDone(int count);

  /// No description provided for @checklistLeft.
  ///
  /// In en, this message translates to:
  /// **'{pending} of {total} left'**
  String checklistLeft(int pending, int total);

  /// No description provided for @mainMenu.
  ///
  /// In en, this message translates to:
  /// **'Main menu'**
  String get mainMenu;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @shareThisView.
  ///
  /// In en, this message translates to:
  /// **'Share this view'**
  String get shareThisView;

  /// No description provided for @themeTapToChange.
  ///
  /// In en, this message translates to:
  /// **'Theme: {theme}, tap to change'**
  String themeTapToChange(String theme);

  /// No description provided for @searchFilters.
  ///
  /// In en, this message translates to:
  /// **'Search filters'**
  String get searchFilters;

  /// No description provided for @semanticOn.
  ///
  /// In en, this message translates to:
  /// **'Semantic search on, results ranked by meaning'**
  String get semanticOn;

  /// No description provided for @searchByMeaning.
  ///
  /// In en, this message translates to:
  /// **'Search by meaning'**
  String get searchByMeaning;

  /// No description provided for @selectNotes.
  ///
  /// In en, this message translates to:
  /// **'Select notes'**
  String get selectNotes;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// Count chip on the desktop selection bar: how many notes are picked out of those in view.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total}'**
  String selectedOfTotal(int count, int total);

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get deselectAll;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @moreSelectionActions.
  ///
  /// In en, this message translates to:
  /// **'More selected-note actions'**
  String get moreSelectionActions;

  /// No description provided for @moveToColumn.
  ///
  /// In en, this message translates to:
  /// **'Move to column'**
  String get moveToColumn;

  /// No description provided for @addLabel.
  ///
  /// In en, this message translates to:
  /// **'Add label'**
  String get addLabel;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @copyToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copy to clipboard'**
  String get copyToClipboard;

  /// No description provided for @changeColor.
  ///
  /// In en, this message translates to:
  /// **'Change color'**
  String get changeColor;

  /// No description provided for @pinNotes.
  ///
  /// In en, this message translates to:
  /// **'Pin notes'**
  String get pinNotes;

  /// No description provided for @unpinNotes.
  ///
  /// In en, this message translates to:
  /// **'Unpin notes'**
  String get unpinNotes;

  /// No description provided for @moveSelectedToColumn.
  ///
  /// In en, this message translates to:
  /// **'Move selected notes to a column'**
  String get moveSelectedToColumn;

  /// No description provided for @labelSelected.
  ///
  /// In en, this message translates to:
  /// **'Add label to selected notes'**
  String get labelSelected;

  /// No description provided for @colorSelected.
  ///
  /// In en, this message translates to:
  /// **'Change selected note colors'**
  String get colorSelected;

  /// No description provided for @pinSelected.
  ///
  /// In en, this message translates to:
  /// **'Pin selected notes'**
  String get pinSelected;

  /// No description provided for @unpinSelected.
  ///
  /// In en, this message translates to:
  /// **'Unpin selected notes'**
  String get unpinSelected;

  /// No description provided for @archiveSelected.
  ///
  /// In en, this message translates to:
  /// **'Archive selected notes'**
  String get archiveSelected;

  /// No description provided for @unarchiveSelected.
  ///
  /// In en, this message translates to:
  /// **'Unarchive selected notes'**
  String get unarchiveSelected;

  /// No description provided for @restoreSelected.
  ///
  /// In en, this message translates to:
  /// **'Restore selected notes'**
  String get restoreSelected;

  /// No description provided for @trashSelected.
  ///
  /// In en, this message translates to:
  /// **'Move selected notes to Trash'**
  String get trashSelected;

  /// No description provided for @cancelSelection.
  ///
  /// In en, this message translates to:
  /// **'Cancel selection'**
  String get cancelSelection;

  /// No description provided for @changesNeedAttention.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change needs attention} other{{count} changes need attention}}'**
  String changesNeedAttention(int count);

  /// No description provided for @offlineStorageAttentionLower.
  ///
  /// In en, this message translates to:
  /// **'offline storage needs attention'**
  String get offlineStorageAttentionLower;

  /// No description provided for @offlineStorageAttention.
  ///
  /// In en, this message translates to:
  /// **'Offline storage needs attention'**
  String get offlineStorageAttention;

  /// No description provided for @syncStatusName.
  ///
  /// In en, this message translates to:
  /// **'{status, select, offline{offline} failed{failed} connecting{connecting} syncing{syncing} synced{synced} other{{status}}}'**
  String syncStatusName(String status);

  /// No description provided for @syncStatusLine.
  ///
  /// In en, this message translates to:
  /// **'Sync status: {status}'**
  String syncStatusLine(String status);

  /// No description provided for @settingsMenuHint.
  ///
  /// In en, this message translates to:
  /// **'Account, theme, AI'**
  String get settingsMenuHint;

  /// No description provided for @asPublicLink.
  ///
  /// In en, this message translates to:
  /// **'As a public link'**
  String get asPublicLink;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @sortByHint.
  ///
  /// In en, this message translates to:
  /// **'Order of the notes'**
  String get sortByHint;

  /// No description provided for @themeIs.
  ///
  /// In en, this message translates to:
  /// **'Theme: {theme}'**
  String themeIs(String theme);

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @syncStatus.
  ///
  /// In en, this message translates to:
  /// **'Sync status'**
  String get syncStatus;

  /// No description provided for @offlineCopyFailedHint.
  ///
  /// In en, this message translates to:
  /// **'This device could not save its offline copy. Keep the app open until changes reach the server.'**
  String get offlineCopyFailedHint;

  /// No description provided for @retryOfflineSave.
  ///
  /// In en, this message translates to:
  /// **'Retry offline save'**
  String get retryOfflineSave;

  /// No description provided for @offlineCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Offline copy was not saved'**
  String get offlineCopyFailed;

  /// No description provided for @offlineWillSync.
  ///
  /// In en, this message translates to:
  /// **'Offline. Changes will sync when you reconnect.'**
  String get offlineWillSync;

  /// No description provided for @allChangesSaved.
  ///
  /// In en, this message translates to:
  /// **'All changes saved'**
  String get allChangesSaved;

  /// No description provided for @pendingChanges.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 pending change} other{{count} pending changes}}'**
  String pendingChanges(int count);

  /// No description provided for @untitledNote.
  ///
  /// In en, this message translates to:
  /// **'Untitled note'**
  String get untitledNote;

  /// No description provided for @editCopied.
  ///
  /// In en, this message translates to:
  /// **'Edit copied'**
  String get editCopied;

  /// No description provided for @copyEdit.
  ///
  /// In en, this message translates to:
  /// **'Copy edit'**
  String get copyEdit;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @offlineWillSyncShort.
  ///
  /// In en, this message translates to:
  /// **'Offline, changes will sync when you reconnect'**
  String get offlineWillSyncShort;

  /// No description provided for @changesNeedAttentionShort.
  ///
  /// In en, this message translates to:
  /// **'Changes need attention'**
  String get changesNeedAttentionShort;

  /// No description provided for @connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to the server…'**
  String get connecting;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing changes…'**
  String get syncing;

  /// No description provided for @sortCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom order'**
  String get sortCustom;

  /// No description provided for @sortEdited.
  ///
  /// In en, this message translates to:
  /// **'Recently edited'**
  String get sortEdited;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get sortNewest;

  /// No description provided for @sortOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get sortOldest;

  /// No description provided for @sortReminder.
  ///
  /// In en, this message translates to:
  /// **'Next reminder'**
  String get sortReminder;

  /// No description provided for @manageCollections.
  ///
  /// In en, this message translates to:
  /// **'Manage collections'**
  String get manageCollections;

  /// No description provided for @createLabels.
  ///
  /// In en, this message translates to:
  /// **'Create labels'**
  String get createLabels;

  /// No description provided for @manageLabels.
  ///
  /// In en, this message translates to:
  /// **'Manage labels'**
  String get manageLabels;

  /// No description provided for @smartViews.
  ///
  /// In en, this message translates to:
  /// **'Smart views'**
  String get smartViews;

  /// No description provided for @createSmartView.
  ///
  /// In en, this message translates to:
  /// **'Create a smart view'**
  String get createSmartView;

  /// No description provided for @manageSmartViews.
  ///
  /// In en, this message translates to:
  /// **'Manage smart views'**
  String get manageSmartViews;

  /// No description provided for @library.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get library;

  /// No description provided for @kindTrackerShort.
  ///
  /// In en, this message translates to:
  /// **'Tracker'**
  String get kindTrackerShort;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @newNote.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get newNote;

  /// No description provided for @sortNewestFirst.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get sortNewestFirst;

  /// No description provided for @newShort.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newShort;

  /// No description provided for @enterCollectionName.
  ///
  /// In en, this message translates to:
  /// **'Enter a collection name'**
  String get enterCollectionName;

  /// No description provided for @deleteThingTitleBare.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deleteThingTitleBare(String name);

  /// No description provided for @deleteCollectionBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note will move to workspace trash. You can restore them to another collection for 7 days.} other{{count} notes will move to workspace trash. You can restore them to another collection for 7 days.}}'**
  String deleteCollectionBody(int count);

  /// No description provided for @deleteCollection.
  ///
  /// In en, this message translates to:
  /// **'Delete collection'**
  String get deleteCollection;

  /// No description provided for @layout.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get layout;

  /// No description provided for @sharedWithWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Shared with everyone in the workspace.'**
  String get sharedWithWorkspace;

  /// No description provided for @sortNotesBy.
  ///
  /// In en, this message translates to:
  /// **'Sort notes by'**
  String get sortNotesBy;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @customColor.
  ///
  /// In en, this message translates to:
  /// **'Custom color'**
  String get customColor;

  /// No description provided for @themeDefault.
  ///
  /// In en, this message translates to:
  /// **'Theme default'**
  String get themeDefault;

  /// No description provided for @icon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get icon;

  /// No description provided for @nameTheCollection.
  ///
  /// In en, this message translates to:
  /// **'Name the collection'**
  String get nameTheCollection;

  /// No description provided for @collectionSettings.
  ///
  /// In en, this message translates to:
  /// **'Collection settings'**
  String get collectionSettings;

  /// No description provided for @chooseCollection.
  ///
  /// In en, this message translates to:
  /// **'Choose a collection'**
  String get chooseCollection;

  /// No description provided for @createCollectionFirst.
  ///
  /// In en, this message translates to:
  /// **'Create a collection in this workspace first.'**
  String get createCollectionFirst;

  /// No description provided for @labelNotesCount.
  ///
  /// In en, this message translates to:
  /// **'Add label to {count} notes'**
  String labelNotesCount(int count);

  /// No description provided for @labelNote.
  ///
  /// In en, this message translates to:
  /// **'Label note'**
  String get labelNote;

  /// No description provided for @enterLabelName.
  ///
  /// In en, this message translates to:
  /// **'Enter label name'**
  String get enterLabelName;

  /// No description provided for @createQuoted.
  ///
  /// In en, this message translates to:
  /// **'Create \"{name}\"'**
  String createQuoted(String name);

  /// No description provided for @noLabelsYet.
  ///
  /// In en, this message translates to:
  /// **'No labels yet, type a name to create one.'**
  String get noLabelsYet;

  /// No description provided for @labelUnused.
  ///
  /// In en, this message translates to:
  /// **'No notes carry this label.'**
  String get labelUnused;

  /// No description provided for @labelDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It comes off 1 note, for everyone in this workspace. The notes stay.} other{It comes off {count} notes, for everyone in this workspace. The notes stay.}}'**
  String labelDeleteBody(int count);

  /// No description provided for @deleteLabel.
  ///
  /// In en, this message translates to:
  /// **'Delete label'**
  String get deleteLabel;

  /// No description provided for @thisCollection.
  ///
  /// In en, this message translates to:
  /// **'this collection'**
  String get thisCollection;

  /// No description provided for @labelLimitTitle.
  ///
  /// In en, this message translates to:
  /// **'Limit {label} to {collection}?'**
  String labelLimitTitle(String label, String collection);

  /// No description provided for @labelLimitBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It comes off 1 note in other collections, for everyone in this workspace.} other{It comes off {count} notes in other collections, for everyone in this workspace.}}'**
  String labelLimitBody(int count);

  /// No description provided for @limitLabel.
  ///
  /// In en, this message translates to:
  /// **'Limit label'**
  String get limitLabel;

  /// No description provided for @editLabels.
  ///
  /// In en, this message translates to:
  /// **'Edit labels'**
  String get editLabels;

  /// No description provided for @createNewLabel.
  ///
  /// In en, this message translates to:
  /// **'Create new label'**
  String get createNewLabel;

  /// No description provided for @onlyIn.
  ///
  /// In en, this message translates to:
  /// **'Only in {collection}'**
  String onlyIn(String collection);

  /// No description provided for @labelExists.
  ///
  /// In en, this message translates to:
  /// **'A label named \"{name}\" already exists'**
  String labelExists(String name);

  /// No description provided for @newLabel.
  ///
  /// In en, this message translates to:
  /// **'New label'**
  String get newLabel;

  /// No description provided for @editLabel.
  ///
  /// In en, this message translates to:
  /// **'Edit label'**
  String get editLabel;

  /// No description provided for @customHex.
  ///
  /// In en, this message translates to:
  /// **'Custom hex'**
  String get customHex;

  /// No description provided for @onlyInHint.
  ///
  /// In en, this message translates to:
  /// **'Otherwise offered in every collection'**
  String get onlyInHint;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @find.
  ///
  /// In en, this message translates to:
  /// **'Find'**
  String get find;

  /// No description provided for @collaborators.
  ///
  /// In en, this message translates to:
  /// **'Collaborators'**
  String get collaborators;

  /// No description provided for @unarchive.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get unarchive;

  /// No description provided for @unarchiveHint.
  ///
  /// In en, this message translates to:
  /// **'Back to your notes'**
  String get unarchiveHint;

  /// No description provided for @archiveAction.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archiveAction;

  /// No description provided for @archiveHint.
  ///
  /// In en, this message translates to:
  /// **'Out of the way, kept'**
  String get archiveHint;

  /// No description provided for @moveToTrash.
  ///
  /// In en, this message translates to:
  /// **'Move to trash'**
  String get moveToTrash;

  /// No description provided for @transcribeAgain.
  ///
  /// In en, this message translates to:
  /// **'Transcribe again'**
  String get transcribeAgain;

  /// No description provided for @transcribeAgainHint.
  ///
  /// In en, this message translates to:
  /// **'Replaces the transcript'**
  String get transcribeAgainHint;

  /// No description provided for @moveToTarget.
  ///
  /// In en, this message translates to:
  /// **'{target, select, stage{Move to column} collection{Move to collection} workspace{Move to workspace} other{Move}}'**
  String moveToTarget(String target);

  /// No description provided for @moveToEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Move to…'**
  String get moveToEllipsis;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @addToHomeScreen.
  ///
  /// In en, this message translates to:
  /// **'Add to Home Screen'**
  String get addToHomeScreen;

  /// No description provided for @noteActions.
  ///
  /// In en, this message translates to:
  /// **'Note actions'**
  String get noteActions;

  /// No description provided for @noteType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get noteType;

  /// No description provided for @rewriteWithAi.
  ///
  /// In en, this message translates to:
  /// **'Rewrite with AI'**
  String get rewriteWithAi;

  /// No description provided for @rewriteCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom…'**
  String get rewriteCustom;

  /// No description provided for @rewriteCustomDone.
  ///
  /// In en, this message translates to:
  /// **'Custom edit'**
  String get rewriteCustomDone;

  /// No description provided for @rewriteInstruction.
  ///
  /// In en, this message translates to:
  /// **'What should the AI do?'**
  String get rewriteInstruction;

  /// No description provided for @rewriteInstructionHint.
  ///
  /// In en, this message translates to:
  /// **'For example: make it friendlier, or translate it into English'**
  String get rewriteInstructionHint;

  /// No description provided for @rewriteAction.
  ///
  /// In en, this message translates to:
  /// **'Rewrite'**
  String get rewriteAction;

  /// No description provided for @cardWidth.
  ///
  /// In en, this message translates to:
  /// **'Card width'**
  String get cardWidth;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// No description provided for @previousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// No description provided for @journalWritten.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing written} other{{count} written}}'**
  String journalWritten(int count);

  /// No description provided for @journalEdited.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing edited} other{{count} edited}}'**
  String journalEdited(int count);

  /// No description provided for @journalStreak.
  ///
  /// In en, this message translates to:
  /// **'{days}-day streak'**
  String journalStreak(int days);

  /// No description provided for @notesCountLower.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no notes} =1{1 note} other{{count} notes}}'**
  String notesCountLower(int count);

  /// No description provided for @allOfMonth.
  ///
  /// In en, this message translates to:
  /// **'All of {month}'**
  String allOfMonth(String month);

  /// No description provided for @journalNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching notes in {month}'**
  String journalNoMatches(String month);

  /// No description provided for @journalNothingThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Nothing written yet this month'**
  String get journalNothingThisMonth;

  /// No description provided for @journalNothingIn.
  ///
  /// In en, this message translates to:
  /// **'Nothing written in {month}'**
  String journalNothingIn(String month);

  /// No description provided for @goTo.
  ///
  /// In en, this message translates to:
  /// **'Go to {target}'**
  String goTo(String target);

  /// No description provided for @journalTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get journalTimeline;

  /// No description provided for @hideCalendar.
  ///
  /// In en, this message translates to:
  /// **'Hide calendar'**
  String get hideCalendar;

  /// No description provided for @showCalendar.
  ///
  /// In en, this message translates to:
  /// **'Show calendar'**
  String get showCalendar;

  /// No description provided for @journalNothingThisDay.
  ///
  /// In en, this message translates to:
  /// **'Nothing written on this day'**
  String get journalNothingThisDay;

  /// No description provided for @onThisDay.
  ///
  /// In en, this message translates to:
  /// **'On this day'**
  String get onThisDay;

  /// No description provided for @onThisDayHint.
  ///
  /// In en, this message translates to:
  /// **'{date} in earlier years'**
  String onThisDayHint(String date);

  /// No description provided for @yearsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 year ago} other{{count} years ago}}'**
  String yearsAgo(int count);

  /// No description provided for @movedToDate.
  ///
  /// In en, this message translates to:
  /// **'Moved to {date}'**
  String movedToDate(String date);

  /// No description provided for @clearedPastReminders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Cleared 1 past reminder} other{Cleared {count} past reminders}}'**
  String clearedPastReminders(int count);

  /// No description provided for @laterToday.
  ///
  /// In en, this message translates to:
  /// **'{count} later today'**
  String laterToday(int count);

  /// No description provided for @upcomingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} upcoming'**
  String upcomingCount(int count);

  /// No description provided for @atPlacesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 at a place} other{{count} at places}}'**
  String atPlacesCount(int count);

  /// No description provided for @nothingComingUp.
  ///
  /// In en, this message translates to:
  /// **'Nothing coming up'**
  String get nothingComingUp;

  /// No description provided for @noMatchingReminders.
  ///
  /// In en, this message translates to:
  /// **'No matching reminders'**
  String get noMatchingReminders;

  /// No description provided for @nothingScheduled.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled for a time'**
  String get nothingScheduled;

  /// No description provided for @earlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get earlier;

  /// No description provided for @agenda.
  ///
  /// In en, this message translates to:
  /// **'Agenda'**
  String get agenda;

  /// No description provided for @allReminders.
  ///
  /// In en, this message translates to:
  /// **'All reminders'**
  String get allReminders;

  /// No description provided for @noRemindersThisDay.
  ///
  /// In en, this message translates to:
  /// **'No reminders on this day'**
  String get noRemindersThisDay;

  /// No description provided for @atAPlace.
  ///
  /// In en, this message translates to:
  /// **'At a place'**
  String get atAPlace;

  /// No description provided for @arrivesOnPhone.
  ///
  /// In en, this message translates to:
  /// **'Arrives on your phone'**
  String get arrivesOnPhone;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAll;

  /// No description provided for @hideEarlier.
  ///
  /// In en, this message translates to:
  /// **'Hide earlier'**
  String get hideEarlier;

  /// No description provided for @showEarlier.
  ///
  /// In en, this message translates to:
  /// **'Show earlier'**
  String get showEarlier;

  /// No description provided for @editReminder.
  ///
  /// In en, this message translates to:
  /// **'Edit reminder'**
  String get editReminder;

  /// No description provided for @removeReminder.
  ///
  /// In en, this message translates to:
  /// **'Remove reminder'**
  String get removeReminder;

  /// No description provided for @reminderOptions.
  ///
  /// In en, this message translates to:
  /// **'Reminder options'**
  String get reminderOptions;

  /// No description provided for @markDone.
  ///
  /// In en, this message translates to:
  /// **'Mark done'**
  String get markDone;

  /// No description provided for @locationReminderCap.
  ///
  /// In en, this message translates to:
  /// **'You can have up to {max} active location reminders.'**
  String locationReminderCap(int max);

  /// No description provided for @reminderRemoved.
  ///
  /// In en, this message translates to:
  /// **'Reminder removed'**
  String get reminderRemoved;

  /// No description provided for @checkedOff.
  ///
  /// In en, this message translates to:
  /// **'Checked off “{title}”'**
  String checkedOff(String title);

  /// No description provided for @remindersCountLower.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no reminders} =1{1 reminder} other{{count} reminders}}'**
  String remindersCountLower(int count);

  /// No description provided for @patternName.
  ///
  /// In en, this message translates to:
  /// **'{name, select, none{Plain} dots{Dots} grid{Grid} lines{Lines} diagonal{Diagonal} checks{Checks} airplanes{Airplanes} cars{Cars} notes{Notes} ideas{Ideas} hearts{Hearts} stars{Stars} coffee{Coffee} leaves{Leaves} weather{Weather} music{Music} paws{Paws} space{Space} sea{Sea} food{Food} other{{name}}}'**
  String patternName(String name);

  /// No description provided for @repeatName.
  ///
  /// In en, this message translates to:
  /// **'{repeat, select, daily{Every day} weekly{Every week} monthly{Every month} yearly{Every year} weekdays{Every weekday} other{{repeat}}}'**
  String repeatName(String repeat);

  /// No description provided for @placeTrigger.
  ///
  /// In en, this message translates to:
  /// **'{trigger, select, arrive{When I arrive} leave{When I leave} other{{trigger}}}'**
  String placeTrigger(String trigger);

  /// No description provided for @placeTriggerEvery.
  ///
  /// In en, this message translates to:
  /// **'{trigger, select, arrive{Every time I arrive} leave{Every time I leave} other{{trigger}}}'**
  String placeTriggerEvery(String trigger);

  /// No description provided for @presetTomorrowMorning.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow morning'**
  String get presetTomorrowMorning;

  /// No description provided for @presetTomorrowNoon.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow at noon'**
  String get presetTomorrowNoon;

  /// No description provided for @presetTomorrowEvening.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow evening'**
  String get presetTomorrowEvening;

  /// No description provided for @presetNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get presetNextWeek;

  /// No description provided for @presetInSevenDays.
  ///
  /// In en, this message translates to:
  /// **'In 7 days'**
  String get presetInSevenDays;

  /// No description provided for @currentlyPlace.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, arrive{Currently when you arrive} leave{Currently when you leave} arriveEvery{Currently every time you arrive} leaveEvery{Currently every time you leave} other{Currently at a place}}'**
  String currentlyPlace(String kind);

  /// No description provided for @currentlyPlaceAt.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, arrive{Currently when you arrive at {place}} leave{Currently when you leave at {place}} arriveEvery{Currently every time you arrive at {place}} leaveEvery{Currently every time you leave at {place}} other{Currently at {place}}}'**
  String currentlyPlaceAt(String kind, String place);

  /// No description provided for @currentlyAt.
  ///
  /// In en, this message translates to:
  /// **'Currently {when}'**
  String currentlyAt(String when);

  /// No description provided for @remindMeAt.
  ///
  /// In en, this message translates to:
  /// **'Remind me at'**
  String get remindMeAt;

  /// No description provided for @atATime.
  ///
  /// In en, this message translates to:
  /// **'At a time'**
  String get atATime;

  /// No description provided for @repeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeat;

  /// No description provided for @doesNotRepeat.
  ///
  /// In en, this message translates to:
  /// **'Does not repeat'**
  String get doesNotRepeat;

  /// No description provided for @atTime.
  ///
  /// In en, this message translates to:
  /// **'At {time}'**
  String atTime(String time);

  /// No description provided for @quickReminderOptions.
  ///
  /// In en, this message translates to:
  /// **'Quick reminder options'**
  String get quickReminderOptions;

  /// No description provided for @quickAdd.
  ///
  /// In en, this message translates to:
  /// **'Quick add'**
  String get quickAdd;

  /// No description provided for @customDateTime.
  ///
  /// In en, this message translates to:
  /// **'Custom date & time'**
  String get customDateTime;

  /// No description provided for @once.
  ///
  /// In en, this message translates to:
  /// **'Once'**
  String get once;

  /// No description provided for @everyTime.
  ///
  /// In en, this message translates to:
  /// **'Every time'**
  String get everyTime;

  /// No description provided for @placeRepeatsHint.
  ///
  /// In en, this message translates to:
  /// **'Stays on the note and reminds you on every visit.'**
  String get placeRepeatsHint;

  /// No description provided for @placeOnceHint.
  ///
  /// In en, this message translates to:
  /// **'Comes off the note once it has reminded you.'**
  String get placeOnceHint;

  /// No description provided for @placeWatchedOnPhone.
  ///
  /// In en, this message translates to:
  /// **'Watched for by Skippy on your phone, so the reminder arrives there.'**
  String get placeWatchedOnPhone;

  /// No description provided for @saveLocationReminder.
  ///
  /// In en, this message translates to:
  /// **'Save location reminder'**
  String get saveLocationReminder;

  /// No description provided for @saveReminder.
  ///
  /// In en, this message translates to:
  /// **'Save reminder'**
  String get saveReminder;

  /// No description provided for @setReminder.
  ///
  /// In en, this message translates to:
  /// **'Set reminder'**
  String get setReminder;

  /// No description provided for @newChecklist.
  ///
  /// In en, this message translates to:
  /// **'New checklist'**
  String get newChecklist;

  /// No description provided for @newMarkdownNote.
  ///
  /// In en, this message translates to:
  /// **'New markdown note'**
  String get newMarkdownNote;

  /// No description provided for @uploadNamedFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload {name}'**
  String uploadNamedFailed(String name);

  /// No description provided for @addImageFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add the image'**
  String get addImageFailed;

  /// No description provided for @addFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add the file'**
  String get addFileFailed;

  /// No description provided for @addContentBeforeSharing.
  ///
  /// In en, this message translates to:
  /// **'Add some content before sharing'**
  String get addContentBeforeSharing;

  /// No description provided for @takeANote.
  ///
  /// In en, this message translates to:
  /// **'Take a note…'**
  String get takeANote;

  /// No description provided for @newNoteWithImage.
  ///
  /// In en, this message translates to:
  /// **'New note with image'**
  String get newNoteWithImage;

  /// No description provided for @markdownEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Markdown…'**
  String get markdownEllipsis;

  /// No description provided for @removeThing.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String removeThing(String name);

  /// No description provided for @remindMe.
  ///
  /// In en, this message translates to:
  /// **'Remind me'**
  String get remindMe;

  /// No description provided for @addImage.
  ///
  /// In en, this message translates to:
  /// **'Add image'**
  String get addImage;

  /// No description provided for @attachFile.
  ///
  /// In en, this message translates to:
  /// **'Attach file'**
  String get attachFile;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @discardNote.
  ///
  /// In en, this message translates to:
  /// **'Discard note'**
  String get discardNote;

  /// No description provided for @convertToText.
  ///
  /// In en, this message translates to:
  /// **'Convert to text note'**
  String get convertToText;

  /// No description provided for @convertToChecklist.
  ///
  /// In en, this message translates to:
  /// **'Convert to checklist'**
  String get convertToChecklist;

  /// No description provided for @convertToMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Convert to markdown note'**
  String get convertToMarkdown;

  /// No description provided for @thisNote.
  ///
  /// In en, this message translates to:
  /// **'this note'**
  String get thisNote;

  /// No description provided for @publicScopeNote.
  ///
  /// In en, this message translates to:
  /// **'Anyone with the link can read this note and open its images. They cannot edit it, and they never see who else it is shared with.'**
  String get publicScopeNote;

  /// No description provided for @untilIRevoke.
  ///
  /// In en, this message translates to:
  /// **'Until I revoke it'**
  String get untilIRevoke;

  /// No description provided for @daysCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String daysCount(int count);

  /// No description provided for @publicLinkCreated.
  ///
  /// In en, this message translates to:
  /// **'Public link created and copied'**
  String get publicLinkCreated;

  /// No description provided for @revokeThisLink.
  ///
  /// In en, this message translates to:
  /// **'Revoke this link?'**
  String get revokeThisLink;

  /// No description provided for @worksUntilRevoked.
  ///
  /// In en, this message translates to:
  /// **'Works until you revoke it'**
  String get worksUntilRevoked;

  /// No description provided for @stopsWorkingOn.
  ///
  /// In en, this message translates to:
  /// **'Stops working on {date}'**
  String stopsWorkingOn(String date);

  /// No description provided for @sharingThing.
  ///
  /// In en, this message translates to:
  /// **'Sharing {title}'**
  String sharingThing(String title);

  /// No description provided for @linkLasts.
  ///
  /// In en, this message translates to:
  /// **'Link lasts'**
  String get linkLasts;

  /// No description provided for @publicLink.
  ///
  /// In en, this message translates to:
  /// **'Public link'**
  String get publicLink;

  /// No description provided for @createLink.
  ///
  /// In en, this message translates to:
  /// **'Create link'**
  String get createLink;

  /// No description provided for @smartViewGone.
  ///
  /// In en, this message translates to:
  /// **'This smart view is no longer available'**
  String get smartViewGone;

  /// No description provided for @enterSearch.
  ///
  /// In en, this message translates to:
  /// **'Enter a search'**
  String get enterSearch;

  /// No description provided for @smartViewExists.
  ///
  /// In en, this message translates to:
  /// **'A smart view named \"{name}\" already exists'**
  String smartViewExists(String name);

  /// No description provided for @noSuchFilter.
  ///
  /// In en, this message translates to:
  /// **'No such filter: {filters}'**
  String noSuchFilter(String filters);

  /// No description provided for @smartViewDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The smart view goes away. The notes it showed are untouched.'**
  String get smartViewDeleteBody;

  /// No description provided for @newSmartView.
  ///
  /// In en, this message translates to:
  /// **'New smart view'**
  String get newSmartView;

  /// No description provided for @editSmartView.
  ///
  /// In en, this message translates to:
  /// **'Edit smart view'**
  String get editSmartView;

  /// No description provided for @sameFiltersAsSearch.
  ///
  /// In en, this message translates to:
  /// **'Same filters as the search box'**
  String get sameFiltersAsSearch;

  /// No description provided for @editSmartViews.
  ///
  /// In en, this message translates to:
  /// **'Edit smart views'**
  String get editSmartViews;

  /// No description provided for @createNewSmartView.
  ///
  /// In en, this message translates to:
  /// **'Create new smart view'**
  String get createNewSmartView;

  /// No description provided for @deleteSmartView.
  ///
  /// In en, this message translates to:
  /// **'Delete smart view'**
  String get deleteSmartView;

  /// No description provided for @shortcutsNotesScreen.
  ///
  /// In en, this message translates to:
  /// **'Notes screen'**
  String get shortcutsNotesScreen;

  /// No description provided for @newDrawing.
  ///
  /// In en, this message translates to:
  /// **'New drawing'**
  String get newDrawing;

  /// No description provided for @newTracker.
  ///
  /// In en, this message translates to:
  /// **'New counter or habit'**
  String get newTracker;

  /// No description provided for @shortcutsExitSelection.
  ///
  /// In en, this message translates to:
  /// **'Exit selection / clear search'**
  String get shortcutsExitSelection;

  /// No description provided for @shortcutsShowHelp.
  ///
  /// In en, this message translates to:
  /// **'Show this help'**
  String get shortcutsShowHelp;

  /// No description provided for @shortcutsEditor.
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get shortcutsEditor;

  /// No description provided for @redo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get redo;

  /// No description provided for @closeAndSave.
  ///
  /// In en, this message translates to:
  /// **'Close and save'**
  String get closeAndSave;

  /// No description provided for @saveAndClose.
  ///
  /// In en, this message translates to:
  /// **'Save and close'**
  String get saveAndClose;

  /// No description provided for @noteGone.
  ///
  /// In en, this message translates to:
  /// **'Note is gone.'**
  String get noteGone;

  /// No description provided for @leaveNote.
  ///
  /// In en, this message translates to:
  /// **'Leave note'**
  String get leaveNote;

  /// No description provided for @addPeopleByEmail.
  ///
  /// In en, this message translates to:
  /// **'Add people by email'**
  String get addPeopleByEmail;

  /// No description provided for @publicLinkHint.
  ///
  /// In en, this message translates to:
  /// **'Read-only, for people without an account'**
  String get publicLinkHint;

  /// No description provided for @everyoneCanEdit.
  ///
  /// In en, this message translates to:
  /// **'Everyone here can edit this note.'**
  String get everyoneCanEdit;

  /// No description provided for @notesShared.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note shared} other{{count} notes shared}}'**
  String notesShared(int count);

  /// No description provided for @shareNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Share 1 note} other{Share {count} notes}}'**
  String shareNotesTitle(int count);

  /// No description provided for @everyoneAddedCanEdit.
  ///
  /// In en, this message translates to:
  /// **'Everyone you add can edit these notes.'**
  String get everyoneAddedCanEdit;

  /// No description provided for @sharedNotesExcluded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 shared note is excluded because only owners can share.} other{{count} shared notes are excluded because only owners can share.}}'**
  String sharedNotesExcluded(int count);

  /// No description provided for @addPersonByEmail.
  ///
  /// In en, this message translates to:
  /// **'Add person by email'**
  String get addPersonByEmail;

  /// No description provided for @theOwner.
  ///
  /// In en, this message translates to:
  /// **'The owner'**
  String get theOwner;

  /// No description provided for @aiRunsOnYours.
  ///
  /// In en, this message translates to:
  /// **'Uses your AI provider for all members'**
  String get aiRunsOnYours;

  /// No description provided for @aiRunsOnOwners.
  ///
  /// In en, this message translates to:
  /// **'Runs on {owner}\'s AI provider'**
  String aiRunsOnOwners(String owner);

  /// No description provided for @aiNeedsYours.
  ///
  /// In en, this message translates to:
  /// **'No AI provider configured'**
  String get aiNeedsYours;

  /// No description provided for @aiOwnerNoProvider.
  ///
  /// In en, this message translates to:
  /// **'No AI provider configured by {owner}'**
  String aiOwnerNoProvider(String owner);

  /// No description provided for @aiInThisWorkspace.
  ///
  /// In en, this message translates to:
  /// **'AI in this workspace'**
  String get aiInThisWorkspace;

  /// No description provided for @aiSetUpProvider.
  ///
  /// In en, this message translates to:
  /// **'Configure AI provider'**
  String get aiSetUpProvider;

  /// No description provided for @aiAutoLabeling.
  ///
  /// In en, this message translates to:
  /// **'Automatic labeling'**
  String get aiAutoLabeling;

  /// No description provided for @aiAutoLabelingHint.
  ///
  /// In en, this message translates to:
  /// **'Apply workspace labels to new and edited notes'**
  String get aiAutoLabelingHint;

  /// No description provided for @aiNotesChat.
  ///
  /// In en, this message translates to:
  /// **'Notes chat'**
  String get aiNotesChat;

  /// No description provided for @aiNotesChatHint.
  ///
  /// In en, this message translates to:
  /// **'Ask questions about the notes in this workspace'**
  String get aiNotesChatHint;

  /// No description provided for @aiNeedsSemantic.
  ///
  /// In en, this message translates to:
  /// **'Requires semantic search'**
  String get aiNeedsSemantic;

  /// No description provided for @aiNoteEditing.
  ///
  /// In en, this message translates to:
  /// **'AI note editing'**
  String get aiNoteEditing;

  /// No description provided for @aiNoteEditingHint.
  ///
  /// In en, this message translates to:
  /// **'Correction and rewrite actions in the note menu'**
  String get aiNoteEditingHint;

  /// No description provided for @aiAssistantHint.
  ///
  /// In en, this message translates to:
  /// **'Allow access tokens to read and edit notes'**
  String get aiAssistantHint;

  /// No description provided for @aiAppliesToEveryone.
  ///
  /// In en, this message translates to:
  /// **'These settings apply to all workspace members.'**
  String get aiAppliesToEveryone;

  /// No description provided for @aiOnlyOwnerChanges.
  ///
  /// In en, this message translates to:
  /// **'Only {owner} can change these settings.'**
  String aiOnlyOwnerChanges(String owner);

  /// No description provided for @on.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get on;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @addNote.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get addNote;

  /// No description provided for @allCountClear.
  ///
  /// In en, this message translates to:
  /// **'All {count} · Clear'**
  String allCountClear(int count);

  /// No description provided for @selectCount.
  ///
  /// In en, this message translates to:
  /// **'Select {count}'**
  String selectCount(int count);

  /// No description provided for @deselectAllIn.
  ///
  /// In en, this message translates to:
  /// **'Deselect all in {title}'**
  String deselectAllIn(String title);

  /// No description provided for @selectAllIn.
  ///
  /// In en, this message translates to:
  /// **'Select all in {title}'**
  String selectAllIn(String title);

  /// No description provided for @collapseThing.
  ///
  /// In en, this message translates to:
  /// **'Collapse {title}'**
  String collapseThing(String title);

  /// No description provided for @thingOptions.
  ///
  /// In en, this message translates to:
  /// **'{title} options'**
  String thingOptions(String title);

  /// No description provided for @selectAllCards.
  ///
  /// In en, this message translates to:
  /// **'Select all cards'**
  String get selectAllCards;

  /// No description provided for @renameColumn.
  ///
  /// In en, this message translates to:
  /// **'Rename column'**
  String get renameColumn;

  /// No description provided for @deleteColumn.
  ///
  /// In en, this message translates to:
  /// **'Delete column'**
  String get deleteColumn;

  /// No description provided for @deleteColumnHint.
  ///
  /// In en, this message translates to:
  /// **'Its notes go back to Unassigned'**
  String get deleteColumnHint;

  /// No description provided for @expandThing.
  ///
  /// In en, this message translates to:
  /// **'Expand {title}'**
  String expandThing(String title);

  /// No description provided for @expand.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get expand;

  /// No description provided for @unplacedNotesHere.
  ///
  /// In en, this message translates to:
  /// **'Notes you have not placed yet appear here'**
  String get unplacedNotesHere;

  /// No description provided for @dropNotesHere.
  ///
  /// In en, this message translates to:
  /// **'Drop notes here'**
  String get dropNotesHere;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show {count} more'**
  String showMore(int count);

  /// No description provided for @searchFiltersHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to match, again to exclude, again to clear. Every filter you pick narrows the search further, and typing words narrows it more.'**
  String get searchFiltersHint;

  /// No description provided for @filterState.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get filterState;

  /// No description provided for @filterContents.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get filterContents;

  /// No description provided for @filterKind.
  ///
  /// In en, this message translates to:
  /// **'Kind'**
  String get filterKind;

  /// No description provided for @buildSearchToSave.
  ///
  /// In en, this message translates to:
  /// **'Build a search to save it as a smart view'**
  String get buildSearchToSave;

  /// No description provided for @saveAsSmartView.
  ///
  /// In en, this message translates to:
  /// **'Save as smart view'**
  String get saveAsSmartView;

  /// No description provided for @excludingThing.
  ///
  /// In en, this message translates to:
  /// **'Excluding {token}'**
  String excludingThing(String token);

  /// No description provided for @matchThing.
  ///
  /// In en, this message translates to:
  /// **'Match {token}'**
  String matchThing(String token);

  /// No description provided for @excludeInstead.
  ///
  /// In en, this message translates to:
  /// **'Exclude instead'**
  String get excludeInstead;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @mdBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get mdBold;

  /// No description provided for @mdItalic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get mdItalic;

  /// No description provided for @mdStrike.
  ///
  /// In en, this message translates to:
  /// **'Strikethrough'**
  String get mdStrike;

  /// No description provided for @mdInlineCode.
  ///
  /// In en, this message translates to:
  /// **'Inline code'**
  String get mdInlineCode;

  /// No description provided for @mdCodeBlock.
  ///
  /// In en, this message translates to:
  /// **'Code block'**
  String get mdCodeBlock;

  /// No description provided for @mdBullets.
  ///
  /// In en, this message translates to:
  /// **'Bulleted list'**
  String get mdBullets;

  /// No description provided for @mdTask.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get mdTask;

  /// No description provided for @mdNumbered.
  ///
  /// In en, this message translates to:
  /// **'Numbered list'**
  String get mdNumbered;

  /// No description provided for @mdQuote.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get mdQuote;

  /// No description provided for @mdLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get mdLink;

  /// No description provided for @mdTextColor.
  ///
  /// In en, this message translates to:
  /// **'Text color'**
  String get mdTextColor;

  /// No description provided for @mdTextBackground.
  ///
  /// In en, this message translates to:
  /// **'Background color'**
  String get mdTextBackground;

  /// No description provided for @mdNoColor.
  ///
  /// In en, this message translates to:
  /// **'No color'**
  String get mdNoColor;

  /// No description provided for @mdHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading {level}'**
  String mdHeading(int level);

  /// No description provided for @addReminder.
  ///
  /// In en, this message translates to:
  /// **'Add reminder'**
  String get addReminder;

  /// No description provided for @unarchiveNote.
  ///
  /// In en, this message translates to:
  /// **'Unarchive note'**
  String get unarchiveNote;

  /// No description provided for @archiveNote.
  ///
  /// In en, this message translates to:
  /// **'Archive note'**
  String get archiveNote;

  /// No description provided for @moreNoteOptions.
  ///
  /// In en, this message translates to:
  /// **'More note options'**
  String get moreNoteOptions;

  /// No description provided for @aiEdit.
  ///
  /// In en, this message translates to:
  /// **'AI edit'**
  String get aiEdit;

  /// No description provided for @moveToCollection.
  ///
  /// In en, this message translates to:
  /// **'Move to collection'**
  String get moveToCollection;

  /// No description provided for @moveToWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Move to workspace'**
  String get moveToWorkspace;

  /// No description provided for @moveToTrashCap.
  ///
  /// In en, this message translates to:
  /// **'Move to Trash'**
  String get moveToTrashCap;

  /// No description provided for @onlyOwnerCanDelete.
  ///
  /// In en, this message translates to:
  /// **'Only the owner can delete'**
  String get onlyOwnerCanDelete;

  /// No description provided for @copyOf.
  ///
  /// In en, this message translates to:
  /// **'{name} copy'**
  String copyOf(String name);

  /// No description provided for @duplicateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not duplicate workspace. Check your connection and try again.'**
  String get duplicateFailed;

  /// No description provided for @include.
  ///
  /// In en, this message translates to:
  /// **'Include'**
  String get include;

  /// No description provided for @structureOnly.
  ///
  /// In en, this message translates to:
  /// **'Structure only'**
  String get structureOnly;

  /// No description provided for @structureOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Collections, layouts, columns, labels, smart views and templates.'**
  String get structureOnlyHint;

  /// No description provided for @structureAndNotes.
  ///
  /// In en, this message translates to:
  /// **'Structure and notes'**
  String get structureAndNotes;

  /// No description provided for @structureAndNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Also includes archived notes and attachments.'**
  String get structureAndNotesHint;

  /// No description provided for @copyReminders.
  ///
  /// In en, this message translates to:
  /// **'Copy reminders'**
  String get copyReminders;

  /// No description provided for @copyRemindersHint.
  ///
  /// In en, this message translates to:
  /// **'Keep scheduled reminders in the copied notes.'**
  String get copyRemindersHint;

  /// No description provided for @duplicateFootnote.
  ///
  /// In en, this message translates to:
  /// **'You own the copy. Sharing, trash and version history stay in the original workspace.'**
  String get duplicateFootnote;

  /// No description provided for @duplicating.
  ///
  /// In en, this message translates to:
  /// **'Duplicating…'**
  String get duplicating;

  /// No description provided for @editColumns.
  ///
  /// In en, this message translates to:
  /// **'Edit columns'**
  String get editColumns;

  /// No description provided for @addColumn.
  ///
  /// In en, this message translates to:
  /// **'Add column'**
  String get addColumn;

  /// No description provided for @showAsDropColumn.
  ///
  /// In en, this message translates to:
  /// **'Show as a board drop column'**
  String get showAsDropColumn;

  /// No description provided for @nameAColumn.
  ///
  /// In en, this message translates to:
  /// **'Name a column'**
  String get nameAColumn;

  /// No description provided for @columnExists.
  ///
  /// In en, this message translates to:
  /// **'That column already exists'**
  String get columnExists;

  /// No description provided for @editColumn.
  ///
  /// In en, this message translates to:
  /// **'Edit column'**
  String get editColumn;

  /// No description provided for @switchWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Switch workspace'**
  String get switchWorkspace;

  /// No description provided for @newWorkspace.
  ///
  /// In en, this message translates to:
  /// **'New workspace'**
  String get newWorkspace;

  /// No description provided for @workspaceSettings.
  ///
  /// In en, this message translates to:
  /// **'Workspace settings'**
  String get workspaceSettings;

  /// No description provided for @workspaceName.
  ///
  /// In en, this message translates to:
  /// **'Workspace name'**
  String get workspaceName;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @peopleCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String peopleCount(int count);

  /// No description provided for @noteUnarchived.
  ///
  /// In en, this message translates to:
  /// **'Note unarchived'**
  String get noteUnarchived;

  /// No description provided for @noteArchived.
  ///
  /// In en, this message translates to:
  /// **'Note archived'**
  String get noteArchived;

  /// No description provided for @noteMovedToTrash.
  ///
  /// In en, this message translates to:
  /// **'Note moved to Trash'**
  String get noteMovedToTrash;

  /// No description provided for @nothingToCopy.
  ///
  /// In en, this message translates to:
  /// **'Nothing to copy'**
  String get nothingToCopy;

  /// No description provided for @notesCopied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Note copied} other{{count} notes copied}}'**
  String notesCopied(int count);

  /// No description provided for @labelsDroppedOnMove.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 label was removed when moving the note} other{{count} labels were removed when moving the note}}'**
  String labelsDroppedOnMove(int count);

  /// No description provided for @rewriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t rewrite the note. {reason}'**
  String rewriteFailed(String reason);

  /// No description provided for @taskComplete.
  ///
  /// In en, this message translates to:
  /// **'{task} complete'**
  String taskComplete(String task);

  /// No description provided for @aiTooSlow.
  ///
  /// In en, this message translates to:
  /// **'the AI took too long to answer'**
  String get aiTooSlow;

  /// No description provided for @serverNotReached.
  ///
  /// In en, this message translates to:
  /// **'the server could not be reached'**
  String get serverNotReached;

  /// No description provided for @filesLimited.
  ///
  /// In en, this message translates to:
  /// **'Files are limited to {mb} MB'**
  String filesLimited(int mb);

  /// No description provided for @allIcons.
  ///
  /// In en, this message translates to:
  /// **'All icons'**
  String get allIcons;

  /// No description provided for @chooseIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose an icon'**
  String get chooseIcon;

  /// No description provided for @iconsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} icons'**
  String iconsCount(int count);

  /// No description provided for @searchIcons.
  ///
  /// In en, this message translates to:
  /// **'Search icons'**
  String get searchIcons;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @noIconsMatch.
  ///
  /// In en, this message translates to:
  /// **'No icons match \"{query}\"'**
  String noIconsMatch(String query);

  /// No description provided for @addToNote.
  ///
  /// In en, this message translates to:
  /// **'Add to note'**
  String get addToNote;

  /// No description provided for @plusMore.
  ///
  /// In en, this message translates to:
  /// **'+ {count} more'**
  String plusMore(int count);

  /// No description provided for @plusFiles.
  ///
  /// In en, this message translates to:
  /// **'+{count} files'**
  String plusFiles(int count);

  /// No description provided for @sharedWithNames.
  ///
  /// In en, this message translates to:
  /// **'Shared with {names}'**
  String sharedWithNames(String names);

  /// No description provided for @imagesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 image} other{{count} images}}'**
  String imagesCount(int count);

  /// No description provided for @fileWord.
  ///
  /// In en, this message translates to:
  /// **'file'**
  String get fileWord;

  /// No description provided for @imageWord.
  ///
  /// In en, this message translates to:
  /// **'image'**
  String get imageWord;

  /// No description provided for @tasksDone.
  ///
  /// In en, this message translates to:
  /// **'{total, plural, =1{{done} of 1 task done} other{{done} of {total} tasks done}}'**
  String tasksDone(int done, int total);

  /// No description provided for @imageCopied.
  ///
  /// In en, this message translates to:
  /// **'Image copied'**
  String get imageCopied;

  /// No description provided for @imageCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy the image'**
  String get imageCopyFailed;

  /// No description provided for @viewThing.
  ///
  /// In en, this message translates to:
  /// **'View {name}'**
  String viewThing(String name);

  /// No description provided for @copyImage.
  ///
  /// In en, this message translates to:
  /// **'Copy image'**
  String get copyImage;

  /// No description provided for @downloadImage.
  ///
  /// In en, this message translates to:
  /// **'Download image'**
  String get downloadImage;

  /// No description provided for @removeImage.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get removeImage;

  /// No description provided for @uploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading… {size}'**
  String uploading(String size);

  /// No description provided for @removeFile.
  ///
  /// In en, this message translates to:
  /// **'Remove file'**
  String get removeFile;

  /// No description provided for @addColumnsToBuild.
  ///
  /// In en, this message translates to:
  /// **'Add columns to build a board\nfor this workspace'**
  String get addColumnsToBuild;

  /// No description provided for @addAColumn.
  ///
  /// In en, this message translates to:
  /// **'Add a column'**
  String get addAColumn;

  /// No description provided for @countToday.
  ///
  /// In en, this message translates to:
  /// **'{count} today'**
  String countToday(int count);

  /// No description provided for @takeOneOff.
  ///
  /// In en, this message translates to:
  /// **'Take one off today'**
  String get takeOneOff;

  /// No description provided for @addOne.
  ///
  /// In en, this message translates to:
  /// **'Add one'**
  String get addOne;

  /// No description provided for @dayStreak.
  ///
  /// In en, this message translates to:
  /// **'day streak'**
  String get dayStreak;

  /// No description provided for @daysThisMonth.
  ///
  /// In en, this message translates to:
  /// **'days this month'**
  String get daysThisMonth;

  /// No description provided for @doneToday.
  ///
  /// In en, this message translates to:
  /// **'Done today'**
  String get doneToday;

  /// No description provided for @markTodayDone.
  ///
  /// In en, this message translates to:
  /// **'Mark today done'**
  String get markTodayDone;

  /// No description provided for @remindAboutItem.
  ///
  /// In en, this message translates to:
  /// **'Remind me about this item'**
  String get remindAboutItem;

  /// No description provided for @removeItem.
  ///
  /// In en, this message translates to:
  /// **'Remove item'**
  String get removeItem;

  /// No description provided for @listItem.
  ///
  /// In en, this message translates to:
  /// **'List item'**
  String get listItem;

  /// No description provided for @closeKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Close keyboard'**
  String get closeKeyboard;

  /// No description provided for @checkedItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 checked item} other{{count} checked items}}'**
  String checkedItems(int count);

  /// No description provided for @clearChecked.
  ///
  /// In en, this message translates to:
  /// **'Clear checked'**
  String get clearChecked;

  /// No description provided for @widgetStep1.
  ///
  /// In en, this message translates to:
  /// **'Touch and hold an empty area of your Home Screen.'**
  String get widgetStep1;

  /// No description provided for @widgetStep2.
  ///
  /// In en, this message translates to:
  /// **'Tap the + button in the corner.'**
  String get widgetStep2;

  /// No description provided for @widgetStep3.
  ///
  /// In en, this message translates to:
  /// **'Search for Skippy and pick a widget size.'**
  String get widgetStep3;

  /// No description provided for @addSkippyWidget.
  ///
  /// In en, this message translates to:
  /// **'Add a Skippy widget'**
  String get addSkippyWidget;

  /// No description provided for @widgetChooseNote.
  ///
  /// In en, this message translates to:
  /// **'Touch and hold the new widget, tap Edit Widget, then choose \"{title}\".'**
  String widgetChooseNote(String title);

  /// No description provided for @widgetTickItems.
  ///
  /// In en, this message translates to:
  /// **'Checklist items can be ticked straight from the widget.'**
  String get widgetTickItems;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @closeImage.
  ///
  /// In en, this message translates to:
  /// **'Close image'**
  String get closeImage;

  /// No description provided for @imageOf.
  ///
  /// In en, this message translates to:
  /// **'Image {index} of {total}'**
  String imageOf(int index, int total);

  /// No description provided for @previousImage.
  ///
  /// In en, this message translates to:
  /// **'Previous image'**
  String get previousImage;

  /// No description provided for @nextImage.
  ///
  /// In en, this message translates to:
  /// **'Next image'**
  String get nextImage;

  /// No description provided for @recordingUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Audio recording isn\'t supported on this device.'**
  String get recordingUnsupported;

  /// No description provided for @microphoneFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t access the microphone. Check your microphone permissions and try again.'**
  String get microphoneFailed;

  /// No description provided for @recording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get recording;

  /// No description provided for @waitingMicrophone.
  ///
  /// In en, this message translates to:
  /// **'Waiting for microphone…'**
  String get waitingMicrophone;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get saving;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @copyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get copyCode;

  /// No description provided for @codeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get codeCopied;

  /// No description provided for @duplicatedAs.
  ///
  /// In en, this message translates to:
  /// **'Duplicated as “{title}”'**
  String duplicatedAs(String title);

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @cardSemantics.
  ///
  /// In en, this message translates to:
  /// **'{action, select, pick{Select} unpick{Deselect} other{Open}} {title}'**
  String cardSemantics(String action, String title);

  /// No description provided for @untitledNoteLower.
  ///
  /// In en, this message translates to:
  /// **'untitled note'**
  String get untitledNoteLower;

  /// No description provided for @unpinNote.
  ///
  /// In en, this message translates to:
  /// **'Unpin note'**
  String get unpinNote;

  /// No description provided for @pinNote.
  ///
  /// In en, this message translates to:
  /// **'Pin note'**
  String get pinNote;

  /// No description provided for @deselectNote.
  ///
  /// In en, this message translates to:
  /// **'Deselect note'**
  String get deselectNote;

  /// No description provided for @selectNote.
  ///
  /// In en, this message translates to:
  /// **'Select note'**
  String get selectNote;

  /// No description provided for @aiEditingNote.
  ///
  /// In en, this message translates to:
  /// **'AI editing note'**
  String get aiEditingNote;

  /// No description provided for @column.
  ///
  /// In en, this message translates to:
  /// **'Column'**
  String get column;

  /// No description provided for @moveTo.
  ///
  /// In en, this message translates to:
  /// **'Move to'**
  String get moveTo;

  /// No description provided for @drawingFull.
  ///
  /// In en, this message translates to:
  /// **'This drawing is full. Start another note.'**
  String get drawingFull;

  /// No description provided for @penSize.
  ///
  /// In en, this message translates to:
  /// **'Pen size {size}'**
  String penSize(int size);

  /// No description provided for @eraser.
  ///
  /// In en, this message translates to:
  /// **'Eraser'**
  String get eraser;

  /// No description provided for @ink.
  ///
  /// In en, this message translates to:
  /// **'Ink'**
  String get ink;

  /// No description provided for @pastedImageUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the pasted image'**
  String get pastedImageUnreadable;

  /// No description provided for @stopSummarizing.
  ///
  /// In en, this message translates to:
  /// **'Stop summarizing'**
  String get stopSummarizing;

  /// No description provided for @summarizePage.
  ///
  /// In en, this message translates to:
  /// **'Summarize page'**
  String get summarizePage;

  /// No description provided for @openLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get openLink;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @chooseFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose from library'**
  String get chooseFromLibrary;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chooseFromGallery;

  /// No description provided for @noNotesToLink.
  ///
  /// In en, this message translates to:
  /// **'No notes to link to'**
  String get noNotesToLink;

  /// No description provided for @noNotesMatch.
  ///
  /// In en, this message translates to:
  /// **'No notes match \"{query}\"'**
  String noNotesMatch(String query);

  /// No description provided for @links.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get links;

  /// No description provided for @linkedFrom.
  ///
  /// In en, this message translates to:
  /// **'Linked from'**
  String get linkedFrom;

  /// No description provided for @audioPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get audioPlay;

  /// No description provided for @audioPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get audioPause;

  /// No description provided for @playbackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get playbackSpeed;

  /// No description provided for @audioPosition.
  ///
  /// In en, this message translates to:
  /// **'Audio playback position'**
  String get audioPosition;

  /// No description provided for @secondsOf.
  ///
  /// In en, this message translates to:
  /// **'{position} of {duration} seconds'**
  String secondsOf(int position, int duration);

  /// No description provided for @audioLoading.
  ///
  /// In en, this message translates to:
  /// **'Audio is loading'**
  String get audioLoading;

  /// No description provided for @transcribing.
  ///
  /// In en, this message translates to:
  /// **'Transcribing…'**
  String get transcribing;

  /// No description provided for @transcribeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t transcribe this recording'**
  String get transcribeFailed;

  /// No description provided for @summarizingLink.
  ///
  /// In en, this message translates to:
  /// **'Summarizing link'**
  String get summarizingLink;

  /// No description provided for @summarizingLinkEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Summarizing link…'**
  String get summarizingLinkEllipsis;

  /// No description provided for @moveNotesToColumn.
  ///
  /// In en, this message translates to:
  /// **'Move {count} notes to column'**
  String moveNotesToColumn(int count);

  /// No description provided for @playbackUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Playback is not supported on this platform yet. The recording is saved and plays on the phone, macOS and web apps.'**
  String get playbackUnsupported;

  /// No description provided for @audioFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t play this recording. This device may not support its format.'**
  String get audioFailed;

  /// No description provided for @skippyLogo.
  ///
  /// In en, this message translates to:
  /// **'Skippy logo'**
  String get skippyLogo;

  /// No description provided for @allDone.
  ///
  /// In en, this message translates to:
  /// **'All done'**
  String get allDone;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again in a moment.'**
  String get somethingWentWrong;

  /// No description provided for @netTimeout.
  ///
  /// In en, this message translates to:
  /// **'{host} did not respond in time. It may be starting up, or unreachable from this network.'**
  String netTimeout(String host);

  /// No description provided for @netLookup.
  ///
  /// In en, this message translates to:
  /// **'Can\'t find {host}. Check the address for typos, and that this device can resolve it.'**
  String netLookup(String host);

  /// No description provided for @netRefused.
  ///
  /// In en, this message translates to:
  /// **'Nothing is answering at {host}. Check the port, and that the server is running.'**
  String netRefused(String host);

  /// No description provided for @netTls.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open a secure connection to {host}. Its HTTPS certificate was rejected — a self-signed one has to be trusted on this device first.'**
  String netTls(String host);

  /// No description provided for @netUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach {host}. Check this device\'s connection, and that the server is reachable from it.'**
  String netUnreachable(String host);

  /// No description provided for @netBrowser.
  ///
  /// In en, this message translates to:
  /// **'The browser couldn\'t reach {host}. It may be offline, using an untrusted certificate, or refusing this origin.'**
  String netBrowser(String host);

  /// No description provided for @netBadAddress.
  ///
  /// In en, this message translates to:
  /// **'That server address is not valid. It has to start with http:// or https://.'**
  String get netBadAddress;

  /// No description provided for @netGeneric.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach {host}. Check the server address and this device\'s connection.'**
  String netGeneric(String host);

  /// No description provided for @theServer.
  ///
  /// In en, this message translates to:
  /// **'the server'**
  String get theServer;

  /// No description provided for @http400.
  ///
  /// In en, this message translates to:
  /// **'The server rejected the request (400).'**
  String get http400;

  /// No description provided for @http401.
  ///
  /// In en, this message translates to:
  /// **'Not signed in, or the session has expired (401).'**
  String get http401;

  /// No description provided for @http403.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have access to that (403).'**
  String get http403;

  /// No description provided for @httpNotSkippy.
  ///
  /// In en, this message translates to:
  /// **'That address didn\'t answer like a Skippy server ({code}). Check the server URL.'**
  String httpNotSkippy(int code);

  /// No description provided for @http408.
  ///
  /// In en, this message translates to:
  /// **'The server gave up waiting for the request (408).'**
  String get http408;

  /// No description provided for @http409.
  ///
  /// In en, this message translates to:
  /// **'That conflicts with something already saved (409).'**
  String get http409;

  /// No description provided for @http413.
  ///
  /// In en, this message translates to:
  /// **'That is larger than this server accepts (413).'**
  String get http413;

  /// No description provided for @http429.
  ///
  /// In en, this message translates to:
  /// **'Too many requests — wait a moment and try again (429).'**
  String get http429;

  /// No description provided for @httpUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The server is unavailable right now ({code}). It may be restarting, or behind a proxy that cannot reach it.'**
  String httpUnavailable(int code);

  /// No description provided for @httpServerError.
  ///
  /// In en, this message translates to:
  /// **'The server ran into an error ({code}).'**
  String httpServerError(int code);

  /// No description provided for @httpRefused.
  ///
  /// In en, this message translates to:
  /// **'The server refused the request ({code}).'**
  String httpRefused(int code);

  /// No description provided for @chatSignIn.
  ///
  /// In en, this message translates to:
  /// **'sign in to use chat'**
  String get chatSignIn;

  /// No description provided for @connectionLost.
  ///
  /// In en, this message translates to:
  /// **'connection lost'**
  String get connectionLost;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'unknown error'**
  String get unknownError;

  /// No description provided for @wrongCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password'**
  String get wrongCredentials;

  /// No description provided for @emailTaken.
  ///
  /// In en, this message translates to:
  /// **'That email is already registered'**
  String get emailTaken;

  /// No description provided for @signInExpired.
  ///
  /// In en, this message translates to:
  /// **'This sign-in expired. Try again.'**
  String get signInExpired;

  /// No description provided for @signInUnfinished.
  ///
  /// In en, this message translates to:
  /// **'sign-in did not finish'**
  String get signInUnfinished;

  /// No description provided for @changeRejected.
  ///
  /// In en, this message translates to:
  /// **'Change was rejected'**
  String get changeRejected;

  /// No description provided for @chooseWorkspaceToRestore.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one workspace to restore'**
  String get chooseWorkspaceToRestore;

  /// No description provided for @connectBeforeRestore.
  ///
  /// In en, this message translates to:
  /// **'Connect to the server before restoring a backup'**
  String get connectBeforeRestore;

  /// No description provided for @connectBeforeImport.
  ///
  /// In en, this message translates to:
  /// **'Connect to the server before importing'**
  String get connectBeforeImport;

  /// No description provided for @connectForDemo.
  ///
  /// In en, this message translates to:
  /// **'Connect to the server to add the demo'**
  String get connectForDemo;

  /// No description provided for @connectBeforeDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Connect and finish syncing before duplicating a workspace'**
  String get connectBeforeDuplicate;

  /// No description provided for @restoreIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Restore could not be completed'**
  String get restoreIncomplete;

  /// No description provided for @importIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Import could not be completed'**
  String get importIncomplete;

  /// No description provided for @unknownPlace.
  ///
  /// In en, this message translates to:
  /// **'Unknown place'**
  String get unknownPlace;

  /// No description provided for @inOneHour.
  ///
  /// In en, this message translates to:
  /// **'In 1 hour'**
  String get inOneHour;

  /// No description provided for @sharedTextNote.
  ///
  /// In en, this message translates to:
  /// **'Created a note from shared text'**
  String get sharedTextNote;

  /// No description provided for @sharedFilesNote.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Created a note from shared file} other{Created a note from shared files}}'**
  String sharedFilesNote(int count);

  /// No description provided for @saveFile.
  ///
  /// In en, this message translates to:
  /// **'Save {name}'**
  String saveFile(String name);

  /// No description provided for @remindersChannelHint.
  ///
  /// In en, this message translates to:
  /// **'Note reminders scheduled on this device'**
  String get remindersChannelHint;

  /// No description provided for @savedPlace.
  ///
  /// In en, this message translates to:
  /// **'saved place'**
  String get savedPlace;

  /// No description provided for @arrivedAt.
  ///
  /// In en, this message translates to:
  /// **'Arrived at {place}'**
  String arrivedAt(String place);

  /// No description provided for @leftPlace.
  ///
  /// In en, this message translates to:
  /// **'Left {place}'**
  String leftPlace(String place);

  /// No description provided for @reminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get reminder;

  /// No description provided for @locationReminders.
  ///
  /// In en, this message translates to:
  /// **'Location reminders'**
  String get locationReminders;

  /// No description provided for @locationRemindersHint.
  ///
  /// In en, this message translates to:
  /// **'Note reminders triggered at saved places'**
  String get locationRemindersHint;

  /// No description provided for @locationGrantsNeeded.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications and “all the time” location access so this reminder can fire while Skippy is closed.'**
  String get locationGrantsNeeded;

  /// No description provided for @openSystemSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get openSystemSettings;

  /// No description provided for @keepTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The export must be a zip under 512 MB'**
  String get keepTooLarge;

  /// No description provided for @notAZip.
  ///
  /// In en, this message translates to:
  /// **'This file is not a readable zip'**
  String get notAZip;

  /// No description provided for @keepUnpackedTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The unpacked export is larger than 512 MB'**
  String get keepUnpackedTooLarge;

  /// No description provided for @keepTooManyNotes.
  ///
  /// In en, this message translates to:
  /// **'The export has more than 10,000 notes'**
  String get keepTooManyNotes;

  /// No description provided for @keepNoNotes.
  ///
  /// In en, this message translates to:
  /// **'No Google Keep notes were found in this zip'**
  String get keepNoNotes;

  /// No description provided for @backupTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Backup must be a non-empty zip under 512 MB'**
  String get backupTooLarge;

  /// No description provided for @backupUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This file is not a readable Skippy backup'**
  String get backupUnreadable;

  /// No description provided for @backupUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported Skippy backup version'**
  String get backupUnsupported;

  /// No description provided for @myNotes.
  ///
  /// In en, this message translates to:
  /// **'My notes'**
  String get myNotes;

  /// No description provided for @plainText.
  ///
  /// In en, this message translates to:
  /// **'Plain text'**
  String get plainText;

  /// No description provided for @rewriteTaskName.
  ///
  /// In en, this message translates to:
  /// **'{id, select, concise{Make concise} grammar{Fix grammar} other{{id}}}'**
  String rewriteTaskName(String id);

  /// No description provided for @starterWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Skippy'**
  String get starterWelcomeTitle;

  /// No description provided for @starterChecklistTitle.
  ///
  /// In en, this message translates to:
  /// **'Try a checklist'**
  String get starterChecklistTitle;

  /// No description provided for @starterGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Ways to organize'**
  String get starterGuideTitle;

  /// No description provided for @starterWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'These notes will get you started. Change or delete them whenever you like.\n\n- {checklist} shows how tasks and subtasks work.\n- {guide} explains collections, boards, labels, and smart views.\n\n**Things to try**\n\n- Type `[[` in a note to link to another one.\n- Keep writing offline. Your edits sync when you reconnect.\n- Share a note, or invite someone to a workspace, to work on it together.'**
  String starterWelcomeBody(String checklist, String guide);

  /// No description provided for @starterGuideBody.
  ///
  /// In en, this message translates to:
  /// **'**Collections** keep related notes together. Each one has its own layout.\n\n**Boards** are a collection layout. Drag notes between columns.\n\n**Labels** cut across collections. Everyone in a workspace shares them.\n\n**Smart views** save a search, so it stays one click away.'**
  String get starterGuideBody;

  /// No description provided for @starterItemTick.
  ///
  /// In en, this message translates to:
  /// **'Tick this box'**
  String get starterItemTick;

  /// No description provided for @starterItemPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan a weekend away'**
  String get starterItemPlan;

  /// No description provided for @starterItemTrain.
  ///
  /// In en, this message translates to:
  /// **'Book the train'**
  String get starterItemTrain;

  /// No description provided for @starterItemStay.
  ///
  /// In en, this message translates to:
  /// **'Find somewhere to stay'**
  String get starterItemStay;

  /// No description provided for @dragToReorder.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder'**
  String get dragToReorder;

  /// No description provided for @suggestions.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get suggestions;

  /// No description provided for @checkOff.
  ///
  /// In en, this message translates to:
  /// **'Check off'**
  String get checkOff;

  /// No description provided for @formatting.
  ///
  /// In en, this message translates to:
  /// **'Formatting'**
  String get formatting;

  /// No description provided for @trackerCount.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get trackerCount;

  /// No description provided for @trackerHabit.
  ///
  /// In en, this message translates to:
  /// **'Habit'**
  String get trackerHabit;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @recordHint.
  ///
  /// In en, this message translates to:
  /// **'Speak, then press Stop to save the recording as a note.'**
  String get recordHint;

  /// No description provided for @noteRestored.
  ///
  /// In en, this message translates to:
  /// **'Note restored'**
  String get noteRestored;

  /// No description provided for @restoreTo.
  ///
  /// In en, this message translates to:
  /// **'Restore to…'**
  String get restoreTo;

  /// No description provided for @restoreHint.
  ///
  /// In en, this message translates to:
  /// **'Back to its collection'**
  String get restoreHint;

  /// No description provided for @cannotBeUndone.
  ///
  /// In en, this message translates to:
  /// **'Cannot be undone'**
  String get cannotBeUndone;

  /// No description provided for @deleteForeverTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete forever?'**
  String get deleteForeverTitle;

  /// No description provided for @deleteForeverBody.
  ///
  /// In en, this message translates to:
  /// **'This note and its files will be permanently deleted.'**
  String get deleteForeverBody;

  /// No description provided for @working.
  ///
  /// In en, this message translates to:
  /// **'Working…'**
  String get working;

  /// No description provided for @markNotDone.
  ///
  /// In en, this message translates to:
  /// **'Mark not done'**
  String get markNotDone;

  /// No description provided for @newListItem.
  ///
  /// In en, this message translates to:
  /// **'New list item'**
  String get newListItem;

  /// No description provided for @findOrCreateLabel.
  ///
  /// In en, this message translates to:
  /// **'Find or create a label'**
  String get findOrCreateLabel;

  /// No description provided for @typeToCreateLabel.
  ///
  /// In en, this message translates to:
  /// **'Type a name to create a label'**
  String get typeToCreateLabel;

  /// No description provided for @copyCodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy the code'**
  String get copyCodeFailed;

  /// No description provided for @copyNoteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy the note'**
  String get copyNoteFailed;

  /// No description provided for @llmChatMay.
  ///
  /// In en, this message translates to:
  /// **'Chat may'**
  String get llmChatMay;

  /// No description provided for @keepImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t import from Google Keep'**
  String get keepImportFailed;

  /// No description provided for @savedServers.
  ///
  /// In en, this message translates to:
  /// **'Saved servers'**
  String get savedServers;

  /// No description provided for @serverUseThis.
  ///
  /// In en, this message translates to:
  /// **'Use {url}'**
  String serverUseThis(String url);

  /// No description provided for @serverChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking'**
  String get serverChecking;

  /// No description provided for @serverAddAnyway.
  ///
  /// In en, this message translates to:
  /// **'Add anyway'**
  String get serverAddAnyway;

  /// No description provided for @serverUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an address like https://notes.example.com'**
  String get serverUrlInvalid;

  /// No description provided for @serverSigningInTo.
  ///
  /// In en, this message translates to:
  /// **'Signing in to'**
  String get serverSigningInTo;

  /// No description provided for @serverChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get serverChange;

  /// No description provided for @serverCantReach.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach {host}'**
  String serverCantReach(String host);

  /// No description provided for @serverCantReachHint.
  ///
  /// In en, this message translates to:
  /// **'It may be down, or you may be offline.'**
  String get serverCantReachHint;

  /// No description provided for @serverChangeServer.
  ///
  /// In en, this message translates to:
  /// **'Change server'**
  String get serverChangeServer;

  /// No description provided for @serverStepTitle.
  ///
  /// In en, this message translates to:
  /// **'Where are your notes?'**
  String get serverStepTitle;

  /// No description provided for @serverAddLabel.
  ///
  /// In en, this message translates to:
  /// **'Add a server'**
  String get serverAddLabel;

  /// No description provided for @serverAddressHint.
  ///
  /// In en, this message translates to:
  /// **'http:// or https://, the domain, and the port if there is one.'**
  String get serverAddressHint;

  /// No description provided for @serverFound.
  ///
  /// In en, this message translates to:
  /// **'Found Skippy at {host}'**
  String serverFound(String host);

  /// No description provided for @serverNoSkippy.
  ///
  /// In en, this message translates to:
  /// **'No Skippy server answers there.'**
  String get serverNoSkippy;

  /// No description provided for @serverClosed.
  ///
  /// In en, this message translates to:
  /// **'This page can\'t check {host}. Open it to sign in there.'**
  String serverClosed(String host);

  /// No description provided for @serverOpen.
  ///
  /// In en, this message translates to:
  /// **'Open {host}'**
  String serverOpen(String host);

  /// No description provided for @placeholderName.
  ///
  /// In en, this message translates to:
  /// **'Jane Doe'**
  String get placeholderName;

  /// No description provided for @placeholderEmail.
  ///
  /// In en, this message translates to:
  /// **'name@example.com'**
  String get placeholderEmail;

  /// No description provided for @placeholderPassword.
  ///
  /// In en, this message translates to:
  /// **'Your password'**
  String get placeholderPassword;

  /// No description provided for @placeholderNewPassword.
  ///
  /// In en, this message translates to:
  /// **'At least 6 characters'**
  String get placeholderNewPassword;

  /// No description provided for @placeholderConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Repeat the password'**
  String get placeholderConfirmPassword;

  /// No description provided for @serverUseThisServer.
  ///
  /// In en, this message translates to:
  /// **'Use this server'**
  String get serverUseThisServer;

  /// No description provided for @resetExpired.
  ///
  /// In en, this message translates to:
  /// **'This link has expired'**
  String get resetExpired;

  /// No description provided for @resetExpiredHint.
  ///
  /// In en, this message translates to:
  /// **'Reset links work once and expire after an hour. Ask for a new one from the sign-in page.'**
  String get resetExpiredHint;

  /// No description provided for @chatSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get chatSources;

  /// No description provided for @chatStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get chatStopped;

  /// No description provided for @chatThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get chatThinking;

  /// No description provided for @chatMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get chatMessage;

  /// No description provided for @chatConversation.
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get chatConversation;

  /// No description provided for @chatNoSearch.
  ///
  /// In en, this message translates to:
  /// **'Chat requires semantic search, which is not configured for this workspace.'**
  String get chatNoSearch;

  /// No description provided for @chatOffOwner.
  ///
  /// In en, this message translates to:
  /// **'AI chat is turned off in this workspace.'**
  String get chatOffOwner;

  /// No description provided for @chatOffMember.
  ///
  /// In en, this message translates to:
  /// **'The owner of this workspace has turned AI chat off.'**
  String get chatOffMember;

  /// No description provided for @chatNoProviderOwner.
  ///
  /// In en, this message translates to:
  /// **'Connect an AI provider to chat with your notes.'**
  String get chatNoProviderOwner;

  /// No description provided for @chatNoProviderMember.
  ///
  /// In en, this message translates to:
  /// **'This workspace\'s owner hasn\'t connected an AI provider yet.'**
  String get chatNoProviderMember;

  /// No description provided for @chatSetUpAi.
  ///
  /// In en, this message translates to:
  /// **'Set up AI'**
  String get chatSetUpAi;

  /// No description provided for @itemDonePrefix.
  ///
  /// In en, this message translates to:
  /// **'Done:'**
  String get itemDonePrefix;

  /// No description provided for @itemToDoPrefix.
  ///
  /// In en, this message translates to:
  /// **'To do:'**
  String get itemToDoPrefix;

  /// No description provided for @historyChanges.
  ///
  /// In en, this message translates to:
  /// **'Changes'**
  String get historyChanges;

  /// No description provided for @historyFullVersion.
  ///
  /// In en, this message translates to:
  /// **'Full version'**
  String get historyFullVersion;

  /// No description provided for @historyNoTextChanges.
  ///
  /// In en, this message translates to:
  /// **'No text changes'**
  String get historyNoTextChanges;

  /// No description provided for @historyUnchangedLines.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unchanged line} other{{count} unchanged lines}}'**
  String historyUnchangedLines(int count);

  /// No description provided for @historyLineAdded.
  ///
  /// In en, this message translates to:
  /// **'Added:'**
  String get historyLineAdded;

  /// No description provided for @historyLineRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed:'**
  String get historyLineRemoved;

  /// No description provided for @chatReads.
  ///
  /// In en, this message translates to:
  /// **'Reads: {place}'**
  String chatReads(String place);

  /// No description provided for @chatReadsHint.
  ///
  /// In en, this message translates to:
  /// **'Choose which notes chat can read'**
  String get chatReadsHint;

  /// No description provided for @chatReadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notes chat can read'**
  String get chatReadsTitle;

  /// No description provided for @chatThisCollection.
  ///
  /// In en, this message translates to:
  /// **'This collection'**
  String get chatThisCollection;

  /// No description provided for @chatThisWorkspace.
  ///
  /// In en, this message translates to:
  /// **'This workspace'**
  String get chatThisWorkspace;

  /// No description provided for @chatAllWorkspacesHint.
  ///
  /// In en, this message translates to:
  /// **'And notes shared with you'**
  String get chatAllWorkspacesHint;

  /// No description provided for @chatNotRead.
  ///
  /// In en, this message translates to:
  /// **'Not read, AI chat is off: {names}'**
  String chatNotRead(String names);

  /// No description provided for @chatNewNotesIn.
  ///
  /// In en, this message translates to:
  /// **'New notes go to {place}'**
  String chatNewNotesIn(String place);

  /// No description provided for @chatSearched.
  ///
  /// In en, this message translates to:
  /// **'Searched: {place}'**
  String chatSearched(String place);

  /// No description provided for @tokenAllWorkspacesHint.
  ///
  /// In en, this message translates to:
  /// **'Includes workspaces you join later'**
  String get tokenAllWorkspacesHint;

  /// No description provided for @tokenPickWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Select at least one workspace.'**
  String get tokenPickWorkspace;

  /// No description provided for @tokenWorkspaceCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 workspace} other{{count} workspaces}}'**
  String tokenWorkspaceCount(int count);

  /// No description provided for @repeatEvery.
  ///
  /// In en, this message translates to:
  /// **'{unit, select, daily{Every {count} days} weekly{Every {count} weeks} monthly{Every {count} months} other{Every {count} years}}'**
  String repeatEvery(String unit, int count);

  /// No description provided for @repeatSpan.
  ///
  /// In en, this message translates to:
  /// **'{unit, select, daily{{count, plural, =1{1 day} other{{count} days}}} weekly{{count, plural, =1{1 week} other{{count} weeks}}} monthly{{count, plural, =1{1 month} other{{count} months}}} other{{count, plural, =1{1 year} other{{count} years}}}}'**
  String repeatSpan(String unit, int count);

  /// No description provided for @repeatUnit.
  ///
  /// In en, this message translates to:
  /// **'{unit, select, daily{{count, plural, =1{day} other{days}}} weekly{{count, plural, =1{week} other{weeks}}} monthly{{count, plural, =1{month} other{months}}} other{{count, plural, =1{year} other{years}}}}'**
  String repeatUnit(String unit, int count);

  /// No description provided for @repeatAfterDone.
  ///
  /// In en, this message translates to:
  /// **'{span} after done'**
  String repeatAfterDone(String span);

  /// No description provided for @repeatCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom…'**
  String get repeatCustom;

  /// No description provided for @repeatInterval.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get repeatInterval;

  /// No description provided for @repeatStartsFrom.
  ///
  /// In en, this message translates to:
  /// **'Next one counts from'**
  String get repeatStartsFrom;

  /// No description provided for @repeatFromDate.
  ///
  /// In en, this message translates to:
  /// **'The date'**
  String get repeatFromDate;

  /// No description provided for @repeatFromDone.
  ///
  /// In en, this message translates to:
  /// **'When I\'m done'**
  String get repeatFromDone;

  /// No description provided for @repeatFromDateHint.
  ///
  /// In en, this message translates to:
  /// **'Comes back on time, finished or not.'**
  String get repeatFromDateHint;

  /// No description provided for @repeatFromDoneHint.
  ///
  /// In en, this message translates to:
  /// **'Comes back {span} after you mark it done.'**
  String repeatFromDoneHint(String span);

  /// No description provided for @intervalDecrease.
  ///
  /// In en, this message translates to:
  /// **'Shorter interval'**
  String get intervalDecrease;

  /// No description provided for @intervalIncrease.
  ///
  /// In en, this message translates to:
  /// **'Longer interval'**
  String get intervalIncrease;

  /// No description provided for @doneNextReminder.
  ///
  /// In en, this message translates to:
  /// **'Done. Next reminder: {when}'**
  String doneNextReminder(String when);

  /// No description provided for @notifyDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get notifyDone;

  /// No description provided for @notifySnoozeHour.
  ///
  /// In en, this message translates to:
  /// **'Snooze 1 hour'**
  String get notifySnoozeHour;

  /// No description provided for @allNotes.
  ///
  /// In en, this message translates to:
  /// **'All notes'**
  String get allNotes;

  /// No description provided for @inOtherCollections.
  ///
  /// In en, this message translates to:
  /// **'In other collections'**
  String get inOtherCollections;

  /// No description provided for @matchesElsewhere.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 match in other collections} other{{count} matches in other collections}}'**
  String matchesElsewhere(int count);

  /// No description provided for @showMatches.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get showMatches;

  /// No description provided for @conflictHint.
  ///
  /// In en, this message translates to:
  /// **'This note was changed in two places. Choose what to keep.'**
  String get conflictHint;

  /// No description provided for @conflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Which version do you want?'**
  String get conflictTitle;

  /// No description provided for @conflictMine.
  ///
  /// In en, this message translates to:
  /// **'Your version'**
  String get conflictMine;

  /// No description provided for @conflictTheirs.
  ///
  /// In en, this message translates to:
  /// **'The other version'**
  String get conflictTheirs;

  /// No description provided for @conflictMineHint.
  ///
  /// In en, this message translates to:
  /// **'Edited on this device'**
  String get conflictMineHint;

  /// No description provided for @conflictReview.
  ///
  /// In en, this message translates to:
  /// **'Compare and choose'**
  String get conflictReview;

  /// No description provided for @conflictKeepMine.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get conflictKeepMine;

  /// No description provided for @conflictKeepTheirs.
  ///
  /// In en, this message translates to:
  /// **'Keep the other'**
  String get conflictKeepTheirs;

  /// No description provided for @conflictKeepBoth.
  ///
  /// In en, this message translates to:
  /// **'Keep both'**
  String get conflictKeepBoth;

  /// No description provided for @conflictKeepBothHint.
  ///
  /// In en, this message translates to:
  /// **'Keeping both saves yours as a separate note.'**
  String get conflictKeepBothHint;

  /// No description provided for @conflictCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'{title} (my version)'**
  String conflictCopyTitle(String title);

  /// No description provided for @conflictUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the other version. Check your connection and try again.'**
  String get conflictUnavailable;

  /// No description provided for @noMatchesIn.
  ///
  /// In en, this message translates to:
  /// **'No matches in {collection}'**
  String noMatchesIn(String collection);

  /// No description provided for @assignee.
  ///
  /// In en, this message translates to:
  /// **'Assignee'**
  String get assignee;

  /// No description provided for @assign.
  ///
  /// In en, this message translates to:
  /// **'Assign'**
  String get assign;

  /// No description provided for @assignTo.
  ///
  /// In en, this message translates to:
  /// **'Assign to'**
  String get assignTo;

  /// No description provided for @assignedTo.
  ///
  /// In en, this message translates to:
  /// **'Assigned to {name}'**
  String assignedTo(String name);

  /// No description provided for @noAssignee.
  ///
  /// In en, this message translates to:
  /// **'No one'**
  String get noAssignee;

  /// No description provided for @templates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get templates;

  /// No description provided for @template.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get template;

  /// No description provided for @newTemplate.
  ///
  /// In en, this message translates to:
  /// **'New template'**
  String get newTemplate;

  /// No description provided for @saveAsTemplate.
  ///
  /// In en, this message translates to:
  /// **'Save as template'**
  String get saveAsTemplate;

  /// No description provided for @savedAsTemplate.
  ///
  /// In en, this message translates to:
  /// **'Saved to Templates'**
  String get savedAsTemplate;

  /// No description provided for @useTemplate.
  ///
  /// In en, this message translates to:
  /// **'Use template'**
  String get useTemplate;

  /// No description provided for @newFromTemplate.
  ///
  /// In en, this message translates to:
  /// **'New from template'**
  String get newFromTemplate;

  /// No description provided for @startedFromTemplate.
  ///
  /// In en, this message translates to:
  /// **'New note started from the template'**
  String get startedFromTemplate;

  /// No description provided for @emptyTemplates.
  ///
  /// In en, this message translates to:
  /// **'Save a note as a template to start new notes from it'**
  String get emptyTemplates;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
