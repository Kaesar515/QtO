import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/ai_failure_policy.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/note_intent_class.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_strength.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_surface_state.dart';
import 'package:mind_flow/database/ai_repository.dart';

const aiPromptVersion = 'mindflow-v3-hybrid-safe';
const _defaultNewNoteTitle = 'New Note';

final aiNoteProcessorProvider = Provider<AiNoteProcessor>((ref) {
  final aiRepository = ref.watch(aiRepositoryProvider);
  final orchestrator = ref.watch(aiOrchestratorProvider);
  return AiNoteProcessor(
    aiRepository: aiRepository,
    orchestrator: orchestrator,
    commandDetector: CommandDetector(),
    hybridSafePolicy: const HybridSafePolicy(),
  );
});

class AiNoteProcessor {
  static final RegExp _genericBulletPrefix =
      RegExp(r'^[\-\*\u2022\s]+');
  static final RegExp _promptLeakPrefix = RegExp(
    r'^(requested|request|requested title|title|command|command intent|prompt version|now|now iso)\s*:',
    caseSensitive: false,
  );
  static final RegExp _sentenceSplitPattern =
      RegExp(r'(?:\r?\n)+|(?<=[.!?])\s+|,\s+(?=also\b)', caseSensitive: false);
  static final RegExp _taskLeadPattern = RegExp(
    r'^(call|email|text|send|buy|pick up|pickup|bring|review|finish|submit|remember|ask|check|book|pay|prepare|follow up)\b',
    caseSensitive: false,
  );
  static final RegExp _eventCuePattern = RegExp(
    r'\b(meeting|appointment|birthday|event|class|lecture|presentation|visit|dinner|lunch|breakfast|flight|trip|session|call)\b|\b(today|tomorrow|tonight|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b|\b(january|february|march|april|may|june|july|august|september|october|november|december)\b|\b\d{1,2}(:\d{2})?\s?(am|pm)\b',
    caseSensitive: false,
  );
  static final RegExp _routineCuePattern = RegExp(
    r'\b(every|daily|weekly|each morning|each night|every morning|every evening|every day)\b',
    caseSensitive: false,
  );
  static const Set<String> _genericSuggestionTitles = {
    'add to calendar',
    'calendar',
    'make event',
    'add event',
    'make task',
    'add task',
    'todo',
    'make routine',
    'add routine',
    'habit',
    'new note',
    'note',
  };
  static const Set<String> _overlapStopWords = {
    'a',
    'an',
    'and',
    'at',
    'calendar',
    'for',
    'from',
    'in',
    'make',
    'note',
    'on',
    'plan',
    'routine',
    'task',
    'the',
    'to',
  };

  final AiRepository aiRepository;
  final AiOrchestrator orchestrator;
  final CommandDetector commandDetector;
  final HybridSafePolicy hybridSafePolicy;

  const AiNoteProcessor({
    required this.aiRepository,
    required this.orchestrator,
    required this.commandDetector,
    required this.hybridSafePolicy,
  });

  Future<AiProcessResult> interpretExplicitAction({
    required String text,
    required AiCommandIntent commandIntent,
    String requestedTitle = 'Chat Action',
  }) async {
    final normalizedContent = text.trim();
    if (normalizedContent.isEmpty) {
      return AiProcessResult.failure(
        stage: 'chat_action',
        error: 'No content provided for the requested action.',
      );
    }

    const analysis = HybridSafeAnalysis(
      noteIntentClass: NoteIntentClass.explicitCommand,
      decisionReason: '',
      allowedKinds: <AiSuggestionKind>{},
      fallbackSuggestions: <AiSuggestionDraft>[],
    );
    final requestPayload = jsonEncode({
      'text': normalizedContent,
      'command_intent': commandIntent.value,
      'note_intent_class': analysis.noteIntentClass.value,
      'allowed_kinds': _allowedKindsForCommand(commandIntent)
          .map((item) => item.value)
          .toList(growable: false),
      'suggestion_mode': 'explicit',
      'prompt_version': '$aiPromptVersion-chat-action',
      'timezone_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
      'requested_title': requestedTitle,
      'now_iso': DateTime.now().toIso8601String(),
    });

    final aiResult = await orchestrator.processNote(
      requestPayload,
      fallbackCommandIntent: commandIntent,
    );
    return _normalizeResult(
      aiResult,
      commandIntent: commandIntent,
      originalContent: normalizedContent,
      currentTitle: requestedTitle,
      analysis: analysis,
    );
  }

