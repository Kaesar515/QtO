import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const aiQualityReviewReportType = 'ai_quality_review';
const aiQualityReviewReportTitle = 'QtO AI Quality Review Report';

final aiQualityReviewReportServiceProvider =
    Provider<AiQualityReviewReportService>((ref) {
  return AiQualityReviewReportService(
    notesRepository: ref.watch(notesRepositoryProvider),
    aiRepository: ref.watch(aiRepositoryProvider),
  );
});

final aiQualityReviewEligibilityProvider =
    FutureProvider.autoDispose<AiQualityReviewEligibility>((ref) {
  return ref.watch(aiQualityReviewReportServiceProvider).getEligibility();
});

class AiQualityReviewExport {
  const AiQualityReviewExport({
    required this.markdownPath,
    required this.jsonPath,
    required this.noteCount,
  });

  final String markdownPath;
  final String jsonPath;
  final int noteCount;
}

class AiQualityReviewEligibility {
  const AiQualityReviewEligibility({
    required this.eligibleRealNoteCount,
    required this.excludedScenarioNoteCount,
  });

  final int eligibleRealNoteCount;
  final int excludedScenarioNoteCount;

  bool get scenarioOnlyExportAvailable =>
      eligibleRealNoteCount == 0 && excludedScenarioNoteCount > 0;

  bool get canExport =>
      eligibleRealNoteCount > 0 || scenarioOnlyExportAvailable;
}

