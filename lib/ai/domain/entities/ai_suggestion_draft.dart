import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_strength.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_surface_state.dart';

class AiSuggestionDraft {
  final AiSuggestionKind kind;
  final String title;
  final String? details;
  final AiCategory? category;
  final AiCommandIntent commandIntent;
  final String? suggestedDestination;
  final DateTime? dueAt;
  final DateTime? startAt;
  final DateTime? endAt;
  final String? repeatPattern;
  final double? confidence;
  final String? extractedText;
  final String? metadataJson;
  final SuggestionStrength strength;
  final SuggestionSurfaceState surfaceState;

  const AiSuggestionDraft({
    required this.kind,
    required this.title,
    this.details,
    this.category,
    this.commandIntent = AiCommandIntent.none,
    this.suggestedDestination,
    this.dueAt,
    this.startAt,
    this.endAt,
    this.repeatPattern,
    this.confidence,
    this.extractedText,
    this.metadataJson,
    this.strength = SuggestionStrength.explicit,
    this.surfaceState = SuggestionSurfaceState.inbox,
  });

  bool get hasSchedule => dueAt != null || startAt != null || endAt != null;

  AiSuggestionDraft copyWith({
    AiSuggestionKind? kind,
    String? title,
    String? details,
    AiCategory? category,
    AiCommandIntent? commandIntent,
    String? suggestedDestination,
    DateTime? dueAt,
    DateTime? startAt,
    DateTime? endAt,
    String? repeatPattern,
    double? confidence,
    String? extractedText,
    String? metadataJson,
    SuggestionStrength? strength,
    SuggestionSurfaceState? surfaceState,
  }) {
    return AiSuggestionDraft(
      kind: kind ?? this.kind,
      title: title ?? this.title,
      details: details ?? this.details,
      category: category ?? this.category,
      commandIntent: commandIntent ?? this.commandIntent,
      suggestedDestination: suggestedDestination ?? this.suggestedDestination,
      dueAt: dueAt ?? this.dueAt,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      repeatPattern: repeatPattern ?? this.repeatPattern,
      confidence: confidence ?? this.confidence,
      extractedText: extractedText ?? this.extractedText,
      metadataJson: metadataJson ?? this.metadataJson,
      strength: strength ?? this.strength,
      surfaceState: surfaceState ?? this.surfaceState,
    );
  }

  factory AiSuggestionDraft.fromJson(
    Map<String, dynamic> json, {
    required AiCommandIntent fallbackCommandIntent,
  }) {
    final kind = AiSuggestionKind.fromValue(
      json['kind']?.toString() ?? json['type']?.toString(),
    );
    final title = json['title']?.toString().trim() ??
        json['text']?.toString().trim() ??
        '';

    if (kind == null || title.isEmpty) {
      throw const FormatException('Invalid AI suggestion payload.');
    }

    return AiSuggestionDraft(
      kind: kind,
      title: title,
      details: _nullableString(json['details']),
      category: AiCategory.fromValue(
        json['category']?.toString() ?? json['label']?.toString(),
      ),
      commandIntent: AiCommandIntent.fromValue(
        json['command_intent']?.toString(),
      ).isNone
          ? fallbackCommandIntent
          : AiCommandIntent.fromValue(json['command_intent']?.toString()),
      suggestedDestination:
          _nullableString(json['suggested_destination']) ??
              _nullableString(json['destination']),
      dueAt: _parseDateTime(json['due_at'] ?? json['date']),
      startAt: _parseDateTime(json['start_at']),
      endAt: _parseDateTime(json['end_at']),
      repeatPattern: _nullableString(json['repeat_pattern']),
      confidence: _parseDouble(json['confidence']),
      extractedText:
          _nullableString(json['extracted_text']) ?? _nullableString(json['text']),
      metadataJson: _nullableString(json['metadata_json']),
      strength: SuggestionStrength.fromValue(json['strength']?.toString()),
      surfaceState: SuggestionSurfaceState.fromValue(
        json['surface_state']?.toString(),
      ),
    );
  }

  static DateTime? _parseDateTime(dynamic raw) {
    if (raw == null) return null;
    final value = raw.toString().trim();
    if (value.isEmpty || value.toLowerCase() == 'null') return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  static double? _parseDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString());
  }

  static String? _nullableString(dynamic raw) {
    if (raw == null) return null;
    final value = raw.toString().trim();
    return value.isEmpty ? null : value;
  }
}
