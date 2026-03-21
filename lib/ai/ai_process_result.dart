import 'dart:convert';

import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/note_intent_class.dart';

class AiProcessResult {
  final String stage;
  final String? refinedTitle;
  final String? refinedText;
  final AiSuggestionKind? primaryKind;
  final AiCategory? primaryCategory;
  final double? confidence;
  final AiCommandIntent commandIntent;
  final List<AiSuggestionDraft> suggestions;
  final List<String> warnings;
  final String? error;
  final NoteIntentClass? noteIntentClass;
  final String? decisionReason;

  const AiProcessResult._({
    required this.stage,
    this.refinedTitle,
    this.refinedText,
    this.primaryKind,
    this.primaryCategory,
    this.confidence,
    required this.commandIntent,
    required this.suggestions,
    required this.warnings,
    this.error,
    this.noteIntentClass,
    this.decisionReason,
  });

  bool get isSuccess =>
      error == null && refinedText != null && refinedText!.isNotEmpty;

  factory AiProcessResult.success({
    required String refinedText,
    String? refinedTitle,
    AiSuggestionKind? primaryKind,
    AiCategory? primaryCategory,
    double? confidence,
    AiCommandIntent commandIntent = AiCommandIntent.none,
    List<AiSuggestionDraft> suggestions = const [],
    List<String> warnings = const [],
    NoteIntentClass? noteIntentClass,
    String? decisionReason,
  }) {
    return AiProcessResult._(
      stage: 'completed',
      refinedTitle: refinedTitle,
      refinedText: refinedText,
      primaryKind: primaryKind,
      primaryCategory: primaryCategory,
      confidence: confidence,
      commandIntent: commandIntent,
      suggestions: suggestions,
      warnings: warnings,
      noteIntentClass: noteIntentClass,
      decisionReason: decisionReason,
    );
  }

  factory AiProcessResult.failure({
    required String stage,
    required String error,
  }) {
    return AiProcessResult._(
      stage: stage,
      commandIntent: AiCommandIntent.none,
      suggestions: const [],
      warnings: const [],
      error: error,
    );
  }

  AiProcessResult copyWith({
    String? stage,
    String? refinedTitle,
    String? refinedText,
    AiSuggestionKind? primaryKind,
    AiCategory? primaryCategory,
    double? confidence,
    AiCommandIntent? commandIntent,
    List<AiSuggestionDraft>? suggestions,
    List<String>? warnings,
    String? error,
    NoteIntentClass? noteIntentClass,
    String? decisionReason,
  }) {
    return AiProcessResult._(
      stage: stage ?? this.stage,
      refinedTitle: refinedTitle ?? this.refinedTitle,
      refinedText: refinedText ?? this.refinedText,
      primaryKind: primaryKind ?? this.primaryKind,
      primaryCategory: primaryCategory ?? this.primaryCategory,
      confidence: confidence ?? this.confidence,
      commandIntent: commandIntent ?? this.commandIntent,
      suggestions: suggestions ?? this.suggestions,
      warnings: warnings ?? this.warnings,
      error: error ?? this.error,
      noteIntentClass: noteIntentClass ?? this.noteIntentClass,
      decisionReason: decisionReason ?? this.decisionReason,
    );
  }

  factory AiProcessResult.fromRawResponse(
    String rawResponse, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
  }) {
    final trimmed = rawResponse.trim();
    if (trimmed.isEmpty) {
      return AiProcessResult.failure(
        stage: 'parse',
        error: 'AI returned an empty response.',
      );
    }

    Map<String, dynamic>? decoded = _decodeJson(trimmed);
    decoded ??= _decodeJson(
      trimmed.replaceAll('\r', '\\r').replaceAll('\n', '\\n'),
    );

    if (decoded == null) {
      return AiProcessResult.failure(
        stage: 'parse',
        error: 'AI returned invalid JSON.',
      );
    }

    final error = decoded['error']?.toString();
    final stage = decoded['stage']?.toString() ?? 'native';
    if (error != null && error.isNotEmpty) {
      return AiProcessResult.failure(
        stage: stage,
        error: error,
      );
    }

    final refinedText =
        decoded['refined_text']?.toString().trim() ??
            decoded['cleaned']?.toString().trim();
    if (refinedText == null || refinedText.isEmpty) {
      return AiProcessResult.failure(
        stage: 'parse',
        error: 'AI output did not include refined text.',
      );
    }

    final suggestions = _parseSuggestions(
      decoded['suggestions'] ?? decoded['detected'],
      fallbackCommandIntent: fallbackCommandIntent,
    );
    final refinedTitle =
        decoded['refined_title']?.toString().trim() ??
            decoded['title']?.toString().trim();
    return AiProcessResult.success(
      refinedText: refinedText,
      refinedTitle:
          refinedTitle == null || refinedTitle.isEmpty ? null : refinedTitle,
      primaryKind: AiSuggestionKind.fromValue(
        decoded['primary_kind']?.toString() ?? decoded['item_type']?.toString(),
      ),
      primaryCategory: AiCategory.fromValue(
        decoded['primary_category']?.toString() ??
            decoded['category']?.toString(),
      ),
      confidence: _parseDouble(decoded['confidence']),
      commandIntent: AiCommandIntent.fromValue(
        decoded['command_intent']?.toString(),
      ).isNone
          ? fallbackCommandIntent
          : AiCommandIntent.fromValue(decoded['command_intent']?.toString()),
      suggestions: suggestions,
      warnings: _parseWarnings(decoded['warnings']),
      noteIntentClass: NoteIntentClass.fromValue(
        decoded['note_intent_class']?.toString(),
      ),
      decisionReason: decoded['decision_reason']?.toString().trim(),
    );
  }

  static Map<String, dynamic>? _decodeJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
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

  static double? _parseDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString());
  }
}