class AiQualityReviewSuggestionRecord {
  const AiQualityReviewSuggestionRecord({
    required this.id,
    required this.status,
    required this.kind,
    required this.title,
    this.details,
    this.category,
    this.commandIntent,
    this.suggestedDestination,
    this.dueAt,
    this.startAt,
    this.endAt,
    this.repeatPattern,
    this.confidence,
    this.extractedText,
    this.appliedEntityType,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String status;
  final String kind;
  final String title;
  final String? details;
  final String? category;
  final String? commandIntent;
  final String? suggestedDestination;
  final DateTime? dueAt;
  final DateTime? startAt;
  final DateTime? endAt;
  final String? repeatPattern;
  final double? confidence;
  final String? extractedText;
  final String? appliedEntityType;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory AiQualityReviewSuggestionRecord.fromEntry(AiSuggestionEntry entry) {
    return AiQualityReviewSuggestionRecord(
      id: entry.id,
      status: entry.status,
      kind: entry.kind,
      title: entry.title,
      details: entry.details,
      category: entry.category,
      commandIntent: entry.commandIntent,
      suggestedDestination: entry.suggestedDestination,
      dueAt: entry.dueAt,
      startAt: entry.startAt,
      endAt: entry.endAt,
      repeatPattern: entry.repeatPattern,
      confidence: entry.confidence,
      extractedText: entry.extractedText,
      appliedEntityType: entry.appliedEntityType,
      createdAt: entry.createdAt,
      updatedAt: entry.updatedAt,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'status': status,
      'kind': kind,
      'title': title,
      'details': details,
      'category': category,
      'commandIntent': commandIntent,
      'suggestedDestination': suggestedDestination,
      'dueAt': dueAt?.toIso8601String(),
      'startAt': startAt?.toIso8601String(),
      'endAt': endAt?.toIso8601String(),
      'repeatPattern': repeatPattern,
      'confidence': confidence,
      'extractedText': extractedText,
      'appliedEntityType': appliedEntityType,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }
}

class AiQualityReviewNoteRecord {
  const AiQualityReviewNoteRecord({
    required this.noteId,
    required this.noteRevision,
    required this.title,
    required this.originalText,
    required this.refinedText,
    required this.aiStatus,
    required this.aiError,
    required this.aiIntentClass,
    required this.aiDecisionReason,
    required this.lastAiProcessedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.isArchived,
    required this.tags,
    required this.jobStatus,
    required this.jobErrorStage,
    required this.jobErrorMessage,
    required this.modelName,
    required this.promptVersion,
    required this.suggestions,
  });

  final int noteId;
  final int noteRevision;
  final String title;
  final String originalText;
  final String? refinedText;
  final String aiStatus;
  final String? aiError;
  final String? aiIntentClass;
  final String? aiDecisionReason;
  final DateTime? lastAiProcessedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isArchived;
  final String? tags;
  final String? jobStatus;
  final String? jobErrorStage;
  final String? jobErrorMessage;
  final String? modelName;
  final String? promptVersion;
  final List<AiQualityReviewSuggestionRecord> suggestions;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'noteId': noteId,
      'noteRevision': noteRevision,
      'title': title,
      'originalText': originalText,
      'refinedText': refinedText,
      'aiStatus': aiStatus,
      'aiError': aiError,
      'aiIntentClass': aiIntentClass,
      'aiDecisionReason': aiDecisionReason,
      'lastAiProcessedAt': lastAiProcessedAt?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'isArchived': isArchived,
      'tags': tags,
      'jobStatus': jobStatus,
      'jobErrorStage': jobErrorStage,
      'jobErrorMessage': jobErrorMessage,
      'modelName': modelName,
      'promptVersion': promptVersion,
      'suggestionCount': suggestions.length,
      'suggestions': suggestions.map((item) => item.toJson()).toList(),
    };
  }
}

Map<String, Object?> buildAiQualityReviewReportPayload({
  required DateTime exportedAt,
  required List<AiQualityReviewNoteRecord> notes,
}) {
  final statusSummary = <String, int>{};
  for (final note in notes) {
    statusSummary.update(note.aiStatus, (current) => current + 1,
        ifAbsent: () => 1);
  }
  return <String, Object?>{
    'reportType': aiQualityReviewReportType,
    'exportedAt': exportedAt.toIso8601String(),
    'noteCount': notes.length,
    'aiStatusSummary': statusSummary,
    'notes': notes.map((item) => item.toJson()).toList(growable: false),
  };
}

String buildAiQualityReviewMarkdownReport({
  required DateTime exportedAt,
  required List<AiQualityReviewNoteRecord> notes,
}) {
  final buffer = StringBuffer()
    ..writeln('# $aiQualityReviewReportTitle')
    ..writeln()
    ..writeln('- Report type: $aiQualityReviewReportType')
    ..writeln('- Exported at: ${exportedAt.toIso8601String()}')
    ..writeln('- Notes: ${notes.length}')
    ..writeln();

  for (final note in notes) {
    buffer
      ..writeln('## Note ${note.noteId}')
      ..writeln()
      ..writeln('- Title: ${note.title}')
      ..writeln('- Revision: ${note.noteRevision}')
      ..writeln('- AI status: ${note.aiStatus}')
      ..writeln('- AI error: ${note.aiError ?? 'none'}')
      ..writeln('- Intent class: ${note.aiIntentClass ?? 'none'}')
      ..writeln('- Decision reason: ${note.aiDecisionReason ?? 'none'}')
      ..writeln('- Job status: ${note.jobStatus ?? 'none'}')
      ..writeln('- Job error stage: ${note.jobErrorStage ?? 'none'}')
      ..writeln('- Job error message: ${note.jobErrorMessage ?? 'none'}')
      ..writeln('- Model: ${note.modelName ?? 'unknown'}')
      ..writeln('- Prompt version: ${note.promptVersion ?? 'unknown'}')
      ..writeln('- Tags: ${note.tags ?? 'none'}')
      ..writeln('- Archived: ${note.isArchived ? 'yes' : 'no'}')
      ..writeln('- Suggestions: ${note.suggestions.length}')
      ..writeln()
      ..writeln('Original input:')
      ..writeln('```text')
      ..writeln(note.originalText)
      ..writeln('```')
      ..writeln('Refined output:')
      ..writeln('```text')
      ..writeln(note.refinedText ?? '')
      ..writeln('```')
      ..writeln('Suggestions:');
    if (note.suggestions.isEmpty) {
      buffer.writeln('- none');
    } else {
      for (final suggestion in note.suggestions) {
        buffer
          ..writeln(
              '- [${suggestion.status}] ${suggestion.kind}: ${suggestion.title}')
          ..writeln('  - Details: ${suggestion.details ?? 'none'}')
          ..writeln('  - Category: ${suggestion.category ?? 'none'}')
          ..writeln(
              '  - Destination: ${suggestion.suggestedDestination ?? 'none'}')
          ..writeln(
              '  - Schedule: ${suggestion.startAt?.toIso8601String() ?? suggestion.dueAt?.toIso8601String() ?? 'none'}')
          ..writeln(
              '  - Extracted text: ${suggestion.extractedText ?? 'none'}');
      }
    }
    buffer.writeln();
  }
  return buffer.toString();
}

class AiQualityReviewReportService {
  const AiQualityReviewReportService({
    required this.notesRepository,
    required this.aiRepository,
  });

