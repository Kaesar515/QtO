import 'dart:convert';

import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/note_intent_class.dart';

class AiActionClause {
  const AiActionClause({
    required this.sourceText,
    this.kindHint,
    this.dateTimeText,
    this.locationText,
    this.repeatText,
    this.confidence,
  });

  final String sourceText;
  final AiSuggestionKind? kindHint;
  final String? dateTimeText;
  final String? locationText;
  final String? repeatText;
  final double? confidence;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'source_text': sourceText,
      'kind_hint': kindHint?.value,
      'date_time_text': dateTimeText,
      'location_text': locationText,
      'repeat_text': repeatText,
      'confidence': confidence,
    };
  }
}

class AiProcessResult {
  final String stage;
  final String? refinedTitle;
  final String? refinedText;
  final int? suggestedColorIndex;
  final AiSuggestionKind? primaryKind;
  final AiCategory? primaryCategory;
  final double? confidence;
  final AiCommandIntent commandIntent;
  final List<AiSuggestionDraft> suggestions;
  final List<String> warnings;
  final String? error;
  final NoteIntentClass? noteIntentClass;
  final String? decisionReason;
  final String? rawResponse;
  final bool recoveredFromPartialResponse;
  final bool? hasActions;
  final List<AiActionClause> actionClauses;

  const AiProcessResult._({
    required this.stage,
    this.refinedTitle,
    this.refinedText,
    this.suggestedColorIndex,
    this.primaryKind,
    this.primaryCategory,
    this.confidence,
    required this.commandIntent,
    required this.suggestions,
    required this.warnings,
    this.error,
    this.noteIntentClass,
    this.decisionReason,
    this.rawResponse,
    this.recoveredFromPartialResponse = false,
    this.hasActions,
    this.actionClauses = const <AiActionClause>[],
  });

  bool get isSuccess =>
      error == null && refinedText != null && refinedText!.isNotEmpty;

  factory AiProcessResult.success({
    required String refinedText,
    String? refinedTitle,
    int? suggestedColorIndex,
    AiSuggestionKind? primaryKind,
    AiCategory? primaryCategory,
    double? confidence,
    AiCommandIntent commandIntent = AiCommandIntent.none,
    List<AiSuggestionDraft> suggestions = const [],
    List<String> warnings = const [],
    NoteIntentClass? noteIntentClass,
    String? decisionReason,
    String? rawResponse,
    bool recoveredFromPartialResponse = false,
    bool? hasActions,
    List<AiActionClause> actionClauses = const <AiActionClause>[],
  }) {
    return AiProcessResult._(
      stage: 'completed',
      refinedTitle: refinedTitle,
      refinedText: refinedText,
      suggestedColorIndex: suggestedColorIndex,
      primaryKind: primaryKind,
      primaryCategory: primaryCategory,
      confidence: confidence,
      commandIntent: commandIntent,
      suggestions: suggestions,
      warnings: warnings,
      noteIntentClass: noteIntentClass,
      decisionReason: decisionReason,
      rawResponse: rawResponse,
      recoveredFromPartialResponse: recoveredFromPartialResponse,
      hasActions: hasActions,
      actionClauses: actionClauses,
    );
  }

  factory AiProcessResult.failure({
    required String stage,
    required String error,
    String? rawResponse,
    bool recoveredFromPartialResponse = false,
  }) {
    return AiProcessResult._(
      stage: stage,
      commandIntent: AiCommandIntent.none,
      suggestions: const [],
      warnings: const [],
      error: error,
      rawResponse: rawResponse,
      recoveredFromPartialResponse: recoveredFromPartialResponse,
    );
  }