  Future<void> queueAndProcess(int noteId) {
    return _queueAndProcess(noteId, attempt: 0);
  }

  Future<void> _queueAndProcess(int noteId, {required int attempt}) async {
    final queued = await aiRepository.queueExistingNote(
      noteId: noteId,
      modelName: aiActiveModelName,
      promptVersion: aiPromptVersion,
    );
    if (queued == null) return;

    await aiRepository.markJobProcessing(
      jobId: queued.jobId,
      noteId: queued.note.id,
      noteRevision: queued.note.aiRevision,
    );

    final detection = commandDetector.detect(queued.note.originalText);
    final normalizedContent = (detection['content'] as String?)?.trim() ?? '';
    final commandIntent = detection['intent'] is AiCommandIntent
        ? detection['intent'] as AiCommandIntent
        : AiCommandIntent.none;
    final analysis = hybridSafePolicy.analyze(
      text: normalizedContent.isEmpty
          ? queued.note.originalText.trim()
          : normalizedContent,
      currentTitle: queued.note.title,
      commandIntent: commandIntent,
    );
    final requestPayload = jsonEncode({
      'text': normalizedContent.isEmpty
          ? queued.note.originalText.trim()
          : normalizedContent,
      'command_intent': commandIntent.value,
      'note_intent_class': analysis.noteIntentClass.value,
      'allowed_kinds': analysis.allowedKinds.map((item) => item.value).toList(),
      'suggestion_mode': commandIntent.isNone
          ? (analysis.allowedKinds.isEmpty ? 'none' : 'soft')
          : 'explicit',
      'prompt_version': aiPromptVersion,
      'timezone_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
      'requested_title': queued.note.title,
      'now_iso': DateTime.now().toIso8601String(),
    });

    final aiResult = await orchestrator.processNote(
      requestPayload,
      fallbackCommandIntent: commandIntent,
    );
    final normalizedResult = _normalizeResult(
      aiResult,
      commandIntent: commandIntent,
      originalContent: normalizedContent.isEmpty
          ? queued.note.originalText.trim()
          : normalizedContent,
      currentTitle: queued.note.title,
      analysis: analysis,
    );

    if (normalizedResult.isSuccess) {
      final resolvedTitle = _shouldAdoptAiTitle(
            queued.note.title,
            normalizedResult,
          )
          ? normalizedResult.refinedTitle!
          : queued.note.title;
      await aiRepository.persistSuccess(
        jobId: queued.jobId,
        noteId: queued.note.id,
        expectedRevision: queued.note.aiRevision,
        resolvedTitle: resolvedTitle,
        result: normalizedResult,
      );
      return;
    }

    final friendlyError = AiFailurePolicy.friendlyFailureMessage(
      normalizedResult,
      hasExplicitCommand: !commandIntent.isNone,
    );
    if (AiFailurePolicy.shouldRetryOnce(normalizedResult, attempt: attempt)) {
      await aiRepository.markNoteRetrying(
        noteId: queued.note.id,
        expectedRevision: queued.note.aiRevision,
        message: '$friendlyError Retrying once...',
      );
      await Future<void>.delayed(const Duration(seconds: 3));
      return _queueAndProcess(noteId, attempt: attempt + 1);
    }

    await aiRepository.persistFailure(
      jobId: queued.jobId,
      noteId: queued.note.id,
      expectedRevision: queued.note.aiRevision,
      stage: normalizedResult.stage,
      error: friendlyError,
      rawError: normalizedResult.error,
    );
  }