  final NotesRepository notesRepository;
  final AiRepository aiRepository;

  Future<AiQualityReviewEligibility> getEligibility({int limit = 100}) async {
    final counts = await notesRepository.getAiQualityReviewCandidateCounts(
      limit: limit,
    );
    return AiQualityReviewEligibility(
      eligibleRealNoteCount: counts.eligibleRealNotes,
      excludedScenarioNoteCount: counts.excludedScenarioNotes,
    );
  }

  Future<AiQualityReviewExport> exportReport({int limit = 100}) async {
    final notes =
        await notesRepository.getNotesForAiQualityReview(limit: limit);
    if (notes.isEmpty) {
      throw StateError('No AI-reviewed notes are available yet.');
    }

    final records = <AiQualityReviewNoteRecord>[];
    for (final note in notes) {
      final job = await aiRepository.getJobForNoteRevision(
        noteId: note.id,
        noteRevision: note.aiRevision,
      );
      final suggestions = await aiRepository.getSuggestionsForNoteRevision(
        noteId: note.id,
        noteRevision: note.aiRevision,
      );
      records.add(
        AiQualityReviewNoteRecord(
          noteId: note.id,
          noteRevision: note.aiRevision,
          title: note.title,
          originalText: note.originalText,
          refinedText: note.refinedText,
          aiStatus: note.aiStatus,
          aiError: note.aiError,
          aiIntentClass: note.aiIntentClass,
          aiDecisionReason: note.aiDecisionReason,
          lastAiProcessedAt: note.lastAiProcessedAt,
          createdAt: note.createdAt,
          updatedAt: note.updatedAt,
          isArchived: note.isArchived,
          tags: note.tags,
          jobStatus: job?.status,
          jobErrorStage: job?.errorStage,
          jobErrorMessage: job?.errorMessage,
          modelName: job?.modelName,
          promptVersion: job?.promptVersion,
          suggestions: suggestions
              .map(AiQualityReviewSuggestionRecord.fromEntry)
              .toList(growable: false),
        ),
      );
    }

    final exportedAt = DateTime.now().toUtc();
    final supportDir = await getApplicationSupportDirectory();
    final exportDir = Directory(p.join(supportDir.path, 'quality-review'));
    await exportDir.create(recursive: true);
    final fileSafeStamp =
        exportedAt.toIso8601String().replaceAll(':', '-').replaceAll('.', '-');
    final markdownPath = p.join(
      exportDir.path,
      'mindflow_ai_quality_review_$fileSafeStamp.md',
    );
    final jsonPath = p.join(
      exportDir.path,
      'mindflow_ai_quality_review_$fileSafeStamp.json',
    );

    final jsonPayload = buildAiQualityReviewReportPayload(
      exportedAt: exportedAt,
      notes: records,
    );
    await File(jsonPath).writeAsString(
      const JsonEncoder.withIndent('  ').convert(jsonPayload),
      flush: true,
    );
    await File(markdownPath).writeAsString(
      buildAiQualityReviewMarkdownReport(
        exportedAt: exportedAt,
        notes: records,
      ),
      flush: true,
    );

    return AiQualityReviewExport(
      markdownPath: markdownPath,
      jsonPath: jsonPath,
      noteCount: records.length,
    );
  }
}
