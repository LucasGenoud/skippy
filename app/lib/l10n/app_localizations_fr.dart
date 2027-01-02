// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get settingsAccount => 'Compte';

  @override
  String get settingsAppearance => 'Apparence';

  @override
  String get settingsReminders => 'Rappels';

  @override
  String get settingsAi => 'IA et recherche';

  @override
  String get settingsSharing => 'Partage et accès';

  @override
  String get settingsData => 'Sauvegarde et import';

  @override
  String get settingsAbout => 'À propos';

  @override
  String get settingsAccountSummary => 'Votre nom, e-mail et mot de passe';

  @override
  String get settingsThemeAutomatic => 'Automatique';

  @override
  String get settingsThemeAuto => 'Auto';

  @override
  String get settingsThemeLight => 'Clair';

  @override
  String get settingsThemeDark => 'Sombre';

  @override
  String settingsAppearanceSummary(String theme, String density) {
    return 'Thème $theme · grille $density';
  }

  @override
  String get settingsOnThisDevice => 'Sur cet appareil';

  @override
  String get settingsPush => 'Push';

  @override
  String settingsPlacesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lieux',
      one: '1 lieu',
    );
    return '$_temp0';
  }

  @override
  String get settingsRemindersNowhere =>
      'Aucun canal de notification configuré';

  @override
  String settingsAiProvider(String model) {
    return 'Fournisseur : $model';
  }

  @override
  String get settingsAiNoProvider => 'Aucun fournisseur d\'IA';

  @override
  String get settingsSharingSummary => 'Liens publics';

  @override
  String get settingsDataSummary =>
      'Sauvegarde, restauration, Google Keep, export';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsDangerZone => 'Zone de danger';

  @override
  String get settingsTheme => 'Thème';

  @override
  String get settingsNotesGrid => 'Grille des notes';

  @override
  String get settingsNewNotesStartAs => 'Les nouvelles notes sont';

  @override
  String get settingsNewNotesStartAsHint =>
      'Le champ de saisie et le raccourci N';

  @override
  String get settingsKindText => 'Texte';

  @override
  String get settingsKindList => 'Liste';

  @override
  String get kindMarkdown => 'Markdown';

  @override
  String get kindChecklist => 'Liste de tâches';

  @override
  String get noteTypeChecklist => 'Liste';

  @override
  String get kindAudio => 'Audio';

  @override
  String get kindDrawing => 'Dessin';

  @override
  String get kindTracker => 'Compteur ou habitude';

  @override
  String get settingsNewNoteTypes => 'Types de notes';

  @override
  String get settingsNewNoteTypesHint =>
      'Choisissez les types de notes proposés par les boutons de création. Vos notes existantes ne changent pas.';

  @override
  String get settingsNoteColors => 'Couleurs des notes';

  @override
  String get settingsNoteColorsHint =>
      'Personnalisez les couleurs disponibles pour vos notes. Chaque couleur a une teinte pour le thème clair et une pour le thème sombre.';

  @override
  String get settingsAddColor => 'Ajouter une couleur';

  @override
  String get settingsResetToDefaults => 'Rétablir les valeurs par défaut';

  @override
  String get settingsDateTime => 'Date et heure';

  @override
  String get settingsDateFormat => 'Format de date';

  @override
  String settingsDateToday(String date) {
    return 'Aujourd\'hui : $date';
  }

  @override
  String get settingsTimeFormat => 'Format de l\'heure';

  @override
  String settingsTimeNow(String time) {
    return 'Maintenant : $time';
  }

  @override
  String get settingsPushNotifications => 'Notifications push';

  @override
  String get settingsReminderNotifications => 'Notifications de rappel';

  @override
  String get settingsReminderNotificationsHint =>
      'Envoyer une notification quand le rappel d\'une note arrive à échéance';

  @override
  String get settingsConfigureChannelFirst => 'Configurez d\'abord un canal';

  @override
  String get settingsSavedPlaces => 'Lieux enregistrés';

  @override
  String get settingsSearch => 'Recherche';

  @override
  String get settingsSemanticSearch => 'Recherche sémantique';

  @override
  String get settingsSemanticSearchHint =>
      'Rechercher les notes par le sens en plus des mots-clés';

  @override
  String get settingsTranscribeRecordings => 'Transcription automatique';

  @override
  String get settingsTranscribeRecordingsHint =>
      'Transcrire automatiquement les nouvelles notes audio';

  @override
  String get settingsYourAiProviderHint =>
      'Utilisé pour l\'étiquetage, le chat et la rédaction dans tous les espaces de travail dont vous êtes propriétaire. Ces fonctionnalités peuvent être désactivées dans les réglages de chaque espace.';

  @override
  String get settingsAssistantAccessHint =>
      'L\'accès des assistants est contrôlé par le propriétaire de chaque espace de travail.';

  @override
  String get settingsNotSetUpHere => 'Non configuré sur ce serveur';

  @override
  String get settingsClientVersion => 'Version de l\'application';

  @override
  String get settingsServerVersion => 'Version du serveur';

  @override
  String get settingsUnavailable => 'Indisponible';

  @override
  String get settingsThisServer => 'Ce serveur';

  @override
  String get settingsFindsByMeaning => 'Rechercher les notes par le sens';

  @override
  String get settingsVoiceTranscription => 'Transcription vocale';

  @override
  String get settingsWhisperTranscribes => 'Transcrire les notes audio';

  @override
  String get settingsNoTranscription => 'Non configuré sur ce serveur';

  @override
  String get settingsTextInImages => 'Reconnaissance de texte (OCR)';

  @override
  String get settingsTextInImagesHint =>
      'Inclure le texte des images dans les résultats de recherche';

  @override
  String get settingsKeyboardShortcuts => 'Raccourcis clavier';

  @override
  String get settingsKeyboardShortcutsHint =>
      'S\'ouvre aussi avec ? sur l\'écran des notes';

  @override
  String get settingsFont => 'Police';

  @override
  String get settingsLanguage => 'Langue';

  @override
  String get settingsLanguageDevice => 'Langue de l\'appareil';

  @override
  String get settingsWorkspaces => 'Espaces de travail';

  @override
  String get aiAndServices => 'IA et services';

  @override
  String get aiAllFeaturesOn => 'Toutes les fonctionnalités autorisées';

  @override
  String aiFeaturesOn(int on, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      on,
      locale: localeName,
      other: '$on fonctionnalités autorisées sur $total',
      one: '1 fonctionnalité autorisée sur $total',
      zero: 'Aucune fonctionnalité autorisée',
    );
    return '$_temp0';
  }

  @override
  String get serviceSearch => 'Service d\'embeddings';

  @override
  String get serviceTranscription => 'Service de transcription';

  @override
  String get serviceImageText => 'Service OCR';

  @override
  String serviceYours(String host) {
    return 'Service personnalisé ($host)';
  }

  @override
  String get serviceFromServer => 'Fourni par le serveur';

  @override
  String get serviceNotSetUp => 'Non configuré';

  @override
  String get serviceIntro =>
      'Ce service est utilisé dans tous les espaces de travail dont vous êtes propriétaire. Son URL et sa clé d\'API ne sont pas visibles par les membres.';

  @override
  String get serviceIntroServer =>
      'Le serveur fournit un service par défaut. Saisissez une URL pour en utiliser un autre dans les espaces de travail dont vous êtes propriétaire.';

  @override
  String get serviceOpenAi => 'Compatible OpenAI';

  @override
  String get serviceApiKeyHint => 'Facultatif';

  @override
  String get serviceSearchModelHint =>
      'Par défaut : bge-m3. Le changement de modèle entraîne la réindexation de toutes les notes.';

  @override
  String get serviceSpeechUrlHint =>
      'Point d\'accès de transcription compatible OpenAI, avec /v1';

  @override
  String get serviceWhisperUrlHint => 'URL du service web Whisper ASR';

  @override
  String get serviceImageTextUrlHint => 'URL du serveur Tesseract';

  @override
  String get serviceLanguages => 'Langues';

  @override
  String get serviceLanguagesHint =>
      'Codes de langue Tesseract séparés par +. Exemple : eng+fra';

  @override
  String get serviceNeeded => 'Aucun service configuré';

  @override
  String workspaceNoService(String owner) {
    return 'Non configuré par $owner';
  }

  @override
  String get workspaceNoServiceYours =>
      'Non configuré. Accédez à Réglages > IA et recherche.';

  @override
  String colorName(String key) {
    String _temp0 = intl.Intl.selectLogic(key, {
      'red': 'Rouge',
      'orange': 'Orange',
      'yellow': 'Jaune',
      'green': 'Vert',
      'teal': 'Turquoise',
      'blue': 'Bleu',
      'purple': 'Violet',
      'pink': 'Rose',
      'gray': 'Gris',
      'other': 'Couleur',
    });
    return '$_temp0';
  }

  @override
  String get colorCustom => 'Personnalisée';

  @override
  String get dateFormatMonthFirst => 'Mois jour année';

  @override
  String get dateFormatDayFirst => 'Jour mois année';

  @override
  String get dateFormatNumericUs => 'Mois/jour/année';

  @override
  String get dateFormatNumericEu => 'Jour.mois.année';

  @override
  String get dateFormatIso => 'Année-mois-jour';

  @override
  String get monthsShort =>
      'janv.,févr.,mars,avr.,mai,juin,juil.,août,sept.,oct.,nov.,déc.';

  @override
  String get monthsLong =>
      'Janvier,Février,Mars,Avril,Mai,Juin,Juillet,Août,Septembre,Octobre,Novembre,Décembre';

  @override
  String get weekdaysShort => 'lun.,mar.,mer.,jeu.,ven.,sam.,dim.';

  @override
  String get weekdaysLong =>
      'Lundi,Mardi,Mercredi,Jeudi,Vendredi,Samedi,Dimanche';

  @override
  String get gridCompact => 'Compacte';

  @override
  String get gridComfortable => 'Confortable';

  @override
  String get gridSpacious => 'Aérée';

  @override
  String get gridCompactHint => 'Plus de cartes, plus petites';

  @override
  String get gridComfortableHint => 'L\'équilibre par défaut';

  @override
  String get gridSpaciousHint => 'Moins de cartes, plus grandes';

  @override
  String get gridNarrow => 'Étroite';

  @override
  String get gridMedium => 'Moyenne';

  @override
  String get gridWide => 'Large';

  @override
  String get gridFull => 'Pleine';

  @override
  String whenToday(String time) {
    return 'Aujourd\'hui $time';
  }

  @override
  String whenTomorrow(String time) {
    return 'Demain $time';
  }

  @override
  String whenYesterday(String time) {
    return 'Hier $time';
  }

  @override
  String get editedJustNow => 'à l\'instant';

  @override
  String editedMinutesAgo(int minutes) {
    return 'il y a $minutes min';
  }

  @override
  String get fontSystemDefault => 'Police du système';

  @override
  String get cancel => 'Annuler';

  @override
  String get save => 'Enregistrer';

  @override
  String get saveChanges => 'Enregistrer les modifications';

  @override
  String get discard => 'Ignorer';

  @override
  String get discardChangesTitle => 'Ignorer les modifications ?';

  @override
  String discardChangesBody(String name) {
    return 'Vos modifications de $name ne sont pas enregistrées.';
  }

  @override
  String get collectionGoneUnsaved =>
      'Cette collection a été supprimée : vos modifications n\'ont pas été enregistrées.';

  @override
  String get showPassword => 'Afficher le mot de passe';

  @override
  String get hidePassword => 'Masquer le mot de passe';

  @override
  String get showPasswords => 'Afficher les mots de passe';

  @override
  String get hidePasswords => 'Masquer les mots de passe';

  @override
  String get enterValidEmail => 'Saisissez une adresse e-mail valide';

  @override
  String get passwordTooShort =>
      'Le mot de passe doit contenir au moins 6 caractères';

  @override
  String get passwordsDontMatch => 'Les mots de passe ne correspondent pas';

  @override
  String get accountPicture => 'Photo';

  @override
  String get accountAddPicture => 'Ajouter une photo';

  @override
  String get accountChangePicture => 'Changer de photo';

  @override
  String get accountRemovePicture => 'Supprimer la photo';

  @override
  String get accountName => 'Nom';

  @override
  String get accountEmail => 'E-mail';

  @override
  String get accountPassword => 'Mot de passe';

  @override
  String get accountPasswordHint => 'Changer votre mot de passe de connexion';

  @override
  String get accountPictureUnreadable => 'Impossible de lire cette image';

  @override
  String get accountPictureSaveFailed => 'Impossible d\'enregistrer la photo';

  @override
  String get accountPictureRemoveFailed => 'Impossible de supprimer la photo';

  @override
  String get accountDelete => 'Supprimer le compte';

  @override
  String get accountDeleteHint =>
      'Supprimer définitivement vos notes et votre compte';

  @override
  String get accountEnterCurrentPassword =>
      'Saisissez votre mot de passe actuel';

  @override
  String get accountCurrentPasswordWrong =>
      'Le mot de passe actuel est incorrect';

  @override
  String get accountDeleteFailed => 'Impossible de supprimer votre compte';

  @override
  String get accountDeleteTitle => 'Supprimer le compte ?';

  @override
  String get accountDeleteBody =>
      'Cette action supprime définitivement votre compte, chaque espace de travail qui vous appartient et toutes les notes qu\'ils contiennent, y compris celles créées par d\'autres personnes. Vos autres notes, pièces jointes, réglages et sessions sont aussi supprimés. Cette action est irréversible.';

  @override
  String get accountCurrentPassword => 'Mot de passe actuel';

  @override
  String get accountChangeName => 'Modifier le nom';

  @override
  String get accountChangeEmail => 'Modifier l\'e-mail';

  @override
  String get accountChangePassword => 'Modifier le mot de passe';

  @override
  String get accountEnterFullName => 'Saisissez votre nom complet';

  @override
  String get accountUpdateFailed => 'Impossible de mettre à jour votre compte';

  @override
  String get accountFullName => 'Nom complet';

  @override
  String get accountNewEmail => 'Nouvel e-mail';

  @override
  String get accountNewPassword => 'Nouveau mot de passe';

  @override
  String get accountConfirmNewPassword => 'Confirmer le nouveau mot de passe';

  @override
  String get accentColor => 'Couleur d\'accent';

  @override
  String get accentCustomEllipsis => 'Personnalisée…';

  @override
  String get accentCustom => 'Accent personnalisé';

  @override
  String get accentPreview =>
      'Aperçu de l\'accent obtenu à partir de cette couleur.';

  @override
  String get accentUseColor => 'Utiliser cette couleur';

  @override
  String get gridDensity => 'Densité de la grille';

  @override
  String get gridContentWidth => 'Largeur du contenu';

  @override
  String get gridContentWidthHint =>
      'Largeur maximale de la grille sur les grands écrans';

  @override
  String get paletteEditColor => 'Modifier la couleur';

  @override
  String get paletteRemoveColor => 'Supprimer la couleur';

  @override
  String get paletteName => 'Nom';

  @override
  String get paletteLightShade => 'Teinte du thème clair';

  @override
  String get paletteDarkShade => 'Teinte du thème sombre';

  @override
  String get probeUnreachable => 'serveur injoignable';

  @override
  String get probeFailed => 'Échec du test';

  @override
  String probeFailedWith(String error) {
    return 'Échec du test : $error';
  }

  @override
  String get managedByServer => 'Géré par le serveur';

  @override
  String get mapZoomIn => 'Zoom avant';

  @override
  String get mapZoomOut => 'Zoom arrière';

  @override
  String get embedNothing => 'Aucune note à réindexer';

  @override
  String embedDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes réindexées',
      one: '1 note réindexée',
    );
    return '$_temp0';
  }

  @override
  String get embedFailed => 'Impossible de réindexer';

  @override
  String get embedLoading => 'Chargement des statistiques de l\'index…';

  @override
  String get embedUnreachable =>
      'Connexion au service d\'embeddings impossible. Vérifiez sa configuration.';

  @override
  String get embedUnavailable =>
      'Les diagnostics de l\'index sont indisponibles.';

  @override
  String get embedModel => 'Modèle';

  @override
  String get embedDimensions => 'Dimensions';

  @override
  String get embedNotesEmbedded => 'Notes indexées';

  @override
  String get embedIncomplete => 'certaines notes ne sont pas encore indexées';

  @override
  String get embedRunning => 'Réindexation…';

  @override
  String get embedRerun => 'Relancer l\'indexation';

  @override
  String get embedIndex => 'Index sémantique';

  @override
  String embedProgress(int done, int total) {
    return '$done / $total indexées';
  }

  @override
  String get deviceNotificationsBlocked =>
      'Les notifications sont bloquées pour Skippy. Autorisez-les dans les réglages du système, puis réessayez.';

  @override
  String get deviceReminders => 'Rappels sur cet appareil';

  @override
  String get deviceRemindersInexact =>
      'Activés, avec parfois quelques minutes de retard tant que les alarmes exactes ne sont pas autorisées dans les réglages du système';

  @override
  String get deviceRemindersOn => 'Activés, même sans réseau ni canal';

  @override
  String get deviceRemindersOff =>
      'Laisser cet appareil afficher la notification lui-même, sans canal';

  @override
  String get deviceRemindersCaveat =>
      'Cet appareil ne peut sonner que pour les rappels qu\'il connaît déjà. Un rappel créé sur un autre appareil arrive à la prochaine synchronisation de Skippy ici : si l\'application reste fermée jusqu\'après l\'échéance, il ne sonnera pas. Ajoutez un canal de notification ci-dessus pour une livraison qui ne dépend pas de cet appareil.';

  @override
  String get llmNotConfigured =>
      'Non configuré. Compatible avec Ollama et les API de type OpenAI.';

  @override
  String get llmProvider => 'Fournisseur d\'IA';

  @override
  String get llmConnection => 'Serveur et modèle';

  @override
  String get llmBehavior => 'Comportement de l\'IA';

  @override
  String get llmBehaviorDefault =>
      'Instructions par défaut et modifications autorisées';

  @override
  String get llmBehaviorCustom =>
      'Instructions personnalisées et modifications autorisées';

  @override
  String get llmRewriteTasks => 'Tâches de réécriture IA';

  @override
  String get llmTranscriptTask => 'Mise en forme';

  @override
  String get llmTranscriptTaskHint =>
      'Tâche de réécriture appliquée aux nouveaux enregistrements';

  @override
  String get llmTranscriptTaskOff => 'Désactivé';

  @override
  String llmTaskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tâches',
      one: '1 tâche',
    );
    return '$_temp0';
  }

  @override
  String get llmRewriteTasksHint =>
      'Ces actions apparaissent dans le menu de chaque note. Les consignes de langue, de format et de sécurité des réponses sont ajoutées automatiquement.';

  @override
  String llmRemoveTask(String name) {
    return 'Supprimer $name';
  }

  @override
  String get llmAddTask => 'Ajouter une tâche';

  @override
  String get llmAddRewriteTask => 'Ajouter une tâche de réécriture';

  @override
  String get llmEditRewriteTask => 'Modifier la tâche de réécriture';

  @override
  String get llmTaskName => 'Nom de la tâche';

  @override
  String get llmPrompt => 'Consigne';

  @override
  String get llmCustomInstructions => 'Instructions personnalisées';

  @override
  String get llmCustomInstructionsExample =>
      'Exemple : réponds en anglais et garde les notes concises.';

  @override
  String get llmCustomInstructionsHint =>
      'Utilisées par le chat, l\'étiquetage, la rédaction et les résumés.';

  @override
  String get llmSummarizeLinks => 'Résumer automatiquement les nouveaux liens';

  @override
  String get llmSummarizeLinksHint => 'Dans les notes texte et Markdown';

  @override
  String get llmSummaryLength => 'Longueur des résumés de liens';

  @override
  String get llmSummaryBrief => 'Bref';

  @override
  String get llmSummaryStandard => 'Standard';

  @override
  String get llmSummaryDetailed => 'Détaillé';

  @override
  String get llmCreateNotes => 'Créer des notes';

  @override
  String get llmEditContent => 'Modifier le contenu des notes';

  @override
  String get llmOrganize => 'Organiser les notes';

  @override
  String get llmOrganizeHint =>
      'Épingler, archiver, supprimer, colorer et rappels';

  @override
  String get llmServerUrl => 'URL du serveur';

  @override
  String get setByServer => 'Défini par le serveur';

  @override
  String get llmServerUrlHint =>
      'Point d\'accès compatible OpenAI, avec /v1 (Ollama, OpenAI, LM Studio, …)';

  @override
  String get llmApiKey => 'Clé d\'API';

  @override
  String get llmApiKeyManaged => '•••••• (définie par le serveur)';

  @override
  String get llmApiKeyHint => 'Laisser vide pour Ollama';

  @override
  String get testConnection => 'Tester la connexion';

  @override
  String get connected => 'Connecté';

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
      other: '$count fichiers',
      one: '1 fichier',
    );
    return '$_temp0';
  }

  @override
  String workspacesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count espaces de travail',
      one: '1 espace de travail',
    );
    return '$_temp0';
  }

  @override
  String labelsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count étiquettes',
      one: '1 étiquette',
    );
    return '$_temp0';
  }

  @override
  String columnsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count colonnes',
      one: '1 colonne',
    );
    return '$_temp0';
  }

  @override
  String get exportNothing => 'Aucune note à exporter';

  @override
  String exportDone(int count, String format) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes exportées en $format',
      one: '1 note exportée en $format',
    );
    return '$_temp0';
  }

  @override
  String get backupAttachmentFailed =>
      'Impossible de télécharger une pièce jointe';

  @override
  String backupFileFailed(String filename) {
    return 'Impossible de télécharger $filename';
  }

  @override
  String get backupNothing => 'Rien à sauvegarder';

  @override
  String get backupPreparing => 'Préparation de la sauvegarde…';

  @override
  String backupAddingFiles(int done, int total) {
    return 'Ajout des fichiers… $done sur $total';
  }

  @override
  String get backupSaving => 'Enregistrement de la sauvegarde…';

  @override
  String backupCreated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sauvegarde créée avec $count notes',
      one: 'Sauvegarde créée avec 1 note',
    );
    return '$_temp0';
  }

  @override
  String get backupFailed => 'Impossible de créer la sauvegarde';

  @override
  String get restoreRunning => 'Restauration de la sauvegarde…';

  @override
  String restoreProgress(int done, int total) {
    return 'Restauration… $done sur $total';
  }

  @override
  String restoreDone(String notes, String files, String workspaces) {
    return '$notes et $files restaurés dans $workspaces';
  }

  @override
  String restorePartial(String message, int count) {
    return '$message. $count notes ont été restaurées avant l\'arrêt.';
  }

  @override
  String get keepImporting => 'Import depuis Google Keep…';

  @override
  String keepProgress(int done, int total) {
    return 'Import… $done sur $total';
  }

  @override
  String keepDone(String notes, String files) {
    return '$notes et $files importés depuis Google Keep';
  }

  @override
  String keepPartial(String message, int count) {
    return '$message. $count notes ont été importées avant l\'arrêt.';
  }

  @override
  String get backupCreate => 'Créer une sauvegarde';

  @override
  String get backupCreateHint =>
      'Un zip de chaque espace de travail qui vous appartient : notes, étiquettes, colonnes, rappels, corbeille et fichiers joints';

  @override
  String get restoreBackup => 'Restaurer une sauvegarde';

  @override
  String get restoreBackupHint =>
      'Remplace les espaces de travail choisis par leur copie sauvegardée';

  @override
  String get keepImport => 'Importer depuis Google Keep';

  @override
  String get keepImportHint =>
      'Ajoute les notes d\'un export Google Takeout, sans rien remplacer';

  @override
  String get exportNotes => 'Exporter les notes';

  @override
  String get exportNotesHint =>
      'Une copie lisible, sans corbeille ni fichiers joints';

  @override
  String get restoreChooseWorkspaces =>
      'Choisir les espaces de travail à restaurer';

  @override
  String get restoreChooseHint =>
      'La restauration remplace toutes les notes, étiquettes et colonnes des espaces de travail qui vous appartiennent. Les espaces partagés avec vous ne changent pas. Seuls les espaces sélectionnés sont recréés.';

  @override
  String get restoreIrreversible =>
      'Cette action est irréversible. Créez d\'abord une nouvelle sauvegarde si vous pourriez avoir besoin des données actuelles.';

  @override
  String get restoreReplace => 'Remplacer et restaurer';

  @override
  String keepWillAdd(String notes, String files) {
    return '$notes et $files seront ajoutés. Les notes existantes ne changent pas et les étiquettes de même nom sont partagées.';
  }

  @override
  String keepMissingFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count fichiers joints sont absents de l\'export ou dépassent 25 Mo et seront ignorés.',
      one:
          '1 fichier joint est absent de l\'export ou dépasse 25 Mo et sera ignoré.',
    );
    return '$_temp0';
  }

  @override
  String get workspace => 'Espace de travail';

  @override
  String get collection => 'Collection';

  @override
  String keepAlsoTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Importer aussi $count notes de la corbeille de Keep',
      one: 'Importer aussi 1 note de la corbeille de Keep',
    );
    return '$_temp0';
  }

  @override
  String get keepAlsoTrashHint => 'Elles iront aussi dans la corbeille ici';

  @override
  String get keepImportButton => 'Importer';

  @override
  String get serverUnreachableNow => 'Serveur injoignable pour le moment';

  @override
  String get tokenCreateFailed => 'Impossible de créer le jeton';

  @override
  String tokenRevokeTitle(String name) {
    return 'Révoquer « $name » ?';
  }

  @override
  String get tokenRevokeBody =>
      'Tout assistant qui utilise ce jeton perd immédiatement l\'accès à vos notes.';

  @override
  String get revoke => 'Révoquer';

  @override
  String get tokenRevoked => 'Jeton révoqué';

  @override
  String get tokenRevokeFailed => 'Impossible de révoquer le jeton';

  @override
  String get assistantAccess => 'Accès des assistants (MCP)';

  @override
  String get loading => 'Chargement…';

  @override
  String get tryAgain => 'Réessayer';

  @override
  String get assistantAccessHint =>
      'Autoriser des assistants IA, comme Claude, à accéder à vos notes';

  @override
  String tokensLive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jetons ont accès à vos notes',
      one: '1 jeton a accès à vos notes',
    );
    return '$_temp0';
  }

  @override
  String get tokenNew => 'Nouveau jeton';

  @override
  String tokenOnly(String workspace) {
    return 'Seulement $workspace';
  }

  @override
  String get tokenOneWorkspace => 'un espace de travail';

  @override
  String get tokenNeverUsed => 'jamais utilisé';

  @override
  String tokenLastUsed(String date) {
    return 'utilisé le $date';
  }

  @override
  String get tokenRevoke => 'Révoquer le jeton';

  @override
  String get tokenEveryWorkspace => 'tous vos espaces de travail';

  @override
  String get tokenNewTitle => 'Nouveau jeton d\'assistant';

  @override
  String get tokenNameExample => 'Claude sur mon ordinateur';

  @override
  String get tokenWhatItMayDo => 'Autorisations';

  @override
  String get tokenWhere => 'Espaces de travail';

  @override
  String get allWorkspaces => 'Tous les espaces de travail';

  @override
  String tokenReadHint(String where) {
    return 'Rechercher, lister et lire les notes dans $where.';
  }

  @override
  String get tokenWriteHint =>
      'Lecture, création et modification des notes. L\'archivage, le déplacement et la suppression ne sont pas autorisés.';

  @override
  String get create => 'Créer';

  @override
  String get tokenCreated => 'Jeton créé';

  @override
  String get tokenCopyNow =>
      'Copiez ce jeton maintenant. Il ne sera plus affiché. En cas de perte, révoquez-le et créez-en un nouveau.';

  @override
  String get token => 'Jeton';

  @override
  String get tokenOtherClients =>
      'Autres clients MCP : ajoutez un serveur HTTP Streamable à l\'URL ci-dessus, avec l\'en-tête Authorization: Bearer suivi du jeton.';

  @override
  String get done => 'Terminé';

  @override
  String copyThing(String thing) {
    return 'Copier : $thing';
  }

  @override
  String thingCopied(String thing) {
    return '$thing copié';
  }

  @override
  String get tokenScopeRead => 'Lecture seule';

  @override
  String get tokenScopeWrite => 'Lecture et écriture';

  @override
  String get tokenScopeManage => 'Contrôle total';

  @override
  String get tokenManageHint =>
      'Lecture, écriture, archivage, déplacement, suppression et restauration des notes. Les notes supprimées sont placées dans la corbeille.';

  @override
  String get tokenChangeScope => 'Modifier l\'accès';

  @override
  String get tokenUpdated => 'Jeton mis à jour';

  @override
  String get tokenUpdateFailed => 'Impossible de mettre à jour le jeton';

  @override
  String get copyFailed =>
      'Copie impossible. Sélectionnez le texte et copiez-le.';

  @override
  String get shareTargetNote => 'Note';

  @override
  String get shareTargetNotes => 'Notes';

  @override
  String get shareTargetBoard => 'Tableau';

  @override
  String get shareTargetLabel => 'Étiquette';

  @override
  String get placesHint =>
      'Enregistrez des lieux personnels comme Maison ou Travail, puis ajoutez à n\'importe quelle note un rappel à l\'arrivée ou au départ. Les coordonnées restent privées et ne sont pas partagées avec vos collaborateurs.';

  @override
  String placeRadius(int meters) {
    return 'rayon de $meters m';
  }

  @override
  String deleteThing(String name) {
    return 'Supprimer $name';
  }

  @override
  String get placeAdd => 'Ajouter un lieu';

  @override
  String get placesMobileOnly =>
      'Les rappels de lieu sont surveillés par l\'application iOS ou Android.';

  @override
  String enterValueBetween(num min, num max) {
    return 'Saisissez une valeur entre $min et $max';
  }

  @override
  String get locationUnavailable =>
      'Position indisponible. Vérifiez l\'autorisation de localisation du système.';

  @override
  String get locationUnknown =>
      'Impossible de déterminer la position actuelle.';

  @override
  String get placeEdit => 'Modifier le lieu';

  @override
  String get placeNameExample => 'Maison, Travail, École…';

  @override
  String get enterName => 'Saisissez un nom';

  @override
  String get placeDragHint =>
      'Faites glisser la carte pour placer l\'épingle sur le lieu. Le cercle indique à quelle distance vous devez être.';

  @override
  String get placeUseCurrent => 'Utiliser la position actuelle';

  @override
  String get latitude => 'Latitude';

  @override
  String get longitude => 'Longitude';

  @override
  String get placeRadiusLabel => 'Rayon en mètres';

  @override
  String get placeRadiusHint =>
      '100 à 150 m suffisent généralement en extérieur';

  @override
  String get placeRadiusInvalid => 'Saisissez un rayon entre 50 et 5000 mètres';

  @override
  String linkRevokeTitle(String title) {
    return 'Révoquer le lien vers « $title » ?';
  }

  @override
  String get linkRevokeBody =>
      'La page cesse immédiatement de fonctionner pour tous ceux qui ont le lien. Rien d\'autre ne change dans les notes.';

  @override
  String get linkRevoked => 'Lien public révoqué';

  @override
  String get linkRevokeFailed => 'Impossible de révoquer le lien';

  @override
  String get linkCopied => 'Lien copié';

  @override
  String get publicLinks => 'Liens publics';

  @override
  String get publicLinksNone =>
      'Rien n\'est partagé publiquement. Partagez une note ou une vue pour créer un lien.';

  @override
  String get refresh => 'Actualiser';

  @override
  String publicLinksLive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count liens sont lisibles par toute personne qui a l\'URL',
      one: '1 lien est lisible par toute personne qui a l\'URL',
    );
    return '$_temp0';
  }

  @override
  String linkShared(String date) {
    return 'partagé le $date';
  }

  @override
  String linkExpires(String date) {
    return 'expire le $date';
  }

  @override
  String get copyLink => 'Copier le lien';

  @override
  String get linkRevoke => 'Révoquer le lien';

  @override
  String notifyNotConfigured(String channels) {
    return 'Non configuré, recevez vos rappels via $channels';
  }

  @override
  String get notifyChannels => 'Canaux de notification';

  @override
  String orPair(String first, String second) {
    return '$first ou $second';
  }

  @override
  String orList(String items, String last) {
    return '$items ou $last';
  }

  @override
  String optionalField(String label) {
    return '$label (facultatif)';
  }

  @override
  String get notifySendTest => 'Envoyer un test';

  @override
  String get notifyTestSent => 'Envoyé, vérifiez votre appareil';

  @override
  String get ntfyBlurb =>
      'Abonnez-vous au même sujet dans l\'application ntfy (ntfy.sh ou auto-hébergé).';

  @override
  String get ntfyTopicUrl => 'URL du sujet';

  @override
  String get ntfyAccessToken => 'Jeton d\'accès';

  @override
  String get ntfyAccessTokenHint =>
      'Nécessaire uniquement pour les sujets protégés';

  @override
  String get telegramBlurb =>
      'Créez un bot avec @BotFather et envoyez-lui /start pour qu\'il puisse vous écrire.';

  @override
  String get telegramBotToken => 'Jeton du bot';

  @override
  String get telegramChatId => 'ID de discussion';

  @override
  String get telegramChatIdHint =>
      'Votre identifiant numérique (demandez à @userinfobot) ou un @nomdecanal';

  @override
  String get emailBlurb =>
      'Envoyez les rappels via un compte SMTP. Votre serveur en fournit peut-être déjà un ; dans ce cas, seule l\'adresse ci-dessous est à remplir.';

  @override
  String get smtpServer => 'Serveur SMTP';

  @override
  String get smtpSecurity => 'Sécurité';

  @override
  String get smtpNone => 'Aucune (port 25)';

  @override
  String get smtpPort => 'Port';

  @override
  String get smtpPortHint =>
      'Laisser vide pour utiliser le port standard de la sécurité choisie';

  @override
  String get smtpUsername => 'Nom d\'utilisateur';

  @override
  String get smtpUsernameHint => 'Généralement l\'adresse e-mail complète';

  @override
  String get smtpFrom => 'Adresse d\'expédition';

  @override
  String get smtpFromHint => 'Par défaut, le nom d\'utilisateur';

  @override
  String get smtpTo => 'Envoyer à';

  @override
  String get smtpToHint => 'Où arrivent vos rappels';

  @override
  String get emailConfirmNeeded =>
      'Aucun rappel n\'est envoyé à cette adresse avant sa confirmation.';

  @override
  String get emailSendCode => 'Envoyer le code';

  @override
  String get emailResendCode => 'Envoyer un nouveau code';

  @override
  String emailCodeSent(String address) {
    return 'Saisissez le code envoyé à $address.';
  }

  @override
  String get emailCode => 'Code de confirmation';

  @override
  String get emailConfirm => 'Confirmer';

  @override
  String get emailConfirmed => 'Adresse confirmée';

  @override
  String get emailCodeWrong => 'Ce code est incorrect ou a expiré.';

  @override
  String get colorDefault => 'Par défaut';

  @override
  String get noteColor => 'Couleur de la note';

  @override
  String get noteBackground => 'Arrière-plan';

  @override
  String get notePattern => 'Motif';

  @override
  String get loginEnterName => 'Saisissez votre nom';

  @override
  String get loginEnterEmail => 'Saisissez votre e-mail';

  @override
  String get loginEnterPassword => 'Saisissez votre mot de passe';

  @override
  String get signIn => 'Se connecter';

  @override
  String get createAccount => 'Créer un compte';

  @override
  String get show => 'Afficher';

  @override
  String get hide => 'Masquer';

  @override
  String get forgotPassword => 'Mot de passe oublié ?';

  @override
  String get confirmPassword => 'Confirmer le mot de passe';

  @override
  String get loginDemoItems => 'Remplir avec des exemples';

  @override
  String get loginDemoItemsHint =>
      'Ajoute un espace de démonstration avec des exemples de chaque fonctionnalité';

  @override
  String ssoHint(String provider) {
    return 'Connectez-vous avec votre compte $provider.';
  }

  @override
  String ssoContinue(String provider) {
    return 'Continuer avec $provider';
  }

  @override
  String get or => 'ou';

  @override
  String get resetPassword => 'Réinitialiser le mot de passe';

  @override
  String get resetCheckEmail => 'Consultez vos e-mails';

  @override
  String get resetSendLink => 'Envoyer le lien';

  @override
  String get resetIntro =>
      'Nous vous enverrons par e-mail un lien pour choisir un nouveau mot de passe.';

  @override
  String resetSent(String email) {
    return 'Si $email a un compte ici, un lien pour choisir un nouveau mot de passe est en route. Il ne fonctionne qu\'une fois et expire dans une heure.';
  }

  @override
  String get add => 'Ajouter';

  @override
  String get edit => 'Modifier';

  @override
  String get remove => 'Retirer';

  @override
  String get resetChoosePassword => 'Choisissez un mot de passe';

  @override
  String get resetTooShort => 'Utilisez au moins 6 caractères';

  @override
  String get resetChooseNew => 'Choisissez un nouveau mot de passe';

  @override
  String get resetSetNew => 'Définir le nouveau mot de passe';

  @override
  String get resetBackToSignIn => 'Retour à la connexion';

  @override
  String get resetUpdated => 'Mot de passe mis à jour';

  @override
  String resetUpdatedHint(String email) {
    return 'Connectez-vous en tant que $email avec votre nouveau mot de passe. Les appareils déjà connectés en auront aussi besoin.';
  }

  @override
  String get shareUnavailable => 'Ce lien n\'est pas disponible';

  @override
  String get shareUnavailableHint =>
      'Il a peut-être été révoqué ou a expiré. Demandez-en un nouveau à la personne qui l\'a partagé.';

  @override
  String get sharedWithYou => 'Partagé avec vous';

  @override
  String sharedBy(String name) {
    return 'Partagé par $name';
  }

  @override
  String get shareNoteEmpty => 'Cette note est vide';

  @override
  String get shareEmpty => 'Rien n\'a encore été ajouté ici';

  @override
  String get unassigned => 'Non classé';

  @override
  String moreCount(int count) {
    return '+$count de plus';
  }

  @override
  String get settings => 'Réglages';

  @override
  String get recordingSaveFailed =>
      'Impossible d\'enregistrer l\'enregistrement';

  @override
  String get semanticSearchDisabled =>
      'La recherche sémantique n\'est pas configurée pour cet espace de travail';

  @override
  String publicScopeNotes(String name) {
    return 'Toute personne disposant du lien peut lire toutes les notes actives de « $name », y compris celles écrites par d\'autres membres. Les notes archivées et supprimées restent privées.';
  }

  @override
  String boardOf(String name) {
    return 'Tableau $name';
  }

  @override
  String publicScopeBoard(String name) {
    return 'Toute personne disposant du lien peut lire le tableau de « $name » : ses colonnes et leurs cartes, y compris celles écrites par d\'autres membres.';
  }

  @override
  String publicScopeLabel(String name) {
    return 'Toute personne disposant du lien peut lire toutes les notes actives étiquetées « $name » dans cette collection, y compris celles écrites par d\'autres membres.';
  }

  @override
  String get smartViewSaved => 'Vue intelligente enregistrée';

  @override
  String get collections => 'Collections';

  @override
  String get archive => 'Archives';

  @override
  String get trash => 'Corbeille';

  @override
  String get smartView => 'Vue intelligente';

  @override
  String get dropUploadFailed => 'Impossible d\'envoyer les fichiers déposés';

  @override
  String get emptyTrashTitle => 'Vider la corbeille ?';

  @override
  String get emptyTrashBody =>
      'Toutes les notes de la corbeille seront définitivement supprimées.';

  @override
  String get emptyTrash => 'Vider la corbeille';

  @override
  String get trashEmptied => 'Corbeille vidée';

  @override
  String get dropFilesHint => 'Déposez des fichiers pour créer une note';

  @override
  String get createCollection => 'Créer une collection';

  @override
  String get pinned => 'Épinglées';

  @override
  String get others => 'Autres';

  @override
  String get noMatchingNotes => 'Aucune note correspondante';

  @override
  String get emptyNotes => 'Les notes que vous ajoutez apparaissent ici';

  @override
  String get emptyReminders => 'Les notes avec un rappel apparaissent ici';

  @override
  String get emptyArchive => 'Vos notes archivées apparaissent ici';

  @override
  String get emptyTrashView => 'Aucune note dans la corbeille';

  @override
  String get emptyLabel => 'Aucune note avec cette étiquette pour l\'instant';

  @override
  String get emptySmartView =>
      'Aucune note ne correspond à cette vue intelligente';

  @override
  String get browseNotes => 'Parcourir les notes';

  @override
  String get createNote => 'Créer une note';

  @override
  String moveCards(int count) {
    return 'Déplacer $count cartes';
  }

  @override
  String get trashAutoDelete =>
      'Les notes de la corbeille sont supprimées au bout de 7 jours';

  @override
  String get offlineBanner =>
      'Serveur injoignable, affichage de vos notes enregistrées. Les modifications seront synchronisées au retour de la connexion.';

  @override
  String movedToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes placées dans la corbeille',
      one: '1 note placée dans la corbeille',
    );
    return '$_temp0';
  }

  @override
  String movedToTrashSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count notes placées dans la corbeille ; les notes partagées ont été ignorées',
      one:
          '1 note placée dans la corbeille ; les notes partagées ont été ignorées',
    );
    return '$_temp0';
  }

  @override
  String get undo => 'Annuler';

  @override
  String get trashOwnersOnly =>
      'Seuls les propriétaires peuvent placer des notes dans la corbeille';

  @override
  String get workspaceGone => 'Cet espace de travail n\'existe plus.';

  @override
  String get general => 'Général';

  @override
  String get ownedByYou => 'Vous appartient';

  @override
  String ownedBy(String name) {
    return 'Appartient à $name';
  }

  @override
  String get someoneElse => 'quelqu\'un d\'autre';

  @override
  String get renameWorkspace => 'Renommer l\'espace de travail';

  @override
  String get layoutBoard => 'Tableau';

  @override
  String get layoutCalendar => 'Calendrier';

  @override
  String get layoutList => 'Liste';

  @override
  String get layoutMasonry => 'Mosaïque';

  @override
  String get newCollection => 'Nouvelle collection';

  @override
  String get duplicateWorkspace => 'Dupliquer l\'espace de travail';

  @override
  String get duplicateWorkspaceHint =>
      'Copier la structure, ou la structure et les notes';

  @override
  String get statistics => 'Statistiques';

  @override
  String get people => 'Membres';

  @override
  String get ai => 'IA';

  @override
  String get you => 'Vous';

  @override
  String get owner => 'Propriétaire';

  @override
  String nameYou(String name) {
    return '$name (vous)';
  }

  @override
  String get member => 'Membre';

  @override
  String get leaveWorkspace => 'Quitter l\'espace de travail';

  @override
  String get inviteByEmail => 'Inviter des personnes par e-mail';

  @override
  String get invite => 'Inviter';

  @override
  String get membersHint =>
      'Tous les membres peuvent voir et modifier les notes et étiquettes de cet espace.';

  @override
  String get membersHintNotOwner =>
      'Tous les membres peuvent voir et modifier les notes et étiquettes de cet espace. Seul le propriétaire peut inviter des personnes.';

  @override
  String get deleteWorkspaceHint =>
      'Supprime définitivement ses notes, étiquettes et colonnes.';

  @override
  String get deleteWorkspace => 'Supprimer l\'espace de travail';

  @override
  String get leaveWorkspaceHint => 'Ses notes restent aux autres membres';

  @override
  String get defaultWorkspace => 'Espace de travail par défaut';

  @override
  String get defaultWorkspaceHint => 'Suppression impossible';

  @override
  String deletedThing(String name) {
    return '« $name » supprimé';
  }

  @override
  String deleteWorkspaceBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count notes et toutes leurs pièces jointes seront définitivement supprimées. Cette action est irréversible.',
      one:
          '1 note et toutes ses pièces jointes seront définitivement supprimées. Cette action est irréversible.',
      zero:
          'Ses étiquettes et colonnes sont supprimées. Cette action est irréversible.',
    );
    return '$_temp0';
  }

  @override
  String deleteThingTitle(String name) {
    return 'Supprimer « $name » ?';
  }

  @override
  String get typeToConfirmBefore => 'Saisissez';

  @override
  String get copyWorkspaceName => 'Copier le nom de l\'espace';

  @override
  String get typeToConfirmAfter => 'pour confirmer.';

  @override
  String get delete => 'Supprimer';

  @override
  String get statsNothing =>
      'Rien à compter pour l\'instant. Ajoutez une note et revenez.';

  @override
  String get statsContent => 'Contenu';

  @override
  String get statsChecklists => 'Listes de tâches';

  @override
  String get statsActivity => 'Activité';

  @override
  String get labels => 'Étiquettes';

  @override
  String get attachments => 'Pièces jointes';

  @override
  String get statsArchived => 'Archivées';

  @override
  String get statsInTrash => 'Dans la corbeille';

  @override
  String get statsDrawings => 'Dessins';

  @override
  String get statsTrackers => 'Suivis';

  @override
  String statsItemsTicked(int done, int total) {
    return '$done éléments cochés sur $total';
  }

  @override
  String get statsNoListFinished => 'Aucune liste n\'est encore terminée';

  @override
  String statsListsFinished(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count listes entièrement cochées',
      one: '1 liste entièrement cochée',
    );
    return '$_temp0';
  }

  @override
  String get statsPerMonth => 'Notes créées par mois';

  @override
  String get statsFirstNote => 'Première note';

  @override
  String get statsLastEdited => 'Dernière modification';

  @override
  String statsLabelsAllUsed(String labels) {
    return '$labels, toutes utilisées';
  }

  @override
  String statsLabelsUnused(String labels, int unused) {
    return '$labels, dont $unused sur aucune note';
  }

  @override
  String get statsNotesWritten => 'notes écrites';

  @override
  String get statsFiles => 'Fichiers';

  @override
  String get statsPictures => 'Images';

  @override
  String get statsRecordings => 'Enregistrements';

  @override
  String get statsDocuments => 'Documents';

  @override
  String get historyRestoreTitle => 'Restaurer cette version ?';

  @override
  String historyRestoreBody(String date) {
    return 'La note reviendra à son état du $date. La version actuelle est d\'abord enregistrée dans l\'historique : vous pourrez annuler.';
  }

  @override
  String get restore => 'Restaurer';

  @override
  String historyRestored(String date) {
    return 'Version du $date restaurée';
  }

  @override
  String get historyRestoreFailed => 'Impossible de restaurer cette version';

  @override
  String get versionHistory => 'Historique des versions';

  @override
  String get historyLoadFailed => 'Impossible de charger l\'historique';

  @override
  String get historyEmpty =>
      'Aucune version antérieure pour l\'instant.\nVos prochaines modifications seront enregistrées ici automatiquement.';

  @override
  String get historyCurrent => 'Actuelle';

  @override
  String get emptyNote => 'Note vide';

  @override
  String get closeNote => 'Fermer la note';

  @override
  String get findInNote => 'Rechercher dans la note';

  @override
  String matchesFound(int count) {
    return '$count trouvé(s)';
  }

  @override
  String get closeSearch => 'Fermer la recherche';

  @override
  String get pin => 'Épingler';

  @override
  String get unpin => 'Désépingler';

  @override
  String get deleteForever => 'Supprimer définitivement';

  @override
  String get noteDeletedForever => 'Note supprimée définitivement';

  @override
  String get dropFilesAttach => 'Déposez des fichiers à joindre';

  @override
  String get cantEditInTrash =>
      'Modification impossible dans la corbeille, restaurez d\'abord la note';

  @override
  String get title => 'Titre';

  @override
  String editedStamp(String when) {
    return 'Modifiée $when';
  }

  @override
  String get nothingToPreview => 'Rien à afficher';

  @override
  String get exitFullScreen => 'Quitter le plein écran';

  @override
  String get fullScreen => 'Plein écran';

  @override
  String get editMarkdown => 'Modifier le Markdown';

  @override
  String get preview => 'Aperçu';

  @override
  String get chatUndoFailed => 'Impossible d\'annuler la modification';

  @override
  String get chatTitle => 'Discuter avec vos notes';

  @override
  String get readOnly => 'Lecture seule';

  @override
  String get chatNew => 'Nouvelle conversation';

  @override
  String get chatHintReadOnly =>
      'Posez une question sur vos notes (lecture seule)…';

  @override
  String get chatHint => 'Posez une question sur vos notes…';

  @override
  String get send => 'Envoyer';

  @override
  String get chatIntro =>
      'Posez des questions sur vos notes : les réponses citent les notes dont elles viennent. Vous pouvez aussi demander d\'en créer, d\'en modifier ou de les organiser.';

  @override
  String get untitled => 'Sans titre';

  @override
  String chatInterrupted(String error) {
    return 'Interrompu : $error';
  }

  @override
  String chatCreated(String title) {
    return 'Créée : $title';
  }

  @override
  String chatUpdated(String title) {
    return 'Modifiée : $title';
  }

  @override
  String get undone => 'Annulé';

  @override
  String get uploadImageFailed => 'Impossible d\'envoyer l\'image';

  @override
  String get uploadFileFailed => 'Impossible d\'envoyer le fichier';

  @override
  String get pasteUploadFailed => 'Impossible d\'envoyer les fichiers collés';

  @override
  String duplicatedEditing(String title) {
    return 'Dupliquée. Vous modifiez maintenant « $title »';
  }

  @override
  String get pageSummaryAdded => 'Résumé de la page ajouté';

  @override
  String get pageSummaryFailed => 'Impossible de résumer la page';

  @override
  String get chooseNote => 'Choisir une note';

  @override
  String get searchYourNotes => 'Rechercher dans vos notes';

  @override
  String get noNotesYet => 'Aucune note à afficher pour l\'instant.';

  @override
  String checklistAllDone(int count) {
    return 'Les $count sont faites';
  }

  @override
  String checklistLeft(int pending, int total) {
    return '$pending sur $total restantes';
  }

  @override
  String get mainMenu => 'Menu principal';

  @override
  String get clearSearch => 'Effacer la recherche';

  @override
  String get shareThisView => 'Partager cette vue';

  @override
  String themeTapToChange(String theme) {
    return 'Thème : $theme, touchez pour changer';
  }

  @override
  String get searchFilters => 'Filtres de recherche';

  @override
  String get semanticOn =>
      'Recherche sémantique activée, résultats classés par sens';

  @override
  String get searchByMeaning => 'Rechercher par le sens';

  @override
  String get selectNotes => 'Sélectionner des notes';

  @override
  String selectedCount(int count) {
    return '$count sélectionnée(s)';
  }

  @override
  String selectedOfTotal(int count, int total) {
    return '$count sur $total';
  }

  @override
  String get deselectAll => 'Tout désélectionner';

  @override
  String get selectAll => 'Tout sélectionner';

  @override
  String get moreSelectionActions => 'Autres actions sur la sélection';

  @override
  String get moveToColumn => 'Déplacer vers une colonne';

  @override
  String get addLabel => 'Ajouter une étiquette';

  @override
  String get share => 'Partager';

  @override
  String get copyToClipboard => 'Copier dans le presse-papiers';

  @override
  String get changeColor => 'Changer la couleur';

  @override
  String get pinNotes => 'Épingler les notes';

  @override
  String get unpinNotes => 'Désépingler les notes';

  @override
  String get moveSelectedToColumn =>
      'Déplacer les notes sélectionnées vers une colonne';

  @override
  String get labelSelected => 'Étiqueter les notes sélectionnées';

  @override
  String get colorSelected => 'Changer la couleur des notes sélectionnées';

  @override
  String get pinSelected => 'Épingler les notes sélectionnées';

  @override
  String get unpinSelected => 'Désépingler les notes sélectionnées';

  @override
  String get archiveSelected => 'Archiver les notes sélectionnées';

  @override
  String get unarchiveSelected => 'Désarchiver les notes sélectionnées';

  @override
  String get restoreSelected => 'Restaurer les notes sélectionnées';

  @override
  String get trashSelected =>
      'Placer les notes sélectionnées dans la corbeille';

  @override
  String get cancelSelection => 'Annuler la sélection';

  @override
  String changesNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modifications demandent votre attention',
      one: '1 modification demande votre attention',
    );
    return '$_temp0';
  }

  @override
  String get offlineStorageAttentionLower =>
      'le stockage hors ligne demande votre attention';

  @override
  String get offlineStorageAttention =>
      'Le stockage hors ligne demande votre attention';

  @override
  String syncStatusName(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'offline': 'hors ligne',
      'failed': 'échec',
      'connecting': 'connexion',
      'syncing': 'synchronisation',
      'synced': 'synchronisé',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String syncStatusLine(String status) {
    return 'Synchronisation : $status';
  }

  @override
  String get settingsMenuHint => 'Compte, thème, IA';

  @override
  String get asPublicLink => 'Sous forme de lien public';

  @override
  String get sortBy => 'Trier par';

  @override
  String get sortByHint => 'Ordre des notes';

  @override
  String themeIs(String theme) {
    return 'Thème : $theme';
  }

  @override
  String get signOut => 'Se déconnecter';

  @override
  String get syncStatus => 'État de la synchronisation';

  @override
  String get offlineCopyFailedHint =>
      'Cet appareil n\'a pas pu enregistrer sa copie hors ligne. Gardez l\'application ouverte jusqu\'à ce que les modifications atteignent le serveur.';

  @override
  String get retryOfflineSave => 'Réessayer l\'enregistrement hors ligne';

  @override
  String get offlineCopyFailed =>
      'La copie hors ligne n\'a pas été enregistrée';

  @override
  String get offlineWillSync =>
      'Hors ligne. Les modifications seront synchronisées à la reconnexion.';

  @override
  String get allChangesSaved => 'Toutes les modifications sont enregistrées';

  @override
  String pendingChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modifications en attente',
      one: '1 modification en attente',
    );
    return '$_temp0';
  }

  @override
  String get untitledNote => 'Note sans titre';

  @override
  String get editCopied => 'Modification copiée';

  @override
  String get copyEdit => 'Copier la modification';

  @override
  String get retry => 'Réessayer';

  @override
  String get dismiss => 'Ignorer';

  @override
  String get offlineWillSyncShort =>
      'Hors ligne, les modifications seront synchronisées à la reconnexion';

  @override
  String get changesNeedAttentionShort =>
      'Des modifications demandent votre attention';

  @override
  String get connecting => 'Connexion au serveur…';

  @override
  String get syncing => 'Synchronisation…';

  @override
  String get sortCustom => 'Ordre personnalisé';

  @override
  String get sortEdited => 'Modifiées récemment';

  @override
  String get sortNewest => 'Ajoutées récemment';

  @override
  String get sortOldest => 'Plus anciennes d\'abord';

  @override
  String get sortReminder => 'Prochain rappel';

  @override
  String get manageCollections => 'Gérer les collections';

  @override
  String get createLabels => 'Créer des étiquettes';

  @override
  String get manageLabels => 'Gérer les étiquettes';

  @override
  String get smartViews => 'Vues intelligentes';

  @override
  String get createSmartView => 'Créer une vue intelligente';

  @override
  String get manageSmartViews => 'Gérer les vues intelligentes';

  @override
  String get library => 'Bibliothèque';

  @override
  String get kindTrackerShort => 'Suivi';

  @override
  String get close => 'Fermer';

  @override
  String get newNote => 'Nouvelle note';

  @override
  String get sortNewestFirst => 'Plus récentes d\'abord';

  @override
  String get newShort => 'Nouvelle';

  @override
  String get enterCollectionName => 'Saisissez un nom de collection';

  @override
  String deleteThingTitleBare(String name) {
    return 'Supprimer $name ?';
  }

  @override
  String deleteCollectionBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count notes iront dans la corbeille de l\'espace. Vous pourrez les restaurer dans une autre collection pendant 7 jours.',
      one:
          '1 note ira dans la corbeille de l\'espace. Vous pourrez la restaurer dans une autre collection pendant 7 jours.',
    );
    return '$_temp0';
  }

  @override
  String get deleteCollection => 'Supprimer la collection';

  @override
  String get layout => 'Disposition';

  @override
  String get sharedWithWorkspace =>
      'Partagé avec tous les membres de l\'espace.';

  @override
  String get sortNotesBy => 'Trier les notes par';

  @override
  String get color => 'Couleur';

  @override
  String get customColor => 'Couleur personnalisée';

  @override
  String get themeDefault => 'Par défaut du thème';

  @override
  String get icon => 'Icône';

  @override
  String get nameTheCollection => 'Nommez la collection';

  @override
  String get collectionSettings => 'Réglages de la collection';

  @override
  String get chooseCollection => 'Choisir une collection';

  @override
  String get createCollectionFirst =>
      'Créez d\'abord une collection dans cet espace.';

  @override
  String labelNotesCount(int count) {
    return 'Étiqueter $count notes';
  }

  @override
  String get labelNote => 'Étiqueter la note';

  @override
  String get enterLabelName => 'Saisissez le nom de l\'étiquette';

  @override
  String createQuoted(String name) {
    return 'Créer « $name »';
  }

  @override
  String get noLabelsYet =>
      'Aucune étiquette, saisissez un nom pour en créer une.';

  @override
  String get labelUnused => 'Aucune note ne porte cette étiquette.';

  @override
  String labelDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Elle sera retirée de $count notes, pour tous les membres de l\'espace. Les notes restent.',
      one:
          'Elle sera retirée d\'1 note, pour tous les membres de l\'espace. Les notes restent.',
    );
    return '$_temp0';
  }

  @override
  String get deleteLabel => 'Supprimer l\'étiquette';

  @override
  String get thisCollection => 'cette collection';

  @override
  String labelLimitTitle(String label, String collection) {
    return 'Limiter $label à $collection ?';
  }

  @override
  String labelLimitBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Elle sera retirée de $count notes dans d\'autres collections, pour tous les membres de l\'espace.',
      one:
          'Elle sera retirée d\'1 note dans d\'autres collections, pour tous les membres de l\'espace.',
    );
    return '$_temp0';
  }

  @override
  String get limitLabel => 'Limiter l\'étiquette';

  @override
  String get editLabels => 'Modifier les étiquettes';

  @override
  String get createNewLabel => 'Créer une étiquette';

  @override
  String onlyIn(String collection) {
    return 'Seulement dans $collection';
  }

  @override
  String labelExists(String name) {
    return 'Une étiquette « $name » existe déjà';
  }

  @override
  String get newLabel => 'Nouvelle étiquette';

  @override
  String get editLabel => 'Modifier l\'étiquette';

  @override
  String get customHex => 'Hexadécimal personnalisé';

  @override
  String get onlyInHint => 'Sinon proposée dans toutes les collections';

  @override
  String get copy => 'Copier';

  @override
  String get find => 'Rechercher';

  @override
  String get collaborators => 'Collaborateurs';

  @override
  String get unarchive => 'Désarchiver';

  @override
  String get unarchiveHint => 'Retour dans vos notes';

  @override
  String get archiveAction => 'Archiver';

  @override
  String get archiveHint => 'Rangée, mais conservée';

  @override
  String get moveToTrash => 'Placer dans la corbeille';

  @override
  String get transcribeAgain => 'Retranscrire';

  @override
  String get transcribeAgainHint => 'Remplace la transcription';

  @override
  String moveToTarget(String target) {
    String _temp0 = intl.Intl.selectLogic(target, {
      'stage': 'Déplacer vers une colonne',
      'collection': 'Déplacer vers une collection',
      'workspace': 'Déplacer vers un espace',
      'other': 'Déplacer',
    });
    return '$_temp0';
  }

  @override
  String get moveToEllipsis => 'Déplacer vers…';

  @override
  String get duplicate => 'Dupliquer';

  @override
  String get addToHomeScreen => 'Ajouter à l\'écran d\'accueil';

  @override
  String get noteActions => 'Actions de la note';

  @override
  String get noteType => 'Type';

  @override
  String get rewriteWithAi => 'Réécrire avec l\'IA';

  @override
  String get rewriteCustom => 'Personnalisé…';

  @override
  String get rewriteCustomDone => 'Modification personnalisée';

  @override
  String get rewriteInstruction => 'Que doit faire l\'IA ?';

  @override
  String get rewriteInstructionHint =>
      'Par exemple : rendre le ton plus chaleureux, ou traduire en anglais';

  @override
  String get rewriteAction => 'Réécrire';

  @override
  String get cardWidth => 'Largeur de la carte';

  @override
  String get today => 'Aujourd\'hui';

  @override
  String get yesterday => 'Hier';

  @override
  String get tomorrow => 'Demain';

  @override
  String get previousMonth => 'Mois précédent';

  @override
  String get nextMonth => 'Mois suivant';

  @override
  String journalWritten(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count écrites',
      one: '1 écrite',
      zero: 'Rien d\'écrit',
    );
    return '$_temp0';
  }

  @override
  String journalEdited(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modifiées',
      one: '1 modifiée',
      zero: 'Rien de modifié',
    );
    return '$_temp0';
  }

  @override
  String journalStreak(int days) {
    return '$days jours d\'affilée';
  }

  @override
  String notesCountLower(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
      zero: 'aucune note',
    );
    return '$_temp0';
  }

  @override
  String allOfMonth(String month) {
    return 'Tout $month';
  }

  @override
  String journalNoMatches(String month) {
    return 'Aucune note correspondante en $month';
  }

  @override
  String get journalNothingThisMonth =>
      'Rien d\'écrit ce mois-ci pour l\'instant';

  @override
  String journalNothingIn(String month) {
    return 'Rien d\'écrit en $month';
  }

  @override
  String goTo(String target) {
    return 'Aller à $target';
  }

  @override
  String get journalTimeline => 'Chronologie';

  @override
  String get hideCalendar => 'Masquer le calendrier';

  @override
  String get showCalendar => 'Afficher le calendrier';

  @override
  String get journalNothingThisDay => 'Rien d\'écrit ce jour-là';

  @override
  String get onThisDay => 'Ce jour-là';

  @override
  String onThisDayHint(String date) {
    return 'Le $date les années précédentes';
  }

  @override
  String yearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count ans',
      one: 'il y a 1 an',
    );
    return '$_temp0';
  }

  @override
  String movedToDate(String date) {
    return 'Déplacé au $date';
  }

  @override
  String clearedPastReminders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rappels passés effacés',
      one: '1 rappel passé effacé',
    );
    return '$_temp0';
  }

  @override
  String laterToday(int count) {
    return '$count plus tard aujourd\'hui';
  }

  @override
  String upcomingCount(int count) {
    return '$count à venir';
  }

  @override
  String atPlacesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count liés à des lieux',
      one: '1 lié à un lieu',
    );
    return '$_temp0';
  }

  @override
  String get nothingComingUp => 'Rien à venir';

  @override
  String get noMatchingReminders => 'Aucun rappel correspondant';

  @override
  String get nothingScheduled => 'Rien de prévu à une heure précise';

  @override
  String get earlier => 'Plus tôt';

  @override
  String get agenda => 'Agenda';

  @override
  String get allReminders => 'Tous les rappels';

  @override
  String get noRemindersThisDay => 'Aucun rappel ce jour-là';

  @override
  String get atAPlace => 'À un lieu';

  @override
  String get arrivesOnPhone => 'Arrive sur votre téléphone';

  @override
  String get clearAll => 'Tout effacer';

  @override
  String get hideEarlier => 'Masquer les précédents';

  @override
  String get showEarlier => 'Afficher les précédents';

  @override
  String get editReminder => 'Modifier le rappel';

  @override
  String get removeReminder => 'Supprimer le rappel';

  @override
  String get reminderOptions => 'Options du rappel';

  @override
  String get markDone => 'Marquer comme fait';

  @override
  String locationReminderCap(int max) {
    return 'Vous pouvez avoir jusqu\'à $max rappels de lieu actifs.';
  }

  @override
  String get reminderRemoved => 'Rappel supprimé';

  @override
  String checkedOff(String title) {
    return '« $title » cochée';
  }

  @override
  String remindersCountLower(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rappels',
      one: '1 rappel',
      zero: 'aucun rappel',
    );
    return '$_temp0';
  }

  @override
  String patternName(String name) {
    String _temp0 = intl.Intl.selectLogic(name, {
      'none': 'Uni',
      'dots': 'Points',
      'grid': 'Quadrillage',
      'lines': 'Lignes',
      'diagonal': 'Diagonales',
      'checks': 'Damier',
      'airplanes': 'Avions',
      'cars': 'Voitures',
      'notes': 'Notes',
      'ideas': 'Idées',
      'hearts': 'Cœurs',
      'stars': 'Étoiles',
      'coffee': 'Café',
      'leaves': 'Feuilles',
      'weather': 'Météo',
      'music': 'Musique',
      'paws': 'Pattes',
      'space': 'Espace',
      'sea': 'Mer',
      'food': 'Cuisine',
      'other': '$name',
    });
    return '$_temp0';
  }

  @override
  String repeatName(String repeat) {
    String _temp0 = intl.Intl.selectLogic(repeat, {
      'daily': 'Chaque jour',
      'weekly': 'Chaque semaine',
      'monthly': 'Chaque mois',
      'yearly': 'Chaque année',
      'weekdays': 'Du lundi au vendredi',
      'other': '$repeat',
    });
    return '$_temp0';
  }

  @override
  String placeTrigger(String trigger) {
    String _temp0 = intl.Intl.selectLogic(trigger, {
      'arrive': 'À mon arrivée',
      'leave': 'À mon départ',
      'other': '$trigger',
    });
    return '$_temp0';
  }

  @override
  String placeTriggerEvery(String trigger) {
    String _temp0 = intl.Intl.selectLogic(trigger, {
      'arrive': 'À chaque arrivée',
      'leave': 'À chaque départ',
      'other': '$trigger',
    });
    return '$_temp0';
  }

  @override
  String get presetTomorrowMorning => 'Demain matin';

  @override
  String get presetTomorrowNoon => 'Demain à midi';

  @override
  String get presetTomorrowEvening => 'Demain soir';

  @override
  String get presetNextWeek => 'La semaine prochaine';

  @override
  String get presetInSevenDays => 'Dans 7 jours';

  @override
  String currentlyPlace(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'arrive': 'Actuellement à votre arrivée',
      'leave': 'Actuellement à votre départ',
      'arriveEvery': 'Actuellement à chaque arrivée',
      'leaveEvery': 'Actuellement à chaque départ',
      'other': 'Actuellement à un lieu',
    });
    return '$_temp0';
  }

  @override
  String currentlyPlaceAt(String kind, String place) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'arrive': 'Actuellement à votre arrivée à $place',
      'leave': 'Actuellement à votre départ de $place',
      'arriveEvery': 'Actuellement à chaque arrivée à $place',
      'leaveEvery': 'Actuellement à chaque départ de $place',
      'other': 'Actuellement à $place',
    });
    return '$_temp0';
  }

  @override
  String currentlyAt(String when) {
    return 'Actuellement $when';
  }

  @override
  String get remindMeAt => 'Me le rappeler à';

  @override
  String get atATime => 'À une heure';

  @override
  String get repeat => 'Répéter';

  @override
  String get doesNotRepeat => 'Ne se répète pas';

  @override
  String atTime(String time) {
    return 'À $time';
  }

  @override
  String get quickReminderOptions => 'Rappels rapides';

  @override
  String get quickAdd => 'Ajout rapide';

  @override
  String get customDateTime => 'Date et heure personnalisées';

  @override
  String get once => 'Une fois';

  @override
  String get everyTime => 'À chaque fois';

  @override
  String get placeRepeatsHint =>
      'Reste sur la note et vous le rappelle à chaque passage.';

  @override
  String get placeOnceHint =>
      'Disparaît de la note une fois qu\'il vous l\'a rappelé.';

  @override
  String get placeWatchedOnPhone =>
      'Surveillé par Skippy sur votre téléphone : le rappel y arrive.';

  @override
  String get saveLocationReminder => 'Enregistrer le rappel de lieu';

  @override
  String get saveReminder => 'Enregistrer le rappel';

  @override
  String get setReminder => 'Définir un rappel';

  @override
  String get newChecklist => 'Nouvelle liste de tâches';

  @override
  String get newMarkdownNote => 'Nouvelle note Markdown';

  @override
  String uploadNamedFailed(String name) {
    return 'Impossible d\'envoyer $name';
  }

  @override
  String get addImageFailed => 'Impossible d\'ajouter l\'image';

  @override
  String get addFileFailed => 'Impossible d\'ajouter le fichier';

  @override
  String get addContentBeforeSharing => 'Ajoutez du contenu avant de partager';

  @override
  String get takeANote => 'Créer une note…';

  @override
  String get newNoteWithImage => 'Nouvelle note avec image';

  @override
  String get markdownEllipsis => 'Markdown…';

  @override
  String removeThing(String name) {
    return 'Retirer $name';
  }

  @override
  String get remindMe => 'Me le rappeler';

  @override
  String get addImage => 'Ajouter une image';

  @override
  String get attachFile => 'Joindre un fichier';

  @override
  String get more => 'Plus';

  @override
  String get discardNote => 'Abandonner la note';

  @override
  String get convertToText => 'Convertir en note texte';

  @override
  String get convertToChecklist => 'Convertir en liste de tâches';

  @override
  String get convertToMarkdown => 'Convertir en note Markdown';

  @override
  String get thisNote => 'cette note';

  @override
  String get publicScopeNote =>
      'Toute personne disposant du lien peut lire cette note et ouvrir ses images. Elle ne peut pas la modifier et ne voit jamais avec qui d\'autre elle est partagée.';

  @override
  String get untilIRevoke => 'Jusqu\'à ce que je le révoque';

  @override
  String daysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jours',
      one: '1 jour',
    );
    return '$_temp0';
  }

  @override
  String get publicLinkCreated => 'Lien public créé et copié';

  @override
  String get revokeThisLink => 'Révoquer ce lien ?';

  @override
  String get worksUntilRevoked =>
      'Fonctionne jusqu\'à ce que vous le révoquiez';

  @override
  String stopsWorkingOn(String date) {
    return 'Cesse de fonctionner le $date';
  }

  @override
  String sharingThing(String title) {
    return 'Partage de $title';
  }

  @override
  String get linkLasts => 'Durée du lien';

  @override
  String get publicLink => 'Lien public';

  @override
  String get createLink => 'Créer le lien';

  @override
  String get smartViewGone => 'Cette vue intelligente n\'est plus disponible';

  @override
  String get enterSearch => 'Saisissez une recherche';

  @override
  String smartViewExists(String name) {
    return 'Une vue intelligente « $name » existe déjà';
  }

  @override
  String noSuchFilter(String filters) {
    return 'Filtre inconnu : $filters';
  }

  @override
  String get smartViewDeleteBody =>
      'La vue intelligente disparaît. Les notes qu\'elle affichait ne changent pas.';

  @override
  String get newSmartView => 'Nouvelle vue intelligente';

  @override
  String get editSmartView => 'Modifier la vue intelligente';

  @override
  String get sameFiltersAsSearch => 'Mêmes filtres que la barre de recherche';

  @override
  String get editSmartViews => 'Modifier les vues intelligentes';

  @override
  String get createNewSmartView => 'Créer une vue intelligente';

  @override
  String get deleteSmartView => 'Supprimer la vue intelligente';

  @override
  String get shortcutsNotesScreen => 'Écran des notes';

  @override
  String get newDrawing => 'Nouveau dessin';

  @override
  String get newTracker => 'Nouveau compteur ou habitude';

  @override
  String get shortcutsExitSelection =>
      'Quitter la sélection / effacer la recherche';

  @override
  String get shortcutsShowHelp => 'Afficher cette aide';

  @override
  String get shortcutsEditor => 'Éditeur';

  @override
  String get redo => 'Rétablir';

  @override
  String get closeAndSave => 'Fermer et enregistrer';

  @override
  String get saveAndClose => 'Enregistrer et fermer';

  @override
  String get noteGone => 'La note n\'existe plus.';

  @override
  String get leaveNote => 'Quitter la note';

  @override
  String get addPeopleByEmail => 'Ajouter des personnes par e-mail';

  @override
  String get publicLinkHint =>
      'En lecture seule, pour les personnes sans compte';

  @override
  String get everyoneCanEdit =>
      'Toutes ces personnes peuvent modifier cette note.';

  @override
  String notesShared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes partagées',
      one: '1 note partagée',
    );
    return '$_temp0';
  }

  @override
  String shareNotesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Partager $count notes',
      one: 'Partager 1 note',
    );
    return '$_temp0';
  }

  @override
  String get everyoneAddedCanEdit =>
      'Toutes les personnes ajoutées pourront modifier ces notes.';

  @override
  String sharedNotesExcluded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count notes partagées sont exclues, car seuls les propriétaires peuvent partager.',
      one:
          '1 note partagée est exclue, car seuls les propriétaires peuvent partager.',
    );
    return '$_temp0';
  }

  @override
  String get addPersonByEmail => 'Ajouter une personne par e-mail';

  @override
  String get theOwner => 'Le propriétaire';

  @override
  String get aiRunsOnYours =>
      'Utilise votre fournisseur d\'IA pour tous les membres';

  @override
  String aiRunsOnOwners(String owner) {
    return 'Utilise le fournisseur d\'IA de $owner';
  }

  @override
  String get aiNeedsYours => 'Aucun fournisseur d\'IA configuré';

  @override
  String aiOwnerNoProvider(String owner) {
    return 'Aucun fournisseur d\'IA configuré par $owner';
  }

  @override
  String get aiInThisWorkspace => 'IA dans cet espace de travail';

  @override
  String get aiSetUpProvider => 'Configurer le fournisseur d\'IA';

  @override
  String get aiAutoLabeling => 'Étiquetage automatique';

  @override
  String get aiAutoLabelingHint =>
      'Appliquer les étiquettes de l\'espace de travail aux notes créées ou modifiées';

  @override
  String get aiNotesChat => 'Chat avec les notes';

  @override
  String get aiNotesChatHint =>
      'Poser des questions sur les notes de cet espace de travail';

  @override
  String get aiNeedsSemantic => 'Nécessite la recherche sémantique';

  @override
  String get aiNoteEditing => 'Rédaction assistée par IA';

  @override
  String get aiNoteEditingHint =>
      'Actions de correction et de réécriture dans le menu des notes';

  @override
  String get aiAssistantHint =>
      'Autoriser les jetons d\'accès à lire et à modifier les notes';

  @override
  String get aiAppliesToEveryone =>
      'Ces réglages s\'appliquent à tous les membres de l\'espace de travail.';

  @override
  String aiOnlyOwnerChanges(String owner) {
    return 'Ces réglages ne peuvent être modifiés que par $owner.';
  }

  @override
  String get on => 'Activé';

  @override
  String get off => 'Désactivé';

  @override
  String get addNote => 'Ajouter une note';

  @override
  String allCountClear(int count) {
    return 'Les $count · Effacer';
  }

  @override
  String selectCount(int count) {
    return 'Sélectionner $count';
  }

  @override
  String deselectAllIn(String title) {
    return 'Tout désélectionner dans $title';
  }

  @override
  String selectAllIn(String title) {
    return 'Tout sélectionner dans $title';
  }

  @override
  String collapseThing(String title) {
    return 'Replier $title';
  }

  @override
  String thingOptions(String title) {
    return 'Options de $title';
  }

  @override
  String get selectAllCards => 'Sélectionner toutes les cartes';

  @override
  String get renameColumn => 'Renommer la colonne';

  @override
  String get deleteColumn => 'Supprimer la colonne';

  @override
  String get deleteColumnHint => 'Ses notes retournent dans Non classé';

  @override
  String expandThing(String title) {
    return 'Déplier $title';
  }

  @override
  String get expand => 'Déplier';

  @override
  String get unplacedNotesHere =>
      'Les notes pas encore placées apparaissent ici';

  @override
  String get dropNotesHere => 'Déposez des notes ici';

  @override
  String showMore(int count) {
    return 'Afficher $count de plus';
  }

  @override
  String get searchFiltersHint =>
      'Touchez pour inclure, encore pour exclure, encore pour effacer. Chaque filtre affine la recherche, et les mots saisis l\'affinent davantage.';

  @override
  String get filterState => 'État';

  @override
  String get filterContents => 'Contenu';

  @override
  String get filterKind => 'Type';

  @override
  String get buildSearchToSave =>
      'Composez une recherche pour l\'enregistrer comme vue intelligente';

  @override
  String get saveAsSmartView => 'Enregistrer comme vue intelligente';

  @override
  String excludingThing(String token) {
    return 'Exclut $token';
  }

  @override
  String matchThing(String token) {
    return 'Inclure $token';
  }

  @override
  String get excludeInstead => 'Exclure plutôt';

  @override
  String get clear => 'Effacer';

  @override
  String get mdBold => 'Gras';

  @override
  String get mdItalic => 'Italique';

  @override
  String get mdStrike => 'Barré';

  @override
  String get mdInlineCode => 'Code en ligne';

  @override
  String get mdCodeBlock => 'Bloc de code';

  @override
  String get mdBullets => 'Liste à puces';

  @override
  String get mdTask => 'Tâche';

  @override
  String get mdNumbered => 'Liste numérotée';

  @override
  String get mdQuote => 'Citation';

  @override
  String get mdLink => 'Lien';

  @override
  String get mdTextColor => 'Couleur du texte';

  @override
  String get mdTextBackground => 'Couleur du fond';

  @override
  String get mdNoColor => 'Aucune couleur';

  @override
  String mdHeading(int level) {
    return 'Titre $level';
  }

  @override
  String get addReminder => 'Ajouter un rappel';

  @override
  String get unarchiveNote => 'Désarchiver la note';

  @override
  String get archiveNote => 'Archiver la note';

  @override
  String get moreNoteOptions => 'Autres options de la note';

  @override
  String get aiEdit => 'Modifier avec l\'IA';

  @override
  String get moveToCollection => 'Déplacer vers une collection';

  @override
  String get moveToWorkspace => 'Déplacer vers un espace de travail';

  @override
  String get moveToTrashCap => 'Placer dans la corbeille';

  @override
  String get onlyOwnerCanDelete => 'Seul le propriétaire peut supprimer';

  @override
  String copyOf(String name) {
    return 'Copie de $name';
  }

  @override
  String get duplicateFailed =>
      'Impossible de dupliquer l\'espace de travail. Vérifiez votre connexion et réessayez.';

  @override
  String get include => 'Inclure';

  @override
  String get structureOnly => 'Structure seule';

  @override
  String get structureOnlyHint =>
      'Collections, dispositions, colonnes, étiquettes, vues intelligentes et modèles.';

  @override
  String get structureAndNotes => 'Structure et notes';

  @override
  String get structureAndNotesHint =>
      'Inclut aussi les notes archivées et les pièces jointes.';

  @override
  String get copyReminders => 'Copier les rappels';

  @override
  String get copyRemindersHint =>
      'Conserver les rappels programmés dans les notes copiées.';

  @override
  String get duplicateFootnote =>
      'La copie vous appartient. Le partage, la corbeille et l\'historique des versions restent dans l\'espace d\'origine.';

  @override
  String get duplicating => 'Duplication…';

  @override
  String get editColumns => 'Modifier les colonnes';

  @override
  String get addColumn => 'Ajouter une colonne';

  @override
  String get showAsDropColumn => 'Afficher comme colonne de dépôt du tableau';

  @override
  String get nameAColumn => 'Nommez la colonne';

  @override
  String get columnExists => 'Cette colonne existe déjà';

  @override
  String get editColumn => 'Modifier la colonne';

  @override
  String get switchWorkspace => 'Changer d\'espace de travail';

  @override
  String get newWorkspace => 'Nouvel espace de travail';

  @override
  String get workspaceSettings => 'Réglages de l\'espace de travail';

  @override
  String get workspaceName => 'Nom de l\'espace de travail';

  @override
  String get rename => 'Renommer';

  @override
  String peopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personnes',
      one: '1 personne',
    );
    return '$_temp0';
  }

  @override
  String get noteUnarchived => 'Note désarchivée';

  @override
  String get noteArchived => 'Note archivée';

  @override
  String get noteMovedToTrash => 'Note placée dans la corbeille';

  @override
  String get nothingToCopy => 'Rien à copier';

  @override
  String notesCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes copiées',
      one: 'Note copiée',
    );
    return '$_temp0';
  }

  @override
  String labelsDroppedOnMove(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count étiquettes ont été retirées lors du déplacement de la note',
      one: '1 étiquette a été retirée lors du déplacement de la note',
    );
    return '$_temp0';
  }

  @override
  String rewriteFailed(String reason) {
    return 'Impossible de réécrire la note. $reason';
  }

  @override
  String taskComplete(String task) {
    return '$task terminé';
  }

  @override
  String get aiTooSlow => 'l\'IA a mis trop de temps à répondre';

  @override
  String get serverNotReached => 'le serveur n\'a pas pu être joint';

  @override
  String filesLimited(int mb) {
    return 'Les fichiers sont limités à $mb Mo';
  }

  @override
  String get allIcons => 'Toutes les icônes';

  @override
  String get chooseIcon => 'Choisir une icône';

  @override
  String iconsCount(int count) {
    return '$count icônes';
  }

  @override
  String get searchIcons => 'Rechercher une icône';

  @override
  String get all => 'Toutes';

  @override
  String noIconsMatch(String query) {
    return 'Aucune icône ne correspond à « $query »';
  }

  @override
  String get addToNote => 'Ajouter à la note';

  @override
  String plusMore(int count) {
    return '+ $count de plus';
  }

  @override
  String plusFiles(int count) {
    return '+$count fichiers';
  }

  @override
  String sharedWithNames(String names) {
    return 'Partagée avec $names';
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
  String get fileWord => 'fichier';

  @override
  String get imageWord => 'image';

  @override
  String tasksDone(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      done,
      locale: localeName,
      other: '$done tâches faites sur $total',
      one: '1 tâche faite sur $total',
      zero: '0 tâche faite sur $total',
    );
    return '$_temp0';
  }

  @override
  String get imageCopied => 'Image copiée';

  @override
  String get imageCopyFailed => 'Impossible de copier l\'image';

  @override
  String viewThing(String name) {
    return 'Voir $name';
  }

  @override
  String get copyImage => 'Copier l\'image';

  @override
  String get downloadImage => 'Télécharger l\'image';

  @override
  String get removeImage => 'Retirer l\'image';

  @override
  String uploading(String size) {
    return 'Envoi… $size';
  }

  @override
  String get removeFile => 'Retirer le fichier';

  @override
  String get addColumnsToBuild =>
      'Ajoutez des colonnes pour construire\nun tableau pour cet espace';

  @override
  String get addAColumn => 'Ajouter une colonne';

  @override
  String countToday(int count) {
    return '$count aujourd\'hui';
  }

  @override
  String get takeOneOff => 'En retirer un aujourd\'hui';

  @override
  String get addOne => 'En ajouter un';

  @override
  String get dayStreak => 'jours d\'affilée';

  @override
  String get daysThisMonth => 'jours ce mois-ci';

  @override
  String get doneToday => 'Fait aujourd\'hui';

  @override
  String get markTodayDone => 'Marquer aujourd\'hui comme fait';

  @override
  String get remindAboutItem => 'Me rappeler cet élément';

  @override
  String get removeItem => 'Retirer l\'élément';

  @override
  String get listItem => 'Élément de liste';

  @override
  String get closeKeyboard => 'Fermer le clavier';

  @override
  String checkedItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments cochés',
      one: '1 élément coché',
    );
    return '$_temp0';
  }

  @override
  String get clearChecked => 'Effacer les cochés';

  @override
  String get widgetStep1 =>
      'Maintenez le doigt sur une zone vide de l\'écran d\'accueil.';

  @override
  String get widgetStep2 => 'Touchez le bouton + dans le coin.';

  @override
  String get widgetStep3 =>
      'Cherchez Skippy et choisissez une taille de widget.';

  @override
  String get addSkippyWidget => 'Ajouter un widget Skippy';

  @override
  String widgetChooseNote(String title) {
    return 'Maintenez le doigt sur le nouveau widget, touchez Modifier le widget, puis choisissez « $title ».';
  }

  @override
  String get widgetTickItems =>
      'Les éléments de liste peuvent être cochés directement depuis le widget.';

  @override
  String get gotIt => 'J\'ai compris';

  @override
  String get closeImage => 'Fermer l\'image';

  @override
  String imageOf(int index, int total) {
    return 'Image $index sur $total';
  }

  @override
  String get previousImage => 'Image précédente';

  @override
  String get nextImage => 'Image suivante';

  @override
  String get recordingUnsupported =>
      'L\'enregistrement audio n\'est pas pris en charge sur cet appareil.';

  @override
  String get microphoneFailed =>
      'Impossible d\'accéder au micro. Vérifiez les autorisations du micro et réessayez.';

  @override
  String get recording => 'Enregistrement';

  @override
  String get waitingMicrophone => 'En attente du micro…';

  @override
  String get saving => 'Enregistrement…';

  @override
  String get stop => 'Arrêter';

  @override
  String get copyCode => 'Copier le code';

  @override
  String get codeCopied => 'Code copié';

  @override
  String duplicatedAs(String title) {
    return 'Dupliquée sous « $title »';
  }

  @override
  String get open => 'Ouvrir';

  @override
  String cardSemantics(String action, String title) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'pick': 'Sélectionner',
      'unpick': 'Désélectionner',
      'other': 'Ouvrir',
    });
    return '$_temp0 $title';
  }

  @override
  String get untitledNoteLower => 'note sans titre';

  @override
  String get unpinNote => 'Désépingler la note';

  @override
  String get pinNote => 'Épingler la note';

  @override
  String get deselectNote => 'Désélectionner la note';

  @override
  String get selectNote => 'Sélectionner la note';

  @override
  String get aiEditingNote => 'L\'IA modifie la note';

  @override
  String get column => 'Colonne';

  @override
  String get moveTo => 'Déplacer vers';

  @override
  String get drawingFull => 'Ce dessin est plein. Commencez une autre note.';

  @override
  String penSize(int size) {
    return 'Taille du stylo $size';
  }

  @override
  String get eraser => 'Gomme';

  @override
  String get ink => 'Encre';

  @override
  String get pastedImageUnreadable => 'Impossible de lire l\'image collée';

  @override
  String get stopSummarizing => 'Arrêter le résumé';

  @override
  String get summarizePage => 'Résumer la page';

  @override
  String get openLink => 'Ouvrir le lien';

  @override
  String get takePhoto => 'Prendre une photo';

  @override
  String get chooseFromLibrary => 'Choisir dans la photothèque';

  @override
  String get chooseFromGallery => 'Choisir dans la galerie';

  @override
  String get noNotesToLink => 'Aucune note à lier';

  @override
  String noNotesMatch(String query) {
    return 'Aucune note ne correspond à « $query »';
  }

  @override
  String get links => 'Liens';

  @override
  String get linkedFrom => 'Liée depuis';

  @override
  String get audioPlay => 'Lire';

  @override
  String get audioPause => 'Pause';

  @override
  String get playbackSpeed => 'Vitesse de lecture';

  @override
  String get audioPosition => 'Position de lecture audio';

  @override
  String secondsOf(int position, int duration) {
    return '$position sur $duration secondes';
  }

  @override
  String get audioLoading => 'L\'audio se charge';

  @override
  String get transcribing => 'Transcription…';

  @override
  String get transcribeFailed => 'Impossible de transcrire cet enregistrement';

  @override
  String get summarizingLink => 'Résumé du lien';

  @override
  String get summarizingLinkEllipsis => 'Résumé du lien…';

  @override
  String moveNotesToColumn(int count) {
    return 'Déplacer $count notes vers une colonne';
  }

  @override
  String get playbackUnsupported =>
      'La lecture n\'est pas encore prise en charge sur cette plateforme. L\'enregistrement est conservé et se lit sur les applications mobile, macOS et web.';

  @override
  String get audioFailed =>
      'Impossible de lire cet enregistrement. Son format n\'est peut-être pas pris en charge sur cet appareil.';

  @override
  String get skippyLogo => 'Logo de Skippy';

  @override
  String get allDone => 'Tout est fait';

  @override
  String get somethingWentWrong =>
      'Un problème est survenu. Réessayez dans un instant.';

  @override
  String netTimeout(String host) {
    return '$host n\'a pas répondu à temps. Il est peut-être en cours de démarrage, ou injoignable depuis ce réseau.';
  }

  @override
  String netLookup(String host) {
    return 'Impossible de trouver $host. Vérifiez l\'adresse et que cet appareil peut la résoudre.';
  }

  @override
  String netRefused(String host) {
    return 'Rien ne répond à $host. Vérifiez le port et que le serveur fonctionne.';
  }

  @override
  String netTls(String host) {
    return 'Impossible d\'établir une connexion sécurisée avec $host. Son certificat HTTPS a été refusé ; un certificat auto-signé doit d\'abord être approuvé sur cet appareil.';
  }

  @override
  String netUnreachable(String host) {
    return 'Impossible de joindre $host. Vérifiez la connexion de cet appareil et que le serveur est accessible depuis celui-ci.';
  }

  @override
  String netBrowser(String host) {
    return 'Le navigateur n\'a pas pu joindre $host. Il est peut-être hors ligne, utilise un certificat non approuvé ou refuse cette origine.';
  }

  @override
  String get netBadAddress =>
      'Cette adresse de serveur n\'est pas valide. Elle doit commencer par http:// ou https://.';

  @override
  String netGeneric(String host) {
    return 'Impossible de joindre $host. Vérifiez l\'adresse du serveur et la connexion de cet appareil.';
  }

  @override
  String get theServer => 'le serveur';

  @override
  String get http400 => 'Le serveur a rejeté la requête (400).';

  @override
  String get http401 => 'Non connecté, ou la session a expiré (401).';

  @override
  String get http403 => 'Vous n\'y avez pas accès (403).';

  @override
  String httpNotSkippy(int code) {
    return 'Cette adresse n\'a pas répondu comme un serveur Skippy ($code). Vérifiez l\'URL du serveur.';
  }

  @override
  String get http408 => 'Le serveur a cessé d\'attendre la requête (408).';

  @override
  String get http409 =>
      'Cela entre en conflit avec un élément déjà enregistré (409).';

  @override
  String get http413 => 'Cela dépasse la taille acceptée par ce serveur (413).';

  @override
  String get http429 =>
      'Trop de requêtes, patientez un instant et réessayez (429).';

  @override
  String httpUnavailable(int code) {
    return 'Le serveur est indisponible pour le moment ($code). Il redémarre peut-être, ou se trouve derrière un proxy qui ne peut pas le joindre.';
  }

  @override
  String httpServerError(int code) {
    return 'Le serveur a rencontré une erreur ($code).';
  }

  @override
  String httpRefused(int code) {
    return 'Le serveur a refusé la requête ($code).';
  }

  @override
  String get chatSignIn => 'connectez-vous pour utiliser le chat';

  @override
  String get connectionLost => 'connexion perdue';

  @override
  String get unknownError => 'erreur inconnue';

  @override
  String get wrongCredentials => 'E-mail ou mot de passe incorrect';

  @override
  String get emailTaken => 'Cet e-mail est déjà enregistré';

  @override
  String get signInExpired => 'Cette connexion a expiré. Réessayez.';

  @override
  String get signInUnfinished => 'la connexion n\'a pas abouti';

  @override
  String get changeRejected => 'La modification a été refusée';

  @override
  String get chooseWorkspaceToRestore =>
      'Choisissez au moins un espace de travail à restaurer';

  @override
  String get connectBeforeRestore =>
      'Connectez-vous au serveur avant de restaurer une sauvegarde';

  @override
  String get connectBeforeImport =>
      'Connectez-vous au serveur avant d\'importer';

  @override
  String get connectForDemo =>
      'Connectez-vous au serveur pour ajouter la démonstration';

  @override
  String get connectBeforeDuplicate =>
      'Connectez-vous et terminez la synchronisation avant de dupliquer un espace de travail';

  @override
  String get restoreIncomplete => 'La restauration n\'a pas pu aboutir';

  @override
  String get importIncomplete => 'L\'import n\'a pas pu aboutir';

  @override
  String get unknownPlace => 'Lieu inconnu';

  @override
  String get inOneHour => 'Dans 1 heure';

  @override
  String get sharedTextNote => 'Note créée à partir du texte partagé';

  @override
  String sharedFilesNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Note créée à partir des fichiers partagés',
      one: 'Note créée à partir du fichier partagé',
    );
    return '$_temp0';
  }

  @override
  String saveFile(String name) {
    return 'Enregistrer $name';
  }

  @override
  String get remindersChannelHint =>
      'Rappels de notes programmés sur cet appareil';

  @override
  String get savedPlace => 'lieu enregistré';

  @override
  String arrivedAt(String place) {
    return 'Arrivé à $place';
  }

  @override
  String leftPlace(String place) {
    return 'Parti de $place';
  }

  @override
  String get reminder => 'Rappel';

  @override
  String get locationReminders => 'Rappels de lieu';

  @override
  String get locationRemindersHint =>
      'Rappels de notes déclenchés aux lieux enregistrés';

  @override
  String get locationGrantsNeeded =>
      'Autorisez les notifications et l\'accès à la position « toujours » pour que ce rappel fonctionne quand Skippy est fermé.';

  @override
  String get openSystemSettings => 'Réglages';

  @override
  String get keepTooLarge => 'L\'export doit être un zip de moins de 512 Mo';

  @override
  String get notAZip => 'Ce fichier n\'est pas un zip lisible';

  @override
  String get keepUnpackedTooLarge => 'L\'export décompressé dépasse 512 Mo';

  @override
  String get keepTooManyNotes => 'L\'export contient plus de 10 000 notes';

  @override
  String get keepNoNotes =>
      'Aucune note Google Keep n\'a été trouvée dans ce zip';

  @override
  String get backupTooLarge =>
      'La sauvegarde doit être un zip non vide de moins de 512 Mo';

  @override
  String get backupUnreadable =>
      'Ce fichier n\'est pas une sauvegarde Skippy lisible';

  @override
  String get backupUnsupported =>
      'Version de sauvegarde Skippy non prise en charge';

  @override
  String get myNotes => 'Mes notes';

  @override
  String get plainText => 'Texte brut';

  @override
  String rewriteTaskName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'concise': 'Rendre concis',
      'grammar': 'Corriger la grammaire',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String get starterWelcomeTitle => 'Bienvenue dans Skippy';

  @override
  String get starterChecklistTitle => 'Essayez une liste de tâches';

  @override
  String get starterGuideTitle => 'Façons de s\'organiser';

  @override
  String starterWelcomeBody(String checklist, String guide) {
    return 'Ces notes vous aideront à démarrer. Modifiez-les ou supprimez-les quand vous voulez.\n\n- $checklist montre comment fonctionnent les tâches et sous-tâches.\n- $guide présente les collections, tableaux, étiquettes et vues intelligentes.\n\n**À essayer**\n\n- Tapez `[[` dans une note pour la lier à une autre.\n- Continuez à écrire hors ligne. Vos modifications se synchronisent à la reconnexion.\n- Partagez une note, ou invitez quelqu\'un dans un espace de travail, pour y travailler ensemble.';
  }

  @override
  String get starterGuideBody =>
      'Les **collections** regroupent les notes liées. Chacune a sa propre disposition.\n\nLes **tableaux** sont une disposition de collection. Faites glisser les notes entre les colonnes.\n\nLes **étiquettes** traversent les collections. Tous les membres d\'un espace les partagent.\n\nLes **vues intelligentes** enregistrent une recherche, accessible en un clic.';

  @override
  String get starterItemTick => 'Cochez cette case';

  @override
  String get starterItemPlan => 'Organiser un week-end';

  @override
  String get starterItemTrain => 'Réserver le train';

  @override
  String get starterItemStay => 'Trouver un logement';

  @override
  String get dragToReorder => 'Glisser pour réordonner';

  @override
  String get suggestions => 'Suggestions';

  @override
  String get checkOff => 'Cocher';

  @override
  String get formatting => 'Mise en forme';

  @override
  String get trackerCount => 'Compteur';

  @override
  String get trackerHabit => 'Habitude';

  @override
  String get back => 'Retour';

  @override
  String get recordHint =>
      'Parlez, puis appuyez sur Arrêter pour enregistrer la note.';

  @override
  String get noteRestored => 'Note restaurée';

  @override
  String get restoreTo => 'Restaurer dans…';

  @override
  String get restoreHint => 'Retour dans sa collection';

  @override
  String get cannotBeUndone => 'Irréversible';

  @override
  String get deleteForeverTitle => 'Supprimer définitivement ?';

  @override
  String get deleteForeverBody =>
      'Cette note et ses fichiers seront supprimés définitivement.';

  @override
  String get working => 'En cours…';

  @override
  String get markNotDone => 'Marquer comme non fait';

  @override
  String get newListItem => 'Nouvel élément';

  @override
  String get findOrCreateLabel => 'Chercher ou créer une étiquette';

  @override
  String get typeToCreateLabel => 'Saisissez un nom pour créer une étiquette';

  @override
  String get copyCodeFailed => 'Impossible de copier le code';

  @override
  String get copyNoteFailed => 'Impossible de copier la note';

  @override
  String get llmChatMay => 'Le chat peut';

  @override
  String get keepImportFailed => 'Impossible d\'importer depuis Google Keep';

  @override
  String get savedServers => 'Serveurs enregistrés';

  @override
  String serverUseThis(String url) {
    return 'Utiliser $url';
  }

  @override
  String get serverChecking => 'Vérification';

  @override
  String get serverAddAnyway => 'Ajouter quand même';

  @override
  String get serverUrlInvalid =>
      'Saisissez une adresse comme https://notes.example.com';

  @override
  String get serverSigningInTo => 'Connexion à';

  @override
  String get serverChange => 'Changer';

  @override
  String serverCantReach(String host) {
    return 'Impossible de joindre $host';
  }

  @override
  String get serverCantReachHint =>
      'Il est peut-être arrêté, ou vous êtes hors ligne.';

  @override
  String get serverChangeServer => 'Changer de serveur';

  @override
  String get serverStepTitle => 'Où sont vos notes ?';

  @override
  String get serverAddLabel => 'Ajouter un serveur';

  @override
  String get serverAddressHint =>
      'http:// ou https://, le domaine, et le port s\'il y en a un.';

  @override
  String serverFound(String host) {
    return 'Skippy trouvé sur $host';
  }

  @override
  String get serverNoSkippy =>
      'Aucun serveur Skippy ne répond à cette adresse.';

  @override
  String serverClosed(String host) {
    return 'Cette page ne peut pas vérifier $host. Ouvrez-le pour vous y connecter.';
  }

  @override
  String serverOpen(String host) {
    return 'Ouvrir $host';
  }

  @override
  String get placeholderName => 'Marie Dupont';

  @override
  String get placeholderEmail => 'nom@example.com';

  @override
  String get placeholderPassword => 'Votre mot de passe';

  @override
  String get placeholderNewPassword => 'Au moins 6 caractères';

  @override
  String get placeholderConfirmPassword => 'Répétez le mot de passe';

  @override
  String get serverUseThisServer => 'Utiliser ce serveur';

  @override
  String get resetExpired => 'Ce lien a expiré';

  @override
  String get resetExpiredHint =>
      'Les liens de réinitialisation ne servent qu\'une fois et expirent au bout d\'une heure. Demandez-en un nouveau depuis la page de connexion.';

  @override
  String get chatSources => 'Sources';

  @override
  String get chatStopped => 'Arrêté';

  @override
  String get chatThinking => 'Réflexion';

  @override
  String get chatMessage => 'Message';

  @override
  String get chatConversation => 'Conversation';

  @override
  String get chatNoSearch =>
      'Le chat nécessite la recherche sémantique, qui n\'est pas configurée pour cet espace de travail.';

  @override
  String get chatOffOwner =>
      'Le chat IA est désactivé dans cet espace de travail.';

  @override
  String get chatOffMember =>
      'Le propriétaire de cet espace de travail a désactivé le chat IA.';

  @override
  String get chatNoProviderOwner =>
      'Connectez un fournisseur d\'IA pour discuter avec vos notes.';

  @override
  String get chatNoProviderMember =>
      'Le propriétaire de cet espace de travail n\'a pas encore connecté de fournisseur d\'IA.';

  @override
  String get chatSetUpAi => 'Configurer l\'IA';

  @override
  String get itemDonePrefix => 'Fait :';

  @override
  String get itemToDoPrefix => 'À faire :';

  @override
  String get historyChanges => 'Modifications';

  @override
  String get historyFullVersion => 'Version complète';

  @override
  String get historyNoTextChanges => 'Aucune modification du texte';

  @override
  String historyUnchangedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lignes inchangées',
      one: '1 ligne inchangée',
    );
    return '$_temp0';
  }

  @override
  String get historyLineAdded => 'Ajouté :';

  @override
  String get historyLineRemoved => 'Supprimé :';

  @override
  String chatReads(String place) {
    return 'Lit : $place';
  }

  @override
  String get chatReadsHint => 'Choisir les notes que le chat peut lire';

  @override
  String get chatReadsTitle => 'Notes que le chat peut lire';

  @override
  String get chatThisCollection => 'Cette collection';

  @override
  String get chatThisWorkspace => 'Cet espace de travail';

  @override
  String get chatAllWorkspacesHint => 'Et les notes partagées avec vous';

  @override
  String chatNotRead(String names) {
    return 'Non lus, chat IA désactivé : $names';
  }

  @override
  String chatNewNotesIn(String place) {
    return 'Les nouvelles notes vont dans $place';
  }

  @override
  String chatSearched(String place) {
    return 'Recherche dans : $place';
  }

  @override
  String get tokenAllWorkspacesHint =>
      'Inclut les espaces de travail rejoints ultérieurement';

  @override
  String get tokenPickWorkspace =>
      'Sélectionnez au moins un espace de travail.';

  @override
  String tokenWorkspaceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count espaces de travail',
      one: '1 espace de travail',
    );
    return '$_temp0';
  }

  @override
  String repeatEvery(String unit, int count) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'daily': 'Tous les $count jours',
      'weekly': 'Toutes les $count semaines',
      'monthly': 'Tous les $count mois',
      'other': 'Tous les $count ans',
    });
    return '$_temp0';
  }

  @override
  String repeatSpan(String unit, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jours',
      one: '1 jour',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count semaines',
      one: '1 semaine',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mois',
      one: '1 mois',
    );
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ans',
      one: '1 an',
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
      other: 'jours',
      one: 'jour',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'semaines',
      one: 'semaine',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mois',
      one: 'mois',
    );
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ans',
      one: 'an',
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
    return '$span une fois fait';
  }

  @override
  String get repeatCustom => 'Personnalisé…';

  @override
  String get repeatInterval => 'Intervalle';

  @override
  String get repeatStartsFrom => 'Le suivant se compte à partir de';

  @override
  String get repeatFromDate => 'La date';

  @override
  String get repeatFromDone => 'Quand c\'est fait';

  @override
  String get repeatFromDateHint =>
      'Revient à l\'heure prévue, que ce soit fait ou non.';

  @override
  String repeatFromDoneHint(String span) {
    return 'Revient $span après que vous l\'avez marqué comme fait.';
  }

  @override
  String get intervalDecrease => 'Intervalle plus court';

  @override
  String get intervalIncrease => 'Intervalle plus long';

  @override
  String doneNextReminder(String when) {
    return 'Fait. Prochain rappel : $when';
  }

  @override
  String get notifyDone => 'Fait';

  @override
  String get notifySnoozeHour => 'Dans 1 heure';

  @override
  String get allNotes => 'Toutes les notes';

  @override
  String get inOtherCollections => 'Dans les autres collections';

  @override
  String matchesElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count résultats dans les autres collections',
      one: '1 résultat dans les autres collections',
    );
    return '$_temp0';
  }

  @override
  String get showMatches => 'Afficher';

  @override
  String get conflictHint =>
      'Cette note a été modifiée à deux endroits. Choisissez ce que vous gardez.';

  @override
  String get conflictTitle => 'Quelle version voulez-vous ?';

  @override
  String get conflictMine => 'Votre version';

  @override
  String get conflictTheirs => 'L\'autre version';

  @override
  String get conflictMineHint => 'Modifiée sur cet appareil';

  @override
  String get conflictReview => 'Comparer et choisir';

  @override
  String get conflictKeepMine => 'Garder la mienne';

  @override
  String get conflictKeepTheirs => 'Garder l\'autre';

  @override
  String get conflictKeepBoth => 'Garder les deux';

  @override
  String get conflictKeepBothHint =>
      'Garder les deux enregistre la vôtre comme une note séparée.';

  @override
  String conflictCopyTitle(String title) {
    return '$title (ma version)';
  }

  @override
  String get conflictUnavailable =>
      'Impossible de charger l\'autre version. Vérifiez votre connexion et réessayez.';

  @override
  String noMatchesIn(String collection) {
    return 'Aucun résultat dans $collection';
  }

  @override
  String get assignee => 'Responsable';

  @override
  String get assign => 'Attribuer';

  @override
  String get assignTo => 'Attribuer à';

  @override
  String assignedTo(String name) {
    return 'Attribuée à $name';
  }

  @override
  String get noAssignee => 'Personne';

  @override
  String get templates => 'Modèles';

  @override
  String get template => 'Modèle';

  @override
  String get newTemplate => 'Nouveau modèle';

  @override
  String get saveAsTemplate => 'Enregistrer comme modèle';

  @override
  String get savedAsTemplate => 'Enregistrée dans les modèles';

  @override
  String get useTemplate => 'Utiliser le modèle';

  @override
  String get newFromTemplate => 'Nouvelle note depuis un modèle';

  @override
  String get startedFromTemplate => 'Nouvelle note créée à partir du modèle';

  @override
  String get emptyTemplates =>
      'Enregistrez une note comme modèle pour créer de nouvelles notes à partir d\'elle';
}
