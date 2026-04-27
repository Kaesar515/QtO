import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/ai/domain/entities/note_intent_class.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_strength.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_surface_state.dart';
import 'package:mind_flow/domain/task_priority.dart';

enum HybridActionEvidenceStrength {
  none('none'),
  weak('weak'),
  clear('clear');

  const HybridActionEvidenceStrength(this.value);

  final String value;
}

class HybridActionEvidence {
  const HybridActionEvidence({
    required this.kinds,
    required this.candidateClauseCount,
    required this.fallbackDraftCount,
    required this.blockedByPassiveReflection,
    required this.strength,
  });

  const HybridActionEvidence.none()
      : kinds = const <AiSuggestionKind>{},
        candidateClauseCount = 0,
        fallbackDraftCount = 0,
        blockedByPassiveReflection = false,
        strength = HybridActionEvidenceStrength.none;

  final Set<AiSuggestionKind> kinds;
  final int candidateClauseCount;
  final int fallbackDraftCount;
  final bool blockedByPassiveReflection;
  final HybridActionEvidenceStrength strength;

  bool get hasAnyAction => strength != HybridActionEvidenceStrength.none;
  bool get hasClearAction => strength == HybridActionEvidenceStrength.clear;
}

class HybridSafeAnalysis {
  final NoteIntentClass noteIntentClass;
  final String decisionReason;
  final Set<AiSuggestionKind> allowedKinds;
  final List<AiSuggestionDraft> fallbackSuggestions;
  final bool ruleFastPathEligible;
  final HybridActionEvidence actionEvidence;

  const HybridSafeAnalysis({
    required this.noteIntentClass,
    required this.decisionReason,
    required this.allowedKinds,
    required this.fallbackSuggestions,
    this.ruleFastPathEligible = false,
    this.actionEvidence = const HybridActionEvidence.none(),
  });
}

