import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/note_intent_class.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_strength.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_surface_state.dart';

class HybridSafeAnalysis {
  final NoteIntentClass noteIntentClass;
  final String decisionReason;
  final Set<AiSuggestionKind> allowedKinds;
  final List<AiSuggestionDraft> fallbackSuggestions;

  const HybridSafeAnalysis({
    required this.noteIntentClass,
    required this.decisionReason,
    required this.allowedKinds,
    required this.fallbackSuggestions,
  });
}

class HybridSafePolicy {
  static final RegExp _bulletPrefix = RegExp(r'^[\-\*\u2022\s]+');
  static final RegExp _ideaCuePattern = RegExp(
    r'\b(idea|concept|brainstorm|maybe|what if|feature idea|app idea|project idea|new app|using ai)\b',
    caseSensitive: false,
  );
  static final RegExp _taskLeadPattern = RegExp(
    r'^(call|email|text|send|finish|submit|buy|pick up|pickup|bring|review|remember to|need to|should|ask|check|book|pay|prepare|follow up)\b',
    caseSensitive: false,
  );
  static final RegExp _eventWordPattern = RegExp(
    r'\b(meeting|appointment|class|lecture|visit|birthday|session|interview|dinner|lunch|breakfast|flight|trip|presentation|call with)\b',
    caseSensitive: false,
  );
  static final RegExp _dateCuePattern = RegExp(
    r'\b(today|tomorrow|tonight|this morning|this evening|this afternoon|next week|next month|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b|\b(january|february|march|april|may|june|july|august|september|october|november|december)\b|\b\d{1,2}(:\d{2})?\s?(am|pm)\b|\bat\s+\d{1,2}(?::\d{2})?\b',
    caseSensitive: false,
  );
  static final RegExp _routineCuePattern = RegExp(
    r'\b(every|daily|weekly|each morning|each night|every morning|every evening|every night|every day)\b',
    caseSensitive: false,
  );
  static final RegExp _commaActionSplitPattern = RegExp(
    r',\s+(?=(call|email|text|send|finish|submit|buy|pick up|pickup|bring|review|remember to|need to|should|ask|check|book|pay|prepare|follow up)\b)',
    caseSensitive: false,
  );
  static final RegExp _strongSplitPattern = RegExp(
    r'(?:\r?\n)+|(?<=[.!?])\s+|,\s+(?=also\b)',
    caseSensitive: false,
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
      );
    }

    final normalizedText = text.trim();
    if (normalizedText.isEmpty) {
      return const HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.passiveNote,
        decisionReason: 'Refined only: this looked like a note, not a clear action.',
        allowedKinds: <AiSuggestionKind>{},
        fallbackSuggestions: <AiSuggestionDraft>[],
      );
    }

    if (_looksLikeIdeaNote(normalizedText) && !_hasStrongActionCue(normalizedText)) {
      return const HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.ideaNote,
        decisionReason: 'Refined only: idea kept as note.',
        allowedKinds: <AiSuggestionKind>{},
        fallbackSuggestions: <AiSuggestionDraft>[],
      );
    }

    final clauses = _extractClauses(normalizedText);
    final fallbackSuggestions = <AiSuggestionDraft>[];
    final allowedKinds = <AiSuggestionKind>{};

    for (final clause in clauses) {
      final suggestion = _buildSoftSuggestion(
        clause: clause,
        currentTitle: currentTitle,
      );
      if (suggestion == null) continue;
      fallbackSuggestions.add(suggestion);
      allowedKinds.add(suggestion.kind);
      if (fallbackSuggestions.length == 2) break;
    }

    if (fallbackSuggestions.isNotEmpty) {
      return HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.actionableMixed,
        decisionReason: '',
        allowedKinds: allowedKinds,
        fallbackSuggestions: fallbackSuggestions,
      );
    }

    if (_hasStrongActionCue(normalizedText)) {
      return const HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.actionableMixed,
        decisionReason: 'AI could not safely create a suggestion.',
        allowedKinds: <AiSuggestionKind>{},
        fallbackSuggestions: <AiSuggestionDraft>[],
      );
    }

    return const HybridSafeAnalysis(
      noteIntentClass: NoteIntentClass.passiveNote,
      decisionReason: 'Refined only: this looked like a note, not a clear action.',
      allowedKinds: <AiSuggestionKind>{},
      fallbackSuggestions: <AiSuggestionDraft>[],
    );
  }

  bool _looksLikeIdeaNote(String text) {
    return _ideaCuePattern.hasMatch(text);
  }

  bool _hasStrongActionCue(String text) {
    final lower = text.toLowerCase();
    return _taskLeadPattern.hasMatch(lower) ||
        _routineCuePattern.hasMatch(lower) ||
        (_eventWordPattern.hasMatch(lower) && _dateCuePattern.hasMatch(lower));
  }

  List<String> _extractClauses(String text) {
    final withCommaSplits = text.replaceAllMapped(_commaActionSplitPattern, (_) => '\n');
    return withCommaSplits
        .split(_strongSplitPattern)
        .map((item) => item.replaceAll(_bulletPrefix, '').trim())
        .where((item) => item.length >= 5)
        .toList(growable: false);
  }

  AiSuggestionDraft? _buildSoftSuggestion({
    required String clause,
    required String currentTitle,
  }) {
    final normalizedClause = clause.replaceAll(_bulletPrefix, '').trim();
    if (normalizedClause.isEmpty) return null;

    final lowerClause = normalizedClause.toLowerCase();
    final hasRoutineCue = _routineCuePattern.hasMatch(lowerClause);
    final hasEventCue =
        _eventWordPattern.hasMatch(lowerClause) && _dateCuePattern.hasMatch(lowerClause);
    final hasTaskCue = _taskLeadPattern.hasMatch(lowerClause) && _hasConcreteObject(lowerClause);

    if (hasRoutineCue) {
      return AiSuggestionDraft(
        kind: AiSuggestionKind.routine,
        title: _compactTitle(normalizedClause, currentTitle),
        category: AiCategory.routine,
        suggestedDestination: 'routine',
        repeatPattern: lowerClause.contains('weekly') ? 'weekly' : 'daily',
        extractedText: normalizedClause,
        strength: SuggestionStrength.soft,
        surfaceState: SuggestionSurfaceState.noteOnly,
      );
    }

    if (hasEventCue) {
      return AiSuggestionDraft(
        kind: AiSuggestionKind.event,
        title: _compactTitle(normalizedClause, currentTitle),
        category: AiCategory.event,
        suggestedDestination: 'calendar',
        extractedText: normalizedClause,
        strength: SuggestionStrength.soft,
        surfaceState: SuggestionSurfaceState.noteOnly,
      );
    }

    if (hasTaskCue) {
      return AiSuggestionDraft(
        kind: AiSuggestionKind.task,
        title: _compactTitle(normalizedClause, currentTitle),
        category: _taskCategoryForClause(lowerClause),
        suggestedDestination: _taskDestinationForClause(lowerClause),
        extractedText: normalizedClause,
        strength: SuggestionStrength.soft,
        surfaceState: SuggestionSurfaceState.noteOnly,
      );
    }

    return null;
  }

  bool _hasConcreteObject(String text) {
    final cleaned = text
        .replaceFirst(_taskLeadPattern, '')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .trim();
    return cleaned
        .split(RegExp(r'\s+'))
        .where((item) => item.length > 1)
        .isNotEmpty;
  }

  AiCategory _taskCategoryForClause(String text) {
    if (text.startsWith('buy') || text.startsWith('pick up') || text.startsWith('pickup')) {
      return AiCategory.shopping;
    }
    return AiCategory.task;
  }

  String _taskDestinationForClause(String text) {
    if (text.contains('today') || text.contains('tonight')) {
      return 'today';
    }
    if (text.contains('tomorrow') ||
        text.contains('next week') ||
        RegExp(r'\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b')
            .hasMatch(text)) {
      return 'week';
    }
    return 'backlog';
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
}
