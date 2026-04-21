import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/note_intent_class.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/platform/note_photo_text_extractor.dart';
import 'package:path/path.dart' as p;

class _CapturingNoteInference implements NoteInference {
  _CapturingNoteInference(this.result);

  final AiProcessResult result;
  String? lastRequestPayload;
  AiCommandIntent? lastFallbackCommandIntent;
  final List<String> requestPayloads = <String>[];

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    lastRequestPayload = text;
    requestPayloads.add(text);
    lastFallbackCommandIntent = fallbackCommandIntent;
    return result;
  }
}

class _SequencedNoteInference implements NoteInference {
  _SequencedNoteInference(this.results);

  final List<AiProcessResult> results;
  final List<String> requestPayloads = <String>[];
  int _index = 0;

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    requestPayloads.add(text);
    final safeIndex = _index < results.length ? _index : results.length - 1;
    _index++;
    return results[safeIndex];
  }
}

class _DelayedSequencedNoteInference implements NoteInference {
  _DelayedSequencedNoteInference({
    required this.results,
    required this.delayedCallNumbers,
    this.delayPastTimeout = const Duration(milliseconds: 20),
  });

  final List<AiProcessResult> results;
  final Set<int> delayedCallNumbers;
  final Duration delayPastTimeout;
  final List<String> requestPayloads = <String>[];
  Duration? lastDelayedRequestTimeout;
  int _index = 0;

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    requestPayloads.add(text);
    final safeIndex = _index < results.length ? _index : results.length - 1;
    final callNumber = _index + 1;
    final result = results[safeIndex];
    _index++;
    if (delayedCallNumbers.contains(callNumber) && requestTimeout != null) {
      lastDelayedRequestTimeout = requestTimeout;
      await Future<void>.delayed(requestTimeout + delayPastTimeout);
    }
    return result;
  }
}

class _FakeNotePhotoTextExtractor extends NotePhotoTextExtractor {
  const _FakeNotePhotoTextExtractor({
    required this.text,
  });

  final String text;