class HybridSafePolicy {
  static const int _maxFallbackSuggestions = 6;
  static const List<String> _unicodeTaskLeadCues = <String>[
    'позвонить',
    'купить',
    'отправить',
    'проверить',
    'оплатить',
    'забронировать',
    'подготовить',
    'напомнить',
    'اتصل',
    'اتصل ب',
    'أرسل',
    'ارسل',
    'راجع',
    'تأكد',
    'تاكد',
    'احجز',
    'ادفع',
    'ذكرني',
  ];
  static const List<String> _unicodeShoppingLeadCues = <String>[
    'купить',
    'взять',
    'اشتر',
    'اشتري',
    'هات',
  ];
  static const List<String> _unicodeRoutineCues = <String>[
    'каждый',
    'ежедневно',
    'еженедельно',
    'каждое утро',
    'каждый вечер',
    'كل يوم',
    'يوميا',
    'يوميًا',
    'أسبوعيا',
    'اسبوعيا',
    'كل صباح',
    'كل مساء',
  ];
  static final RegExp _bulletPrefix = RegExp(r'^[\-\*\u2022\s]+');
  static final RegExp _ideaCuePattern = RegExp(
    r'\b(idea|idee|идея|concept|brainstorm|maybe|what if|feature idea|app idea|project idea|new app|using ai)\b|(?:\bفكرة\b)',
    caseSensitive: false,
  );
  static final RegExp _taskLeadPattern = RegExp(
    r'^(call|email|text|send|finish|submit|buy|pick up|pickup|bring|review|remember to|need to|should|ask|check|book|pay|prepare|follow up|make|create|anrufen|kaufen|senden|prüfen|prufen|bezahlen|buchen|vorbereiten|erinnern|позвонить|купить|отправить|проверить|оплатить|забронировать|подготовить|напомнить|اتصل|اتصل ب|اشتر|اشتري|أرسل|ارسل|راجع|تأكد|تاكد|احجز|ادفع|ذكرني)\b',
    caseSensitive: false,
  );
  static final RegExp _eventWordPattern = RegExp(
    r'\b(meeting|meet|meet up|appointment|class|lecture|visit|birthday|session|interview|dinner|lunch|breakfast|flight|trip|presentation|call with|exam|deadline|conference|doctor|dentist|interview|workshop|seminar|termin|besprechung|treffen|vorlesung|geburtstag|flug|reise|arzt|zahnarzt|встреча|встречу|созвон|лекция|занятие|день рождения|поездка|рейс|врач|стоматолог)\b|(?:\bموعد\b|\bاجتماع\b|\bمحاضرة\b|\bرحلة\b|\bعيد ميلاد\b|\bطيران\b|\bطبيب\b)',
    caseSensitive: false,
  );
  static final RegExp _dateCuePattern = RegExp(
    r'\b(today|tomorrow|tonight|this morning|this evening|this afternoon|next week|next month|monday|tuesday|wednesday|thursday|friday|saturday|sunday|heute|morgen|heute abend|diese woche|nächste woche|naechste woche|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|januar|februar|märz|maerz|april|mai|juni|juli|august|september|oktober|november|dezember|сегодня|завтра|сегодня вечером|на следующей неделе|понедельник|вторник|среда|среду|четверг|пятница|суббота|воскресенье|января|февраля|марта|апреля|мая|июня|июля|августа|сентября|октября|ноября|декабря)\b|(?:\bاليوم\b|\bغدًا\b|\bغدا\b|\bالليلة\b|\bهذا الأسبوع\b|\bالأسبوع القادم\b|\bالاثنين\b|\bالثلاثاء\b|\bالأربعاء\b|\bالخميس\b|\bالجمعة\b|\bالسبت\b|\bالأحد\b)|\b\d{1,2}(:\d{2})?\s?(am|pm)\b|\bum\s+\d{1,2}(?::\d{2})?\b|\bв\s+\d{1,2}(?::\d{2})?\b|\bat\s+\d{1,2}(?::\d{2})?\b|\b\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?\b',
    caseSensitive: false,
  );
  static final RegExp _passiveEventReflectionPattern = RegExp(
    r'\b(meeting|meetings|call|calls|appointment|class|lecture)\b.*\b(thought|thoughts|thinking|reflect|reflection|felt|feel|strange|weird|note|notes)\b|\b(thought|thoughts|thinking|reflect|reflection|felt|feel|strange|weird|note|notes)\b.*\b(meeting|meetings|call|calls|appointment|class|lecture)\b',
    caseSensitive: false,
  );
  static final RegExp _tentativePassiveEventPattern = RegExp(
    r'\b(thinking out loud|thinking aloud|just thinking|mostly me thinking|just a thought)\b',
    caseSensitive: false,
  );
  static final RegExp _embeddedTaskCuePattern = RegExp(
    r"\b(need to|needs to|should|have to|has to|must|remember to|don't forget to|do not forget to|please|also|then|and|und|dann)\s+(call|email|text|send|finish|submit|bring|review|ask|check|book|pay|prepare|follow up|write|make|create|update)\b",
    caseSensitive: false,
  );
  static final RegExp _contextualTaskCuePattern = RegExp(
    r'\b(after|following|from|for)\s+(the\s+)?(meeting|call|appointment|session|workshop|planning)\b.*\b(send|review|check|call|email|prepare|finish|update|bring|write|make|create|share)\b',
    caseSensitive: false,
  );
  static final RegExp _routineCuePattern = RegExp(
    r'\b(every|daily|weekly|each morning|each night|every morning|every evening|every night|every day|jeden|jede|täglich|taeglich|wöchentlich|woechentlich|jeden morgen|jeden abend|каждый|ежедневно|еженедельно|каждое утро|каждый вечер)\b|(?:\bكل يوم\b|\bيوميا\b|\bيوميًا\b|\bأسبوعيا\b|\bاسبوعيا\b|\bكل صباح\b|\bكل مساء\b)',
    caseSensitive: false,
  );
  static final RegExp _commaActionSplitPattern = RegExp(
    r',\s+(?=(call|email|text|send|finish|submit|buy|pick up|pickup|bring|review|remember to|need to|should|ask|check|book|pay|prepare|follow up|every|daily|weekly|each morning|each night|every morning|every evening|every night|every day|jeden|jede|tÃ¤glich|taeglich|wÃ¶chentlich|woechentlich|jeden morgen|jeden abend|ÐºÐ°Ð¶Ð´Ñ‹Ð¹|ÐµÐ¶ÐµÐ´Ð½ÐµÐ²Ð½Ð¾|ÐµÐ¶ÐµÐ½ÐµÐ´ÐµÐ»ÑŒÐ½Ð¾|ÐºÐ°Ð¶Ð´Ð¾Ðµ ÑƒÑ‚Ñ€Ð¾|ÐºÐ°Ð¶Ð´Ñ‹Ð¹ Ð²ÐµÑ‡ÐµÑ€|ÙƒÙ„ ÙŠÙˆÙ…|ÙŠÙˆÙ…ÙŠØ§|ÙŠÙˆÙ…ÙŠÙ‹Ø§|Ø£Ø³Ø¨ÙˆØ¹ÙŠØ§|Ø§Ø³Ø¨ÙˆØ¹ÙŠØ§|ÙƒÙ„ ØµØ¨Ø§Ø­|ÙƒÙ„ Ù…Ø³Ø§Ø¡)\b)',
    caseSensitive: false,
  );
  static final RegExp _shoppingListSplitPattern = RegExp(
    r',\s+|(?:\r?\n)+',
    caseSensitive: false,
  );
  static final RegExp _shoppingLeadPattern = RegExp(
    r'^(buy|pickup|pick up|grab|get|kaufen|hol|besorg|купить|взять|اشتر|اشتري|هات)\b',
    caseSensitive: false,
  );
  static final RegExp _bareShoppingItemPattern = RegExp(
    r'^[a-z0-9][a-z0-9\s\-]{1,28}$',
    caseSensitive: false,
  );
  static final RegExp _strongSplitPattern = RegExp(
    r'(?:\r?\n)+|(?<=[.!?])\s+|,\s+(?=also\b)',
    caseSensitive: false,
  );
  static final RegExp _leadingTaskQualifierPattern = RegExp(
    r'^(?:(urgent|asap|critical|please|pls|today|tomorrow|tonight|this week|next week|dringend|sofort|heute|morgen|ÑÑ€Ð¾Ñ‡Ð½Ð¾|Ð²Ð°Ð¶Ð½Ð¾|ÑÐµÐ³Ð¾Ð´Ð½Ñ|Ð·Ð°Ð²Ñ‚Ñ€Ð°|Ø¹Ø§Ø¬Ù„|Ø§Ù„ÙŠÙˆÙ…|ØºØ¯Ø§|ØºØ¯Ù‹Ø§)\s+)+',
    caseSensitive: false,
  );
  static final RegExp _wordLikePattern = RegExp(
    r'[\p{L}\p{N}][\p{L}\p{N}\-]*',
    caseSensitive: false,
    unicode: true,
  );