  Set<AiSuggestionKind> _allowedKindsForCommand(AiCommandIntent commandIntent) {
    switch (commandIntent) {
      case AiCommandIntent.makeTask:
        return {AiSuggestionKind.task};
      case AiCommandIntent.makeEvent:
      case AiCommandIntent.addToCalendar:
        return {AiSuggestionKind.event};
      case AiCommandIntent.makeRoutine:
        return {AiSuggestionKind.routine};
      case AiCommandIntent.addIdea:
      case AiCommandIntent.labelIdea:
        return {AiSuggestionKind.label};
      case AiCommandIntent.none:
        return const <AiSuggestionKind>{};
    }
  }

  AiProcessResult _normalizeResult(
    AiProcessResult result, {
    required AiCommandIntent commandIntent,
    required String originalContent,
    required String currentTitle,
    required HybridSafeAnalysis analysis,
  }) {
    if (!result.isSuccess) {
      return result.copyWith(
        noteIntentClass: analysis.noteIntentClass,
        decisionReason:
            analysis.decisionReason.isEmpty ? null : analysis.decisionReason,
      );
    }

    final normalizedRefinedText = _normalizeRefinedText(
      result.refinedText!,
      originalContent: originalContent,
      commandIntent: commandIntent,
      noteIntentClass: analysis.noteIntentClass,
    );
    final normalizedSuggestions = result.suggestions.isNotEmpty
        ? result.suggestions
            .map(
              (item) => item.commandIntent.isNone && !commandIntent.isNone
                  ? item.copyWith(commandIntent: commandIntent)
                  : item,
            )
            .toList(growable: false)
        : _fallbackSuggestions(
            refinedText: result.refinedText!,
            originalContent: originalContent,
            currentTitle: currentTitle,
            commandIntent: commandIntent,
          );
    final sanitizedSuggestions = _sanitizeSuggestions(
      suggestions: normalizedSuggestions,
      refinedText: normalizedRefinedText,
      originalContent: originalContent,
      currentTitle: currentTitle,
      commandIntent: commandIntent,
    );
    final completedSuggestions = commandIntent.isNone
        ? _resolveSoftSuggestions(
            aiSuggestions: sanitizedSuggestions,
            analysis: analysis,
            currentTitle: currentTitle,
            originalContent: originalContent,
          )
        : _supplementSuggestions(
            suggestions: sanitizedSuggestions,
            originalContent: originalContent,
            currentTitle: currentTitle,
            commandIntent: commandIntent,
          );
    final decisionReason = _resolveDecisionReason(
      analysis: analysis,
      suggestions: completedSuggestions,
      commandIntent: commandIntent,
    );
    final primaryKind = completedSuggestions.isNotEmpty
        ? completedSuggestions.first.kind
        : result.primaryKind;
    final primaryCategory = completedSuggestions.isNotEmpty
        ? (completedSuggestions.first.category ?? result.primaryCategory)
        : result.primaryCategory;

    return AiProcessResult.success(
      refinedText: normalizedRefinedText,
      refinedTitle: result.refinedTitle,
      primaryKind: primaryKind,
      primaryCategory: primaryCategory,
      confidence: result.confidence,
      commandIntent: result.commandIntent.isNone
          ? commandIntent
          : result.commandIntent,
      suggestions: completedSuggestions,
      warnings: result.warnings,
      noteIntentClass: analysis.noteIntentClass,
      decisionReason: decisionReason,
    );
  }