  @override
  Future<List<ExtractedNotePhotoText>> extractTextFromImages(
    Iterable<String> filePaths,
  ) async {
    return filePaths
        .map(
          (path) => ExtractedNotePhotoText(
            filePath: path,
            fileName: p.basename(path),
            text: text,
          ),
        )
        .toList(growable: false);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiNoteProcessor', () {
    late AppDatabase db;
    late AiRepository aiRepository;
    late NotesRepository notesRepository;
    late Directory attachmentsRoot;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      aiRepository = AiRepository(db);
      attachmentsRoot = await Directory.systemTemp.createTemp(
        'mindflow_ai_note_attachments',
      );
      notesRepository = NotesRepository(
        db,
        attachmentsDirectoryResolver: () async => attachmentsRoot,
      );
    });

    tearDown(() async {
      if (await attachmentsRoot.exists()) {
        await attachmentsRoot.delete(recursive: true);
      }
      await db.close();
    });

    test('queues OCR text from note photos into the AI request payload',
        () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_ocr_test',
      );
      addTearDown(() async {
        if (await tempDirectory.exists()) {
          await tempDirectory.delete(recursive: true);
        }
      });
      final sourceImage = File(p.join(tempDirectory.path, 'meeting.jpg'));
      await sourceImage.writeAsBytes(const <int>[1, 2, 3, 4]);

      final noteId = await notesRepository.addNote(
        'Meeting Scan',
        'photo from meeting room',
        attachmentSourcePaths: <String>[sourceImage.path],
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(refinedText: 'Photo from meeting room'),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        photoTextExtractor: const _FakeNotePhotoTextExtractor(
          text: 'Team sync Friday 18:00 room B',
        ),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final payload =
          jsonDecode(inference.requestPayloads.first) as Map<String, dynamic>;
      expect(payload['input_text'], 'photo from meeting room');
      expect(
        payload['ocr_text'],
        'Team sync Friday 18:00 room B',
      );
      expect(payload.containsKey('image_text_context'), isFalse);
    });

    test('keeps OCR-driven refined text when the note body is empty', () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_ocr_empty_note',
      );
      addTearDown(() async {
        if (await tempDirectory.exists()) {
          await tempDirectory.delete(recursive: true);
        }
      });
      final sourceImage = File(p.join(tempDirectory.path, 'schedule.jpg'));
      await sourceImage.writeAsBytes(const <int>[8, 6, 7, 5, 3, 0, 9]);

      final noteId = await notesRepository.addNote(
        'New Note',
        '',
        attachmentSourcePaths: <String>[sourceImage.path],
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Conference Friday 14:00',
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        photoTextExtractor: const _FakeNotePhotoTextExtractor(
          text: 'Conference Friday 14:00',
        ),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);

      expect(note, isNotNull);
      expect(note!.refinedText, 'Conference Friday 14:00');
      expect(note.aiStatus, 'succeeded');
    });

    test('uses refine-only prompt mode for passive notes', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'life is hard lol',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(refinedText: 'Life is hard lol'),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 50),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final payload =
          jsonDecode(inference.lastRequestPayload!) as Map<String, dynamic>;
      expect(payload['operation_mode'], 'refine_only_note');
      expect(payload['input_text'], 'life is hard lol');
      expect(payload.containsKey('text'), isFalse);
      expect(payload.containsKey('source_text'), isFalse);
    });

    test(
        'completes obvious single-action note after refine-only without extraction',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'buy milk tomorrow',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Buy milk tomorrow.',
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 50),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);
      final suggestions = await aiRepository.watchPendingSuggestions().first;

      expect(inference.requestPayloads, hasLength(1));
      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(note.refinedText, 'Buy milk tomorrow.');
      expect(
        suggestions
            .where((item) => item.kind == 'task')
            .map((item) => item.title),
        contains('Buy milk tomorrow'),
      );
    });

    test('uses staged refine then action extraction for actionable notes',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10 about the visa documents and client handoff, call Diana about the missing passport copy, and review the supporting files before leaving',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText:
              'Meeting tomorrow at 10 about the visa documents and client handoff, call Diana about the missing passport copy, and review the supporting files before leaving',
        ),
        AiProcessResult.success(
          refinedText:
              'Meeting tomorrow at 10 about the visa documents and client handoff, call Diana about the missing passport copy, and review the supporting files before leaving',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Meeting tomorrow at 10',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              extractedText: 'meeting tomorrow at 10 about the visa documents',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana about the missing passport copy',
              category: AiCategory.task,
              suggestedDestination: 'week',
              extractedText: 'call Diana about the missing passport copy',
            ),
          ],
        ),
      ]);
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 50),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      expect(inference.requestPayloads, hasLength(2));
      final refinePayload =
          jsonDecode(inference.requestPayloads.first) as Map<String, dynamic>;
      final extractPayload =
          jsonDecode(inference.requestPayloads.last) as Map<String, dynamic>;
      expect(refinePayload['operation_mode'], 'refine_only_note');
      expect(refinePayload['input_text'], startsWith('meeting tomorrow at 10'));
      expect(refinePayload.containsKey('text'), isFalse);
      expect(refinePayload.containsKey('source_text'), isFalse);
      expect(extractPayload['operation_mode'], 'extract_actions');
      expect(extractPayload.containsKey('text'), isFalse);
      expect(extractPayload.containsKey('source_text'), isFalse);
      expect(
        extractPayload['refined_text'],
        'Meeting tomorrow at 10 about the visa documents and client handoff, call Diana about the missing passport copy, and review the supporting files before leaving',
      );
    });

    test('skips action extraction when refinement downgrades note to passive',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10 maybe but actually just thinking out loud',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText:
              'Meeting tomorrow at 10 maybe, but this is mostly me thinking out loud.',
          noteIntentClass: NoteIntentClass.passiveNote,
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 50),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      expect(inference.requestPayloads, hasLength(1));
      final note = await notesRepository.getNoteById(noteId);
      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
    });

    test('does not create helper suggestions for short keyword notes',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10, call Diana',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Meeting tomorrow at 10. Call Diana.',
        ),
        AiProcessResult.success(
          refinedText: 'Meeting tomorrow at 10. Call Diana.',
        ),
      ]);
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 50),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(inference.requestPayloads, hasLength(2));
      expect(suggestions.where((item) => item.kind == 'event'), isEmpty);
      expect(suggestions.where((item) => item.kind == 'task'), isEmpty);
    });

    test('marks the note failed when structured AI output fails', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'call Diana tomorrow morning about the passport copy',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.failure(
          stage: 'parse',
          error: 'AI returned invalid JSON.',
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 50),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);
      final suggestions = await aiRepository.watchPendingSuggestions().first;

      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.failed);
      expect(note.refinedText, isNull);
      expect(suggestions, isEmpty);
    });

    test('keeps partial refined text when action extraction is malformed',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10, call Diana about the passport copy',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText:
              'Meeting tomorrow at 10. Call Diana about the passport copy.',
        ),
        AiProcessResult.success(
          refinedText:
              'Meeting tomorrow at 10. Call Diana about the passport copy.',
          recoveredFromPartialResponse: true,
        ),
      ]);
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);
      final suggestions = await aiRepository.watchPendingSuggestions().first;

      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.failed);
      expect(note.refinedText, contains('Meeting tomorrow at 10'));
      expect(note.aiError, contains('refined note was kept'));
      expect(suggestions.where((item) => item.kind != 'label'), isEmpty);
      expect(inference.requestPayloads, hasLength(2));
    });

    test('surfaces watchdog-expired action extraction as timeout, not parse',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10, call Diana about the passport copy',
      );
      final inference = _DelayedSequencedNoteInference(
        results: <AiProcessResult>[
          AiProcessResult.success(
            refinedText:
                'Meeting tomorrow at 10. Call Diana about the passport copy.',
          ),
          AiProcessResult.failure(
            stage: 'parse',
            error: 'AI returned invalid JSON.',
            recoveredFromPartialResponse: true,
          ),
          AiProcessResult.success(
            refinedText:
                'Meeting tomorrow at 10. Call Diana about the passport copy.',
          ),
          AiProcessResult.failure(
            stage: 'parse',
            error: 'AI returned invalid JSON.',
            recoveredFromPartialResponse: true,
          ),
        ],
        delayedCallNumbers: const <int>{2, 4},
        delayPastTimeout: const Duration(milliseconds: 20),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 50),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);
      final suggestions = await aiRepository.watchPendingSuggestions().first;

      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.failed);
      expect(note.refinedText, contains('Meeting tomorrow at 10'));
      expect(note.aiError, contains('took too long'));
      expect(note.aiError, isNot(contains('incomplete suggestions')));
      expect(suggestions.where((item) => item.kind != 'label'), isEmpty);
      expect(inference.lastDelayedRequestTimeout, isNotNull);
      expect(inference.requestPayloads, hasLength(4));
    });

    test(
        'handles short obvious actionable note without losing event/task suggestions',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10, call Diana',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Meeting tomorrow at 10. Call Diana.',
        ),
        AiProcessResult.success(
          refinedText: 'Meeting tomorrow at 10. Call Diana.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Meeting tomorrow at 10',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              extractedText: 'meeting tomorrow at 10',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana',
              category: AiCategory.task,
              suggestedDestination: 'week',
              extractedText: 'call Diana',
            ),
          ],
        ),
      ]);
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);
      final suggestions = await aiRepository.watchPendingSuggestions().first;

      expect(note, isNotNull);
      expect(
        note!.refinedText!.toLowerCase(),
        contains('meeting tomorrow at 10'),
      );
      expect(note.aiStatus, AiNoteStatus.succeeded);
      expect(suggestions.where((item) => item.kind == 'event'), isNotEmpty);
      expect(suggestions.where((item) => item.kind == 'task'), isNotEmpty);
    });

    test('does not add a fallback event when model returns only one task',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10 am, call Diana',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Meeting tomorrow at 10 am, call Diana',
          suggestions: <AiSuggestionDraft>[
            const AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana',
              category: AiCategory.task,
              extractedText: 'meeting tomorrow at 10 am, call Diana',
            ),
          ],
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(
        suggestions
            .where((item) => item.kind == 'event')
            .map((item) => item.title),
        isEmpty,
      );
      expect(
        suggestions
            .where((item) => item.kind == 'task')
            .map((item) => item.title),
        contains('Call Diana'),
      );
    });

    test('adds study category label and fallback title for passive study note',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'study db chapter for exam tomorrow',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Study DB chapter for exam tomorrow',
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);
      final suggestions = await aiRepository.watchPendingSuggestions().first;

      expect(note, isNotNull);
      expect(note!.title, 'Study DB chapter for exam tomorrow');
      expect(note.aiPrimaryCategory, isNotNull);
      expect(suggestions, isNotEmpty);
    });

    test('adds work category label for a German work note', () async {
      final noteId = await notesRepository.addNote(
        'Neue Notiz',
        'kunde projekt präsentation im büro',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Kunde Projekt Präsentation im Büro',
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);
      final suggestions = await aiRepository.watchPendingSuggestions().first;
      final labelSuggestion =
          suggestions.where((item) => item.kind == 'label').single;

      expect(note, isNotNull);
      expect(note!.aiPrimaryCategory, 'work');
      expect(labelSuggestion.title, 'Work');
      expect(labelSuggestion.category, 'work');
    });

    test('keeps reflective buy phrasing as personal note instead of shopping',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'buy life is nice\nbuy but a you should work harder',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Buy life is nice. Buy but you should work harder.',
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);
      final suggestions = await aiRepository.watchPendingSuggestions().first;
      final labelSuggestion =
          suggestions.where((item) => item.kind == 'label').single;

      expect(note, isNotNull);
      expect(note!.aiPrimaryCategory, 'personal');
      expect(labelSuggestion.title, 'Personal');
      expect(labelSuggestion.category, 'personal');
    });

    test('uses the Gemma command contract without local fallback', () async {
      final inference = _CapturingNoteInference(
        AiProcessResult.failure(
          stage: 'parse',
          error: 'AI returned invalid JSON.',
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
      );

      final result = await processor.interpretExplicitAction(
        text: 'buy milk, eggs, bread',
        commandIntent: AiCommandIntent.makeTask,
        requestedTitle: 'Chat Action',
      );

      final payload =
          jsonDecode(inference.lastRequestPayload!) as Map<String, dynamic>;
      expect(payload['operation_mode'], 'execute_command');
      expect(payload['input_text'], 'buy milk, eggs, bread');
      expect(payload.containsKey('text'), isFalse);
      expect(payload.containsKey('source_text'), isFalse);
      expect(result.isSuccess, isFalse);
      expect(result.suggestions, isEmpty);
    });
  });
}
