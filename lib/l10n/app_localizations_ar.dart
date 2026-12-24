// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'QtO';

  @override
  String get navInbox => 'الوارد';

  @override
  String get navTasks => 'المهام';

  @override
  String get navNotes => 'الملاحظات';

  @override
  String get navRoutine => 'الروتين';

  @override
  String get navStats => 'الإحصاءات';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get aiSettingsTitle => 'إعدادات الذكاء';

  @override
  String get aiSettingsRuntimeTitle => 'محرك الذكاء المحلي';

  @override
  String get themeLabel => 'المظهر';

  @override
  String get languageLabel => 'اللغة';

  @override
  String get appearanceSectionTitle => 'المظهر';

  @override
  String get appBehaviorSectionTitle => 'سلوك التطبيق';

  @override
  String get aiSectionTitle => 'الذكاء';

  @override
  String get dataManagementSectionTitle => 'إدارة البيانات';

  @override
  String get aboutSectionTitle => 'حول';

  @override
  String get themeDark => 'داكن';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeSystem => 'افتراضي النظام';

  @override
  String get chooseThemeTitle => 'اختر المظهر';

  @override
  String get chooseLanguageTitle => 'اختر اللغة';

  @override
  String get languageSystemDefault => 'افتراضي النظام';

  @override
  String get languageEnglish => 'الإنجليزية';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageGerman => 'الألمانية';

  @override
  String get languageRussian => 'الروسية';

  @override
  String get settingsStatsSubtitle => 'إظهار أو إخفاء إضافات الإحصاءات فقط.';

  @override
  String get settingsAiSubtitle => 'النموذج والواجهة الخلفية وعناصر المراجعة.';

  @override
  String get settingsDataSubtitle =>
      'النسخ الاحتياطية والاستيراد وأدوات الصيانة.';

  @override
  String get settingsBackupsTitle => 'إدارة النسخ الاحتياطية';

  @override
  String get settingsBackupsSubtitle =>
      'إنشاء نسخ ZIP احتياطية واستعادتها وحفظها أو مشاركتها.';

  @override
  String get settingsImportTitle => 'استيراد الملاحظات';

  @override
  String get settingsImportSubtitle =>
      'استورد ملفات تصدير الملاحظات فقط. تتم استعادة نسخ ZIP من إدارة النسخ الاحتياطية.';

  @override
  String get settingsMaintenanceTitle => 'أدوات الصيانة';

  @override
  String get settingsMaintenanceSubtitle =>
      'التشخيص وأدوات اختبار الذكاء والإجراءات الحساسة.';

  @override
  String get settingsAboutSubtitle =>
      'هوية البناء ووضع الخصوصية لهذا التطبيق المحلي.';

  @override
  String get settingsPrivacyTitle => 'الخصوصية';

  @override
  String get settingsPrivacySubtitle =>
      'الذكاء المحلي افتراضيًا | قد تستخدم تنزيلات النماذج والصوت/التقارير الاختيارية الإنترنت';

  @override
  String get settingsExportDiagnosticsTitle => 'تصدير سجل التشخيص';

  @override
  String get settingsExportDiagnosticsSubtitle =>
      'تصدير تصحيحي مؤقت يتضمن أزمنة الذكاء وتدفق الملاحظات والسجلات الأصلية.';

  @override
  String get settingsClearDiagnosticsTitle => 'مسح سجل التشخيص';

  @override
  String get settingsClearDiagnosticsSubtitle =>
      'احذف فقط سجلات تشخيص التطبيق والذكاء المحلية المؤقتة.';

  @override
  String get settingsExportAiQualityReviewTitle => 'تصدير مراجعة جودة الذكاء';

  @override
  String get settingsAiScenarioToolsTitle => 'أدوات سيناريو الذكاء';

  @override
  String get settingsAiScenarioToolsSubtitle =>
      'اختبارات سريعة وتشغيل تغطية وموجات ضغط وتنظيف.';

  @override
  String get settingsClearAllDataTitle => 'مسح كل البيانات';

  @override
  String get settingsClearAllDataSubtitle =>
      'إعادة تعيين التطبيق إلى الوضع الافتراضي.';

  @override
  String taskWeekOf(Object date) {
    return 'أسبوع $date';
  }

  @override
  String get taskSortTooltip => 'فرز المهام';

  @override
  String get taskSortCustom => 'مخصص';

  @override
  String get taskSortPriority => 'الأولوية';

  @override
  String get taskSortTime => 'الوقت';

  @override
  String get taskSortTitle => 'العنوان';

  @override
  String get routineSortTooltip => 'فرز الروتين';

  @override
  String get routineSortTime => 'الوقت';

  @override
  String get routineSortCustom => 'ترتيب مخصص';

  @override
  String get routineTodayLabel => 'اليوم';

  @override
  String get routineChecklistSection => 'قائمة الروتين';

  @override
  String statsWeekOf(Object date) {
    return 'أسبوع $date';
  }

  @override
  String get tasksTitle => 'المهام';

  @override
  String get taskScopeYesterday => 'أمس';

  @override
  String get taskScopeToday => 'اليوم';

  @override
  String get taskScopeTomorrow => 'غداً';

  @override
  String get taskScopeWeek => 'الأسبوع';

  @override
  String get routineTitle => 'الروتين';

  @override
  String get overviewTitle => 'نظرة عامة';

  @override
  String get aiInboxTitle => 'وارد الذكاء';

  @override
  String get aiInboxPendingLabel => 'قيد الانتظار';

  @override
  String get aiInboxActiveLabel => 'الذكاء نشط';

  @override
  String get aiInboxInactiveLabel => 'الذكاء غير نشط';

  @override
  String get aiInboxRetryableLabel => 'قابل للإعادة';

  @override
  String get aiInboxLoadToContinuePendingWork =>
      'حمّل الذكاء لمتابعة العمل المعلّق.';

  @override
  String get aiChatBackgroundNotesWaitingCanLoadOnSend =>
      'ملاحظات الذكاء الخلفية تنتظر. ما زال بإمكان الدردشة تحميل الذكاء عند الإرسال.';

  @override
  String get aiInboxSectionActivityTitle => 'نشاط الذكاء';

  @override
  String get aiInboxSectionActivitySubtitle =>
      'الانتظار وإعادة المحاولة والأخطاء.';

  @override
  String get aiInboxSectionPendingTitle => 'اقتراحات معلقة';

  @override
  String get aiInboxSectionPendingSubtitle => 'اقتراحات تنتظر الموافقة.';

  @override
  String get aiInboxAllClearTitle => 'كل شيء واضح!';

  @override
  String get aiInboxAllClearSubtitle =>
      'اكتب ملاحظة وسيضع الذكاء التقدم والاقتراحات هنا للمراجعة.';

  @override
  String get notesSearchHint => 'ابحث في QtO';

  @override
  String get notesEmptyTitle => 'لا توجد ملاحظات بعد';

  @override
  String get notesEmptySubtitle => 'اضغط + لالتقاط أول ملاحظة لك.';

  @override
  String get notesSearchEmptyTitle => 'لا توجد ملاحظات تطابق البحث';

  @override
  String get notesSearchEmptySubtitle => 'جرّب عنواناً أو كلمة أخرى.';

  @override
  String get routineEmptyTitle =>
      'لا توجد عادات نشطة بعد. أنشئ واحدة في الأسفل.';

  @override
  String get statsRoutineSignals => 'إشارات الروتين';

  @override
  String get statsTaskHealth => 'حالة المهام';

  @override
  String get statsInsights => 'الرؤى';

  @override
  String get statsTopRoutineStreaks => 'أفضل سلاسل الروتين';

  @override
  String get statsTotalNotes => 'إجمالي الملاحظات';

  @override
  String get statsNotesThisWeek => 'ملاحظات هذا الأسبوع';

  @override
  String get statsTodayTasks => 'مهام اليوم';

  @override
  String get statsAllTimeDone => 'المنجز الكلي';

  @override
  String get statsPersonalScore => 'النتيجة الشخصية';

  @override
  String get statsOptIn => 'اختياري';

  @override
  String get statsWeeklyTaskProductivity => 'إنتاجية المهام الأسبوعية';

  @override
  String get statsCompleted => 'مكتمل';

  @override
  String get statsOverdue => 'متأخر';

  @override
  String get statsWeeklyRoutineProgress => 'تقدم الروتين الأسبوعي';

  @override
  String statsWeeklyRoutineProgressSubtitle(Object completed, Object expected) {
    return 'اكتمل $completed/$expected من عمليات الروتين هذا الأسبوع.';
  }

  @override
  String get statsRoutineHeatmap => 'خريطة حرارة الروتين';

  @override
  String get statsRoutineHeatmapSubtitle =>
      'آخر أربعة أسابيع من التزام الروتين.';

  @override
  String statsScheduledRoutinesDone(Object completed, Object expected) {
    return '$completed/$expected من الروتينات المجدولة أُنجزت';
  }

  @override
  String statsPersonalScoreSummary(
      Object routineRate, Object taskRate, Object tasksCompletedToday) {
    return 'الروتين $routineRate% | المهام $taskRate% | أُنجزت $tasksCompletedToday مهمة اليوم';
  }

  @override
  String statsStreakLast30Days(Object scheduleSummary, Object completionRate) {
    return '$scheduleSummary | $completionRate% خلال آخر 30 يومًا';
  }

  @override
  String statsStreakDays(Object days) {
    return '$days يوم';
  }

  @override
  String get statsNoStreaks => 'لا توجد سلاسل نشطة بعد. أكمل الروتين باستمرار.';

  @override
  String get showPersonalScoreLabel => 'إظهار النتيجة الشخصية';

  @override
  String get commonOk => 'حسنًا';

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get commonContinue => 'متابعة';

  @override
  String genericErrorMessage(Object error) {
    return 'خطأ: $error';
  }

  @override
  String get settingsAppearanceSubtitle =>
      'تفضيلات المظهر والعرض لواجهة التطبيق.';

  @override
  String get settingsBehaviorSubtitle => 'إضافات اختيارية لصفحة الإحصاءات.';

  @override
  String get settingsShowScoreCardTitle => 'إظهار بطاقة النتيجة في الإحصاءات';

  @override
  String get settingsShowScoreCardSubtitle =>
      'يضيف بطاقة النتيجة الشخصية إلى صفحة الإحصاءات.';

  @override
  String get settingsVersionLabel => 'v1.0.2';

  @override
  String get panelLabelsTitle => 'الوسوم';

  @override
  String get panelLabelsSubtitle => 'إدارة الوسوم والفلاتر';

  @override
  String get panelTrashTitle => 'المهملات';

  @override
  String get panelTrashSubtitle => 'العناصر المحذوفة';

  @override
  String get panelArchiveTitle => 'الأرشيف';

  @override
  String get panelArchiveSubtitle => 'الملاحظات المؤرشفة';

  @override
  String get panelThermalTitle => 'الحرارة والأداء';

  @override
  String get panelSecurityTitle => 'الأمان والخصوصية';

  @override
  String get panelSecuritySubtitle => 'حماية محلية وخيارات مخططة';

  @override
  String get panelDataTitle => 'البيانات والتصدير';

  @override
  String get panelDataSubtitle => 'النسخ الاحتياطي والاستيراد والاستعادة';

  @override
  String get settingsPrivacyPlannedSubtitle =>
      'يبقى الذكاء المحلي على الجهاز؛ وقد تستخدم تنزيلات النماذج والصوت/التقارير الاختيارية الإنترنت.';

  @override
  String get settingsPrivacyPlannedMessage =>
      'تبقى الملاحظات والذكاء المحلي على هذا الجهاز. تحتاج تنزيلات النماذج إلى الإنترنت. إذا لم يتوفر التعرّف على الكلام داخل الجهاز، فلن يستخدم الإدخال الصوتي مزوّد النظام إلا بعد موافقتك، وقد يعالج هذا المزوّد الصوت عبر الإنترنت. إرسال تقرير عن الذكاء الاصطناعي هو أيضًا إجراء صريح عبر الإنترنت.';

  @override
  String get settingsClearAllDataConfirmTitle => 'مسح كل البيانات؟';

  @override
  String get settingsClearAllDataConfirmMessage =>
      'سيؤدي هذا إلى حذف جميع الملاحظات والمهام والروتينات واقتراحات الذكاء وسجلات التشخيص المؤقتة نهائيًا. سيتم الاحتفاظ بملفات النموذج المحلية. لا يمكن التراجع عن هذا الإجراء.';

  @override
  String get settingsClearAllDataSuccess => 'تم مسح كل البيانات.';

  @override
  String get settingsScenarioCleanupTitle => 'تنظيف ملاحظات سيناريو الذكاء';

  @override
  String get settingsScenarioCleanupSubtitle =>
      'احذف الملاحظات التشخيصية الاصطناعية من هذا الجهاز.';

  @override
  String get settingsFinalConfirmationTitle => 'التأكيد النهائي';

  @override
  String get settingsFinalConfirmationMessage =>
      'للتحقق من حذف كل شيء، أجب عن هذا السؤال.';

  @override
  String get settingsFinalConfirmationQuestion => 'كم يساوي 2 + 2؟';

  @override
  String get settingsFinalConfirmationHint => 'اكتب الإجابة';

  @override
  String get settingsDeleteEverythingAction => 'احذف كل شيء';

  @override
  String get noteImportTitle => 'استيراد الملاحظات';

  @override
  String get noteImportDescription =>
      'اختر ملف ملاحظات مُصدَّر من QtO، أو استخدم أحد ملفات التصدير المحلية أدناه. تستورد هذه الشاشة ملفات الملاحظات فقط مثل .txt أو .md أو .json. تتم استعادة نسخ ZIP الاحتياطية من إدارة النسخ الاحتياطية وتستبدل بيانات التطبيق الحالية.';

  @override
  String get noteImportLocalFilesTitle =>
      'ملفات تصدير الملاحظات المحلية الحديثة';

  @override
  String get noteImportLocalFilesEmpty =>
      'لم يتم العثور بعد على أي ملفات ملاحظات محلية مُصدّرة. استخدم تصدير الملاحظة أولًا أو اختر ملفًا من التخزين.';

  @override
  String get noteImportLocalFileAction => 'استيراد ملف';

  @override
  String get noteImportPasteSectionTitle => 'الصق نص الملاحظة أو JSON';

  @override
  String get noteImportHint =>
      'اكتب أو الصق نص الملاحظة هنا...\n\nيمكنك أيضًا لصق JSON خاص بملاحظة مُصدَّرة إذا كان متوفرًا لديك.';

  @override
  String get noteImportAction => 'استيراد';

  @override
  String noteImportSuccessMessage(Object count) {
    return 'تم استيراد $count ملاحظة.';
  }

  @override
  String get backupManagerTitle => 'النسخ الاحتياطية المحلية';

  @override
  String get backupManagerDescription =>
      'أنشئ نسخة احتياطية كاملة للتطبيق، واحفظ نسخة على جهازك، أو استعد ملف ZIP محليًا، أو استعد ملف ZIP من مساحة التخزين، أو شارك نسخة احتياطية عبر قائمة المشاركة.';

  @override
  String get backupManagerCreateButton => 'إنشاء نسخة احتياطية';

  @override
  String get backupManagerRestoreFromFileButton => 'استعادة من ملف';

  @override
  String get backupManagerEmptyState =>
      'لا توجد نسخ احتياطية بعد. أنشئ واحدة من هذه النافذة.';

  @override
  String get backupManagerRestoreButton => 'استعادة';

  @override
  String get backupManagerSaveCopyButton => 'حفظ نسخة';

  @override
  String get backupManagerShareButton => 'مشاركة النسخة';

  @override
  String get backupManagerDeleteButton => 'حذف';

  @override
  String backupManagerCreatedMessage(Object fileName) {
    return 'تم إنشاء نسخة احتياطية: $fileName. استخدم حفظ نسخة لتخزينها على جهازك.';
  }

  @override
  String get backupManagerRestoreConfirmTitle => 'استعادة النسخة الاحتياطية؟';

  @override
  String backupManagerRestoreConfirmMessage(Object fileName) {
    return 'سيتم استبدال بيانات التطبيق الحالية بالملف $fileName.';
  }

  @override
  String backupManagerRestoredMessage(
      Object notes, Object tasks, Object routines) {
    return 'تمت استعادة $notes ملاحظة و$tasks مهمة و$routines روتين.';
  }

  @override
  String get backupManagerShareExportText => 'تصدير نسخة QtO الاحتياطية';

  @override
  String get backupManagerSaveCopyChooserTitle => 'حفظ نسخة احتياطية';

  @override
  String backupManagerSavedToDeviceMessage(Object fileName) {
    return 'تم حفظ $fileName على جهازك.';
  }

  @override
  String get backupManagerSaveUnavailableMessage => 'تعذر حفظ نسخة على جهازك.';

  @override
  String get backupManagerShareChooserTitle => 'مشاركة النسخة الاحتياطية';

  @override
  String get backupManagerShareOpenedMessage =>
      'فُتحت نافذة المشاركة. اختر التطبيق الهدف.';

  @override
  String get backupManagerShareUnavailableMessage =>
      'المشاركة غير متاحة على هذه المنصة.';

  @override
  String get backupManagerDeleteConfirmTitle => 'حذف النسخة الاحتياطية؟';

  @override
  String backupManagerDeleteConfirmMessage(Object fileName) {
    return 'هل تريد إزالة $fileName من التخزين المحلي؟';
  }

  @override
  String backupManagerDeletedMessage(Object fileName) {
    return 'تم حذف $fileName.';
  }

  @override
  String get commonSave => 'حفظ';

  @override
  String get commonDelete => 'حذف';

  @override
  String get aiReviewOriginalNote => 'النص الأصلي';

  @override
  String get aiReviewRefinedNote => 'نص منقح';

  @override
  String get aiReviewShowOriginalNote => 'عرض النص الأصلي';

  @override
  String get aiReviewShowRefinedNote => 'عرض النص المنقح';

  @override
  String get aiReviewNoSuggestions => 'لا توجد اقتراحات';

  @override
  String aiReviewSuggestionCount(Object count) {
    return '$count اقتراحات للمراجعة';
  }

  @override
  String get aiReviewReviewAll => 'مراجعة الكل';

  @override
  String get aiReviewClearSelection => 'مسح التحديد';

  @override
  String get aiReviewAllSelected => 'تم تحديد الكل';

  @override
  String aiReviewSelectedCount(Object count) {
    return 'تم تحديد $count';
  }

  @override
  String get aiReviewNoActiveSuggestions =>
      'لا توجد اقتراحات نشطة لهذه الملاحظة.';

  @override
  String get aiReviewRecovered => 'مستعاد';

  @override
  String get aiReviewDismissSuggestion => 'رفض الاقتراح';

  @override
  String get aiReviewEditSuggestion => 'تعديل الاقتراح';

  @override
  String get aiReviewAddSelected => 'إضافة المحدد';

  @override
  String get aiReviewAddAndClearRest => 'إضافة المحدد ومسح الباقي';

  @override
  String aiReviewErrorLoadingSuggestions(Object error) {
    return 'خطأ أثناء تحميل الاقتراحات: $error';
  }

  @override
  String get aiReviewStatusNeedsAnotherTry => 'الذكاء يحتاج إلى محاولة أخرى';

  @override
  String get aiReviewStatusRetryingOnce => 'الذكاء يعيد المحاولة مرة واحدة';

  @override
  String get aiReviewStatusWorking => 'الذكاء يعمل على هذه الملاحظة';

  @override
  String get aiReviewStatusQueued => 'الذكاء في قائمة الانتظار';

  @override
  String get aiReviewStatusLabel => 'حالة الذكاء';

  @override
  String get aiReviewStatusFailedMessage =>
      'تعذر على الذكاء إكمال هذه الملاحظة.';

  @override
  String get aiReviewStatusProcessingMessage =>
      'لا تزال هذه الملاحظة قيد المعالجة.';

  @override
  String get aiReviewDismiss => 'تجاهل';

  @override
  String get aiReviewRetryingNote => 'تجري إعادة محاولة الذكاء لهذه الملاحظة.';

  @override
  String get aiReviewRetryAi => 'إعادة تشغيل الذكاء';

  @override
  String get aiReviewNoTextAvailable => 'لا يوجد نص متاح.';

  @override
  String get aiReviewSuggestionsUpdated => 'تم تحديث الاقتراحات.';

  @override
  String get aiReviewSuggestionsRejected => 'تم رفض الاقتراحات.';

  @override
  String aiReviewAppliedMessage(Object count, Object message) {
    return 'تم تطبيق $count. $message';
  }

  @override
  String get aiReviewEditSuggestionTitle => 'تعديل الاقتراح';

  @override
  String get aiReviewFieldTitle => 'العنوان';

  @override
  String get aiReviewFieldDetails => 'التفاصيل';

  @override
  String get aiReviewFieldCategory => 'الفئة';

  @override
  String get aiReviewSetDueDate => 'تعيين تاريخ الاستحقاق';

  @override
  String get aiReviewSetStart => 'تعيين البداية';

  @override
  String get aiReviewSetEnd => 'تعيين النهاية';

  @override
  String aiReviewStartsAt(Object date) {
    return 'يبدأ $date';
  }

  @override
  String aiReviewDueAt(Object date) {
    return 'الاستحقاق $date';
  }

  @override
  String aiReviewDateRange(Object start, Object end) {
    return '$start - $end';
  }

  @override
  String get aiChatDefaultTitle => 'دردشة الذكاء';

  @override
  String aiChatErrorLoadingNotes(Object error) {
    return 'تعذر تحميل الملاحظات: $error';
  }

  @override
  String get aiChatCameraUnavailable =>
      'التقاط الكاميرا غير متاح على هذا الجهاز.';

  @override
  String get aiChatPhotoSelectionUnavailable =>
      'اختيار الصورة غير متاح على هذا الجهاز.';

  @override
  String get aiChatAttachedPhotoTitle => 'صورة مرفقة';

  @override
  String get aiChatVoiceUnavailable =>
      'الإدخال الصوتي غير متاح على هذا الجهاز.';

  @override
  String get aiChatVoicePermissionUnavailable =>
      'الإدخال الصوتي غير متاح أو تم رفض الإذن.';

  @override
  String get aiChatHistoryTitle => 'سجل الدردشة';

  @override
  String get aiChatHistoryTooltip => 'سجل الدردشة';

  @override
  String get aiChatNewChatTooltip => 'دردشة جديدة';

  @override
  String get aiChatPromptTestLocal =>
      'ساعدني في اختبار هذه الدردشة المحلية للذكاء.';

  @override
  String get aiChatPromptThreeIdeas => 'أعطني 3 أفكار لليوم.';

  @override
  String get aiChatPromptRewrite => 'أعد صياغة هذه الرسالة بشكل أوضح.';

  @override
  String get aiChatEmptyTitle => 'ابدأ دردشة ذكاء جديدة';

  @override
  String get aiChatEmptySubtitle =>
      'اكتب أو تحدث أولًا، ثم أرسل عندما تكون جاهزًا.';

  @override
  String get aiChatBusyMessage => 'لا يزال الذكاء يرد. انتظر حتى ينتهي أولاً.';

  @override
  String get aiChatReplyFailed => 'فشل الرد';

  @override
  String get aiChatReplyFailedMessage => 'تعذر إنشاء رد الذكاء.';

  @override
  String get aiChatPhotoAttached => 'تم إرفاق صورة';

  @override
  String get aiChatCopy => 'نسخ';

  @override
  String get aiChatSaveNote => 'حفظ كملاحظة';

  @override
  String get aiChatAddTask => 'إضافة مهمة';

  @override
  String get aiChatAddRoutine => 'إضافة روتين';

  @override
  String get aiChatAddToNote => 'إضافة إلى الملاحظة';

  @override
  String get aiChatCopiedToClipboard => 'تم النسخ إلى الحافظة.';

  @override
  String get aiChatNewNoteTitle => 'ملاحظة جديدة';

  @override
  String get aiChatImageOnlyDecisionReason =>
      'يتم تخطي تحسين الذكاء للملاحظات التي تحتوي على صورة فقط.';

  @override
  String get aiChatSavedFromChatDecisionReason => 'تم الحفظ من دردشة الذكاء.';

  @override
  String get aiChatSavedAsNewNote => 'تم الحفظ كملاحظة جديدة.';

  @override
  String get aiChatAddToNoteTitle => 'إضافة إلى الملاحظة';

  @override
  String aiChatAddedToNote(Object title) {
    return 'تمت الإضافة إلى $title.';
  }

  @override
  String get aiChatSavedAsTask => 'تم الحفظ كمهمة.';

  @override
  String get aiChatSavedAsRoutine => 'تم الحفظ كروتين.';

  @override
  String get aiChatThinking => 'جارٍ التفكير...';

  @override
  String get aiChatAnalyzingImage => 'جارٍ تحليل الصورة...';

  @override
  String get aiChatWaitingForFirstWords => 'في انتظار الكلمات الأولى';

  @override
  String get aiChatChooseNoteTarget =>
      'اختر الملاحظة التي يجب أن تستقبل محتوى هذه الدردشة.';

  @override
  String get aiChatNoNotesAvailable =>
      'لا توجد ملاحظات بعد. استخدم «حفظ كملاحظة» أولًا.';

  @override
  String aiChatClipboardImageLabel(Object fileName) {
    return '[صورة من دردشة الذكاء: $fileName]';
  }

  @override
  String get aiChatChoosePhoto => 'اختر صورة';

  @override
  String get aiChatTakePhoto => 'التقاط صورة';

  @override
  String get aiChatAskAnything => 'اسأل الذكاء أي شيء';

  @override
  String get aiChatListening => 'جارٍ الاستماع...';

  @override
  String get aiChatVoiceInput => 'إدخال صوتي';

  @override
  String aiChatStatusPaused(Object active, Object queued) {
    return 'تم إيقاف ملاحظات الذكاء مؤقتًا أثناء الدردشة. النشط $active، والمنتظر $queued.';
  }

  @override
  String aiChatStatusActive(Object active, Object queued) {
    return 'ملاحظات الذكاء: النشط $active، والمنتظر $queued.';
  }

  @override
  String get aiChatNoSavedChats => 'لا توجد دردشات محفوظة بعد.';

  @override
  String get aiChatStartNewChatAction => 'ابدأ دردشة جديدة';

  @override
  String aiInboxActiveWithStatus(Object status) {
    return 'الذكاء نشط، $status';
  }

  @override
  String get aiRuntimeLoadAction => 'تحميل الذكاء';

  @override
  String get aiRuntimeUnloadAction => 'إخراج الذكاء';

  @override
  String get aiRuntimePauseQueueAction => 'إيقاف القائمة مؤقتًا';

  @override
  String get aiRuntimeResumeQueueAction => 'استئناف القائمة';

  @override
  String get aiRuntimeLoadDialogTitle => 'تحميل الذكاء؟';

  @override
  String get aiRuntimeLoadDialogMessage =>
      'سيقوم QtO بتحميل نموذج الذكاء المحلي الآن. قد يستغرق ذلك بضع ثوانٍ ويستخدم الذاكرة.';

  @override
  String get aiRuntimeUnloadDialogTitle => 'إخراج الذكاء؟';

  @override
  String get aiRuntimeUnloadDialogMessage =>
      'سيتوقف عمل الذكاء الحالي وستنتظر الملاحظات المعلقة حتى تعيد تحميل الذكاء.';

  @override
  String get aiRuntimeStatusResting => 'الذكاء في راحة';

  @override
  String get aiRuntimeStatusLoading => 'جارٍ تحميل الذكاء';

  @override
  String get aiRuntimeStatusUnloading => 'جارٍ إخراج الذكاء';

  @override
  String get aiRuntimeStatusLoaded => 'تم تحميل الذكاء';

  @override
  String get aiRuntimeStatusUnloaded => 'تم إخراج الذكاء';

  @override
  String get aiCoolingQuickBreakLabel => 'استراحة تبريد سريعة';

  @override
  String get aiCoolingWarmLabel => 'الجهاز دافئ قليلًا. وضع الذكاء الآمن نشط.';

  @override
  String get aiCoolingDownLabel => 'جارٍ التبريد';

  @override
  String get aiCoolingQuickBreakMessage =>
      'يأخذ QtO استراحة تبريد سريعة بين مهام الملاحظات.';

  @override
  String get aiCoolingWarmMessage =>
      'جهازك دافئ قليلًا، وهذا طبيعي أثناء عمل الذكاء المحلي. سيأخذ QtO استراحة تبريد إذا لزم الأمر. الاستراحة القصيرة اختيارية.';

  @override
  String get aiCoolingHotMessage =>
      'جهازك أكثر سخونة من المعتاد. يأخذ QtO استراحة تبريد قصيرة لحماية الأداء وصحة البطارية.';

  @override
  String get aiCoolingCriticalMessage =>
      'الجهاز ساخن جدًا. يبقى الذكاء متوقفًا حتى يبرد.';

  @override
  String aiCoolingTimerRemaining(Object time) {
    return 'جارٍ التبريد: متبقٍ $time';
  }
}