  List<AiSuggestionDraft> _fallbackSuggestions({
    required String refinedText,
    required String originalContent,
    required String currentTitle,
    required AiCommandIntent commandIntent,
  }) {
    if (commandIntent.isNone) return const [];

    final fallbackTitle = _resolveSuggestionTitle(
      refinedText: refinedText,
      currentTitle: currentTitle,
      originalContent: originalContent,
    );

    switch (commandIntent) {
      case AiCommandIntent.makeTask:
        return [
          AiSuggestionDraft(
            kind: AiSuggestionKind.task,
            title: fallbackTitle,
            category: AiCategory.task,
            commandIntent: commandIntent,
            suggestedDestination: 'today',
            extractedText: originalContent,
          ),
        ];
      case AiCommandIntent.makeEvent:
      case AiCommandIntent.addToCalendar:
        return [
          AiSuggestionDraft(
            kind: AiSuggestionKind.event,
            title: fallbackTitle,
            category: AiCategory.event,
            commandIntent: commandIntent,
            suggestedDestination: 'calendar',
            extractedText: originalContent,
          ),
        ];
      case AiCommandIntent.makeRoutine:
        return [
          AiSuggestionDraft(
            kind: AiSuggestionKind.routine,
            title: fallbackTitle,
            category: AiCategory.routine,
            commandIntent: commandIntent,
            suggestedDestination: 'routine',
            repeatPattern: 'daily',
            extractedText: originalContent,
          ),
        ];
      case AiCommandIntent.addIdea:
      case AiCommandIntent.labelIdea:
        return [
          AiSuggestionDraft(
            kind: AiSuggestionKind.label,
            title: 'Idea',
            category: AiCategory.idea,
            commandIntent: commandIntent,
            suggestedDestination: 'note_label',
            extractedText: originalContent,
          ),
        ];
      case AiCommandIntent.none:
        return const [];
    }
  }

  List<AiSuggestionDraft> _resolveSoftSuggestions({
    required List<AiSuggestionDraft> aiSuggestions,
    required HybridSafeAnalysis analysis,
    required String currentTitle,
    required String originalContent,
  }) {
    if (analysis.allowedKinds.isEmpty) {
      return const [];
    }

    final filteredAiSuggestions = aiSuggestions
        .where((item) => analysis.allowedKinds.contains(item.kind))
        .take(2)
        .map(
          (item) => item.copyWith(
            strength: SuggestionStrength.soft,
            surfaceState: SuggestionSurfaceState.noteOnly,
          ),
        )
        .toList(growable: true);

    for (final fallback in analysis.fallbackSuggestions) {
      if (filteredAiSuggestions.length >= 2) break;
      final alreadyCovered = filteredAiSuggestions.any((item) {
        final suggestionText = [
          item.title,
          item.details,
          item.extractedText,
        ].whereType<String>().join(' ');
        return _hasMeaningfulSourceOverlap(
          fallback.extractedText ?? fallback.title,
          suggestionText,
        );
      });
      if (!alreadyCovered) {
        filteredAiSuggestions.add(
          fallback.copyWith(
            title: _resolveSuggestionTitle(
              refinedText:
                  fallback.extractedText ?? originalContent,
              currentTitle: currentTitle,
              originalContent: fallback.extractedText ?? originalContent,
            ),
          ),
        );
      }
    }

    return filteredAiSuggestions;
  }

  String? _resolveDecisionReason({
    required HybridSafeAnalysis analysis,
    required List<AiSuggestionDraft> suggestions,
    required AiCommandIntent commandIntent,
  }) {
    if (!commandIntent.isNone) return null;
    if (suggestions.isNotEmpty) return null;
    return analysis.decisionReason.isEmpty ? null : analysis.decisionReason;
  }

  String _resolveSuggestionTitle({
    required String refinedText,
    required String currentTitle,
    required String originalContent,
  }) {
    final firstLine = refinedText
        .split('\n')
        .map((line) => line.replaceAll(_genericBulletPrefix, '').trim())
        .firstWhere(
          (line) => line.isNotEmpty,
          orElse: () => '',
        );
    if (firstLine.isNotEmpty) return _compactTitle(firstLine);
    if (currentTitle.trim().isNotEmpty && currentTitle != _defaultNewNoteTitle) {
      return _compactTitle(currentTitle.trim());
    }
    return _compactTitle(originalContent.trim().split('\n').first.trim());
  }

