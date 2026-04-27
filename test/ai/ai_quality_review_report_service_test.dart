import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:mind_flow/ai/application/ai_quality_review_report_service.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AI quality review report payload', () {
    test('keeps raw input, refined output, and suggestion details', () {
      final exportedAt = DateTime.utc(2026, 4, 23, 10, 30);
      final note = AiQualityReviewNoteRecord(
        noteId: 7,
        noteRevision: 2,
        title: 'Groceries',
        originalText: 'buy milk and eggs tomorrow',
        refinedText: 'Buy milk and eggs tomorrow.',
        aiStatus: 'succeeded',
        aiError: null,
        aiIntentClass: 'actionable_mixed',
        aiDecisionReason: 'Tiny task stayed actionable after refine.',
        lastAiProcessedAt: null,
        createdAt: DateTime.utc(2026, 4, 23, 9, 0),
        updatedAt: DateTime.utc(2026, 4, 23, 10, 0),
        isArchived: false,
        tags: 'Personal',
        jobStatus: 'succeeded',
        jobErrorStage: null,
        jobErrorMessage: null,
        modelName: 'Gemma 4',
        promptVersion: 'phase11',
        suggestions: [
          const AiQualityReviewSuggestionRecord(
            id: 3,
            status: 'pending',
            kind: 'task',
            title: 'Buy milk and eggs',
            details: 'Tomorrow',
            category: 'shopping',
            commandIntent: 'none',
            suggestedDestination: 'today',
            dueAt: null,
            startAt: null,
            endAt: null,
            repeatPattern: null,
            confidence: 0.92,
            extractedText: 'buy milk and eggs tomorrow',
            appliedEntityType: null,
            createdAt: null,
            updatedAt: null,
          ),
        ],
      );

      final payload = buildAiQualityReviewReportPayload(
        exportedAt: exportedAt,
        notes: [note],
      );

      expect(payload['reportType'], aiQualityReviewReportType);
      expect(payload['noteCount'], 1);
      final notes = payload['notes'] as List<Object?>;
      final first = notes.single as Map<String, Object?>;
      expect(first['originalText'], 'buy milk and eggs tomorrow');
      expect(first['refinedText'], 'Buy milk and eggs tomorrow.');
      final suggestions = first['suggestions'] as List<Object?>;
      final firstSuggestion = suggestions.single as Map<String, Object?>;
      expect(firstSuggestion['title'], 'Buy milk and eggs');
      expect(firstSuggestion['extractedText'], 'buy milk and eggs tomorrow');
    });

    test('markdown report includes explicit raw input and suggestions section',
        () {
      final markdown = buildAiQualityReviewMarkdownReport(
        exportedAt: DateTime.utc(2026, 4, 23, 10, 30),
        notes: [
          AiQualityReviewNoteRecord(
            noteId: 8,
            noteRevision: 1,
            title: 'Travel',
            originalText: 'book train for friday',
            refinedText: 'Book the train for Friday.',
            aiStatus: 'succeeded',
            aiError: null,
            aiIntentClass: null,
            aiDecisionReason: null,
            lastAiProcessedAt: null,
            createdAt: DateTime.utc(2026, 4, 23, 9, 0),
            updatedAt: DateTime.utc(2026, 4, 23, 10, 0),
            isArchived: false,
            tags: null,
            jobStatus: 'succeeded',
            jobErrorStage: null,
            jobErrorMessage: null,
            modelName: 'Gemma 4',
            promptVersion: 'phase11',
            suggestions: [
              const AiQualityReviewSuggestionRecord(
                id: 1,
                status: 'pending',
                kind: 'task',
                title: 'Book the train',
                details: null,
                category: null,
                commandIntent: null,
                suggestedDestination: null,
                dueAt: null,
                startAt: null,
                endAt: null,
                repeatPattern: null,
                confidence: null,
                extractedText: null,
                appliedEntityType: null,
                createdAt: null,
                updatedAt: null,
              ),
            ],
          ),
        ],
      );

      expect(markdown, contains('Original input:'));
      expect(markdown, contains('book train for friday'));
      expect(markdown, contains('Refined output:'));
      expect(markdown, contains('Suggestions:'));
      expect(markdown, contains('Book the train'));
    });
  });

  group('AI quality review export service', () {
    late AppDatabase db;
    late NotesRepository notesRepository;
    late AiRepository aiRepository;
    late AiQualityReviewReportService service;
    late Directory tempDir;
    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync(
        'mindflow_quality_review_test_',
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, (call) async {
        if (call.method == 'getApplicationDocumentsDirectory' ||
            call.method == 'getApplicationSupportDirectory') {
          return tempDir.path;
        }
        return null;
      });
      db = AppDatabase.forTesting(NativeDatabase.memory());
      notesRepository = NotesRepository(db);
      aiRepository = AiRepository(db);
      service = AiQualityReviewReportService(
        notesRepository: notesRepository,
        aiRepository: aiRepository,
      );
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, null);
      await db.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('allows export when only scenario-reviewed notes are available',
        () async {
      final noteId = await notesRepository.addNote(
        'Scenario note',
        'buy milk',
        refinedText: 'Buy milk.',
        tags: 'diagnostic-scenario',
        aiStatus: AiNoteStatus.succeeded,
        aiRevision: 1,
        lastAiProcessedAt: DateTime.utc(2026, 4, 26, 19, 0),
      );
      final note = await notesRepository.getNoteById(noteId);
      expect(note, isNotNull);

      final eligibility = await service.getEligibility();
      expect(eligibility.eligibleRealNoteCount, 0);
      expect(eligibility.excludedScenarioNoteCount, 1);
      expect(eligibility.canExport, isTrue);
      expect(eligibility.scenarioOnlyExportAvailable, isTrue);

      final export = await service.exportReport();
      expect(export.noteCount, 1);
    });
  });
}