  AiProcessResult copyWith({
    String? stage,
    String? refinedTitle,
    String? refinedText,
    int? suggestedColorIndex,
    AiSuggestionKind? primaryKind,
    AiCategory? primaryCategory,
    double? confidence,
    AiCommandIntent? commandIntent,
    List<AiSuggestionDraft>? suggestions,
    List<String>? warnings,
    String? error,
    NoteIntentClass? noteIntentClass,
    String? decisionReason,
    String? rawResponse,
    bool? recoveredFromPartialResponse,
    bool? hasActions,
    List<AiActionClause>? actionClauses,
  }) {
    return AiProcessResult._(
      stage: stage ?? this.stage,
      refinedTitle: refinedTitle ?? this.refinedTitle,
      refinedText: refinedText ?? this.refinedText,
      suggestedColorIndex: suggestedColorIndex ?? this.suggestedColorIndex,
      primaryKind: primaryKind ?? this.primaryKind,
      primaryCategory: primaryCategory ?? this.primaryCategory,
      confidence: confidence ?? this.confidence,
      commandIntent: commandIntent ?? this.commandIntent,
      suggestions: suggestions ?? this.suggestions,
      warnings: warnings ?? this.warnings,
      error: error ?? this.error,
      noteIntentClass: noteIntentClass ?? this.noteIntentClass,
      decisionReason: decisionReason ?? this.decisionReason,
      rawResponse: rawResponse ?? this.rawResponse,
      recoveredFromPartialResponse:
          recoveredFromPartialResponse ?? this.recoveredFromPartialResponse,
      hasActions: hasActions ?? this.hasActions,
      actionClauses: actionClauses ?? this.actionClauses,
    );
  }