  bool _shouldAdoptAiTitle(String requestedTitle, AiProcessResult result) {
    return (requestedTitle.isEmpty || requestedTitle == _defaultNewNoteTitle) &&
        result.refinedTitle != null &&
        result.refinedTitle!.isNotEmpty;
  }

  List<AiSuggestionDraft> _sanitizeSuggestions({
    required List<AiSuggestionDraft> suggestions,
    required String refinedText,
    required String originalContent,
    required String currentTitle,
    required AiCommandIntent commandIntent,
  }) {
    final explicitMonth = _extractExplicitMonth(originalContent);

    return suggestions.map((suggestion) {
      final sourceReference = [
        suggestion.extractedText?.trim(),
        originalContent.trim(),
      ].whereType<String>().where((item) => item.isNotEmpty).join('\n');
      final fallbackSource = suggestion.extractedText?.trim().isNotEmpty == true
          ? suggestion.extractedText!.trim()
          : originalContent;
      final titleNeedsFallback =
          _isGenericSuggestionTitle(suggestion.title) ||
          !_hasMeaningfulSourceOverlap(suggestion.title, sourceReference);
      final normalizedTitle = titleNeedsFallback
          ? _resolveSuggestionTitle(
              refinedText: fallbackSource,
              currentTitle: currentTitle,
              originalContent: fallbackSource,
            )
          : _compactTitle(suggestion.title);

      String? normalizedDetails = suggestion.details?.trim();
      if (normalizedDetails != null &&
          normalizedDetails.isNotEmpty &&
          !_hasMeaningfulSourceOverlap(normalizedDetails, sourceReference)) {
        normalizedDetails = null;
      }

      final normalizedCategory = _sanitizeCategory(
        category: suggestion.category,
        kind: suggestion.kind,
        sourceReference: sourceReference,
        commandIntent: commandIntent,
      );

      final dueAt = _validateMonth(suggestion.dueAt, explicitMonth);
      final startAt = _validateMonth(suggestion.startAt, explicitMonth);
      final endAt = _validateMonth(suggestion.endAt, explicitMonth);

      return AiSuggestionDraft(
        kind: suggestion.kind,
        title: normalizedTitle,
        details: normalizedDetails,
        category: normalizedCategory,
        commandIntent: suggestion.commandIntent,
        suggestedDestination: suggestion.suggestedDestination,
        dueAt: dueAt,
        startAt: startAt,
        endAt: endAt,
        repeatPattern: suggestion.repeatPattern,
        confidence: suggestion.confidence,
        extractedText: suggestion.extractedText,
        metadataJson: suggestion.metadataJson,
        strength: suggestion.strength,
        surfaceState: suggestion.surfaceState,
      );
    }).toList(growable: false);
  }

  List<AiSuggestionDraft> _supplementSuggestions({
    required List<AiSuggestionDraft> suggestions,
    required String originalContent,
    required String currentTitle,
    required AiCommandIntent commandIntent,
  }) {
    if (commandIntent.isNone) return suggestions;

    final clauses = _extractCandidateClauses(originalContent);
    if (clauses.length <= suggestions.length || clauses.length > 4) {
      return suggestions;
    }

    final completed = [...suggestions];
    for (final clause in clauses) {
      final alreadyCovered = completed.any((suggestion) {
        final suggestionText = [
          suggestion.title,
          suggestion.details,
          suggestion.extractedText,
        ].whereType<String>().join(' ');
        return _hasMeaningfulSourceOverlap(clause, suggestionText);
      });
      if (alreadyCovered) continue;

      final supplemental = _buildSupplementalSuggestion(
        clause: clause,
        currentTitle: currentTitle,
        commandIntent: commandIntent,
      );
      if (supplemental != null) {
        completed.add(supplemental);
      }
    }
    return completed;
  }