  const HybridSafePolicy();

  HybridSafeAnalysis analyze({
    required String text,
    required String currentTitle,
    required AiCommandIntent commandIntent,
  }) {
    if (!commandIntent.isNone) {
      return const HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.explicitCommand,
        decisionReason: '',
        allowedKinds: <AiSuggestionKind>{},
        fallbackSuggestions: <AiSuggestionDraft>[],
        actionEvidence: HybridActionEvidence.none(),
      );
    }

    final normalizedText = text.trim();
    if (normalizedText.isEmpty) {
      return const HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.passiveNote,
        decisionReason:
            'Refined only: this looked like a note, not a clear action.',
        allowedKinds: <AiSuggestionKind>{},
        fallbackSuggestions: <AiSuggestionDraft>[],
        actionEvidence: HybridActionEvidence.none(),
      );
    }

    final clauses = _extractClauses(normalizedText);
    final blockEventRecovery = _isPassiveEventReflection(
      _normalizeForCueDetection(normalizedText.toLowerCase()),
    );
    final fallbackSuggestions = <AiSuggestionDraft>[];
    final allowedKinds = <AiSuggestionKind>{};
    var candidateClauseCount = 0;

    for (final clause in clauses) {
      final suggestions = _buildSoftSuggestions(
        clause: clause,
        currentTitle: currentTitle,
      ).where((suggestion) {
        return !blockEventRecovery || suggestion.kind != AiSuggestionKind.event;
      }).toList(growable: false);
      if (suggestions.isNotEmpty ||
          _directAllowedKinds(clause).isNotEmpty ||
          _hasStrongActionCue(clause)) {
        candidateClauseCount++;
      }
      for (final suggestion in suggestions) {
        fallbackSuggestions.add(suggestion);
        allowedKinds.add(suggestion.kind);
        if (fallbackSuggestions.length >= _maxFallbackSuggestions) break;
      }
      if (fallbackSuggestions.length >= _maxFallbackSuggestions) break;
    }

    allowedKinds.addAll(_directAllowedKinds(normalizedText).where((kind) {
      return !blockEventRecovery || kind != AiSuggestionKind.event;
    }));
    final actionEvidence = _buildActionEvidence(
      text: normalizedText,
      allowedKinds: allowedKinds,
      fallbackSuggestions: fallbackSuggestions,
      candidateClauseCount: candidateClauseCount,
    );

    if (_looksLikeIdeaNote(normalizedText) &&
        !actionEvidence.hasAnyAction &&
        !_hasStrongActionCue(normalizedText) &&
        _directAllowedKinds(normalizedText).isEmpty) {
      return HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.ideaNote,
        decisionReason: 'Refined only: idea kept as note.',
        allowedKinds: <AiSuggestionKind>{},
        fallbackSuggestions: <AiSuggestionDraft>[],
        actionEvidence: actionEvidence,
      );
    }

    if (fallbackSuggestions.isNotEmpty) {
      fallbackSuggestions.sort((a, b) {
        final byKind =
            _suggestionRank(a.kind).compareTo(_suggestionRank(b.kind));
        if (byKind != 0) {
          return byKind;
        }
        return a.title.compareTo(b.title);
      });
      return HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.actionableMixed,
        decisionReason: '',
        allowedKinds: allowedKinds,
        fallbackSuggestions: fallbackSuggestions,
        ruleFastPathEligible: _isRuleFastPathEligible(
          text: normalizedText,
          fallbackSuggestions: fallbackSuggestions,
        ),
        actionEvidence: actionEvidence,
      );
    }

    if (actionEvidence.hasAnyAction) {
      return HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.actionableMixed,
        decisionReason: 'AI could not safely create a suggestion.',
        allowedKinds: allowedKinds.isEmpty
            ? const <AiSuggestionKind>{AiSuggestionKind.task}
            : allowedKinds,
        fallbackSuggestions: <AiSuggestionDraft>[],
        actionEvidence: actionEvidence,
      );
    }

    return HybridSafeAnalysis(
      noteIntentClass: NoteIntentClass.passiveNote,
      decisionReason:
          'Refined only: this looked like a note, not a clear action.',
      allowedKinds: <AiSuggestionKind>{},
      fallbackSuggestions: <AiSuggestionDraft>[],
      actionEvidence: actionEvidence,
    );
  }

  bool _isRuleFastPathEligible({
    required String text,
    required List<AiSuggestionDraft> fallbackSuggestions,
  }) {
    if (fallbackSuggestions.isEmpty || fallbackSuggestions.length > 6) {
      return false;
    }
    if (fallbackSuggestions.length > 3) {
      return false;
    }
    final normalized = text.trim();
    if (normalized.isEmpty || normalized.length > 80) {
      return false;
    }
    if (normalized.contains('?')) {
      return false;
    }
    final words = normalized
        .split(RegExp(r'\s+'))
        .where((item) => item.trim().isNotEmpty)
        .length;
    if (words > 12) {
      return false;
    }
    return fallbackSuggestions.every((suggestion) {
      final extracted = suggestion.extractedText?.trim() ?? '';
      return extracted.isNotEmpty && extracted.length <= 90;
    });
  }

  bool _looksLikeIdeaNote(String text) {
    return _ideaCuePattern.hasMatch(_normalizeForCueDetection(text.toLowerCase()));
  }

  bool _hasStrongActionCue(String text) {
    final lower = _normalizeForCueDetection(text.toLowerCase());
    return _hasSafeTaskCue(lower) ||
        _hasRoutineCue(lower) ||
        _hasSafeEventCue(lower) ||
        _isStandaloneScheduledEventClause(lower);
  }

  Set<AiSuggestionKind> _directAllowedKinds(String text) {
    final lower = _normalizeForCueDetection(text.toLowerCase());
    final kinds = <AiSuggestionKind>{};
    if (_hasRoutineCue(lower)) {
      kinds.add(AiSuggestionKind.routine);
    }
    if (_hasSafeTaskCue(lower) ||
        _embeddedTaskCuePattern.hasMatch(lower) ||
        _contextualTaskCuePattern.hasMatch(lower)) {
      kinds.add(AiSuggestionKind.task);
    }
    if (_hasSafeEventCue(lower) || _isStandaloneScheduledEventClause(lower)) {
      kinds.add(AiSuggestionKind.event);
    }
    return kinds;
  }

  List<String> _extractClauses(String text) {
    final withCommaSplits =
        text.replaceAllMapped(_commaActionSplitPattern, (_) => '\n');
    final baseClauses = withCommaSplits
        .split(_strongSplitPattern)
        .map((item) => item.replaceAll(_bulletPrefix, '').trim())
        .where((item) => item.length >= 5)
        .toList(growable: false);
    final clauses = <String>[];
    for (final clause in baseClauses) {
      final commaSegments = clause
          .split(',')
          .map((item) => item.replaceAll(_bulletPrefix, '').trim())
          .where((item) => item.length >= 5)
          .toList(growable: false);
      final shouldExpandCommaSegments = commaSegments.length > 1 &&
          commaSegments.any((segment) {
            final lower = segment.toLowerCase();
            return _hasSafeTaskCue(lower) ||
                _hasRoutineCue(lower) ||
                _hasSafeEventCue(lower) ||
                _isStandaloneScheduledEventClause(lower);
          });
      if (shouldExpandCommaSegments) {
        clauses.addAll(commaSegments);
        continue;
      }
      clauses.add(clause);
    }
    final shoppingClauses = _extractShoppingItems(text);
    if (shoppingClauses.isEmpty) {
      return clauses;
    }
    return <String>[
      ...clauses,
      ...shoppingClauses.where((item) => !clauses.contains(item)),
    ];
  }

  List<String> _extractShoppingItems(String text) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) {
      return const <String>[];
    }

    final segments = cleaned
        .split(_shoppingListSplitPattern)
        .map((item) => item.replaceAll(_bulletPrefix, '').trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    if (segments.length < 2) {
      return const <String>[];
    }

    final normalizedSegments = <String>[];
    for (final segment in segments) {
      final lower = segment.toLowerCase();
      if ((_hasTaskLeadCue(lower) && !_hasShoppingLeadCue(lower)) ||
          _eventWordPattern.hasMatch(lower) ||
          _hasRoutineCue(lower) ||
          _dateCuePattern.hasMatch(lower)) {
        return const <String>[];
      }
      final withoutLead = segment.replaceFirst(_shoppingLeadPattern, '').trim();
      if (!_bareShoppingItemPattern.hasMatch(withoutLead)) {
        return const <String>[];
      }
      normalizedSegments.add('buy $withoutLead');
    }
    return normalizedSegments;
  }

  List<AiSuggestionDraft> _buildSoftSuggestions({
    required String clause,
    required String currentTitle,
  }) {
    final normalizedClause = clause.replaceAll(_bulletPrefix, '').trim();
    if (normalizedClause.isEmpty) return const <AiSuggestionDraft>[];

    final lowerClause = _normalizeForCueDetection(normalizedClause.toLowerCase());
    final hasRoutineCue = _hasRoutineCue(lowerClause);
    final hasEventCue = _hasSafeEventCue(lowerClause) ||
        _isStandaloneScheduledEventClause(lowerClause);
    final hasTaskCue = _hasSafeTaskCue(lowerClause);

    final suggestions = <AiSuggestionDraft>[];

    if (hasRoutineCue) {
      final routineSchedule = _routineScheduleForClause(lowerClause);
      suggestions.add(
        AiSuggestionDraft(
          kind: AiSuggestionKind.routine,
          title: _compactTitle(normalizedClause, currentTitle),
          category: AiCategory.routine,
          suggestedDestination: 'routine',
          repeatPattern: routineSchedule.$1,
          repeatDays: routineSchedule.$2,
          extractedText: normalizedClause,
          strength: SuggestionStrength.soft,
          surfaceState: SuggestionSurfaceState.noteOnly,
        ),
      );
      return suggestions;
    }

    if (hasEventCue) {
      suggestions.add(
        AiSuggestionDraft(
          kind: AiSuggestionKind.event,
          title: _compactTitle(normalizedClause, currentTitle),
          category: AiCategory.event,
          suggestedDestination: 'calendar',
          extractedText: normalizedClause,
          strength: SuggestionStrength.soft,
          surfaceState: SuggestionSurfaceState.noteOnly,
        ),
      );
    }

    if (hasTaskCue) {
      final taskBucket = _taskBucketForClause(lowerClause);
      suggestions.add(
        AiSuggestionDraft(
          kind: AiSuggestionKind.task,
          title: _compactTitle(normalizedClause, currentTitle),
          category: _taskCategoryForClause(lowerClause),
          suggestedDestination: taskBucket.value,
          taskPriority: _taskPriorityForClause(lowerClause),
          taskBucket: taskBucket,
          extractedText: normalizedClause,
          strength: SuggestionStrength.soft,
          surfaceState: SuggestionSurfaceState.noteOnly,
        ),
      );
    }

    return suggestions;
  }

  HybridActionEvidence _buildActionEvidence({
    required String text,
    required Set<AiSuggestionKind> allowedKinds,
    required List<AiSuggestionDraft> fallbackSuggestions,
    required int candidateClauseCount,
  }) {
    final normalized = _normalizeForCueDetection(text.toLowerCase());
    final fallbackDraftCount = fallbackSuggestions
        .where((item) => item.kind != AiSuggestionKind.label)
        .length;
    final kinds = <AiSuggestionKind>{
      ...allowedKinds.where((item) => item != AiSuggestionKind.label),
      ...fallbackSuggestions
          .where((item) => item.kind != AiSuggestionKind.label)
          .map((item) => item.kind),
    };
    final blockedByPassiveReflection =
        _isPassiveEventReflection(normalized) &&
        !_hasSafeTaskCue(normalized) &&
        !_hasRoutineCue(normalized) &&
        !_embeddedTaskCuePattern.hasMatch(normalized) &&
        !_contextualTaskCuePattern.hasMatch(normalized);
    final hasStrongCue = _hasStrongActionCue(normalized);
    final strength = blockedByPassiveReflection && fallbackDraftCount == 0
        ? HybridActionEvidenceStrength.none
        : fallbackDraftCount > 0 || (kinds.isNotEmpty && candidateClauseCount > 0)
            ? HybridActionEvidenceStrength.clear
            : (hasStrongCue || kinds.isNotEmpty || candidateClauseCount > 0)
                ? HybridActionEvidenceStrength.weak
                : HybridActionEvidenceStrength.none;
    return HybridActionEvidence(
      kinds: kinds,
      candidateClauseCount: blockedByPassiveReflection && fallbackDraftCount == 0
          ? 0
          : candidateClauseCount,
      fallbackDraftCount: fallbackDraftCount,
      blockedByPassiveReflection: blockedByPassiveReflection,
      strength: strength,
    );
  }

  String _normalizeForCueDetection(String text) {
    var normalized = text;
    const replacements = <String, String>{
      'meting': 'meeting',
      'metting': 'meeting',
      'meetng': 'meeting',
      'tomorow': 'tomorrow',
      'tommorow': 'tomorrow',
      'tmrw': 'tomorrow',
      'tmr': 'tomorrow',
      'cal ': 'call ',
      'remeber': 'remember',
      'snd ': 'send ',
      'wensday': 'wednesday',
      'thurday': 'thursday',
      'frday': 'friday',
      'teusday': 'tuesday',
    };
    replacements.forEach((from, to) {
      normalized = normalized.replaceAll(from, to);
    });
    return normalized;
  }

  bool _isStandaloneScheduledEventClause(String text) {
    if (_isPassiveEventReflection(text)) {
      return false;
    }
    if (!_dateCuePattern.hasMatch(text)) {
      return false;
    }
    if (_hasSafeTaskCue(text) || _hasRoutineCue(text)) {
      return false;
    }
    final words = _wordLikeTokens(text);
    if (words.length < 2 || words.length > 10) {
      return false;
    }
    return RegExp(r'\b(at|with|on|in|tomorrow|today|tonight|next)\b')
        .hasMatch(text);
  }

  bool _hasSafeEventCue(String text) {
    if (_isPassiveEventReflection(text)) {
      return false;
    }
    return _eventWordPattern.hasMatch(text) &&
        _dateCuePattern.hasMatch(text) &&
        !_isPassiveEventReflection(text);
  }

  bool _isPassiveEventReflection(String text) {
    return _passiveEventReflectionPattern.hasMatch(text) ||
        _tentativePassiveEventPattern.hasMatch(text);
  }

  bool _hasConcreteObject(String text) {
    final cleaned = _stripLeadingTaskQualifiers(text)
        .replaceFirst(_taskLeadPattern, '')
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s-]', unicode: true), ' ')
        .trim();
    return _wordLikeTokens(cleaned).isNotEmpty;
  }

  AiCategory _taskCategoryForClause(String text) {
    if (_looksLikeShoppingClause(text)) {
      return AiCategory.shopping;
    }
    return AiCategory.task;
  }

  bool _hasSafeTaskCue(String text) {
    if (_looksLikeShoppingClause(text)) {
      return true;
    }
    final normalized = _stripLeadingTaskQualifiers(text);
    if (!_hasTaskLeadCue(normalized) &&
        !_embeddedTaskCuePattern.hasMatch(normalized) &&
        !_contextualTaskCuePattern.hasMatch(normalized)) {
      return false;
    }
    if (_hasShoppingLeadCue(normalized)) {
      return false;
    }
    if (RegExp(r'^(buy|pick up|pickup|kaufen|купить|اشتر|اشتري)\b').hasMatch(
      normalized,
    )) {
      return false;
    }
    return _hasConcreteObject(normalized);
  }

  bool _looksLikeShoppingClause(String text) {
    if (!_hasShoppingLeadCue(text)) {
      return false;
    }
    final tail = text
        .replaceFirst(_shoppingLeadPattern, '')
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s-]', unicode: true), ' ')
        .trim();
    if (tail.isEmpty) {
      return false;
    }
    if (RegExp(
      r'^(but|and|or|if|because|when|while|although|though|that|this|these|those|i|you|he|she|we|they|it|my|your|his|her|our|their)\b',
      caseSensitive: false,
    ).hasMatch(tail)) {
      return false;
    }
    if (RegExp(
      r'\b(is|are|am|was|were|be|been|being|should|need|needs|needed|must|have|has|had|do|does|did|work|works|working|feel|feels|felt|think|thinks|thought|say|says|said|call|calls|called|email|emails|text|texts|review|reviews|finish|finishes|submit|submits|remember|remembers|ask|asks|check|checks|book|books|pay|pays|prepare|prepares|follow)\b',
      caseSensitive: false,
    ).hasMatch(tail)) {
      return false;
    }
    final words = _wordLikeTokens(tail);
    return words.isNotEmpty && words.length <= 4;
  }

  TaskPlacement _taskBucketForClause(String text) {
    if (text.contains('today') ||
        text.contains('tonight') ||
        text.contains('heute') ||
        text.contains('сегодня') ||
        text.contains('اليوم') ||
        text.contains('الليلة')) {
      return TaskPlacement.today;
    }
    if (text.contains('tomorrow') ||
        text.contains('morgen') ||
        text.contains('завтра') ||
        text.contains('غدا') ||
        text.contains('غدًا') ||
        text.contains('next week') ||
        text.contains('nächste woche') ||
        text.contains('naechste woche') ||
        text.contains('на следующей неделе') ||
        text.contains('الأسبوع القادم') ||
        RegExp(r'\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b')
            .hasMatch(text)) {
      return TaskPlacement.week;
    }
    return TaskPlacement.today;
  }

  TaskPriority? _taskPriorityForClause(String text) {
    if (RegExp(
            r'\b(urgent|asap|critical|must do|must-do|dringend|sofort|срочно|важно)\b|(?:\bعاجل\b|\bمهم جدا\b|\bمهم جدًا\b)')
        .hasMatch(text)) {
      return TaskPriority.mustDo;
    }
    if (RegExp(
            r'\b(optional|later|low priority|someday|später|spaeter|niedrige priorität|niedrige prioritaet|когда-нибудь|позже)\b|(?:\bلاحقا\b|\bلاحقًا\b)')
        .hasMatch(text)) {
      return TaskPriority.lowPriority;
    }
    if (RegExp(
            r'\b(want to|would like to|nice to have|möchte|moechte|würde gern|wuerde gern|хочу)\b|(?:\bأود\b|\bاريد\b|\bأريد\b)')
        .hasMatch(text)) {
      return TaskPriority.wantToDo;
    }
    if (text.contains('today') ||
        text.contains('tomorrow') ||
        text.contains('heute') ||
        text.contains('morgen') ||
        text.contains('сегодня') ||
        text.contains('завтра') ||
        text.contains('اليوم') ||
        text.contains('غدا') ||
        text.contains('غدًا')) {
      return TaskPriority.important;
    }
    return null;
  }

  (String, List<int>) _routineScheduleForClause(String text) {
    if (text.contains('weekdays') ||
        text.contains('werktage') ||
        text.contains('будни') ||
        text.contains('أيام الأسبوع') ||
        text.contains('ايام الأسبوع')) {
      return ('weekdays', const <int>[]);
    }

    final repeatDays = AiSuggestionDraft.parseRepeatDays(text);
    if (repeatDays.length > 1) {
      return ('selected_days', repeatDays);
    }
    if (repeatDays.length == 1) {
      return ('weekly', repeatDays);
    }
    if (text.contains('weekly') ||
        text.contains('every week') ||
        text.contains('wöchentlich') ||
        text.contains('woechentlich') ||
        text.contains('еженедельно') ||
        text.contains('أسبوعيا') ||
        text.contains('اسبوعيا')) {
      return ('weekly', const <int>[]);
    }
    return ('daily', const <int>[]);
  }

  String _compactTitle(String clause, String currentTitle) {
    final normalized = clause.trim();
    if (normalized.isEmpty && currentTitle.trim().isNotEmpty) {
      return currentTitle.trim();
    }
    if (normalized.length <= 58) return _sentenceCase(normalized);
    return '${_sentenceCase(normalized.substring(0, 55).trimRight())}...';
  }

  String _sentenceCase(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }

  int _suggestionRank(AiSuggestionKind kind) {
    switch (kind) {
      case AiSuggestionKind.event:
        return 0;
      case AiSuggestionKind.task:
        return 1;
      case AiSuggestionKind.routine:
        return 2;
      case AiSuggestionKind.label:
        return 3;
    }
  }

  String _stripLeadingTaskQualifiers(String text) {
    return text.replaceFirst(_leadingTaskQualifierPattern, '').trimLeft();
  }

  List<String> _wordLikeTokens(String text) {
    return _wordLikePattern
        .allMatches(text)
        .map((match) => match.group(0)!)
        .where((item) => item.length > 1)
        .toList(growable: false);
  }

  bool _hasTaskLeadCue(String text) {
    return _taskLeadPattern.hasMatch(text) ||
        _startsWithAnyCue(text, _unicodeTaskLeadCues);
  }

  bool _hasShoppingLeadCue(String text) {
    return _shoppingLeadPattern.hasMatch(text) ||
        _startsWithAnyCue(text, _unicodeShoppingLeadCues);
  }

  bool _hasRoutineCue(String text) {
    return _routineCuePattern.hasMatch(text) ||
        _containsAnyCue(text, _unicodeRoutineCues);
  }

  bool _startsWithAnyCue(String text, List<String> cues) {
    final normalized = text.trimLeft();
    for (final cue in cues) {
      if (normalized == cue || normalized.startsWith('$cue ')) {
        return true;
      }
    }
    return false;
  }

  bool _containsAnyCue(String text, List<String> cues) {
    for (final cue in cues) {
      if (text.contains(cue)) {
        return true;
      }
    }
    return false;
  }
}