  factory AiProcessResult.fromRawResponse(
    String rawResponse, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
  }) {
    return _parseResponse(
      rawResponse,
      fallbackCommandIntent: fallbackCommandIntent,
      allowMissingRefinedText: false,
    );
  }

  factory AiProcessResult.fromActionExtractionResponse(
    String rawResponse, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
  }) {
    return _parseResponse(
      rawResponse,
      fallbackCommandIntent: fallbackCommandIntent,
      allowMissingRefinedText: true,
    );
  }

  static AiProcessResult _parseResponse(
    String rawResponse, {
    required AiCommandIntent fallbackCommandIntent,
    required bool allowMissingRefinedText,
  }) {
    final trimmed = rawResponse.trim();
    if (trimmed.isEmpty) {
      return AiProcessResult.failure(
        stage: 'parse',
        error: 'AI returned an empty response.',
        rawResponse: rawResponse,
      );
    }

    final sanitized = _stripMarkdownCodeFences(trimmed);
    final decodeAttempt = _decodeBestEffortJson(sanitized);
    final decoded = decodeAttempt.map;
    final recoveredFromPartialResponse = decodeAttempt.recovered;

    if (decoded == null) {
      final salvagedRefinedText =
          _extractJsonStringField(sanitized, 'refined_text') ??
              _extractJsonStringField(sanitized, 'cleaned');
      final salvagedRefinedTitle = _extractJsonStringField(
        sanitized,
        'refined_title',
      );
      if (salvagedRefinedText != null && salvagedRefinedText.trim().isNotEmpty) {
        return AiProcessResult.success(
          refinedText: salvagedRefinedText.trim(),
          refinedTitle: salvagedRefinedTitle?.trim().isEmpty == true
              ? null
              : salvagedRefinedTitle?.trim(),
          commandIntent: fallbackCommandIntent,
          rawResponse: rawResponse,
          recoveredFromPartialResponse: true,
        );
      }
      if (allowMissingRefinedText) {
        final salvagedSuggestions = salvageSuggestionsFromRawResponse(
          rawResponse,
          fallbackCommandIntent: fallbackCommandIntent,
        );
        if (salvagedSuggestions.isNotEmpty) {
          return _actionExtractionResult(
            fallbackCommandIntent: fallbackCommandIntent,
            suggestions: salvagedSuggestions,
            rawResponse: rawResponse,
            recoveredFromPartialResponse: true,
            warnings: const <String>[
              'compact_action_extract_result',
              'partial_action_extract_response',
            ],
          );
        }
      }
      return AiProcessResult.failure(
        stage: 'parse',
        error: 'AI returned invalid JSON.',
        rawResponse: rawResponse,
      );
    }

    final error = decoded['error']?.toString();
    final stage = decoded['stage']?.toString() ?? 'native';
    if (error != null && error.isNotEmpty) {
      return AiProcessResult.failure(
        stage: stage,
        error: error,
        rawResponse: rawResponse,
        recoveredFromPartialResponse: recoveredFromPartialResponse,
      );
    }

    final suggestions = _parseSuggestions(
      decoded['suggestions'] ?? decoded['detected'],
      fallbackCommandIntent: fallbackCommandIntent,
    );
    final resolvedCommandIntent = AiCommandIntent.fromValue(
      decoded['command_intent']?.toString(),
    ).isNone
        ? fallbackCommandIntent
        : AiCommandIntent.fromValue(decoded['command_intent']?.toString());
    final refinedText = decoded['refined_text']?.toString().trim() ??
        decoded['cleaned']?.toString().trim();
    if (allowMissingRefinedText &&
        (refinedText == null || refinedText.isEmpty)) {
      final hasSuggestionField =
          decoded.containsKey('suggestions') || decoded.containsKey('detected');
      if (!hasSuggestionField) {
        return AiProcessResult.failure(
          stage: 'parse',
          error: 'AI output did not include action suggestions.',
          rawResponse: rawResponse,
          recoveredFromPartialResponse: recoveredFromPartialResponse,
        );
      }
      return _actionExtractionResult(
        fallbackCommandIntent: resolvedCommandIntent,
        suggestions: suggestions,
        warnings: <String>{
          ..._parseWarnings(decoded['warnings']),
          'compact_action_extract_result',
        }.toList(growable: false),
        rawResponse: rawResponse,
        recoveredFromPartialResponse: recoveredFromPartialResponse,
        stage: stage == 'native' ? 'completed' : stage,
        suggestedColorIndex: AiSuggestionDraft.parseColorIndex(
          decoded['color_index'] ?? decoded['note_color_index'],
        ),
        primaryKind: AiSuggestionKind.fromValue(
          decoded['primary_kind']?.toString() ?? decoded['item_type']?.toString(),
        ),
        primaryCategory: AiCategory.fromValue(
          decoded['primary_category']?.toString() ??
              decoded['category']?.toString(),
        ),
        confidence: _parseDouble(decoded['confidence']),
        noteIntentClass: NoteIntentClass.fromValue(
          decoded['note_intent_class']?.toString(),
        ),
        decisionReason: decoded['decision_reason']?.toString().trim(),
        hasActions: _parseBool(decoded['has_actions']),
        actionClauses: _parseActionClauses(decoded['action_clauses']),
      );
    }
    if (refinedText == null || refinedText.isEmpty) {
      return AiProcessResult.failure(
        stage: 'parse',
        error: 'AI output did not include refined text.',
        rawResponse: rawResponse,
        recoveredFromPartialResponse: recoveredFromPartialResponse,
      );
    }

    final refinedTitle = decoded['refined_title']?.toString().trim() ??
        decoded['title']?.toString().trim();
    return AiProcessResult.success(
      refinedText: refinedText,
      refinedTitle:
          refinedTitle == null || refinedTitle.isEmpty ? null : refinedTitle,
      suggestedColorIndex: AiSuggestionDraft.parseColorIndex(
        decoded['color_index'] ?? decoded['note_color_index'],
      ),
      primaryKind: AiSuggestionKind.fromValue(
        decoded['primary_kind']?.toString() ?? decoded['item_type']?.toString(),
      ),
      primaryCategory: AiCategory.fromValue(
        decoded['primary_category']?.toString() ??
            decoded['category']?.toString(),
      ),
      confidence: _parseDouble(decoded['confidence']),
      commandIntent: resolvedCommandIntent,
      suggestions: suggestions,
      warnings: _parseWarnings(decoded['warnings']),
      noteIntentClass: NoteIntentClass.fromValue(
        decoded['note_intent_class']?.toString(),
      ),
      decisionReason: decoded['decision_reason']?.toString().trim(),
      hasActions: _parseBool(decoded['has_actions']),
      actionClauses: _parseActionClauses(decoded['action_clauses']),
      rawResponse: rawResponse,
      recoveredFromPartialResponse: recoveredFromPartialResponse,
    );
  }

  static AiProcessResult _actionExtractionResult({
    required AiCommandIntent fallbackCommandIntent,
    required List<AiSuggestionDraft> suggestions,
    required List<String> warnings,
    required String rawResponse,
    required bool recoveredFromPartialResponse,
    String stage = 'completed',
    int? suggestedColorIndex,
    AiSuggestionKind? primaryKind,
    AiCategory? primaryCategory,
    double? confidence,
    NoteIntentClass? noteIntentClass,
    String? decisionReason,
    bool? hasActions,
    List<AiActionClause> actionClauses = const <AiActionClause>[],
  }) {
    return AiProcessResult._(
      stage: stage,
      commandIntent: fallbackCommandIntent,
      suggestions: suggestions,
      warnings: warnings,
      rawResponse: rawResponse,
      recoveredFromPartialResponse: recoveredFromPartialResponse,
      suggestedColorIndex: suggestedColorIndex,
      primaryKind: primaryKind,
      primaryCategory: primaryCategory,
      confidence: confidence,
      noteIntentClass: noteIntentClass,
      decisionReason: decisionReason,
      hasActions: hasActions,
      actionClauses: actionClauses,
    );
  }

  static List<AiSuggestionDraft> salvageSuggestionsFromRawResponse(
    String rawResponse, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
  }) {
    final trimmed = rawResponse.trim();
    if (trimmed.isEmpty) {
      return const <AiSuggestionDraft>[];
    }

    final sanitized = _stripMarkdownCodeFences(trimmed);
    final decodeAttempt = _decodeBestEffortJson(sanitized);
    final decoded = decodeAttempt.map;
    if (decoded != null) {
      final parsed = _parseSuggestions(
        decoded['suggestions'] ?? decoded['detected'],
        fallbackCommandIntent: fallbackCommandIntent,
      );
      if (parsed.isNotEmpty) {
        return parsed;
      }
    }

    return _salvageLooseSuggestions(
      sanitized,
      fallbackCommandIntent: fallbackCommandIntent,
    );
  }

  static _JsonDecodeAttempt _decodeBestEffortJson(String raw) {
    final direct = _decodeJson(raw);
    if (direct != null) {
      return _JsonDecodeAttempt(map: direct, recovered: false);
    }

    final escaped = _decodeJson(
      raw.replaceAll('\r', '\\r').replaceAll('\n', '\\n'),
    );
    if (escaped != null) {
      return _JsonDecodeAttempt(map: escaped, recovered: true);
    }

    final extractedCandidate = _extractJsonObjectCandidate(raw);
    if (extractedCandidate != null) {
      final extracted = _decodeJson(extractedCandidate);
      if (extracted != null) {
        return _JsonDecodeAttempt(map: extracted, recovered: true);
      }

      final repairedCandidate = _repairTruncatedJsonObject(extractedCandidate);
      if (repairedCandidate != null) {
        final repaired = _decodeJson(repairedCandidate);
        if (repaired != null) {
          return _JsonDecodeAttempt(map: repaired, recovered: true);
        }
      }
    }

    return const _JsonDecodeAttempt(map: null, recovered: false);
  }

  static Map<String, dynamic>? _decodeJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static List<dynamic>? _decodeJsonList(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is List<dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static String _stripMarkdownCodeFences(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('```')) {
      return trimmed;
    }
    final lines = trimmed.split('\n');
    if (lines.length < 2) {
      return trimmed;
    }
    final withoutLeadingFence = lines.skip(1).toList(growable: false);
    if (withoutLeadingFence.isNotEmpty &&
        withoutLeadingFence.last.trim() == '```') {
      return withoutLeadingFence
          .sublist(0, withoutLeadingFence.length - 1)
          .join('\n')
          .trim();
    }
    return trimmed;
  }

  static String? _extractJsonObjectCandidate(String raw) {
    final start = raw.indexOf('{');
    if (start < 0) {
      return null;
    }
    var inString = false;
    var escapeNext = false;
    var depth = 0;
    for (var index = start; index < raw.length; index++) {
      final char = raw[index];
      if (escapeNext) {
        escapeNext = false;
        continue;
      }
      if (char == '\\') {
        escapeNext = true;
        continue;
      }
      if (char == '"') {
        inString = !inString;
        continue;
      }
      if (inString) {
        continue;
      }
      if (char == '{') {
        depth++;
      } else if (char == '}') {
        depth--;
        if (depth == 0) {
          return raw.substring(start, index + 1);
        }
      }
    }
    return raw.substring(start).trim();
  }

  static List<String> _extractJsonObjectCandidates(String raw) {
    final candidates = <String>[];
    var searchStart = 0;
    while (searchStart < raw.length) {
      final candidate = _extractJsonObjectCandidate(raw.substring(searchStart));
      if (candidate == null || candidate.isEmpty) {
        break;
      }
      candidates.add(candidate);
      final nextStart = raw.indexOf(candidate, searchStart);
      if (nextStart < 0) {
        break;
      }
      searchStart = nextStart + candidate.length;
    }
    return candidates;
  }

  static String? _extractJsonArrayFieldCandidate(String raw, String fieldName) {
    final fieldIndex = raw.indexOf('"$fieldName"');
    if (fieldIndex < 0) {
      return null;
    }
    final arrayStart = raw.indexOf('[', fieldIndex);
    if (arrayStart < 0) {
      return null;
    }
    var inString = false;
    var escapeNext = false;
    var depth = 0;
    for (var index = arrayStart; index < raw.length; index++) {
      final char = raw[index];
      if (escapeNext) {
        escapeNext = false;
        continue;
      }
      if (char == '\\') {
        escapeNext = true;
        continue;
      }
      if (char == '"') {
        inString = !inString;
        continue;
      }
      if (inString) {
        continue;
      }
      if (char == '[') {
        depth++;
      } else if (char == ']') {
        depth--;
        if (depth == 0) {
          return raw.substring(arrayStart, index + 1);
        }
      }
    }
    return raw.substring(arrayStart).trim();
  }

  static String? _extractJsonStringField(String raw, String fieldName) {
    final fieldIndex = raw.indexOf('"$fieldName"');
    if (fieldIndex < 0) {
      return null;
    }
    final colonIndex = raw.indexOf(':', fieldIndex);
    if (colonIndex < 0) {
      return null;
    }
    var quoteIndex = colonIndex + 1;
    while (quoteIndex < raw.length &&
        raw[quoteIndex] != '"' &&
        raw[quoteIndex] != "'") {
      quoteIndex++;
    }
    if (quoteIndex >= raw.length) {
      return null;
    }

    final quoteChar = raw[quoteIndex];
    final buffer = StringBuffer();
    var escapeNext = false;
    for (var index = quoteIndex + 1; index < raw.length; index++) {
      final char = raw[index];
      if (escapeNext) {
        switch (char) {
          case 'n':
            buffer.write('\n');
            break;
          case 'r':
            buffer.write('\r');
            break;
          case 't':
            buffer.write('\t');
            break;
          case '\\':
          case '"':
          case '\'':
          case '/':
            buffer.write(char);
            break;
          default:
            buffer.write(char);
            break;
        }
        escapeNext = false;
        continue;
      }
      if (char == '\\') {
        escapeNext = true;
        continue;
      }
      if (char == quoteChar) {
        return buffer.toString();
      }
      buffer.write(char);
    }

    final value = buffer.toString().trimRight();
    return value.isEmpty ? null : value;
  }

  static String? _repairTruncatedJsonObject(String raw) {
    final candidate = raw.trim();
    if (candidate.isEmpty || !candidate.startsWith('{')) {
      return null;
    }
    var inString = false;
    var escapeNext = false;
    var depth = 0;
    for (var index = 0; index < candidate.length; index++) {
      final char = candidate[index];
      if (escapeNext) {
        escapeNext = false;
        continue;
      }
      if (char == '\\') {
        escapeNext = true;
        continue;
      }
      if (char == '"') {
        inString = !inString;
        continue;
      }
      if (inString) {
        continue;
      }
      if (char == '{') {
        depth++;
      } else if (char == '}') {
        depth--;
      }
    }
    if (inString) {
      return '$candidate"';
    }
    if (depth <= 0) {
      return candidate;
    }
    return '$candidate${List.filled(depth, '}').join()}';
  }

  static String? _repairTruncatedJsonArray(String raw) {
    final candidate = raw.trim();
    if (candidate.isEmpty || !candidate.startsWith('[')) {
      return null;
    }
    var inString = false;
    var escapeNext = false;
    var arrayDepth = 0;
    var objectDepth = 0;
    final buffer = StringBuffer(candidate);
    for (var index = 0; index < candidate.length; index++) {
      final char = candidate[index];
      if (escapeNext) {
        escapeNext = false;
        continue;
      }
      if (char == '\\') {
        escapeNext = true;
        continue;
      }
      if (char == '"') {
        inString = !inString;
        continue;
      }
      if (inString) {
        continue;
      }
      if (char == '[') {
        arrayDepth++;
      } else if (char == ']') {
        arrayDepth--;
      } else if (char == '{') {
        objectDepth++;
      } else if (char == '}') {
        objectDepth--;
      }
    }
    if (inString) {
      buffer.write('"');
    }
    if (objectDepth > 0) {
      buffer.write(List.filled(objectDepth, '}').join());
    }
    if (arrayDepth > 0) {
      buffer.write(List.filled(arrayDepth, ']').join());
    }
    return buffer.toString();
  }

  static List<AiSuggestionDraft> _salvageLooseSuggestions(
    String raw, {
    required AiCommandIntent fallbackCommandIntent,
  }) {
    final arrayCandidate = _extractJsonArrayFieldCandidate(raw, 'suggestions');
    if (arrayCandidate == null || arrayCandidate.trim().isEmpty) {
      return const <AiSuggestionDraft>[];
    }

    final repairedArray = _repairTruncatedJsonArray(arrayCandidate);
    if (repairedArray != null) {
      final decodedList = _decodeJsonList(repairedArray);
      if (decodedList != null) {
        final parsed = _parseSuggestions(
          decodedList,
          fallbackCommandIntent: fallbackCommandIntent,
        );
        if (parsed.isNotEmpty) {
          return parsed;
        }
      }
    }

    final suggestions = <AiSuggestionDraft>[];
    for (final objectCandidate
        in _extractJsonObjectCandidates(arrayCandidate)) {
      final repairedObject = _repairTruncatedJsonObject(objectCandidate);
      if (repairedObject == null) {
        continue;
      }
      final decoded = _decodeJson(repairedObject);
      if (decoded == null) {
        continue;
      }
      try {
        suggestions.add(
          AiSuggestionDraft.fromJson(
            decoded,
            fallbackCommandIntent: fallbackCommandIntent,
          ),
        );
      } on FormatException {
        continue;
      }
    }
    return suggestions;
  }

  static List<AiSuggestionDraft> _parseSuggestions(
    dynamic raw, {
    required AiCommandIntent fallbackCommandIntent,
  }) {
    if (raw is! List) return const [];
    final suggestions = <AiSuggestionDraft>[];
    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;
      try {
        suggestions.add(
          AiSuggestionDraft.fromJson(
            item,
            fallbackCommandIntent: fallbackCommandIntent,
          ),
        );
      } on FormatException {
        continue;
      }
    }
    return suggestions;
  }

  static List<String> _parseWarnings(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }

  static List<AiActionClause> _parseActionClauses(dynamic raw) {
    if (raw is! List) {
      return const <AiActionClause>[];
    }
    final clauses = <AiActionClause>[];
    for (final item in raw) {
      if (item is! Map) {
        continue;
      }
      final map = item.map(
        (key, value) => MapEntry(key.toString(), value),
      );
      final sourceText =
          map['source_text']?.toString().trim() ??
          map['text']?.toString().trim() ??
          '';
      if (sourceText.isEmpty) {
        continue;
      }
      clauses.add(
        AiActionClause(
          sourceText: _truncateActionClauseField(sourceText),
          kindHint: AiSuggestionKind.fromValue(
            map['kind_hint']?.toString() ?? map['kind']?.toString(),
          ),
          dateTimeText: _normalizeActionClauseField(map['date_time_text']),
          locationText: _normalizeActionClauseField(map['location_text']),
          repeatText: _normalizeActionClauseField(map['repeat_text']),
          confidence: _parseDouble(map['confidence']),
        ),
      );
      if (clauses.length >= 5) {
        break;
      }
    }
    return clauses;
  }

  static String _truncateActionClauseField(String text) {
    final normalized = text.trim();
    if (normalized.length <= 160) {
      return normalized;
    }
    return normalized.substring(0, 160).trimRight();
  }

  static String? _normalizeActionClauseField(dynamic raw) {
    final value = raw?.toString().trim();
    if (value == null || value.isEmpty) {
      return null;
    }
    return _truncateActionClauseField(value);
  }

  static bool? _parseBool(dynamic raw) {
    if (raw == null) return null;
    if (raw is bool) return raw;
    final normalized = raw.toString().trim().toLowerCase();
    if (normalized == 'true') {
      return true;
    }
    if (normalized == 'false') {
      return false;
    }
    return null;
  }

  static double? _parseDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString());
  }
}

class _JsonDecodeAttempt {
  const _JsonDecodeAttempt({
    required this.map,
    required this.recovered,
  });

  final Map<String, dynamic>? map;
  final bool recovered;
}