  AiSuggestionDraft? _buildSupplementalSuggestion({
    required String clause,
    required String currentTitle,
    required AiCommandIntent commandIntent,
  }) {
    final normalizedClause = clause.trim();
    if (normalizedClause.isEmpty) return null;

    final lowerClause = normalizedClause.toLowerCase();
    final bool isRoutine =
        commandIntent == AiCommandIntent.makeRoutine ||
        _routineCuePattern.hasMatch(lowerClause);
    final bool isEventCommand =
        commandIntent == AiCommandIntent.makeEvent ||
        commandIntent == AiCommandIntent.addToCalendar;
    final bool isTaskLead = _taskLeadPattern.hasMatch(lowerClause);
    final bool hasEventCue = _eventCuePattern.hasMatch(lowerClause);

    final AiSuggestionKind kind;
    final AiCategory? category;
    final String destination;
    final String? repeatPattern;

    if (isRoutine) {
      kind = AiSuggestionKind.routine;
      category = AiCategory.routine;
      destination = 'routine';
      repeatPattern = 'daily';
    } else if (commandIntent == AiCommandIntent.addIdea ||
        commandIntent == AiCommandIntent.labelIdea) {
      kind = AiSuggestionKind.label;
      category = AiCategory.idea;
      destination = 'note_label';
      repeatPattern = null;
    } else if (isTaskLead && !hasEventCue) {
      kind = AiSuggestionKind.task;
      category = AiCategory.task;
      destination = 'today';
      repeatPattern = null;
    } else if (isEventCommand || hasEventCue) {
      kind = AiSuggestionKind.event;
      category = AiCategory.event;
      destination = 'calendar';
      repeatPattern = null;
    } else {
      kind = AiSuggestionKind.task;
      category = AiCategory.task;
      destination = 'today';
      repeatPattern = null;
    }

    return AiSuggestionDraft(
      kind: kind,
      title: _resolveSuggestionTitle(
        refinedText: normalizedClause,
        currentTitle: currentTitle,
        originalContent: normalizedClause,
      ),
      details: null,
      category: category,
      commandIntent: commandIntent,
      suggestedDestination: destination,
      repeatPattern: repeatPattern,
      extractedText: normalizedClause,
    );
  }

  List<String> _extractCandidateClauses(String originalContent) {
    return originalContent
        .split(_sentenceSplitPattern)
        .map((item) => item.replaceAll(_genericBulletPrefix, '').trim())
        .where((item) => item.length >= 6)
        .toList(growable: false);
  }

  bool _isGenericSuggestionTitle(String title) {
    final normalized = title.trim().toLowerCase();
    return normalized.isEmpty || _genericSuggestionTitles.contains(normalized);
  }

  bool _hasMeaningfulSourceOverlap(String candidate, String source) {
    final candidateWords = _tokenizeMeaningfulWords(candidate);
    final sourceWords = _tokenizeMeaningfulWords(source);
    if (candidateWords.isEmpty || sourceWords.isEmpty) {
      return false;
    }
    return candidateWords.any(sourceWords.contains);
  }

  Set<String> _tokenizeMeaningfulWords(String input) {
    return input
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((word) => word.length > 2 && !_overlapStopWords.contains(word))
        .toSet();
  }

  AiCategory? _sanitizeCategory({
    required AiCategory? category,
    required AiSuggestionKind kind,
    required String sourceReference,
    required AiCommandIntent commandIntent,
  }) {
    if (category == null) return null;
    if (kind == AiSuggestionKind.task &&
        category == AiCategory.routine &&
        commandIntent != AiCommandIntent.makeRoutine &&
        !_routineCuePattern.hasMatch(sourceReference.toLowerCase())) {
      return AiCategory.task;
    }
    if (kind == AiSuggestionKind.event && category == AiCategory.routine) {
      return AiCategory.event;
    }
    return category;
  }

