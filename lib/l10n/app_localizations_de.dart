// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'QtO';

  @override
  String get navInbox => 'POSTEINGANG';

  @override
  String get navTasks => 'AUFGABEN';

  @override
  String get navNotes => 'NOTIZEN';

  @override
  String get navRoutine => 'ROUTINE';

  @override
  String get navStats => 'STATISTIK';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get aiSettingsTitle => 'KI-Einstellungen';

  @override
  String get aiSettingsRuntimeTitle => 'LOKALE KI-LAUFZEIT';

  @override
  String get themeLabel => 'Design';

  @override
  String get languageLabel => 'Sprache';

  @override
  String get appearanceSectionTitle => 'DARSTELLUNG';

  @override
  String get appBehaviorSectionTitle => 'APP-VERHALTEN';

  @override
  String get aiSectionTitle => 'KI';

  @override
  String get dataManagementSectionTitle => 'DATENVERWALTUNG';

  @override
  String get aboutSectionTitle => 'INFO';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeSystem => 'Systemstandard';

  @override
  String get chooseThemeTitle => 'Design wählen';

  @override
  String get chooseLanguageTitle => 'Sprache wählen';

  @override
  String get languageSystemDefault => 'Systemstandard';

  @override
  String get languageEnglish => 'Englisch';

  @override
  String get languageArabic => 'Arabisch';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageRussian => 'Russisch';

  @override
  String get settingsStatsSubtitle =>
      'Statistik-Zusatzfunktionen ein- oder ausblenden.';

  @override
  String get settingsAiSubtitle => 'Modell-, Backend- und Prüfsteuerung.';

  @override
  String get settingsDataSubtitle => 'Backups, Import und Wartungswerkzeuge.';

  @override
  String get settingsBackupsTitle => 'Backups verwalten';

  @override
  String get settingsBackupsSubtitle =>
      'ZIP-Backups erstellen, wiederherstellen, löschen oder teilen.';

  @override
  String get settingsImportTitle => 'Notizen importieren';

  @override
  String get settingsImportSubtitle =>
      'Importiere nur exportierte Notizdateien. ZIP-Backups werden über „Backups verwalten“ wiederhergestellt.';

  @override
  String get settingsMaintenanceTitle => 'Wartungswerkzeuge';

  @override
  String get settingsMaintenanceSubtitle =>
      'Diagnose, KI-Testwerkzeuge und kritische Aktionen.';

  @override
  String get settingsAboutSubtitle =>
      'Build-Identität und Datenschutzstatus dieser lokalen App.';

  @override
  String get settingsPrivacyTitle => 'Datenschutz';

  @override
  String get settingsPrivacySubtitle =>
      'Lokale KI standardmäßig | Modelldownloads sowie optionale Sprache/Berichte können das Internet nutzen';

  @override
  String get settingsExportDiagnosticsTitle => 'Diagnoseprotokoll exportieren';

  @override
  String get settingsExportDiagnosticsSubtitle =>
      'Temporärer Debug-Export mit KI-Zeiten, Notizfluss und nativen Logs.';

  @override
  String get settingsClearDiagnosticsTitle => 'Diagnoseprotokoll löschen';

  @override
  String get settingsClearDiagnosticsSubtitle =>
      'Nur temporäre App- und native KI-Diagnosen löschen.';

  @override
  String get settingsExportAiQualityReviewTitle =>
      'KI-Qualitätsprüfung exportieren';

  @override
  String get settingsAiScenarioToolsTitle => 'KI-Szenario-Werkzeuge';

  @override
  String get settingsAiScenarioToolsSubtitle =>
      'Smoke-Tests, Abdeckungsläufe, Lastwellen und Bereinigung.';

  @override
  String get settingsClearAllDataTitle => 'Alle Daten löschen';

  @override
  String get settingsClearAllDataSubtitle =>
      'App auf Standardwerte zurücksetzen.';

  @override
  String taskWeekOf(Object date) {
    return 'Woche von $date';
  }

  @override
  String get taskSortTooltip => 'Aufgaben sortieren';

  @override
  String get taskSortCustom => 'Benutzerdefiniert';

  @override
  String get taskSortPriority => 'Priorität';

  @override
  String get taskSortTime => 'Zeit';

  @override
  String get taskSortTitle => 'Titel';

  @override
  String get routineSortTooltip => 'Routinen sortieren';

  @override
  String get routineSortTime => 'Zeit';

  @override
  String get routineSortCustom => 'Benutzerdefinierte Reihenfolge';

  @override
  String get routineTodayLabel => 'Heute';

  @override
  String get routineChecklistSection => 'ROUTINEN-CHECKLISTE';

  @override
  String statsWeekOf(Object date) {
    return 'Woche von $date';
  }

  @override
  String get tasksTitle => 'Aufgaben';

  @override
  String get taskScopeYesterday => 'Gestern';

  @override
  String get taskScopeToday => 'Heute';

  @override
  String get taskScopeTomorrow => 'Morgen';

  @override
  String get taskScopeWeek => 'Woche';

  @override
  String get routineTitle => 'Routine';

  @override
  String get overviewTitle => 'Überblick';

  @override
  String get aiInboxTitle => 'KI-Posteingang';

  @override
  String get aiInboxPendingLabel => 'Ausstehend';

  @override
  String get aiInboxActiveLabel => 'KI aktiv';

  @override
  String get aiInboxInactiveLabel => 'KI inaktiv';

  @override
  String get aiInboxRetryableLabel => 'erneut möglich';

  @override
  String get aiInboxLoadToContinuePendingWork =>
      'KI laden, um ausstehende Arbeit fortzusetzen.';

  @override
  String get aiChatBackgroundNotesWaitingCanLoadOnSend =>
      'KI-Notizen warten im Hintergrund. Der Chat kann die KI beim Senden trotzdem laden.';

  @override
  String get aiInboxSectionActivityTitle => 'KI-Aktivität';

  @override
  String get aiInboxSectionActivitySubtitle =>
      'Warteschlange, Wiederholungen und Fehler.';

  @override
  String get aiInboxSectionPendingTitle => 'Ausstehende Vorschläge';

  @override
  String get aiInboxSectionPendingSubtitle =>
      'Vorschläge warten auf Bestätigung.';

  @override
  String get aiInboxAllClearTitle => 'Alles erledigt!';

  @override
  String get aiInboxAllClearSubtitle =>
      'Schreibe eine Notiz und die KI stellt Fortschritt und Vorschläge hier zur Prüfung bereit.';

  @override
  String get notesSearchHint => 'QtO durchsuchen';

  @override
  String get notesEmptyTitle => 'Noch keine Notizen';

  @override
  String get notesEmptySubtitle =>
      'Tippe auf +, um deine erste Notiz zu erfassen.';

  @override
  String get notesSearchEmptyTitle => 'Keine Notizen gefunden';

  @override
  String get notesSearchEmptySubtitle =>
      'Versuche einen anderen Titel oder ein anderes Stichwort.';

  @override
  String get routineEmptyTitle =>
      'Noch keine aktiven Routinen. Erstelle unten eine.';

  @override
  String get statsRoutineSignals => 'ROUTINEN-SIGNALE';

  @override
  String get statsTaskHealth => 'AUFGABENSTATUS';

  @override
  String get statsInsights => 'ERKENNTNISSE';

  @override
  String get statsTopRoutineStreaks => 'BESTE ROUTINENSERIEN';

  @override
  String get statsTotalNotes => 'Notizen gesamt';

  @override
  String get statsNotesThisWeek => 'Notizen diese Woche';

  @override
  String get statsTodayTasks => 'Heutige Aufgaben';

  @override
  String get statsAllTimeDone => 'Insgesamt erledigt';

  @override
  String get statsPersonalScore => 'Persönlicher Wert';

  @override
  String get statsOptIn => 'Optional';

  @override
  String get statsWeeklyTaskProductivity =>
      'Wöchentliche Aufgabenproduktivität';

  @override
  String get statsCompleted => 'Erledigt';

  @override
  String get statsOverdue => 'Überfällig';

  @override
  String get statsWeeklyRoutineProgress => 'Wöchentlicher Routinenfortschritt';

  @override
  String statsWeeklyRoutineProgressSubtitle(Object completed, Object expected) {
    return '$completed/$expected Routinen in dieser Woche abgeschlossen.';
  }

  @override
  String get statsRoutineHeatmap => 'Routinen-Heatmap';

  @override
  String get statsRoutineHeatmapSubtitle =>
      'Die letzten vier Wochen der Routinen-Konsistenz.';

  @override
  String statsScheduledRoutinesDone(Object completed, Object expected) {
    return '$completed/$expected geplante Routinen erledigt';
  }

  @override
  String statsPersonalScoreSummary(
      Object routineRate, Object taskRate, Object tasksCompletedToday) {
    return 'Routine $routineRate% | Aufgabe $taskRate% | $tasksCompletedToday Aufgaben heute erledigt';
  }

  @override
  String statsStreakLast30Days(Object scheduleSummary, Object completionRate) {
    return '$scheduleSummary | $completionRate% in den letzten 30 Tagen';
  }

  @override
  String statsStreakDays(Object days) {
    return '$days Tag';
  }

  @override
  String get statsNoStreaks =>
      'Noch keine aktiven Serien. Erledige Routinen regelmäßig.';

  @override
  String get showPersonalScoreLabel => 'Persönlichen Wert anzeigen';

  @override
  String get commonOk => 'OK';

  @override
  String get commonCancel => 'Abbrechen';

  @override
  String get commonContinue => 'Weiter';

  @override
  String genericErrorMessage(Object error) {
    return 'Fehler: $error';
  }

  @override
  String get settingsAppearanceSubtitle =>
      'Themen- und Anzeigeeinstellungen für die App-Oberfläche.';

  @override
  String get settingsBehaviorSubtitle =>
      'Optionale Extras für die Statistikseite.';

  @override
  String get settingsShowScoreCardTitle => 'Punktekarte in Statistik anzeigen';

  @override
  String get settingsShowScoreCardSubtitle =>
      'Blendet die persönliche Punktekarte auf der Statistikseite ein.';

  @override
  String get settingsVersionLabel => 'v1.0.2';

  @override
  String get panelLabelsTitle => 'Labels';

  @override
  String get panelLabelsSubtitle => 'Labels und Filter verwalten';

  @override
  String get panelTrashTitle => 'Papierkorb';

  @override
  String get panelTrashSubtitle => 'Gelöschte Elemente';

  @override
  String get panelArchiveTitle => 'Archiv';

  @override
  String get panelArchiveSubtitle => 'Archivierte Notizen';

  @override
  String get panelThermalTitle => 'Thermik & Leistung';

  @override
  String get panelSecurityTitle => 'Sicherheit & Datenschutz';

  @override
  String get panelSecuritySubtitle => 'Offline-Schutz und geplante Optionen';

  @override
  String get panelDataTitle => 'Daten & Export';

  @override
  String get panelDataSubtitle => 'Backups, Import und Wiederherstellung';

  @override
  String get settingsPrivacyPlannedSubtitle =>
      'Lokale KI bleibt auf dem Gerät; Modelldownloads sowie optionale Sprache/Berichte können das Internet nutzen.';

  @override
  String get settingsPrivacyPlannedMessage =>
      'Notizen und lokale KI bleiben auf diesem Gerät. Modelldownloads benötigen das Internet. Wenn Spracherkennung auf dem Gerät nicht verfügbar ist, nutzt die Spracheingabe den konfigurierten Systemanbieter nur nach deiner Zustimmung; dieser kann Audio online verarbeiten. Das Senden eines KI-Berichts ist ebenfalls eine ausdrückliche Online-Aktion.';

  @override
  String get settingsClearAllDataConfirmTitle => 'Alle Daten löschen?';

  @override
  String get settingsClearAllDataConfirmMessage =>
      'Dadurch werden alle Notizen, Aufgaben, Routinen, KI-Vorschläge und temporären Diagnoseprotokolle dauerhaft gelöscht. Lokale Modelldateien bleiben erhalten. Diese Aktion kann nicht rückgängig gemacht werden.';

  @override
  String get settingsClearAllDataSuccess => 'Alle Daten wurden gelöscht.';

  @override
  String get settingsScenarioCleanupTitle => 'KI-Szenario-Notizen bereinigen';

  @override
  String get settingsScenarioCleanupSubtitle =>
      'Synthetische Diagnose-Notizen von diesem Gerät entfernen.';

  @override
  String get settingsFinalConfirmationTitle => 'Letzte Bestätigung';

  @override
  String get settingsFinalConfirmationMessage =>
      'Beantworte diese Frage, um das Löschen aller Daten zu bestätigen.';

  @override
  String get settingsFinalConfirmationQuestion => 'Was ist 2 + 2?';

  @override
  String get settingsFinalConfirmationHint => 'Antwort eingeben';

  @override
  String get settingsDeleteEverythingAction => 'Alles löschen';

  @override
  String get noteImportTitle => 'Notizen importieren';

  @override
  String get noteImportDescription =>
      'Wähle eine aus QtO exportierte Notizdatei oder nutze unten eine der zuletzt lokal exportierten Notizdateien. Dieser Bildschirm importiert nur Notizdateien wie .txt, .md oder .json. ZIP-Backups werden über „Backups verwalten“ wiederhergestellt und ersetzen die aktuellen App-Daten.';

  @override
  String get noteImportLocalFilesTitle => 'Lokal exportierte Notizdateien';

  @override
  String get noteImportLocalFilesEmpty =>
      'Es wurden noch keine lokal exportierten Notizdateien gefunden. Nutze zuerst „Notiz exportieren“ oder füge unten Notiztext ein.';

  @override
  String get noteImportLocalFileAction => 'Datei importieren';

  @override
  String get noteImportPasteSectionTitle => 'Notiztext oder JSON einfügen';

  @override
  String get noteImportHint =>
      'Schreibe oder füge hier Notiztext ein...\n\nDu kannst auch exportiertes Notiz-JSON einfügen, wenn du es hast.';

  @override
  String get noteImportAction => 'Importieren';

  @override
  String noteImportSuccessMessage(Object count) {
    return '$count Notiz(en) importiert.';
  }

  @override
  String get backupManagerTitle => 'Lokale Backups';

  @override
  String get backupManagerDescription =>
      'Erstelle ein vollständiges App-Backup, speichere eine Kopie auf deinem Gerät, stelle eine lokale ZIP-Datei wieder her, stelle eine ZIP-Datei aus dem Speicher wieder her oder teile ein Backup über das Systemmenü.';

  @override
  String get backupManagerCreateButton => 'Backup erstellen';

  @override
  String get backupManagerRestoreFromFileButton => 'Aus Datei wiederherstellen';

  @override
  String get backupManagerEmptyState =>
      'Noch keine Backups. Erstelle eines in diesem Dialog.';

  @override
  String get backupManagerRestoreButton => 'Wiederherstellen';

  @override
  String get backupManagerSaveCopyButton => 'Kopie speichern';

  @override
  String get backupManagerShareButton => 'Backup teilen';

  @override
  String get backupManagerDeleteButton => 'Löschen';

  @override
  String backupManagerCreatedMessage(Object fileName) {
    return 'Backup erstellt: $fileName';
  }

  @override
  String get backupManagerRestoreConfirmTitle => 'Backup wiederherstellen?';

  @override
  String backupManagerRestoreConfirmMessage(Object fileName) {
    return 'Dadurch werden die aktuellen App-Daten durch $fileName ersetzt.';
  }

  @override
  String backupManagerRestoredMessage(
      Object notes, Object tasks, Object routines) {
    return '$notes Notizen, $tasks Aufgaben und $routines Routinen wurden wiederhergestellt.';
  }

  @override
  String get backupManagerShareExportText => 'QtO-Backup-Export';

  @override
  String get backupManagerSaveCopyChooserTitle => 'Backup-Kopie speichern';

  @override
  String backupManagerSavedToDeviceMessage(Object fileName) {
    return '$fileName wurde auf deinem Gerät gespeichert.';
  }

  @override
  String get backupManagerSaveUnavailableMessage =>
      'Eine Kopie konnte nicht auf deinem Gerät gespeichert werden.';

  @override
  String get backupManagerShareChooserTitle => 'Backup teilen';

  @override
  String get backupManagerShareOpenedMessage =>
      'Teilen-Menü geöffnet. Wähle die Ziel-App aus.';

  @override
  String get backupManagerShareUnavailableMessage =>
      'Teilen ist auf dieser Plattform nicht verfügbar.';

  @override
  String get backupManagerDeleteConfirmTitle => 'Backup löschen?';

  @override
  String backupManagerDeleteConfirmMessage(Object fileName) {
    return '$fileName aus dem lokalen Speicher entfernen?';
  }

  @override
  String backupManagerDeletedMessage(Object fileName) {
    return '$fileName wurde gelöscht.';
  }

  @override
  String get commonSave => 'Speichern';

  @override
  String get commonDelete => 'Löschen';

  @override
  String get aiReviewOriginalNote => 'Originalnotiz';

  @override
  String get aiReviewRefinedNote => 'Bereinigte Notiz';

  @override
  String get aiReviewShowOriginalNote => 'Originalnotiz anzeigen';

  @override
  String get aiReviewShowRefinedNote => 'Bereinigte Notiz anzeigen';

  @override
  String get aiReviewNoSuggestions => 'Keine Vorschläge';

  @override
  String aiReviewSuggestionCount(Object count) {
    return '$count Vorschläge zur Prüfung';
  }

  @override
  String get aiReviewReviewAll => 'Alle prüfen';

  @override
  String get aiReviewClearSelection => 'Auswahl löschen';

  @override
  String get aiReviewAllSelected => 'Alle ausgewählt';

  @override
  String aiReviewSelectedCount(Object count) {
    return '$count ausgewählt';
  }

  @override
  String get aiReviewNoActiveSuggestions =>
      'Für diese Notiz gibt es keine aktiven Vorschläge.';

  @override
  String get aiReviewRecovered => 'Wiederhergestellt';

  @override
  String get aiReviewDismissSuggestion => 'Vorschlag verwerfen';

  @override
  String get aiReviewEditSuggestion => 'Vorschlag bearbeiten';

  @override
  String get aiReviewAddSelected => 'Auswahl hinzufügen';

  @override
  String get aiReviewAddAndClearRest => 'Hinzufügen und Rest verwerfen';

  @override
  String aiReviewErrorLoadingSuggestions(Object error) {
    return 'Fehler beim Laden der Vorschläge: $error';
  }

  @override
  String get aiReviewStatusNeedsAnotherTry => 'KI braucht einen neuen Versuch';

  @override
  String get aiReviewStatusRetryingOnce => 'KI versucht es noch einmal';

  @override
  String get aiReviewStatusWorking => 'KI verarbeitet diese Notiz';

  @override
  String get aiReviewStatusQueued => 'KI steht in der Warteschlange';

  @override
  String get aiReviewStatusLabel => 'KI-Status';

  @override
  String get aiReviewStatusFailedMessage =>
      'Die KI konnte diese Notiz nicht abschließen.';

  @override
  String get aiReviewStatusProcessingMessage =>
      'Diese Notiz wird noch verarbeitet.';

  @override
  String get aiReviewDismiss => 'Verwerfen';

  @override
  String get aiReviewRetryingNote =>
      'KI wird für diese Notiz erneut gestartet.';

  @override
  String get aiReviewRetryAi => 'KI erneut starten';

  @override
  String get aiReviewNoTextAvailable => 'Kein Text verfügbar.';

  @override
  String get aiReviewSuggestionsUpdated => 'Vorschläge aktualisiert.';

  @override
  String get aiReviewSuggestionsRejected => 'Vorschläge verworfen.';

  @override
  String aiReviewAppliedMessage(Object count, Object message) {
    return '$count übernommen. $message';
  }

  @override
  String get aiReviewEditSuggestionTitle => 'Vorschlag bearbeiten';

  @override
  String get aiReviewFieldTitle => 'Titel';

  @override
  String get aiReviewFieldDetails => 'Details';

  @override
  String get aiReviewFieldCategory => 'Kategorie';

  @override
  String get aiReviewSetDueDate => 'Fälligkeitsdatum setzen';

  @override
  String get aiReviewSetStart => 'Start setzen';

  @override
  String get aiReviewSetEnd => 'Ende setzen';

  @override
  String aiReviewStartsAt(Object date) {
    return 'Startet $date';
  }

  @override
  String aiReviewDueAt(Object date) {
    return 'Fällig $date';
  }

  @override
  String aiReviewDateRange(Object start, Object end) {
    return '$start - $end';
  }

  @override
  String get aiChatDefaultTitle => 'KI-Chat';

  @override
  String aiChatErrorLoadingNotes(Object error) {
    return 'Notizen konnten nicht geladen werden: $error';
  }

  @override
  String get aiChatCameraUnavailable =>
      'Kameraufnahme ist auf diesem Gerät nicht verfügbar.';

  @override
  String get aiChatPhotoSelectionUnavailable =>
      'Fotoauswahl ist auf diesem Gerät nicht verfügbar.';

  @override
  String get aiChatAttachedPhotoTitle => 'Angehängtes Foto';

  @override
  String get aiChatVoiceUnavailable =>
      'Spracheingabe ist auf diesem Gerät nicht verfügbar.';

  @override
  String get aiChatVoicePermissionUnavailable =>
      'Spracheingabe ist nicht verfügbar oder die Berechtigung wurde verweigert.';

  @override
  String get aiChatHistoryTitle => 'Chatverlauf';

  @override
  String get aiChatHistoryTooltip => 'Chatverlauf';

  @override
  String get aiChatNewChatTooltip => 'Neuer Chat';

  @override
  String get aiChatPromptTestLocal =>
      'Hilf mir, diesen lokalen KI-Chat zu testen.';

  @override
  String get aiChatPromptThreeIdeas => 'Gib mir 3 Ideen für heute.';

  @override
  String get aiChatPromptRewrite => 'Formuliere diese Nachricht klarer um.';

  @override
  String get aiChatEmptyTitle => 'Neue KI-Unterhaltung starten';

  @override
  String get aiChatEmptySubtitle =>
      'Tippe oder sprich zuerst und sende, wenn du bereit bist.';

  @override
  String get aiChatBusyMessage =>
      'Die KI antwortet noch. Warte, bis sie fertig ist.';

  @override
  String get aiChatReplyFailed => 'Antwort fehlgeschlagen';

  @override
  String get aiChatReplyFailedMessage =>
      'Die KI-Antwort konnte nicht erzeugt werden.';

  @override
  String get aiChatPhotoAttached => 'Foto angehängt';

  @override
  String get aiChatCopy => 'Kopieren';

  @override
  String get aiChatSaveNote => 'Notiz speichern';

  @override
  String get aiChatAddTask => 'Aufgabe hinzufügen';

  @override
  String get aiChatAddRoutine => 'Routine hinzufügen';

  @override
  String get aiChatAddToNote => 'Zu Notiz hinzufügen';

  @override
  String get aiChatCopiedToClipboard => 'In die Zwischenablage kopiert.';

  @override
  String get aiChatNewNoteTitle => 'Neue Notiz';

  @override
  String get aiChatImageOnlyDecisionReason =>
      'Die KI-Bereinigung wird für reine Bildnotizen übersprungen.';

  @override
  String get aiChatSavedFromChatDecisionReason =>
      'Aus dem KI-Chat gespeichert.';

  @override
  String get aiChatSavedAsNewNote => 'Als neue Notiz gespeichert.';

  @override
  String get aiChatAddToNoteTitle => 'Zu Notiz hinzufügen';

  @override
  String aiChatAddedToNote(Object title) {
    return 'Zu $title hinzugefügt.';
  }

  @override
  String get aiChatSavedAsTask => 'Als Aufgabe gespeichert.';

  @override
  String get aiChatSavedAsRoutine => 'Als Routine gespeichert.';

  @override
  String get aiChatThinking => 'Denke nach...';

  @override
  String get aiChatAnalyzingImage => 'Bild wird analysiert...';

  @override
  String get aiChatWaitingForFirstWords => 'Warten auf die ersten Wörter';

  @override
  String get aiChatChooseNoteTarget =>
      'Wähle, welche Notiz diesen Chatinhalt erhalten soll.';

  @override
  String get aiChatNoNotesAvailable =>
      'Noch keine Notizen vorhanden. Nutze zuerst „Notiz speichern“.';

  @override
  String aiChatClipboardImageLabel(Object fileName) {
    return '[Bild aus dem KI-Chat: $fileName]';
  }

  @override
  String get aiChatChoosePhoto => 'Foto auswählen';

  @override
  String get aiChatTakePhoto => 'Foto aufnehmen';

  @override
  String get aiChatAskAnything => 'Frag die KI alles';

  @override
  String get aiChatListening => 'Höre zu...';

  @override
  String get aiChatVoiceInput => 'Spracheingabe';

  @override
  String aiChatStatusPaused(Object active, Object queued) {
    return 'KI-Notizen pausiert, während du chattest. Aktiv $active, in Warteschlange $queued.';
  }

  @override
  String aiChatStatusActive(Object active, Object queued) {
    return 'KI-Notizen: aktiv $active, in Warteschlange $queued.';
  }

  @override
  String get aiChatNoSavedChats => 'Noch keine gespeicherten Chats.';

  @override
  String get aiChatStartNewChatAction => 'Neuen Chat starten';

  @override
  String aiInboxActiveWithStatus(Object status) {
    return 'KI aktiv, $status';
  }

  @override
  String get aiRuntimeLoadAction => 'KI laden';

  @override
  String get aiRuntimeUnloadAction => 'KI entladen';

  @override
  String get aiRuntimePauseQueueAction => 'Warteschlange pausieren';

  @override
  String get aiRuntimeResumeQueueAction => 'Warteschlange fortsetzen';

  @override
  String get aiRuntimeLoadDialogTitle => 'KI laden?';

  @override
  String get aiRuntimeLoadDialogMessage =>
      'QtO lädt jetzt das lokale KI-Modell. Das kann ein paar Sekunden dauern und Arbeitsspeicher belegen.';

  @override
  String get aiRuntimeUnloadDialogTitle => 'KI entladen?';

  @override
  String get aiRuntimeUnloadDialogMessage =>
      'Aktuelle KI-Arbeit stoppt und wartende Notizen warten, bis du die KI wieder lädst.';

  @override
  String get aiRuntimeStatusResting => 'KI ruht';

  @override
  String get aiRuntimeStatusLoading => 'KI wird geladen';

  @override
  String get aiRuntimeStatusUnloading => 'KI wird entladen';

  @override
  String get aiRuntimeStatusLoaded => 'KI geladen';

  @override
  String get aiRuntimeStatusUnloaded => 'KI entladen';

  @override
  String get aiCoolingQuickBreakLabel => 'Kurze Abkühlpause';

  @override
  String get aiCoolingWarmLabel =>
      'Gerät leicht warm. Sicherer KI-Modus ist aktiv.';

  @override
  String get aiCoolingDownLabel => 'Kühlt ab';

  @override
  String get aiCoolingQuickBreakMessage =>
      'QtO legt zwischen Notizjobs eine kurze Abkühlpause ein.';

  @override
  String get aiCoolingWarmMessage =>
      'Dein Gerät ist leicht warm, was bei lokaler KI normal ist. QtO legt bei Bedarf eine Abkühlpause ein. Eine kurze Pause ist optional.';

  @override
  String get aiCoolingHotMessage =>
      'Dein Gerät ist wärmer als üblich. QtO macht eine kurze Abkühlpause, um Leistung und Akkugesundheit zu schützen.';

  @override
  String get aiCoolingCriticalMessage =>
      'Gerät zu heiß. Die KI bleibt pausiert, bis es abgekühlt ist.';

  @override
  String aiCoolingTimerRemaining(Object time) {
    return 'Kühlt ab: noch $time';
  }
}
