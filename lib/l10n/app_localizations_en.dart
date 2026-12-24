// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'QtO';

  @override
  String get navInbox => 'INBOX';

  @override
  String get navTasks => 'TASKS';

  @override
  String get navNotes => 'NOTES';

  @override
  String get navRoutine => 'ROUTINE';

  @override
  String get navStats => 'STATS';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get aiSettingsTitle => 'AI Settings';

  @override
  String get aiSettingsRuntimeTitle => 'LOCAL AI RUNTIME';

  @override
  String get themeLabel => 'Theme';

  @override
  String get languageLabel => 'Language';

  @override
  String get appearanceSectionTitle => 'APPEARANCE';

  @override
  String get appBehaviorSectionTitle => 'APP BEHAVIOR';

  @override
  String get aiSectionTitle => 'AI';

  @override
  String get dataManagementSectionTitle => 'DATA MANAGEMENT';

  @override
  String get aboutSectionTitle => 'ABOUT';

  @override
  String get themeDark => 'Dark Mode';

  @override
  String get themeLight => 'Light Mode';

  @override
  String get themeSystem => 'System Default';

  @override
  String get chooseThemeTitle => 'Choose Theme';

  @override
  String get chooseLanguageTitle => 'Choose Language';

  @override
  String get languageSystemDefault => 'System Default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'Arabic';

  @override
  String get languageGerman => 'German';

  @override
  String get languageRussian => 'Russian';

  @override
  String get settingsStatsSubtitle => 'Show or hide statistics-only extras.';

  @override
  String get settingsAiSubtitle => 'Model, backend, and review controls.';

  @override
  String get settingsDataSubtitle => 'Backups, imports, and maintenance tools.';

  @override
  String get settingsBackupsTitle => 'Manage Backups';

  @override
  String get settingsBackupsSubtitle =>
      'Create, restore, save, or share ZIP backups.';

  @override
  String get settingsImportTitle => 'Import Notes';

  @override
  String get settingsImportSubtitle =>
      'Import note export files only. ZIP backups are restored from Manage Backups.';

  @override
  String get settingsMaintenanceTitle => 'Maintenance Tools';

  @override
  String get settingsMaintenanceSubtitle =>
      'Diagnostics, AI testing tools, and destructive actions.';

  @override
  String get settingsAboutSubtitle =>
      'Build identity and privacy posture for this local app.';

  @override
  String get settingsPrivacyTitle => 'Privacy';

  @override
  String get settingsPrivacySubtitle =>
      'Local AI by default | Model downloads and optional voice/reporting may use the Internet';

  @override
  String get settingsExportDiagnosticsTitle => 'Export Diagnostics Log';

  @override
  String get settingsExportDiagnosticsSubtitle =>
      'Temporary debugging export with AI timings, note flow, and native logs.';

  @override
  String get settingsClearDiagnosticsTitle => 'Clear Diagnostics Log';

  @override
  String get settingsClearDiagnosticsSubtitle =>
      'Delete temporary app and native AI diagnostics only.';

  @override
  String get settingsExportAiQualityReviewTitle => 'Export AI Quality Review';

  @override
  String get settingsAiScenarioToolsTitle => 'AI Scenario Tools';

  @override
  String get settingsAiScenarioToolsSubtitle =>
      'Smoke tests, coverage runs, load waves, and cleanup.';

  @override
  String get settingsClearAllDataTitle => 'Clear All Data';

  @override
  String get settingsClearAllDataSubtitle => 'Reset app to defaults.';

  @override
  String taskWeekOf(Object date) {
    return 'Week of $date';
  }

  @override
  String get taskSortTooltip => 'Sort tasks';

  @override
  String get taskSortCustom => 'Custom';

  @override
  String get taskSortPriority => 'Priority';

  @override
  String get taskSortTime => 'Time';

  @override
  String get taskSortTitle => 'Title';

  @override
  String get routineSortTooltip => 'Sort routines';

  @override
  String get routineSortTime => 'Time';

  @override
  String get routineSortCustom => 'Custom order';

  @override
  String get routineTodayLabel => 'Today';

  @override
  String get routineChecklistSection => 'ROUTINE CHECKLIST';

  @override
  String statsWeekOf(Object date) {
    return 'Week of $date';
  }

  @override
  String get tasksTitle => 'Tasks';

  @override
  String get taskScopeYesterday => 'Yesterday';

  @override
  String get taskScopeToday => 'Today';

  @override
  String get taskScopeTomorrow => 'Tomorrow';

  @override
  String get taskScopeWeek => 'Week';

  @override
  String get routineTitle => 'Routine';

  @override
  String get overviewTitle => 'Overview';

  @override
  String get aiInboxTitle => 'AI Inbox';

  @override
  String get aiInboxPendingLabel => 'Pending';

  @override
  String get aiInboxActiveLabel => 'AI Active';

  @override
  String get aiInboxInactiveLabel => 'AI Inactive';

  @override
  String get aiInboxRetryableLabel => 'retryable';

  @override
  String get aiInboxLoadToContinuePendingWork =>
      'Load AI to continue pending work.';

  @override
  String get aiChatBackgroundNotesWaitingCanLoadOnSend =>
      'Background AI notes are waiting. Chat can still load AI when you send.';

  @override
  String get aiInboxSectionActivityTitle => 'AI Activity';

  @override
  String get aiInboxSectionActivitySubtitle =>
      'Queued work, retries, and failures.';

  @override
  String get aiInboxSectionPendingTitle => 'Pending Suggestions';

  @override
  String get aiInboxSectionPendingSubtitle =>
      'Suggestions waiting for approval.';

  @override
  String get aiInboxAllClearTitle => 'All clear!';

  @override
  String get aiInboxAllClearSubtitle =>
      'Write a note and the AI will queue live progress and suggestions here for review.';

  @override
  String get notesSearchHint => 'Search QtO';

  @override
  String get notesEmptyTitle => 'No notes yet';

  @override
  String get notesEmptySubtitle => 'Tap + to capture your first note.';

  @override
  String get notesSearchEmptyTitle => 'No notes match this search';

  @override
  String get notesSearchEmptySubtitle => 'Try a different title or keyword.';

  @override
  String get routineEmptyTitle => 'No active routines yet. Create one below.';

  @override
  String get statsRoutineSignals => 'ROUTINE SIGNALS';

  @override
  String get statsTaskHealth => 'TASK HEALTH';

  @override
  String get statsInsights => 'INSIGHTS';

  @override
  String get statsTopRoutineStreaks => 'TOP ROUTINE STREAKS';

  @override
  String get statsTotalNotes => 'Total Notes';

  @override
  String get statsNotesThisWeek => 'Notes This Week';

  @override
  String get statsTodayTasks => 'Today Tasks';

  @override
  String get statsAllTimeDone => 'All-time Done';

  @override
  String get statsPersonalScore => 'Personal score';

  @override
  String get statsOptIn => 'Opt-in';

  @override
  String get statsWeeklyTaskProductivity => 'Weekly task productivity';

  @override
  String get statsCompleted => 'Completed';

  @override
  String get statsOverdue => 'Overdue';

  @override
  String get statsWeeklyRoutineProgress => 'Weekly routine progress';

  @override
  String statsWeeklyRoutineProgressSubtitle(Object completed, Object expected) {
    return '$completed/$expected routine checkoffs completed this week.';
  }

  @override
  String get statsRoutineHeatmap => 'Routine heatmap';

  @override
  String get statsRoutineHeatmapSubtitle =>
      'The last four weeks of routine consistency.';

  @override
  String statsScheduledRoutinesDone(Object completed, Object expected) {
    return '$completed/$expected scheduled routines done';
  }

  @override
  String statsPersonalScoreSummary(
      Object routineRate, Object taskRate, Object tasksCompletedToday) {
    return 'Routine $routineRate% | Task $taskRate% | $tasksCompletedToday tasks done today';
  }

  @override
  String statsStreakLast30Days(Object scheduleSummary, Object completionRate) {
    return '$scheduleSummary | $completionRate% last 30d';
  }

  @override
  String statsStreakDays(Object days) {
    return '$days day';
  }

  @override
  String get statsNoStreaks =>
      'No active streaks yet. Start completing routines consistently.';

  @override
  String get showPersonalScoreLabel => 'Show Personal Score';

  @override
  String get commonOk => 'OK';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonContinue => 'Continue';

  @override
  String genericErrorMessage(Object error) {
    return 'Error: $error';
  }

  @override
  String get settingsAppearanceSubtitle =>
      'Theme and display preferences for the app shell.';

  @override
  String get settingsBehaviorSubtitle =>
      'Optional extras for the Statistics page.';

  @override
  String get settingsShowScoreCardTitle => 'Show score card in Statistics';

  @override
  String get settingsShowScoreCardSubtitle =>
      'Adds the personal score card to the Statistics page.';

  @override
  String get settingsVersionLabel => 'v1.0.2';

  @override
  String get panelLabelsTitle => 'Labels';

  @override
  String get panelLabelsSubtitle => 'Manage labels and filters';

  @override
  String get panelTrashTitle => 'Trash';

  @override
  String get panelTrashSubtitle => 'Deleted items';

  @override
  String get panelArchiveTitle => 'Archive';

  @override
  String get panelArchiveSubtitle => 'Archived notes';

  @override
  String get panelThermalTitle => 'Thermal & Performance';

  @override
  String get panelSecurityTitle => 'Security & Privacy';

  @override
  String get panelSecuritySubtitle => 'Offline protection and planned controls';

  @override
  String get panelDataTitle => 'Data & Export';

  @override
  String get panelDataSubtitle => 'Backups, imports, and restore tools';

  @override
  String get settingsPrivacyPlannedSubtitle =>
      'Local AI stays on-device; model downloads and optional voice/reporting may use the Internet.';

  @override
  String get settingsPrivacyPlannedMessage =>
      'Notes and local AI stay on this device. Model downloads need the Internet. If on-device speech is unavailable, voice uses the configured system provider only after your consent and that provider may process audio online. Sending an AI report is also an explicit online action.';

  @override
  String get settingsClearAllDataConfirmTitle => 'Clear All Data?';

  @override
  String get settingsClearAllDataConfirmMessage =>
      'This will permanently delete all notes, tasks, routines, AI suggestions, and temporary diagnostics logs. Local model files are kept. This action cannot be undone.';

  @override
  String get settingsClearAllDataSuccess => 'All data cleared.';

  @override
  String get settingsScenarioCleanupTitle => 'Clean AI Scenario Notes';

  @override
  String get settingsScenarioCleanupSubtitle =>
      'Remove synthetic diagnostic notes from this device.';

  @override
  String get settingsFinalConfirmationTitle => 'Final Confirmation';

  @override
  String get settingsFinalConfirmationMessage =>
      'To confirm deleting everything, answer this check.';

  @override
  String get settingsFinalConfirmationQuestion => 'What is 2 + 2?';

  @override
  String get settingsFinalConfirmationHint => 'Type the answer';

  @override
  String get settingsDeleteEverythingAction => 'Delete everything';

  @override
  String get noteImportTitle => 'Import Notes';

  @override
  String get noteImportDescription =>
      'Choose a note export file from QtO, or use one of the recent local note exports below. This screen imports note files only like .txt, .md, or .json. ZIP backups are restored from Manage Backups and replace the current app data.';

  @override
  String get noteImportLocalFilesTitle => 'Recent local note export files';

  @override
  String get noteImportLocalFilesEmpty =>
      'No locally exported note files were found yet. Use Export note first or choose a file from storage.';

  @override
  String get noteImportLocalFileAction => 'Import file';

  @override
  String get noteImportPasteSectionTitle => 'Paste note text or JSON';

  @override
  String get noteImportHint =>
      'Write or paste note text here...\n\nYou can also paste exported note JSON if you have it.';

  @override
  String get noteImportAction => 'Import';

  @override
  String noteImportSuccessMessage(Object count) {
    return '$count note(s) imported.';
  }

  @override
  String get backupManagerTitle => 'Local Backups';

  @override
  String get backupManagerDescription =>
      'Create a full app backup, save a copy to your device, restore a local ZIP, restore a ZIP from device storage, or share a backup through the system share sheet.';

  @override
  String get backupManagerCreateButton => 'Create backup';

  @override
  String get backupManagerRestoreFromFileButton => 'Restore from file';

  @override
  String get backupManagerEmptyState =>
      'No backups yet. Create one from this dialog.';

  @override
  String get backupManagerRestoreButton => 'Restore';

  @override
  String get backupManagerSaveCopyButton => 'Save copy';

  @override
  String get backupManagerShareButton => 'Share backup';

  @override
  String get backupManagerDeleteButton => 'Delete';

  @override
  String backupManagerCreatedMessage(Object fileName) {
    return 'Backup created: $fileName. Use Save copy to store it on your device.';
  }

  @override
  String get backupManagerRestoreConfirmTitle => 'Restore backup?';

  @override
  String backupManagerRestoreConfirmMessage(Object fileName) {
    return 'This replaces the current app data with $fileName.';
  }

  @override
  String backupManagerRestoredMessage(
      Object notes, Object tasks, Object routines) {
    return 'Restored $notes notes, $tasks tasks, and $routines routines.';
  }

  @override
  String get backupManagerShareExportText => 'QtO backup export';

  @override
  String get backupManagerSaveCopyChooserTitle => 'Save backup copy';

  @override
  String backupManagerSavedToDeviceMessage(Object fileName) {
    return '$fileName saved to your device.';
  }

  @override
  String get backupManagerSaveUnavailableMessage =>
      'Could not save a copy to your device.';

  @override
  String get backupManagerShareChooserTitle => 'Share backup';

  @override
  String get backupManagerShareOpenedMessage =>
      'Share sheet opened. Choose the target app you want.';

  @override
  String get backupManagerShareUnavailableMessage =>
      'Share is unavailable on this platform.';

  @override
  String get backupManagerDeleteConfirmTitle => 'Delete backup?';

  @override
  String backupManagerDeleteConfirmMessage(Object fileName) {
    return 'Remove $fileName from local storage?';
  }

  @override
  String backupManagerDeletedMessage(Object fileName) {
    return '$fileName deleted.';
  }

  @override
  String get commonSave => 'Save';

  @override
  String get commonDelete => 'Delete';

  @override
  String get aiReviewOriginalNote => 'Original note';

  @override
  String get aiReviewRefinedNote => 'Refined note';

  @override
  String get aiReviewShowOriginalNote => 'Show original note';

  @override
  String get aiReviewShowRefinedNote => 'Show refined note';

  @override
  String get aiReviewNoSuggestions => 'No suggestions';

  @override
  String aiReviewSuggestionCount(Object count) {
    return '$count suggestions to review';
  }

  @override
  String get aiReviewReviewAll => 'Review all';

  @override
  String get aiReviewClearSelection => 'Clear selection';

  @override
  String get aiReviewAllSelected => 'All selected';

  @override
  String aiReviewSelectedCount(Object count) {
    return '$count selected';
  }

  @override
  String get aiReviewNoActiveSuggestions =>
      'No active suggestions for this note.';

  @override
  String get aiReviewRecovered => 'Recovered';

  @override
  String get aiReviewDismissSuggestion => 'Dismiss suggestion';

  @override
  String get aiReviewEditSuggestion => 'Edit suggestion';

  @override
  String get aiReviewAddSelected => 'Add selected';

  @override
  String get aiReviewAddAndClearRest => 'Add and clear rest';

  @override
  String aiReviewErrorLoadingSuggestions(Object error) {
    return 'Error loading suggestions: $error';
  }

  @override
  String get aiReviewStatusNeedsAnotherTry => 'AI needs another try';

  @override
  String get aiReviewStatusRetryingOnce => 'AI is retrying once';

  @override
  String get aiReviewStatusWorking => 'AI is working on this note';

  @override
  String get aiReviewStatusQueued => 'AI is queued';

  @override
  String get aiReviewStatusLabel => 'AI status';

  @override
  String get aiReviewStatusFailedMessage => 'AI could not finish this note.';

  @override
  String get aiReviewStatusProcessingMessage =>
      'This note is still being processed.';

  @override
  String get aiReviewDismiss => 'Dismiss';

  @override
  String get aiReviewRetryingNote => 'Retrying AI for this note.';

  @override
  String get aiReviewRetryAi => 'Retry AI';

  @override
  String get aiReviewNoTextAvailable => 'No text available.';

  @override
  String get aiReviewSuggestionsUpdated => 'Suggestions updated.';

  @override
  String get aiReviewSuggestionsRejected => 'Suggestions rejected.';

  @override
  String aiReviewAppliedMessage(Object count, Object message) {
    return '$count applied. $message';
  }

  @override
  String get aiReviewEditSuggestionTitle => 'Edit Suggestion';

  @override
  String get aiReviewFieldTitle => 'Title';

  @override
  String get aiReviewFieldDetails => 'Details';

  @override
  String get aiReviewFieldCategory => 'Category';

  @override
  String get aiReviewSetDueDate => 'Set due date';

  @override
  String get aiReviewSetStart => 'Set start';

  @override
  String get aiReviewSetEnd => 'Set end';

  @override
  String aiReviewStartsAt(Object date) {
    return 'Starts $date';
  }

  @override
  String aiReviewDueAt(Object date) {
    return 'Due $date';
  }

  @override
  String aiReviewDateRange(Object start, Object end) {
    return '$start - $end';
  }

  @override
  String get aiChatDefaultTitle => 'AI Chat';

  @override
  String aiChatErrorLoadingNotes(Object error) {
    return 'Failed to load notes: $error';
  }

  @override
  String get aiChatCameraUnavailable =>
      'Camera capture is unavailable on this device.';

  @override
  String get aiChatPhotoSelectionUnavailable =>
      'Photo selection is unavailable on this device.';

  @override
  String get aiChatAttachedPhotoTitle => 'Attached Photo';

  @override
  String get aiChatVoiceUnavailable =>
      'Voice input is unavailable on this device.';

  @override
  String get aiChatVoicePermissionUnavailable =>
      'Voice input is unavailable or permission was denied.';

  @override
  String get aiChatHistoryTitle => 'Chat History';

  @override
  String get aiChatHistoryTooltip => 'Chat history';

  @override
  String get aiChatNewChatTooltip => 'New chat';

  @override
  String get aiChatPromptTestLocal => 'Help me test this local AI chat.';

  @override
  String get aiChatPromptThreeIdeas => 'Give me 3 ideas for today.';

  @override
  String get aiChatPromptRewrite => 'Rewrite this message more clearly.';

  @override
  String get aiChatEmptyTitle => 'Start a new AI chat';

  @override
  String get aiChatEmptySubtitle =>
      'Type or speak first, then send when you are ready.';

  @override
  String get aiChatBusyMessage =>
      'AI is still replying. Wait for it to finish first.';

  @override
  String get aiChatReplyFailed => 'Reply failed';

  @override
  String get aiChatReplyFailedMessage => 'The AI reply could not be generated.';

  @override
  String get aiChatPhotoAttached => 'Photo attached';

  @override
  String get aiChatCopy => 'Copy';

  @override
  String get aiChatSaveNote => 'Save note';

  @override
  String get aiChatAddTask => 'Add task';

  @override
  String get aiChatAddRoutine => 'Add routine';

  @override
  String get aiChatAddToNote => 'Add to note';

  @override
  String get aiChatCopiedToClipboard => 'Copied to clipboard.';

  @override
  String get aiChatNewNoteTitle => 'New Note';

  @override
  String get aiChatImageOnlyDecisionReason =>
      'AI refinement is skipped for image-only notes.';

  @override
  String get aiChatSavedFromChatDecisionReason => 'Saved from AI chat.';

  @override
  String get aiChatSavedAsNewNote => 'Saved as a new note.';

  @override
  String get aiChatAddToNoteTitle => 'Add To Note';

  @override
  String aiChatAddedToNote(Object title) {
    return 'Added to $title.';
  }

  @override
  String get aiChatSavedAsTask => 'Saved as a task.';

  @override
  String get aiChatSavedAsRoutine => 'Saved as a routine.';

  @override
  String get aiChatThinking => 'Thinking...';

  @override
  String get aiChatAnalyzingImage => 'Analyzing image...';

  @override
  String get aiChatWaitingForFirstWords => 'Waiting for first words';

  @override
  String get aiChatChooseNoteTarget =>
      'Choose which note should receive this chat content.';

  @override
  String get aiChatNoNotesAvailable =>
      'No notes available yet. Use \"Save note\" first.';

  @override
  String aiChatClipboardImageLabel(Object fileName) {
    return '[Image from AI chat: $fileName]';
  }

  @override
  String get aiChatChoosePhoto => 'Choose photo';

  @override
  String get aiChatTakePhoto => 'Take photo';

  @override
  String get aiChatAskAnything => 'Ask the AI anything';

  @override
  String get aiChatListening => 'Listening...';

  @override
  String get aiChatVoiceInput => 'Voice input';

  @override
  String aiChatStatusPaused(Object active, Object queued) {
    return 'AI notes paused while you chat. Active $active, queued $queued.';
  }

  @override
  String aiChatStatusActive(Object active, Object queued) {
    return 'AI notes: active $active, queued $queued.';
  }

  @override
  String get aiChatNoSavedChats => 'No saved chats yet.';

  @override
  String get aiChatStartNewChatAction => 'Start new chat';

  @override
  String aiInboxActiveWithStatus(Object status) {
    return 'AI Active, $status';
  }

  @override
  String get aiRuntimeLoadAction => 'Load AI';

  @override
  String get aiRuntimeUnloadAction => 'Unload AI';

  @override
  String get aiRuntimePauseQueueAction => 'Pause queue';

  @override
  String get aiRuntimeResumeQueueAction => 'Resume queue';

  @override
  String get aiRuntimeLoadDialogTitle => 'Load AI?';

  @override
  String get aiRuntimeLoadDialogMessage =>
      'QtO will load the local AI model now. This may take a few seconds and use memory.';

  @override
  String get aiRuntimeUnloadDialogTitle => 'Unload AI?';

  @override
  String get aiRuntimeUnloadDialogMessage =>
      'Current AI work will stop and queued notes will wait until you load AI again.';

  @override
  String get aiRuntimeStatusResting => 'AI resting';

  @override
  String get aiRuntimeStatusLoading => 'Loading AI';

  @override
  String get aiRuntimeStatusUnloading => 'Unloading AI';

  @override
  String get aiRuntimeStatusLoaded => 'AI loaded';

  @override
  String get aiRuntimeStatusUnloaded => 'AI unloaded';

  @override
  String get aiCoolingQuickBreakLabel => 'Quick cool-down break';

  @override
  String get aiCoolingWarmLabel => 'Device a bit warm. Safer AI mode is on.';

  @override
  String get aiCoolingDownLabel => 'Cooling down';

  @override
  String get aiCoolingQuickBreakMessage =>
      'QtO is taking a quick cool-down break between note jobs.';

  @override
  String get aiCoolingWarmMessage =>
      'Your device is a bit warm, which is normal during local AI work. QtO will take a cooling break if needed. A short break is optional.';

  @override
  String get aiCoolingHotMessage =>
      'Your device is hotter than usual. QtO is taking a short cooling break to protect performance and battery health.';

  @override
  String get aiCoolingCriticalMessage =>
      'Device too hot. AI is paused until it cools down.';

  @override
  String aiCoolingTimerRemaining(Object time) {
    return 'Cooling down: $time remaining';
  }
}
