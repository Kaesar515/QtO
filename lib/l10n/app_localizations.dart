import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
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
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('ru')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'QtO'**
  String get appTitle;

  /// No description provided for @navInbox.
  ///
  /// In en, this message translates to:
  /// **'INBOX'**
  String get navInbox;

  /// No description provided for @navTasks.
  ///
  /// In en, this message translates to:
  /// **'TASKS'**
  String get navTasks;

  /// No description provided for @navNotes.
  ///
  /// In en, this message translates to:
  /// **'NOTES'**
  String get navNotes;

  /// No description provided for @navRoutine.
  ///
  /// In en, this message translates to:
  /// **'ROUTINE'**
  String get navRoutine;

  /// No description provided for @navStats.
  ///
  /// In en, this message translates to:
  /// **'STATS'**
  String get navStats;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @aiSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Settings'**
  String get aiSettingsTitle;

  /// No description provided for @aiSettingsRuntimeTitle.
  ///
  /// In en, this message translates to:
  /// **'LOCAL AI RUNTIME'**
  String get aiSettingsRuntimeTitle;

  /// No description provided for @themeLabel.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeLabel;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// No description provided for @appearanceSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'APPEARANCE'**
  String get appearanceSectionTitle;

  /// No description provided for @appBehaviorSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'APP BEHAVIOR'**
  String get appBehaviorSectionTitle;

  /// No description provided for @aiSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get aiSectionTitle;

  /// No description provided for @dataManagementSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'DATA MANAGEMENT'**
  String get dataManagementSectionTitle;

  /// No description provided for @aboutSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'ABOUT'**
  String get aboutSectionTitle;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light Mode'**
  String get themeLight;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get themeSystem;

  /// No description provided for @chooseThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Theme'**
  String get chooseThemeTitle;

  /// No description provided for @chooseLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Language'**
  String get chooseLanguageTitle;

  /// No description provided for @languageSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get languageSystemDefault;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get languageArabic;

  /// No description provided for @languageGerman.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get languageGerman;

  /// No description provided for @languageRussian.
  ///
  /// In en, this message translates to:
  /// **'Russian'**
  String get languageRussian;

  /// No description provided for @settingsStatsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show or hide statistics-only extras.'**
  String get settingsStatsSubtitle;

  /// No description provided for @settingsAiSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Model, backend, and review controls.'**
  String get settingsAiSubtitle;

  /// No description provided for @settingsDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Backups, imports, and maintenance tools.'**
  String get settingsDataSubtitle;

  /// No description provided for @settingsBackupsTitle.
  ///
  /// In en, this message translates to:
  /// **'Manage Backups'**
  String get settingsBackupsTitle;

  /// No description provided for @settingsBackupsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create, restore, save, or share ZIP backups.'**
  String get settingsBackupsSubtitle;

  /// No description provided for @settingsImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Notes'**
  String get settingsImportTitle;

  /// No description provided for @settingsImportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Import note export files only. ZIP backups are restored from Manage Backups.'**
  String get settingsImportSubtitle;

  /// No description provided for @settingsMaintenanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Maintenance Tools'**
  String get settingsMaintenanceTitle;

  /// No description provided for @settingsMaintenanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics, AI testing tools, and destructive actions.'**
  String get settingsMaintenanceSubtitle;

  /// No description provided for @settingsAboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Build identity and privacy posture for this local app.'**
  String get settingsAboutSubtitle;

  /// No description provided for @settingsPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsPrivacyTitle;

  /// No description provided for @settingsPrivacySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local AI by default | Model downloads and optional voice/reporting may use the Internet'**
  String get settingsPrivacySubtitle;

  /// No description provided for @settingsExportDiagnosticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Diagnostics Log'**
  String get settingsExportDiagnosticsTitle;

  /// No description provided for @settingsExportDiagnosticsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Temporary debugging export with AI timings, note flow, and native logs.'**
  String get settingsExportDiagnosticsSubtitle;

  /// No description provided for @settingsClearDiagnosticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear Diagnostics Log'**
  String get settingsClearDiagnosticsTitle;

  /// No description provided for @settingsClearDiagnosticsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Delete temporary app and native AI diagnostics only.'**
  String get settingsClearDiagnosticsSubtitle;

  /// No description provided for @settingsExportAiQualityReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Export AI Quality Review'**
  String get settingsExportAiQualityReviewTitle;

  /// No description provided for @settingsAiScenarioToolsTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Scenario Tools'**
  String get settingsAiScenarioToolsTitle;

  /// No description provided for @settingsAiScenarioToolsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Smoke tests, coverage runs, load waves, and cleanup.'**
  String get settingsAiScenarioToolsSubtitle;

  /// No description provided for @settingsClearAllDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear All Data'**
  String get settingsClearAllDataTitle;

  /// No description provided for @settingsClearAllDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reset app to defaults.'**
  String get settingsClearAllDataSubtitle;

  /// No description provided for @taskWeekOf.
  ///
  /// In en, this message translates to:
  /// **'Week of {date}'**
  String taskWeekOf(Object date);

  /// No description provided for @taskSortTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sort tasks'**
  String get taskSortTooltip;

  /// No description provided for @taskSortCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get taskSortCustom;

  /// No description provided for @taskSortPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get taskSortPriority;

  /// No description provided for @taskSortTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get taskSortTime;

  /// No description provided for @taskSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get taskSortTitle;

  /// No description provided for @routineSortTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sort routines'**
  String get routineSortTooltip;

  /// No description provided for @routineSortTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get routineSortTime;

  /// No description provided for @routineSortCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom order'**
  String get routineSortCustom;

  /// No description provided for @routineTodayLabel.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get routineTodayLabel;

  /// No description provided for @routineChecklistSection.
  ///
  /// In en, this message translates to:
  /// **'ROUTINE CHECKLIST'**
  String get routineChecklistSection;

  /// No description provided for @statsWeekOf.
  ///
  /// In en, this message translates to:
  /// **'Week of {date}'**
  String statsWeekOf(Object date);

  /// No description provided for @tasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasksTitle;

  /// No description provided for @taskScopeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get taskScopeYesterday;

  /// No description provided for @taskScopeToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get taskScopeToday;

  /// No description provided for @taskScopeTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get taskScopeTomorrow;

  /// No description provided for @taskScopeWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get taskScopeWeek;

  /// No description provided for @routineTitle.
  ///
  /// In en, this message translates to:
  /// **'Routine'**
  String get routineTitle;

  /// No description provided for @overviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get overviewTitle;

  /// No description provided for @aiInboxTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Inbox'**
  String get aiInboxTitle;

  /// No description provided for @aiInboxPendingLabel.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get aiInboxPendingLabel;

  /// No description provided for @aiInboxActiveLabel.
  ///
  /// In en, this message translates to:
  /// **'AI Active'**
  String get aiInboxActiveLabel;

  /// No description provided for @aiInboxInactiveLabel.
  ///
  /// In en, this message translates to:
  /// **'AI Inactive'**
  String get aiInboxInactiveLabel;

  /// No description provided for @aiInboxRetryableLabel.
  ///
  /// In en, this message translates to:
  /// **'retryable'**
  String get aiInboxRetryableLabel;

  /// No description provided for @aiInboxLoadToContinuePendingWork.
  ///
  /// In en, this message translates to:
  /// **'Load AI to continue pending work.'**
  String get aiInboxLoadToContinuePendingWork;

  /// No description provided for @aiChatBackgroundNotesWaitingCanLoadOnSend.
  ///
  /// In en, this message translates to:
  /// **'Background AI notes are waiting. Chat can still load AI when you send.'**
  String get aiChatBackgroundNotesWaitingCanLoadOnSend;

  /// No description provided for @aiInboxSectionActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Activity'**
  String get aiInboxSectionActivityTitle;

  /// No description provided for @aiInboxSectionActivitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Queued work, retries, and failures.'**
  String get aiInboxSectionActivitySubtitle;

  /// No description provided for @aiInboxSectionPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Pending Suggestions'**
  String get aiInboxSectionPendingTitle;

  /// No description provided for @aiInboxSectionPendingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Suggestions waiting for approval.'**
  String get aiInboxSectionPendingSubtitle;

  /// No description provided for @aiInboxAllClearTitle.
  ///
  /// In en, this message translates to:
  /// **'All clear!'**
  String get aiInboxAllClearTitle;

  /// No description provided for @aiInboxAllClearSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Write a note and the AI will queue live progress and suggestions here for review.'**
  String get aiInboxAllClearSubtitle;

  /// No description provided for @notesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search QtO'**
  String get notesSearchHint;

  /// No description provided for @notesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No notes yet'**
  String get notesEmptyTitle;

  /// No description provided for @notesEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap + to capture your first note.'**
  String get notesEmptySubtitle;

  /// No description provided for @notesSearchEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No notes match this search'**
  String get notesSearchEmptyTitle;

  /// No description provided for @notesSearchEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Try a different title or keyword.'**
  String get notesSearchEmptySubtitle;

  /// No description provided for @routineEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No active routines yet. Create one below.'**
  String get routineEmptyTitle;

  /// No description provided for @statsRoutineSignals.
  ///
  /// In en, this message translates to:
  /// **'ROUTINE SIGNALS'**
  String get statsRoutineSignals;

  /// No description provided for @statsTaskHealth.
  ///
  /// In en, this message translates to:
  /// **'TASK HEALTH'**
  String get statsTaskHealth;

  /// No description provided for @statsInsights.
  ///
  /// In en, this message translates to:
  /// **'INSIGHTS'**
  String get statsInsights;

  /// No description provided for @statsTopRoutineStreaks.
  ///
  /// In en, this message translates to:
  /// **'TOP ROUTINE STREAKS'**
  String get statsTopRoutineStreaks;

  /// No description provided for @statsTotalNotes.
  ///
  /// In en, this message translates to:
  /// **'Total Notes'**
  String get statsTotalNotes;

  /// No description provided for @statsNotesThisWeek.
  ///
  /// In en, this message translates to:
  /// **'Notes This Week'**
  String get statsNotesThisWeek;

  /// No description provided for @statsTodayTasks.
  ///
  /// In en, this message translates to:
  /// **'Today Tasks'**
  String get statsTodayTasks;

  /// No description provided for @statsAllTimeDone.
  ///
  /// In en, this message translates to:
  /// **'All-time Done'**
  String get statsAllTimeDone;

  /// No description provided for @statsPersonalScore.
  ///
  /// In en, this message translates to:
  /// **'Personal score'**
  String get statsPersonalScore;

  /// No description provided for @statsOptIn.
  ///
  /// In en, this message translates to:
  /// **'Opt-in'**
  String get statsOptIn;

  /// No description provided for @statsWeeklyTaskProductivity.
  ///
  /// In en, this message translates to:
  /// **'Weekly task productivity'**
  String get statsWeeklyTaskProductivity;

  /// No description provided for @statsCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statsCompleted;

  /// No description provided for @statsOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get statsOverdue;

  /// No description provided for @statsWeeklyRoutineProgress.
  ///
  /// In en, this message translates to:
  /// **'Weekly routine progress'**
  String get statsWeeklyRoutineProgress;

  /// No description provided for @statsWeeklyRoutineProgressSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{completed}/{expected} routine checkoffs completed this week.'**
  String statsWeeklyRoutineProgressSubtitle(Object completed, Object expected);

  /// No description provided for @statsRoutineHeatmap.
  ///
  /// In en, this message translates to:
  /// **'Routine heatmap'**
  String get statsRoutineHeatmap;

  /// No description provided for @statsRoutineHeatmapSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The last four weeks of routine consistency.'**
  String get statsRoutineHeatmapSubtitle;

  /// No description provided for @statsScheduledRoutinesDone.
  ///
  /// In en, this message translates to:
  /// **'{completed}/{expected} scheduled routines done'**
  String statsScheduledRoutinesDone(Object completed, Object expected);

  /// No description provided for @statsPersonalScoreSummary.
  ///
  /// In en, this message translates to:
  /// **'Routine {routineRate}% | Task {taskRate}% | {tasksCompletedToday} tasks done today'**
  String statsPersonalScoreSummary(
      Object routineRate, Object taskRate, Object tasksCompletedToday);

  /// No description provided for @statsStreakLast30Days.
  ///
  /// In en, this message translates to:
  /// **'{scheduleSummary} | {completionRate}% last 30d'**
  String statsStreakLast30Days(Object scheduleSummary, Object completionRate);

  /// No description provided for @statsStreakDays.
  ///
  /// In en, this message translates to:
  /// **'{days} day'**
  String statsStreakDays(Object days);

  /// No description provided for @statsNoStreaks.
  ///
  /// In en, this message translates to:
  /// **'No active streaks yet. Start completing routines consistently.'**
  String get statsNoStreaks;

  /// No description provided for @showPersonalScoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Show Personal Score'**
  String get showPersonalScoreLabel;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @genericErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String genericErrorMessage(Object error);

  /// No description provided for @settingsAppearanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Theme and display preferences for the app shell.'**
  String get settingsAppearanceSubtitle;

  /// No description provided for @settingsBehaviorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Optional extras for the Statistics page.'**
  String get settingsBehaviorSubtitle;

  /// No description provided for @settingsShowScoreCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Show score card in Statistics'**
  String get settingsShowScoreCardTitle;

  /// No description provided for @settingsShowScoreCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adds the personal score card to the Statistics page.'**
  String get settingsShowScoreCardSubtitle;

  /// No description provided for @settingsVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'v1.0.2'**
  String get settingsVersionLabel;

  /// No description provided for @panelLabelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Labels'**
  String get panelLabelsTitle;

  /// No description provided for @panelLabelsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage labels and filters'**
  String get panelLabelsSubtitle;

  /// No description provided for @panelTrashTitle.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get panelTrashTitle;

  /// No description provided for @panelTrashSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Deleted items'**
  String get panelTrashSubtitle;

  /// No description provided for @panelArchiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get panelArchiveTitle;

  /// No description provided for @panelArchiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Archived notes'**
  String get panelArchiveSubtitle;

  /// No description provided for @panelThermalTitle.
  ///
  /// In en, this message translates to:
  /// **'Thermal & Performance'**
  String get panelThermalTitle;

  /// No description provided for @panelSecurityTitle.
  ///
  /// In en, this message translates to:
  /// **'Security & Privacy'**
  String get panelSecurityTitle;

  /// No description provided for @panelSecuritySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Offline protection and planned controls'**
  String get panelSecuritySubtitle;

  /// No description provided for @panelDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Data & Export'**
  String get panelDataTitle;

  /// No description provided for @panelDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Backups, imports, and restore tools'**
  String get panelDataSubtitle;

  /// No description provided for @settingsPrivacyPlannedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local AI stays on-device; model downloads and optional voice/reporting may use the Internet.'**
  String get settingsPrivacyPlannedSubtitle;

  /// No description provided for @settingsPrivacyPlannedMessage.
  ///
  /// In en, this message translates to:
  /// **'Notes and local AI stay on this device. Model downloads need the Internet. If on-device speech is unavailable, voice uses the configured system provider only after your consent and that provider may process audio online. Sending an AI report is also an explicit online action.'**
  String get settingsPrivacyPlannedMessage;

  /// No description provided for @settingsClearAllDataConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear All Data?'**
  String get settingsClearAllDataConfirmTitle;

  /// No description provided for @settingsClearAllDataConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This will permanently delete all notes, tasks, routines, AI suggestions, and temporary diagnostics logs. Local model files are kept. This action cannot be undone.'**
  String get settingsClearAllDataConfirmMessage;

  /// No description provided for @settingsClearAllDataSuccess.
  ///
  /// In en, this message translates to:
  /// **'All data cleared.'**
  String get settingsClearAllDataSuccess;

  /// No description provided for @settingsScenarioCleanupTitle.
  ///
  /// In en, this message translates to:
  /// **'Clean AI Scenario Notes'**
  String get settingsScenarioCleanupTitle;

  /// No description provided for @settingsScenarioCleanupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove synthetic diagnostic notes from this device.'**
  String get settingsScenarioCleanupSubtitle;

  /// No description provided for @settingsFinalConfirmationTitle.
  ///
  /// In en, this message translates to:
  /// **'Final Confirmation'**
  String get settingsFinalConfirmationTitle;

  /// No description provided for @settingsFinalConfirmationMessage.
  ///
  /// In en, this message translates to:
  /// **'To confirm deleting everything, answer this check.'**
  String get settingsFinalConfirmationMessage;

  /// No description provided for @settingsFinalConfirmationQuestion.
  ///
  /// In en, this message translates to:
  /// **'What is 2 + 2?'**
  String get settingsFinalConfirmationQuestion;

  /// No description provided for @settingsFinalConfirmationHint.
  ///
  /// In en, this message translates to:
  /// **'Type the answer'**
  String get settingsFinalConfirmationHint;

  /// No description provided for @settingsDeleteEverythingAction.
  ///
  /// In en, this message translates to:
  /// **'Delete everything'**
  String get settingsDeleteEverythingAction;

  /// No description provided for @noteImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Notes'**
  String get noteImportTitle;

  /// No description provided for @noteImportDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose a note export file from QtO, or use one of the recent local note exports below. This screen imports note files only like .txt, .md, or .json. ZIP backups are restored from Manage Backups and replace the current app data.'**
  String get noteImportDescription;

  /// No description provided for @noteImportLocalFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent local note export files'**
  String get noteImportLocalFilesTitle;

  /// No description provided for @noteImportLocalFilesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No locally exported note files were found yet. Use Export note first or choose a file from storage.'**
  String get noteImportLocalFilesEmpty;

  /// No description provided for @noteImportLocalFileAction.
  ///
  /// In en, this message translates to:
  /// **'Import file'**
  String get noteImportLocalFileAction;

  /// No description provided for @noteImportPasteSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste note text or JSON'**
  String get noteImportPasteSectionTitle;

  /// No description provided for @noteImportHint.
  ///
  /// In en, this message translates to:
  /// **'Write or paste note text here...\n\nYou can also paste exported note JSON if you have it.'**
  String get noteImportHint;

  /// No description provided for @noteImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get noteImportAction;

  /// No description provided for @noteImportSuccessMessage.
  ///
  /// In en, this message translates to:
  /// **'{count} note(s) imported.'**
  String noteImportSuccessMessage(Object count);

  /// No description provided for @backupManagerTitle.
  ///
  /// In en, this message translates to:
  /// **'Local Backups'**
  String get backupManagerTitle;

  /// No description provided for @backupManagerDescription.
  ///
  /// In en, this message translates to:
  /// **'Create a full app backup, save a copy to your device, restore a local ZIP, restore a ZIP from device storage, or share a backup through the system share sheet.'**
  String get backupManagerDescription;

  /// No description provided for @backupManagerCreateButton.
  ///
  /// In en, this message translates to:
  /// **'Create backup'**
  String get backupManagerCreateButton;

  /// No description provided for @backupManagerRestoreFromFileButton.
  ///
  /// In en, this message translates to:
  /// **'Restore from file'**
  String get backupManagerRestoreFromFileButton;

  /// No description provided for @backupManagerEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No backups yet. Create one from this dialog.'**
  String get backupManagerEmptyState;

  /// No description provided for @backupManagerRestoreButton.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get backupManagerRestoreButton;

  /// No description provided for @backupManagerSaveCopyButton.
  ///
  /// In en, this message translates to:
  /// **'Save copy'**
  String get backupManagerSaveCopyButton;

  /// No description provided for @backupManagerShareButton.
  ///
  /// In en, this message translates to:
  /// **'Share backup'**
  String get backupManagerShareButton;

  /// No description provided for @backupManagerDeleteButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get backupManagerDeleteButton;

  /// No description provided for @backupManagerCreatedMessage.
  ///
  /// In en, this message translates to:
  /// **'Backup created: {fileName}. Use Save copy to store it on your device.'**
  String backupManagerCreatedMessage(Object fileName);

  /// No description provided for @backupManagerRestoreConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore backup?'**
  String get backupManagerRestoreConfirmTitle;

  /// No description provided for @backupManagerRestoreConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This replaces the current app data with {fileName}.'**
  String backupManagerRestoreConfirmMessage(Object fileName);

  /// No description provided for @backupManagerRestoredMessage.
  ///
  /// In en, this message translates to:
  /// **'Restored {notes} notes, {tasks} tasks, and {routines} routines.'**
  String backupManagerRestoredMessage(
      Object notes, Object tasks, Object routines);

  /// No description provided for @backupManagerShareExportText.
  ///
  /// In en, this message translates to:
  /// **'QtO backup export'**
  String get backupManagerShareExportText;

  /// No description provided for @backupManagerSaveCopyChooserTitle.
  ///
  /// In en, this message translates to:
  /// **'Save backup copy'**
  String get backupManagerSaveCopyChooserTitle;

  /// No description provided for @backupManagerSavedToDeviceMessage.
  ///
  /// In en, this message translates to:
  /// **'{fileName} saved to your device.'**
  String backupManagerSavedToDeviceMessage(Object fileName);

  /// No description provided for @backupManagerSaveUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'Could not save a copy to your device.'**
  String get backupManagerSaveUnavailableMessage;

  /// No description provided for @backupManagerShareChooserTitle.
  ///
  /// In en, this message translates to:
  /// **'Share backup'**
  String get backupManagerShareChooserTitle;

  /// No description provided for @backupManagerShareOpenedMessage.
  ///
  /// In en, this message translates to:
  /// **'Share sheet opened. Choose the target app you want.'**
  String get backupManagerShareOpenedMessage;

  /// No description provided for @backupManagerShareUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'Share is unavailable on this platform.'**
  String get backupManagerShareUnavailableMessage;

  /// No description provided for @backupManagerDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete backup?'**
  String get backupManagerDeleteConfirmTitle;

  /// No description provided for @backupManagerDeleteConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Remove {fileName} from local storage?'**
  String backupManagerDeleteConfirmMessage(Object fileName);

  /// No description provided for @backupManagerDeletedMessage.
  ///
  /// In en, this message translates to:
  /// **'{fileName} deleted.'**
  String backupManagerDeletedMessage(Object fileName);

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @aiReviewOriginalNote.
  ///
  /// In en, this message translates to:
  /// **'Original note'**
  String get aiReviewOriginalNote;

  /// No description provided for @aiReviewRefinedNote.
  ///
  /// In en, this message translates to:
  /// **'Refined note'**
  String get aiReviewRefinedNote;

  /// No description provided for @aiReviewShowOriginalNote.
  ///
  /// In en, this message translates to:
  /// **'Show original note'**
  String get aiReviewShowOriginalNote;

  /// No description provided for @aiReviewShowRefinedNote.
  ///
  /// In en, this message translates to:
  /// **'Show refined note'**
  String get aiReviewShowRefinedNote;

  /// No description provided for @aiReviewNoSuggestions.
  ///
  /// In en, this message translates to:
  /// **'No suggestions'**
  String get aiReviewNoSuggestions;

  /// No description provided for @aiReviewSuggestionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} suggestions to review'**
  String aiReviewSuggestionCount(Object count);

  /// No description provided for @aiReviewReviewAll.
  ///
  /// In en, this message translates to:
  /// **'Review all'**
  String get aiReviewReviewAll;

  /// No description provided for @aiReviewClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get aiReviewClearSelection;

  /// No description provided for @aiReviewAllSelected.
  ///
  /// In en, this message translates to:
  /// **'All selected'**
  String get aiReviewAllSelected;

  /// No description provided for @aiReviewSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String aiReviewSelectedCount(Object count);

  /// No description provided for @aiReviewNoActiveSuggestions.
  ///
  /// In en, this message translates to:
  /// **'No active suggestions for this note.'**
  String get aiReviewNoActiveSuggestions;

  /// No description provided for @aiReviewRecovered.
  ///
  /// In en, this message translates to:
  /// **'Recovered'**
  String get aiReviewRecovered;

  /// No description provided for @aiReviewDismissSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Dismiss suggestion'**
  String get aiReviewDismissSuggestion;

  /// No description provided for @aiReviewEditSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Edit suggestion'**
  String get aiReviewEditSuggestion;

  /// No description provided for @aiReviewAddSelected.
  ///
  /// In en, this message translates to:
  /// **'Add selected'**
  String get aiReviewAddSelected;

  /// No description provided for @aiReviewAddAndClearRest.
  ///
  /// In en, this message translates to:
  /// **'Add and clear rest'**
  String get aiReviewAddAndClearRest;

  /// No description provided for @aiReviewErrorLoadingSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Error loading suggestions: {error}'**
  String aiReviewErrorLoadingSuggestions(Object error);

  /// No description provided for @aiReviewStatusNeedsAnotherTry.
  ///
  /// In en, this message translates to:
  /// **'AI needs another try'**
  String get aiReviewStatusNeedsAnotherTry;

  /// No description provided for @aiReviewStatusRetryingOnce.
  ///
  /// In en, this message translates to:
  /// **'AI is retrying once'**
  String get aiReviewStatusRetryingOnce;

  /// No description provided for @aiReviewStatusWorking.
  ///
  /// In en, this message translates to:
  /// **'AI is working on this note'**
  String get aiReviewStatusWorking;

  /// No description provided for @aiReviewStatusQueued.
  ///
  /// In en, this message translates to:
  /// **'AI is queued'**
  String get aiReviewStatusQueued;

  /// No description provided for @aiReviewStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'AI status'**
  String get aiReviewStatusLabel;

  /// No description provided for @aiReviewStatusFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'AI could not finish this note.'**
  String get aiReviewStatusFailedMessage;

  /// No description provided for @aiReviewStatusProcessingMessage.
  ///
  /// In en, this message translates to:
  /// **'This note is still being processed.'**
  String get aiReviewStatusProcessingMessage;

  /// No description provided for @aiReviewDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get aiReviewDismiss;

  /// No description provided for @aiReviewRetryingNote.
  ///
  /// In en, this message translates to:
  /// **'Retrying AI for this note.'**
  String get aiReviewRetryingNote;

  /// No description provided for @aiReviewRetryAi.
  ///
  /// In en, this message translates to:
  /// **'Retry AI'**
  String get aiReviewRetryAi;

  /// No description provided for @aiReviewNoTextAvailable.
  ///
  /// In en, this message translates to:
  /// **'No text available.'**
  String get aiReviewNoTextAvailable;

  /// No description provided for @aiReviewSuggestionsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Suggestions updated.'**
  String get aiReviewSuggestionsUpdated;

  /// No description provided for @aiReviewSuggestionsRejected.
  ///
  /// In en, this message translates to:
  /// **'Suggestions rejected.'**
  String get aiReviewSuggestionsRejected;

  /// No description provided for @aiReviewAppliedMessage.
  ///
  /// In en, this message translates to:
  /// **'{count} applied. {message}'**
  String aiReviewAppliedMessage(Object count, Object message);

  /// No description provided for @aiReviewEditSuggestionTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Suggestion'**
  String get aiReviewEditSuggestionTitle;

  /// No description provided for @aiReviewFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get aiReviewFieldTitle;

  /// No description provided for @aiReviewFieldDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get aiReviewFieldDetails;

  /// No description provided for @aiReviewFieldCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get aiReviewFieldCategory;

  /// No description provided for @aiReviewSetDueDate.
  ///
  /// In en, this message translates to:
  /// **'Set due date'**
  String get aiReviewSetDueDate;

  /// No description provided for @aiReviewSetStart.
  ///
  /// In en, this message translates to:
  /// **'Set start'**
  String get aiReviewSetStart;

  /// No description provided for @aiReviewSetEnd.
  ///
  /// In en, this message translates to:
  /// **'Set end'**
  String get aiReviewSetEnd;

  /// No description provided for @aiReviewStartsAt.
  ///
  /// In en, this message translates to:
  /// **'Starts {date}'**
  String aiReviewStartsAt(Object date);

  /// No description provided for @aiReviewDueAt.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String aiReviewDueAt(Object date);

  /// No description provided for @aiReviewDateRange.
  ///
  /// In en, this message translates to:
  /// **'{start} - {end}'**
  String aiReviewDateRange(Object start, Object end);

  /// No description provided for @aiChatDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Chat'**
  String get aiChatDefaultTitle;

  /// No description provided for @aiChatErrorLoadingNotes.
  ///
  /// In en, this message translates to:
  /// **'Failed to load notes: {error}'**
  String aiChatErrorLoadingNotes(Object error);

  /// No description provided for @aiChatCameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Camera capture is unavailable on this device.'**
  String get aiChatCameraUnavailable;

  /// No description provided for @aiChatPhotoSelectionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Photo selection is unavailable on this device.'**
  String get aiChatPhotoSelectionUnavailable;

  /// No description provided for @aiChatAttachedPhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Attached Photo'**
  String get aiChatAttachedPhotoTitle;

  /// No description provided for @aiChatVoiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice input is unavailable on this device.'**
  String get aiChatVoiceUnavailable;

  /// No description provided for @aiChatVoicePermissionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice input is unavailable or permission was denied.'**
  String get aiChatVoicePermissionUnavailable;

  /// No description provided for @aiChatHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat History'**
  String get aiChatHistoryTitle;

  /// No description provided for @aiChatHistoryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Chat history'**
  String get aiChatHistoryTooltip;

  /// No description provided for @aiChatNewChatTooltip.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get aiChatNewChatTooltip;

  /// No description provided for @aiChatPromptTestLocal.
  ///
  /// In en, this message translates to:
  /// **'Help me test this local AI chat.'**
  String get aiChatPromptTestLocal;

  /// No description provided for @aiChatPromptThreeIdeas.
  ///
  /// In en, this message translates to:
  /// **'Give me 3 ideas for today.'**
  String get aiChatPromptThreeIdeas;

  /// No description provided for @aiChatPromptRewrite.
  ///
  /// In en, this message translates to:
  /// **'Rewrite this message more clearly.'**
  String get aiChatPromptRewrite;

  /// No description provided for @aiChatEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Start a new AI chat'**
  String get aiChatEmptyTitle;

  /// No description provided for @aiChatEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Type or speak first, then send when you are ready.'**
  String get aiChatEmptySubtitle;

  /// No description provided for @aiChatBusyMessage.
  ///
  /// In en, this message translates to:
  /// **'AI is still replying. Wait for it to finish first.'**
  String get aiChatBusyMessage;

  /// No description provided for @aiChatReplyFailed.
  ///
  /// In en, this message translates to:
  /// **'Reply failed'**
  String get aiChatReplyFailed;

  /// No description provided for @aiChatReplyFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'The AI reply could not be generated.'**
  String get aiChatReplyFailedMessage;

  /// No description provided for @aiChatPhotoAttached.
  ///
  /// In en, this message translates to:
  /// **'Photo attached'**
  String get aiChatPhotoAttached;

  /// No description provided for @aiChatCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get aiChatCopy;

  /// No description provided for @aiChatSaveNote.
  ///
  /// In en, this message translates to:
  /// **'Save note'**
  String get aiChatSaveNote;

  /// No description provided for @aiChatAddTask.
  ///
  /// In en, this message translates to:
  /// **'Add task'**
  String get aiChatAddTask;

  /// No description provided for @aiChatAddRoutine.
  ///
  /// In en, this message translates to:
  /// **'Add routine'**
  String get aiChatAddRoutine;

  /// No description provided for @aiChatAddToNote.
  ///
  /// In en, this message translates to:
  /// **'Add to note'**
  String get aiChatAddToNote;

  /// No description provided for @aiChatCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard.'**
  String get aiChatCopiedToClipboard;

  /// No description provided for @aiChatNewNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'New Note'**
  String get aiChatNewNoteTitle;

  /// No description provided for @aiChatImageOnlyDecisionReason.
  ///
  /// In en, this message translates to:
  /// **'AI refinement is skipped for image-only notes.'**
  String get aiChatImageOnlyDecisionReason;

  /// No description provided for @aiChatSavedFromChatDecisionReason.
  ///
  /// In en, this message translates to:
  /// **'Saved from AI chat.'**
  String get aiChatSavedFromChatDecisionReason;

  /// No description provided for @aiChatSavedAsNewNote.
  ///
  /// In en, this message translates to:
  /// **'Saved as a new note.'**
  String get aiChatSavedAsNewNote;

  /// No description provided for @aiChatAddToNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Add To Note'**
  String get aiChatAddToNoteTitle;

  /// No description provided for @aiChatAddedToNote.
  ///
  /// In en, this message translates to:
  /// **'Added to {title}.'**
  String aiChatAddedToNote(Object title);

  /// No description provided for @aiChatSavedAsTask.
  ///
  /// In en, this message translates to:
  /// **'Saved as a task.'**
  String get aiChatSavedAsTask;

  /// No description provided for @aiChatSavedAsRoutine.
  ///
  /// In en, this message translates to:
  /// **'Saved as a routine.'**
  String get aiChatSavedAsRoutine;

  /// No description provided for @aiChatThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking...'**
  String get aiChatThinking;

  /// No description provided for @aiChatAnalyzingImage.
  ///
  /// In en, this message translates to:
  /// **'Analyzing image...'**
  String get aiChatAnalyzingImage;

  /// No description provided for @aiChatWaitingForFirstWords.
  ///
  /// In en, this message translates to:
  /// **'Waiting for first words'**
  String get aiChatWaitingForFirstWords;

  /// No description provided for @aiChatChooseNoteTarget.
  ///
  /// In en, this message translates to:
  /// **'Choose which note should receive this chat content.'**
  String get aiChatChooseNoteTarget;

  /// No description provided for @aiChatNoNotesAvailable.
  ///
  /// In en, this message translates to:
  /// **'No notes available yet. Use \"Save note\" first.'**
  String get aiChatNoNotesAvailable;

  /// No description provided for @aiChatClipboardImageLabel.
  ///
  /// In en, this message translates to:
  /// **'[Image from AI chat: {fileName}]'**
  String aiChatClipboardImageLabel(Object fileName);

  /// No description provided for @aiChatChoosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get aiChatChoosePhoto;

  /// No description provided for @aiChatTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get aiChatTakePhoto;

  /// No description provided for @aiChatAskAnything.
  ///
  /// In en, this message translates to:
  /// **'Ask the AI anything'**
  String get aiChatAskAnything;

  /// No description provided for @aiChatListening.
  ///
  /// In en, this message translates to:
  /// **'Listening...'**
  String get aiChatListening;

  /// No description provided for @aiChatVoiceInput.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get aiChatVoiceInput;

  /// No description provided for @aiChatStatusPaused.
  ///
  /// In en, this message translates to:
  /// **'AI notes paused while you chat. Active {active}, queued {queued}.'**
  String aiChatStatusPaused(Object active, Object queued);

  /// No description provided for @aiChatStatusActive.
  ///
  /// In en, this message translates to:
  /// **'AI notes: active {active}, queued {queued}.'**
  String aiChatStatusActive(Object active, Object queued);

  /// No description provided for @aiChatNoSavedChats.
  ///
  /// In en, this message translates to:
  /// **'No saved chats yet.'**
  String get aiChatNoSavedChats;

  /// No description provided for @aiChatStartNewChatAction.
  ///
  /// In en, this message translates to:
  /// **'Start new chat'**
  String get aiChatStartNewChatAction;

  /// No description provided for @aiInboxActiveWithStatus.
  ///
  /// In en, this message translates to:
  /// **'AI Active, {status}'**
  String aiInboxActiveWithStatus(Object status);

  /// No description provided for @aiRuntimeLoadAction.
  ///
  /// In en, this message translates to:
  /// **'Load AI'**
  String get aiRuntimeLoadAction;

  /// No description provided for @aiRuntimeUnloadAction.
  ///
  /// In en, this message translates to:
  /// **'Unload AI'**
  String get aiRuntimeUnloadAction;

  /// No description provided for @aiRuntimePauseQueueAction.
  ///
  /// In en, this message translates to:
  /// **'Pause queue'**
  String get aiRuntimePauseQueueAction;

  /// No description provided for @aiRuntimeResumeQueueAction.
  ///
  /// In en, this message translates to:
  /// **'Resume queue'**
  String get aiRuntimeResumeQueueAction;

  /// No description provided for @aiRuntimeLoadDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Load AI?'**
  String get aiRuntimeLoadDialogTitle;

  /// No description provided for @aiRuntimeLoadDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'QtO will load the local AI model now. This may take a few seconds and use memory.'**
  String get aiRuntimeLoadDialogMessage;

  /// No description provided for @aiRuntimeUnloadDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Unload AI?'**
  String get aiRuntimeUnloadDialogTitle;

  /// No description provided for @aiRuntimeUnloadDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'Current AI work will stop and queued notes will wait until you load AI again.'**
  String get aiRuntimeUnloadDialogMessage;

  /// No description provided for @aiRuntimeStatusResting.
  ///
  /// In en, this message translates to:
  /// **'AI resting'**
  String get aiRuntimeStatusResting;

  /// No description provided for @aiRuntimeStatusLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading AI'**
  String get aiRuntimeStatusLoading;

  /// No description provided for @aiRuntimeStatusUnloading.
  ///
  /// In en, this message translates to:
  /// **'Unloading AI'**
  String get aiRuntimeStatusUnloading;

  /// No description provided for @aiRuntimeStatusLoaded.
  ///
  /// In en, this message translates to:
  /// **'AI loaded'**
  String get aiRuntimeStatusLoaded;

  /// No description provided for @aiRuntimeStatusUnloaded.
  ///
  /// In en, this message translates to:
  /// **'AI unloaded'**
  String get aiRuntimeStatusUnloaded;

  /// No description provided for @aiCoolingQuickBreakLabel.
  ///
  /// In en, this message translates to:
  /// **'Quick cool-down break'**
  String get aiCoolingQuickBreakLabel;

  /// No description provided for @aiCoolingWarmLabel.
  ///
  /// In en, this message translates to:
  /// **'Device a bit warm. Safer AI mode is on.'**
  String get aiCoolingWarmLabel;

  /// No description provided for @aiCoolingDownLabel.
  ///
  /// In en, this message translates to:
  /// **'Cooling down'**
  String get aiCoolingDownLabel;

  /// No description provided for @aiCoolingQuickBreakMessage.
  ///
  /// In en, this message translates to:
  /// **'QtO is taking a quick cool-down break between note jobs.'**
  String get aiCoolingQuickBreakMessage;

  /// No description provided for @aiCoolingWarmMessage.
  ///
  /// In en, this message translates to:
  /// **'Your device is a bit warm, which is normal during local AI work. QtO will take a cooling break if needed. A short break is optional.'**
  String get aiCoolingWarmMessage;

  /// No description provided for @aiCoolingHotMessage.
  ///
  /// In en, this message translates to:
  /// **'Your device is hotter than usual. QtO is taking a short cooling break to protect performance and battery health.'**
  String get aiCoolingHotMessage;

  /// No description provided for @aiCoolingCriticalMessage.
  ///
  /// In en, this message translates to:
  /// **'Device too hot. AI is paused until it cools down.'**
  String get aiCoolingCriticalMessage;

  /// No description provided for @aiCoolingTimerRemaining.
  ///
  /// In en, this message translates to:
  /// **'Cooling down: {time} remaining'**
  String aiCoolingTimerRemaining(Object time);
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
      <String>['ar', 'de', 'en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
