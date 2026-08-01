// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'QtO';

  @override
  String get navInbox => 'ВХОДЯЩИЕ';

  @override
  String get navTasks => 'ЗАДАЧИ';

  @override
  String get navNotes => 'ЗАМЕТКИ';

  @override
  String get navRoutine => 'РУТИНА';

  @override
  String get navStats => 'СТАТИСТИКА';

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get aiSettingsTitle => 'Настройки ИИ';

  @override
  String get aiSettingsRuntimeTitle => 'ЛОКАЛЬНЫЙ ИИ';

  @override
  String get themeLabel => 'Тема';

  @override
  String get languageLabel => 'Язык';

  @override
  String get appearanceSectionTitle => 'ВНЕШНИЙ ВИД';

  @override
  String get appBehaviorSectionTitle => 'ПОВЕДЕНИЕ ПРИЛОЖЕНИЯ';

  @override
  String get aiSectionTitle => 'ИИ';

  @override
  String get dataManagementSectionTitle => 'УПРАВЛЕНИЕ ДАННЫМИ';

  @override
  String get aboutSectionTitle => 'О ПРИЛОЖЕНИИ';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeSystem => 'Системная';

  @override
  String get chooseThemeTitle => 'Выберите тему';

  @override
  String get chooseLanguageTitle => 'Выберите язык';

  @override
  String get languageSystemDefault => 'Системный';

  @override
  String get languageEnglish => 'Английский';

  @override
  String get languageArabic => 'Арабский';

  @override
  String get languageGerman => 'Немецкий';

  @override
  String get languageRussian => 'Русский';

  @override
  String get settingsStatsSubtitle =>
      'Показывать или скрывать дополнительные элементы статистики.';

  @override
  String get settingsAiSubtitle => 'Модель, бэкенд и элементы проверки.';

  @override
  String get settingsDataSubtitle =>
      'Резервные копии, импорт и инструменты обслуживания.';

  @override
  String get settingsBackupsTitle => 'Управление резервными копиями';

  @override
  String get settingsBackupsSubtitle =>
      'Создавайте, восстанавливайте, сохраняйте и отправляйте ZIP-резервные копии.';

  @override
  String get settingsImportTitle => 'Импорт заметок';

  @override
  String get settingsImportSubtitle =>
      'Импортируйте только экспортированные файлы заметок. ZIP-резервные копии восстанавливаются из управления резервными копиями.';

  @override
  String get settingsMaintenanceTitle => 'Инструменты обслуживания';

  @override
  String get settingsMaintenanceSubtitle =>
      'Диагностика, инструменты проверки ИИ и чувствительные действия.';

  @override
  String get settingsAboutSubtitle =>
      'Сборка и статус приватности этого локального приложения.';

  @override
  String get settingsPrivacyTitle => 'Приватность';

  @override
  String get settingsPrivacySubtitle =>
      'Локальный ИИ по умолчанию | Загрузки моделей и необязательные голос/отчёты могут использовать Интернет';

  @override
  String get settingsExportDiagnosticsTitle => 'Экспорт журнала диагностики';

  @override
  String get settingsExportDiagnosticsSubtitle =>
      'Временный отладочный экспорт с таймингами ИИ, потоком заметок и нативными логами.';

  @override
  String get settingsClearDiagnosticsTitle => 'Очистить журнал диагностики';

  @override
  String get settingsClearDiagnosticsSubtitle =>
      'Удаляет только временные журналы диагностики приложения и локального ИИ.';

  @override
  String get settingsExportAiQualityReviewTitle =>
      'Экспорт проверки качества ИИ';

  @override
  String get settingsAiScenarioToolsTitle => 'Сценарии ИИ';

  @override
  String get settingsAiScenarioToolsSubtitle =>
      'Смоук-тесты, прогоны покрытия, волны нагрузки и очистка.';

  @override
  String get settingsClearAllDataTitle => 'Очистить все данные';

  @override
  String get settingsClearAllDataSubtitle =>
      'Сбросить приложение к значениям по умолчанию.';

  @override
  String taskWeekOf(Object date) {
    return 'Неделя от $date';
  }

  @override
  String get taskSortTooltip => 'Сортировать задачи';

  @override
  String get taskSortCustom => 'Своя';

  @override
  String get taskSortPriority => 'Приоритет';

  @override
  String get taskSortTime => 'Время';

  @override
  String get taskSortTitle => 'Название';

  @override
  String get routineSortTooltip => 'Сортировать рутину';

  @override
  String get routineSortTime => 'Время';

  @override
  String get routineSortCustom => 'Свои порядок';

  @override
  String get routineTodayLabel => 'Сегодня';

  @override
  String get routineChecklistSection => 'СПИСОК РУТИНЫ';

  @override
  String statsWeekOf(Object date) {
    return 'Неделя от $date';
  }

  @override
  String get tasksTitle => 'Задачи';

  @override
  String get taskScopeYesterday => 'Вчера';

  @override
  String get taskScopeToday => 'Сегодня';

  @override
  String get taskScopeTomorrow => 'Завтра';

  @override
  String get taskScopeWeek => 'Неделя';

  @override
  String get routineTitle => 'Рутина';

  @override
  String get overviewTitle => 'Обзор';

  @override
  String get aiInboxTitle => 'Входящие ИИ';

  @override
  String get aiInboxPendingLabel => 'В ожидании';

  @override
  String get aiInboxActiveLabel => 'ИИ активен';

  @override
  String get aiInboxInactiveLabel => 'ИИ неактивен';

  @override
  String get aiInboxRetryableLabel => 'можно повторить';

  @override
  String get aiInboxLoadToContinuePendingWork =>
      'Загрузите ИИ, чтобы продолжить ожидающую работу.';

  @override
  String get aiChatBackgroundNotesWaitingCanLoadOnSend =>
      'Фоновые ИИ-заметки ждут. Чат всё ещё может загрузить ИИ при отправке.';

  @override
  String get aiInboxSectionActivityTitle => 'Активность ИИ';

  @override
  String get aiInboxSectionActivitySubtitle => 'Очередь, повторы и ошибки.';

  @override
  String get aiInboxSectionPendingTitle => 'Ожидающие предложения';

  @override
  String get aiInboxSectionPendingSubtitle => 'Предложения ждут подтверждения.';

  @override
  String get aiInboxAllClearTitle => 'Всё чисто!';

  @override
  String get aiInboxAllClearSubtitle =>
      'Напишите заметку, и ИИ покажет здесь прогресс и предложения для проверки.';

  @override
  String get notesSearchHint => 'Поиск в QtO';

  @override
  String get notesEmptyTitle => 'Заметок пока нет';

  @override
  String get notesEmptySubtitle => 'Нажмите +, чтобы создать первую заметку.';

  @override
  String get notesSearchEmptyTitle => 'Поиск не дал результатов';

  @override
  String get notesSearchEmptySubtitle =>
      'Попробуйте другой заголовок или ключевое слово.';

  @override
  String get routineEmptyTitle =>
      'Активных рутин пока нет. Создайте одну ниже.';

  @override
  String get statsRoutineSignals => 'СИГНАЛЫ РУТИНЫ';

  @override
  String get statsTaskHealth => 'СОСТОЯНИЕ ЗАДАЧ';

  @override
  String get statsInsights => 'ИНСАЙТЫ';

  @override
  String get statsTopRoutineStreaks => 'ЛУЧШИЕ СЕРИИ РУТИН';

  @override
  String get statsTotalNotes => 'Всего заметок';

  @override
  String get statsNotesThisWeek => 'Заметок за неделю';

  @override
  String get statsTodayTasks => 'Задачи на сегодня';

  @override
  String get statsAllTimeDone => 'Всего выполнено';

  @override
  String get statsPersonalScore => 'Личный балл';

  @override
  String get statsOptIn => 'Опция';

  @override
  String get statsWeeklyTaskProductivity => 'Недельная продуктивность задач';

  @override
  String get statsCompleted => 'Выполнено';

  @override
  String get statsOverdue => 'Просрочено';

  @override
  String get statsWeeklyRoutineProgress => 'Недельный прогресс рутины';

  @override
  String statsWeeklyRoutineProgressSubtitle(Object completed, Object expected) {
    return 'На этой неделе выполнено $completed/$expected отметок рутины.';
  }

  @override
  String get statsRoutineHeatmap => 'Тепловая карта рутины';

  @override
  String get statsRoutineHeatmapSubtitle =>
      'Последние четыре недели последовательности рутины.';

  @override
  String statsScheduledRoutinesDone(Object completed, Object expected) {
    return 'Выполнено $completed/$expected запланированных рутин';
  }

  @override
  String statsPersonalScoreSummary(
      Object routineRate, Object taskRate, Object tasksCompletedToday) {
    return 'Рутина $routineRate% | Задачи $taskRate% | Сегодня выполнено задач: $tasksCompletedToday';
  }

  @override
  String statsStreakLast30Days(Object scheduleSummary, Object completionRate) {
    return '$scheduleSummary | $completionRate% за последние 30 дней';
  }

  @override
  String statsStreakDays(Object days) {
    return '$days дн.';
  }

  @override
  String get statsNoStreaks =>
      'Активных серий пока нет. Выполняйте рутины регулярно.';

  @override
  String get showPersonalScoreLabel => 'Показывать личный балл';

  @override
  String get commonOk => 'ОК';

  @override
  String get commonCancel => 'Отмена';

  @override
  String get commonContinue => 'Продолжить';

  @override
  String genericErrorMessage(Object error) {
    return 'Ошибка: $error';
  }

  @override
  String get settingsAppearanceSubtitle =>
      'Настройки темы и внешнего вида оболочки приложения.';

  @override
  String get settingsBehaviorSubtitle =>
      'Дополнительные опции для страницы статистики.';

  @override
  String get settingsShowScoreCardTitle =>
      'Показывать карточку балла в статистике';

  @override
  String get settingsShowScoreCardSubtitle =>
      'Добавляет карточку личного балла на страницу статистики.';

  @override
  String get settingsVersionLabel => 'v1.0.0';

  @override
  String get panelLabelsTitle => 'Метки';

  @override
  String get panelLabelsSubtitle => 'Управление метками и фильтрами';

  @override
  String get panelTrashTitle => 'Корзина';

  @override
  String get panelTrashSubtitle => 'Удалённые элементы';

  @override
  String get panelArchiveTitle => 'Архив';

  @override
  String get panelArchiveSubtitle => 'Архивные заметки';

  @override
  String get panelThermalTitle => 'Термозащита и производительность';

  @override
  String get panelSecurityTitle => 'Безопасность и приватность';

  @override
  String get panelSecuritySubtitle =>
      'Локальная защита и запланированные опции';

  @override
  String get panelDataTitle => 'Данные и экспорт';

  @override
  String get panelDataSubtitle => 'Резервные копии, импорт и восстановление';

  @override
  String get settingsPrivacyPlannedSubtitle =>
      'Локальный ИИ остаётся на устройстве; загрузки моделей и необязательные голос/отчёты могут использовать Интернет.';

  @override
  String get settingsPrivacyPlannedMessage =>
      'Заметки и локальный ИИ остаются на этом устройстве. Для загрузки моделей нужен Интернет. Если распознавание речи на устройстве недоступно, голосовой ввод использует системного поставщика только после вашего согласия; поставщик может обрабатывать аудио онлайн. Отправка отчёта об ИИ также является явным онлайн-действием.';

  @override
  String get settingsClearAllDataConfirmTitle => 'Очистить все данные?';

  @override
  String get settingsClearAllDataConfirmMessage =>
      'Это навсегда удалит все заметки, задачи, рутины, предложения ИИ и временные журналы диагностики. Локальные файлы моделей будут сохранены. Это действие нельзя отменить.';

  @override
  String get settingsClearAllDataSuccess => 'Все данные очищены.';

  @override
  String get settingsScenarioCleanupTitle => 'Очистить сценарные заметки ИИ';

  @override
  String get settingsScenarioCleanupSubtitle =>
      'Удалить синтетические диагностические заметки с этого устройства.';

  @override
  String get settingsFinalConfirmationTitle => 'Последнее подтверждение';

  @override
  String get settingsFinalConfirmationMessage =>
      'Чтобы подтвердить удаление всего, ответьте на этот вопрос.';

  @override
  String get settingsFinalConfirmationQuestion => 'Сколько будет 2 + 2?';

  @override
  String get settingsFinalConfirmationHint => 'Введите ответ';

  @override
  String get settingsDeleteEverythingAction => 'Удалить всё';

  @override
  String get noteImportTitle => 'Импорт заметок';

  @override
  String get noteImportDescription =>
      'Выберите файл заметки, экспортированный из QtO, или используйте один из недавних локальных экспортов ниже. Этот экран импортирует только файлы заметок, например .txt, .md или .json. ZIP-резервные копии восстанавливаются из управления резервными копиями и заменяют текущие данные приложения.';

  @override
  String get noteImportLocalFilesTitle =>
      'Недавние локальные экспортированные файлы заметок';

  @override
  String get noteImportLocalFilesEmpty =>
      'Локально экспортированные файлы заметок пока не найдены. Сначала используйте экспорт заметки или выберите файл из памяти.';

  @override
  String get noteImportLocalFileAction => 'Импортировать файл';

  @override
  String get noteImportPasteSectionTitle => 'Вставьте текст заметки или JSON';

  @override
  String get noteImportHint =>
      'Введите или вставьте текст заметки здесь...\n\nВы также можете вставить JSON экспортированной заметки, если он у вас есть.';

  @override
  String get noteImportAction => 'Импортировать';

  @override
  String noteImportSuccessMessage(Object count) {
    return 'Импортировано заметок: $count.';
  }

  @override
  String get backupManagerTitle => 'Локальные резервные копии';

  @override
  String get backupManagerDescription =>
      'Создайте полную резервную копию приложения, сохраните копию на устройство, восстановите локальный ZIP, восстановите ZIP из памяти устройства или поделитесь резервной копией через системное меню.';

  @override
  String get backupManagerCreateButton => 'Создать копию';

  @override
  String get backupManagerRestoreFromFileButton => 'Восстановить из файла';

  @override
  String get backupManagerEmptyState =>
      'Резервных копий пока нет. Создайте одну в этом окне.';

  @override
  String get backupManagerRestoreButton => 'Восстановить';

  @override
  String get backupManagerSaveCopyButton => 'Сохранить копию';

  @override
  String get backupManagerShareButton => 'Поделиться копией';

  @override
  String get backupManagerDeleteButton => 'Удалить';

  @override
  String backupManagerCreatedMessage(Object fileName) {
    return 'Резервная копия создана: $fileName. Используйте «Сохранить копию», чтобы перенести ее на устройство.';
  }

  @override
  String get backupManagerRestoreConfirmTitle =>
      'Восстановить резервную копию?';

  @override
  String backupManagerRestoreConfirmMessage(Object fileName) {
    return 'Текущие данные приложения будут заменены файлом $fileName.';
  }

  @override
  String backupManagerRestoredMessage(
      Object notes, Object tasks, Object routines) {
    return 'Восстановлено: $notes заметок, $tasks задач и $routines рутин.';
  }

  @override
  String get backupManagerShareExportText => 'Экспорт резервной копии QtO';

  @override
  String get backupManagerSaveCopyChooserTitle =>
      'Сохранить копию резервной копии';

  @override
  String backupManagerSavedToDeviceMessage(Object fileName) {
    return '$fileName сохранен на устройстве.';
  }

  @override
  String get backupManagerSaveUnavailableMessage =>
      'Не удалось сохранить копию на устройство.';

  @override
  String get backupManagerShareChooserTitle => 'Поделиться резервной копией';

  @override
  String get backupManagerShareOpenedMessage =>
      'Открыто меню обмена. Выберите приложение назначения.';

  @override
  String get backupManagerShareUnavailableMessage =>
      'Обмен недоступен на этой платформе.';

  @override
  String get backupManagerDeleteConfirmTitle => 'Удалить резервную копию?';

  @override
  String backupManagerDeleteConfirmMessage(Object fileName) {
    return 'Удалить $fileName из локального хранилища?';
  }

  @override
  String backupManagerDeletedMessage(Object fileName) {
    return '$fileName удален.';
  }

  @override
  String get commonSave => 'Сохранить';

  @override
  String get commonDelete => 'Удалить';

  @override
  String get aiReviewOriginalNote => 'Исходная заметка';

  @override
  String get aiReviewRefinedNote => 'Уточненная заметка';

  @override
  String get aiReviewShowOriginalNote => 'Показать исходный текст';

  @override
  String get aiReviewShowRefinedNote => 'Показать уточненный текст';

  @override
  String get aiReviewNoSuggestions => 'Нет предложений';

  @override
  String aiReviewSuggestionCount(Object count) {
    return '$count предложений на проверку';
  }

  @override
  String get aiReviewReviewAll => 'Проверить всё';

  @override
  String get aiReviewClearSelection => 'Снять выделение';

  @override
  String get aiReviewAllSelected => 'Выбрано всё';

  @override
  String aiReviewSelectedCount(Object count) {
    return 'Выбрано: $count';
  }

  @override
  String get aiReviewNoActiveSuggestions =>
      'Для этой заметки нет активных предложений.';

  @override
  String get aiReviewRecovered => 'Восстановлено';

  @override
  String get aiReviewDismissSuggestion => 'Отклонить предложение';

  @override
  String get aiReviewEditSuggestion => 'Изменить предложение';

  @override
  String get aiReviewAddSelected => 'Добавить выбранное';

  @override
  String get aiReviewAddAndClearRest => 'Добавить и очистить остальное';

  @override
  String aiReviewErrorLoadingSuggestions(Object error) {
    return 'Ошибка загрузки предложений: $error';
  }

  @override
  String get aiReviewStatusNeedsAnotherTry => 'ИИ нужен еще один запуск';

  @override
  String get aiReviewStatusRetryingOnce => 'ИИ повторяет попытку один раз';

  @override
  String get aiReviewStatusWorking => 'ИИ обрабатывает эту заметку';

  @override
  String get aiReviewStatusQueued => 'ИИ в очереди';

  @override
  String get aiReviewStatusLabel => 'Статус ИИ';

  @override
  String get aiReviewStatusFailedMessage => 'ИИ не смог завершить эту заметку.';

  @override
  String get aiReviewStatusProcessingMessage =>
      'Эта заметка все еще обрабатывается.';

  @override
  String get aiReviewDismiss => 'Закрыть';

  @override
  String get aiReviewRetryingNote =>
      'ИИ повторно запускается для этой заметки.';

  @override
  String get aiReviewRetryAi => 'Повторить ИИ';

  @override
  String get aiReviewNoTextAvailable => 'Текст недоступен.';

  @override
  String get aiReviewSuggestionsUpdated => 'Предложения обновлены.';

  @override
  String get aiReviewSuggestionsRejected => 'Предложения отклонены.';

  @override
  String aiReviewAppliedMessage(Object count, Object message) {
    return 'Применено: $count. $message';
  }

  @override
  String get aiReviewEditSuggestionTitle => 'Изменить предложение';

  @override
  String get aiReviewFieldTitle => 'Название';

  @override
  String get aiReviewFieldDetails => 'Детали';

  @override
  String get aiReviewFieldCategory => 'Категория';

  @override
  String get aiReviewSetDueDate => 'Указать срок';

  @override
  String get aiReviewSetStart => 'Указать начало';

  @override
  String get aiReviewSetEnd => 'Указать конец';

  @override
  String aiReviewStartsAt(Object date) {
    return 'Начало $date';
  }

  @override
  String aiReviewDueAt(Object date) {
    return 'Срок $date';
  }

  @override
  String aiReviewDateRange(Object start, Object end) {
    return '$start - $end';
  }

  @override
  String get aiChatDefaultTitle => 'ИИ-чат';

  @override
  String aiChatErrorLoadingNotes(Object error) {
    return 'Не удалось загрузить заметки: $error';
  }

  @override
  String get aiChatCameraUnavailable =>
      'Съемка с камеры недоступна на этом устройстве.';

  @override
  String get aiChatPhotoSelectionUnavailable =>
      'Выбор фото недоступен на этом устройстве.';

  @override
  String get aiChatAttachedPhotoTitle => 'Прикрепленное фото';

  @override
  String get aiChatVoiceUnavailable =>
      'Голосовой ввод недоступен на этом устройстве.';

  @override
  String get aiChatVoicePermissionUnavailable =>
      'Голосовой ввод недоступен или доступ был запрещен.';

  @override
  String get aiChatHistoryTitle => 'История чата';

  @override
  String get aiChatHistoryTooltip => 'История чата';

  @override
  String get aiChatNewChatTooltip => 'Новый чат';

  @override
  String get aiChatPromptTestLocal =>
      'Помоги мне протестировать этот локальный ИИ-чат.';

  @override
  String get aiChatPromptThreeIdeas => 'Дай мне 3 идеи на сегодня.';

  @override
  String get aiChatPromptRewrite => 'Перепиши это сообщение понятнее.';

  @override
  String get aiChatEmptyTitle => 'Начать новый ИИ-чат';

  @override
  String get aiChatEmptySubtitle =>
      'Сначала напишите или скажите текст, затем отправьте его.';

  @override
  String get aiChatBusyMessage =>
      'ИИ всё ещё отвечает. Подождите, пока он закончит.';

  @override
  String get aiChatReplyFailed => 'Ответ не получен';

  @override
  String get aiChatReplyFailedMessage => 'Не удалось создать ответ ИИ.';

  @override
  String get aiChatPhotoAttached => 'Фото прикреплено';

  @override
  String get aiChatCopy => 'Копировать';

  @override
  String get aiChatSaveNote => 'Сохранить заметку';

  @override
  String get aiChatAddTask => 'Добавить задачу';

  @override
  String get aiChatAddRoutine => 'Добавить рутину';

  @override
  String get aiChatAddToNote => 'Добавить в заметку';

  @override
  String get aiChatCopiedToClipboard => 'Скопировано в буфер обмена.';

  @override
  String get aiChatNewNoteTitle => 'Новая заметка';

  @override
  String get aiChatImageOnlyDecisionReason =>
      'Уточнение ИИ пропускается для заметок только с изображением.';

  @override
  String get aiChatSavedFromChatDecisionReason => 'Сохранено из ИИ-чата.';

  @override
  String get aiChatSavedAsNewNote => 'Сохранено как новая заметка.';

  @override
  String get aiChatAddToNoteTitle => 'Добавить в заметку';

  @override
  String aiChatAddedToNote(Object title) {
    return 'Добавлено в $title.';
  }

  @override
  String get aiChatSavedAsTask => 'Сохранено как задача.';

  @override
  String get aiChatSavedAsRoutine => 'Сохранено как рутина.';

  @override
  String get aiChatThinking => 'Думаю...';

  @override
  String get aiChatAnalyzingImage => 'Анализирую изображение...';

  @override
  String get aiChatWaitingForFirstWords => 'Ожидание первых слов';

  @override
  String get aiChatChooseNoteTarget =>
      'Выберите заметку, в которую нужно добавить этот контент чата.';

  @override
  String get aiChatNoNotesAvailable =>
      'Заметок пока нет. Сначала используйте «Сохранить заметку».';

  @override
  String aiChatClipboardImageLabel(Object fileName) {
    return '[Изображение из ИИ-чата: $fileName]';
  }

  @override
  String get aiChatChoosePhoto => 'Выбрать фото';

  @override
  String get aiChatTakePhoto => 'Сделать фото';

  @override
  String get aiChatAskAnything => 'Спросите ИИ о чем угодно';

  @override
  String get aiChatListening => 'Слушаю...';

  @override
  String get aiChatVoiceInput => 'Голосовой ввод';

  @override
  String aiChatStatusPaused(Object active, Object queued) {
    return 'Заметки ИИ приостановлены, пока вы в чате. Активно $active, в очереди $queued.';
  }

  @override
  String aiChatStatusActive(Object active, Object queued) {
    return 'Заметки ИИ: активно $active, в очереди $queued.';
  }

  @override
  String get aiChatNoSavedChats => 'Сохраненных чатов пока нет.';

  @override
  String get aiChatStartNewChatAction => 'Начать новый чат';

  @override
  String aiInboxActiveWithStatus(Object status) {
    return 'ИИ активен, $status';
  }

  @override
  String get aiRuntimeLoadAction => 'Загрузить ИИ';

  @override
  String get aiRuntimeUnloadAction => 'Выгрузить ИИ';

  @override
  String get aiRuntimePauseQueueAction => 'Пауза очереди';

  @override
  String get aiRuntimeResumeQueueAction => 'Продолжить очередь';

  @override
  String get aiRuntimeLoadDialogTitle => 'Загрузить ИИ?';

  @override
  String get aiRuntimeLoadDialogMessage =>
      'QtO сейчас загрузит локальную модель ИИ. Это может занять несколько секунд и использовать память.';

  @override
  String get aiRuntimeUnloadDialogTitle => 'Выгрузить ИИ?';

  @override
  String get aiRuntimeUnloadDialogMessage =>
      'Текущая работа ИИ остановится, а ожидающие заметки будут ждать, пока вы снова не загрузите ИИ.';

  @override
  String get aiRuntimeStatusResting => 'ИИ отдыхает';

  @override
  String get aiRuntimeStatusLoading => 'Загрузка ИИ';

  @override
  String get aiRuntimeStatusUnloading => 'Выгрузка ИИ';

  @override
  String get aiRuntimeStatusLoaded => 'ИИ загружен';

  @override
  String get aiRuntimeStatusUnloaded => 'ИИ выгружен';

  @override
  String get aiCoolingQuickBreakLabel => 'Короткая пауза на охлаждение';

  @override
  String get aiCoolingWarmLabel =>
      'Устройство немного тёплое. Безопасный режим ИИ активен.';

  @override
  String get aiCoolingDownLabel => 'Охлаждение';

  @override
  String get aiCoolingQuickBreakMessage =>
      'QtO делает короткую паузу на охлаждение между задачами заметок.';

  @override
  String get aiCoolingWarmMessage =>
      'Устройство немного тёплое, что нормально при локальной работе ИИ. При необходимости QtO сделает паузу на охлаждение. Короткий перерыв необязателен.';

  @override
  String get aiCoolingHotMessage =>
      'Устройство горячее обычного. QtO делает короткую паузу на охлаждение, чтобы защитить производительность и батарею.';

  @override
  String get aiCoolingCriticalMessage =>
      'Устройство слишком горячее. ИИ остаётся на паузе, пока не остынет.';

  @override
  String aiCoolingTimerRemaining(Object time) {
    return 'Охлаждение: осталось $time';
  }
}