  DateTime? _validateMonth(DateTime? value, int? explicitMonth) {
    if (value == null || explicitMonth == null) return value;
    if (value.month != explicitMonth) return null;
    return value;
  }

  int? _extractExplicitMonth(String input) {
    final normalized = input.toLowerCase();
    const monthNames = {
      'january': 1,
      'february': 2,
      'march': 3,
      'april': 4,
      'may': 5,
      'june': 6,
      'july': 7,
      'august': 8,
      'september': 9,
      'october': 10,
      'november': 11,
      'december': 12,
    };

    for (final entry in monthNames.entries) {
      if (normalized.contains(entry.key)) return entry.value;
    }
    return null;
  }

  String _compactTitle(String text) {
    final normalized = text.replaceAll(_genericBulletPrefix, '').trim();
    if (normalized.length <= 58) return normalized;
    return '${normalized.substring(0, 55).trimRight()}...';
  }

  String _normalizeRefinedText(
    String refinedText, {
    required String originalContent,
    required AiCommandIntent commandIntent,
    required NoteIntentClass noteIntentClass,
  }) {
    final lines = refinedText
        .split('\n')
        .map((line) => line.trimRight())
        .where((line) => line.trim().isNotEmpty)
        .toList(growable: false);

    if (lines.isEmpty) {
      return originalContent.trim();
    }

    final seen = <String>{};
    final deduped = <String>[];
    for (final line in lines) {
      final normalizedLine =
          line.replaceAll(_genericBulletPrefix, '').trim();
      if (normalizedLine.isEmpty || _promptLeakPrefix.hasMatch(normalizedLine)) {
        continue;
      }
      final key = normalizedLine.toLowerCase();
      if (key.isEmpty || !seen.add(key)) continue;
      deduped.add(line.trim());
    }

    if (deduped.isEmpty) {
      return originalContent.trim();
    }

    if (commandIntent.isNone) {
      final passiveRefinement = deduped
          .map((line) => line.replaceAll(_genericBulletPrefix, '').trim())
          .join('\n');
      return _isSafePassiveRefinement(
        original: originalContent,
        refined: passiveRefinement,
        allowStructuredFormatting:
            noteIntentClass == NoteIntentClass.ideaNote ||
            noteIntentClass == NoteIntentClass.actionableMixed,
      )
          ? passiveRefinement
          : originalContent.trim();
    }

    return deduped.join('\n');
  }

  bool _isSafePassiveRefinement({
    required String original,
    required String refined,
    required bool allowStructuredFormatting,
  }) {
    final trimmedOriginal = original.trim();
    final trimmedRefined = refined.trim();
    if (trimmedOriginal.isEmpty || trimmedRefined.isEmpty) {
      return false;
    }

    final maxLengthMultiplier = allowStructuredFormatting ? 1.55 : 1.35;
    final maxLengthDelta = allowStructuredFormatting ? 36 : 24;
    if (trimmedRefined.length > (trimmedOriginal.length * maxLengthMultiplier) + maxLengthDelta) {
      return false;
    }

    final originalWords = _tokenizeMeaningfulWords(trimmedOriginal);
    final refinedWords = _tokenizeMeaningfulWords(trimmedRefined);
    if (originalWords.isEmpty || refinedWords.isEmpty) {
      return trimmedRefined.length <= trimmedOriginal.length + 16;
    }

    final overlapCount =
        refinedWords.where(originalWords.contains).length;
    final extraWords = refinedWords.difference(originalWords);
    if (extraWords.length > 2) {
      return false;
    }

    final minimumOverlap = originalWords.length < 3
        ? 1
        : (originalWords.length / 2).ceil();
    return overlapCount >= minimumOverlap;
  }
}
