enum AiCategory {
  task('task'),
  event('event'),
  idea('idea'),
  study('study'),
  personal('personal'),
  work('work'),
  shopping('shopping'),
  routine('routine');

  const AiCategory(this.value);

  final String value;

  static AiCategory? fromValue(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toLowerCase();
    for (final value in AiCategory.values) {
      if (value.value == normalized) return value;
    }
    return null;
  }
}

const _aiCategoryAutonymLanguages = <String>{'en', 'ar', 'de', 'ru'};

String localizedAiCategoryLabel(
  AiCategory category, {
  required String languageCode,
}) {
  final normalizedLanguageCode = languageCode.toLowerCase();
  switch (category) {
    case AiCategory.task:
      return switch (normalizedLanguageCode) {
        'ar' => 'مهمة',
        'de' => 'Aufgabe',
        'ru' => 'Задача',
        _ => 'Task',
      };
    case AiCategory.event:
      return switch (normalizedLanguageCode) {
        'ar' => 'حدث',
        'de' => 'Termin',
        'ru' => 'Событие',
        _ => 'Event',
      };
    case AiCategory.idea:
      return switch (normalizedLanguageCode) {
        'ar' => 'أفكار',
        'de' => 'Ideen',
        'ru' => 'Идеи',
        _ => 'Ideas',
      };
    case AiCategory.study:
      return switch (normalizedLanguageCode) {
        'ar' => 'دراسة',
        'de' => 'Lernen',
        'ru' => 'Учёба',
        _ => 'Study',
      };
    case AiCategory.personal:
      return switch (normalizedLanguageCode) {
        'ar' => 'شخصي',
        'de' => 'Persönlich',
        'ru' => 'Личное',
        _ => 'Personal',
      };
    case AiCategory.work:
      return switch (normalizedLanguageCode) {
        'ar' => 'عمل',
        'de' => 'Arbeit',
        'ru' => 'Работа',
        _ => 'Work',
      };
    case AiCategory.shopping:
      return switch (normalizedLanguageCode) {
        'ar' => 'تسوق',
        'de' => 'Einkaufen',
        'ru' => 'Покупки',
        _ => 'Shopping',
      };
    case AiCategory.routine:
      return switch (normalizedLanguageCode) {
        'ar' => 'روتين',
        'de' => 'Routine',
        'ru' => 'Рутина',
        _ => 'Routine',
      };
  }
}

String localizedAiSuggestionDescriptor(
  String raw, {
  required String languageCode,
}) {
  final normalized = raw.trim().toLowerCase();
  final category = AiCategory.fromValue(normalized);
  if (category != null) {
    return localizedAiCategoryLabel(
      category,
      languageCode: languageCode,
    );
  }
  return switch (normalized) {
    'label' => switch (languageCode.toLowerCase()) {
        'ar' => 'وسم',
        'de' => 'Label',
        'ru' => 'Метка',
        _ => 'Label',
      },
    _ => raw,
  };
}

bool isDefaultAiCategoryLabelTitle(
  String title, {
  required AiCategory category,
}) {
  final normalizedTitle = title.trim().toLowerCase();
  return _aiCategoryAutonymLanguages.any(
    (languageCode) =>
        localizedAiCategoryLabel(
          category,
          languageCode: languageCode,
        ).toLowerCase() ==
        normalizedTitle,
  );
}

String localizedAiSuggestionTitle(
  String title, {
  required String kind,
  required String? category,
  required String languageCode,
}) {
  if (kind.trim().toLowerCase() != 'label') {
    return title;
  }
  final parsedCategory = AiCategory.fromValue(category);
  if (parsedCategory == null ||
      !isDefaultAiCategoryLabelTitle(title, category: parsedCategory)) {
    return title;
  }
  return localizedAiCategoryLabel(
    parsedCategory,
    languageCode: languageCode,
  );
}
