import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_image_input_preprocessor.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/ai_runtime_capabilities.dart';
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
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/note_photo_text_extractor.dart';
import 'package:path/path.dart' as p;

class _CapturingNoteInference
    implements NoteInference, MultimodalNoteInference {
  _CapturingNoteInference(this.result);

  final AiProcessResult result;
  String? lastRequestPayload;
  AiMultimodalRequest? lastMultimodalRequest;
  AiCommandIntent? lastFallbackCommandIntent;
  final List<String> requestPayloads = <String>[];
  final List<Duration?> requestTimeouts = <Duration?>[];
  int multimodalCallCount = 0;

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    lastRequestPayload = text;
    requestPayloads.add(text);
    requestTimeouts.add(requestTimeout);
    lastFallbackCommandIntent = fallbackCommandIntent;
    return result;
  }

  @override
  Future<AiProcessResult> processMultimodalNote(
    AiMultimodalRequest request, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    multimodalCallCount++;
    lastMultimodalRequest = request;
    return processNote(
      request.textPayload,
      fallbackCommandIntent: fallbackCommandIntent,
      modelFileName: modelFileName,
      backendType: backendType,
      runtimeProfileOverride: runtimeProfileOverride,
      requestTimeout: requestTimeout,
      cancelDrainTimeout: cancelDrainTimeout,
    );
  }
}

class _SequencedNoteInference implements NoteInference {
  _SequencedNoteInference(this.results);

  final List<AiProcessResult> results;
  final List<String> requestPayloads = <String>[];
  final List<Duration?> requestTimeouts = <Duration?>[];
  int _index = 0;

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    requestPayloads.add(text);
    requestTimeouts.add(requestTimeout);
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
  final List<Duration?> requestTimeouts = <Duration?>[];
  Duration? lastDelayedRequestTimeout;
  int _index = 0;

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    requestPayloads.add(text);
    requestTimeouts.add(requestTimeout);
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

class _FakeAiImageInputPreprocessor implements AiImageInputPreprocessor {
  _FakeAiImageInputPreprocessor({
    required this.image,
  });

  final AiImageInput? image;

  @override
  Future<AiImageInput?> prepare(String path) async => image;

  @override
  Future<List<AiImageInput>> prepareMany(Iterable<String> paths) async {
    final prepared = <AiImageInput>[];
    for (final path in paths) {
      final image = await prepare(path);
      if (image != null) {
        prepared.add(image);
      }
    }
    return prepared;
  }
}

class _NoActionHybridSafePolicy extends HybridSafePolicy {
  @override
  HybridSafeAnalysis analyze({
    required String text,
    required String currentTitle,
    required AiCommandIntent commandIntent,
  }) {
    return const HybridSafeAnalysis(
      noteIntentClass: NoteIntentClass.actionableMixed,
      decisionReason: 'stubbed actionable analysis without kinds',
      allowedKinds: <AiSuggestionKind>{},
      fallbackSuggestions: <AiSuggestionDraft>[],
      actionEvidence: HybridActionEvidence.none(),
    );
  }
}

class _TrackingAiRepository extends AiRepository {
  _TrackingAiRepository(super.db);

  int intermediateRefinementPersistCount = 0;
  int successPersistCount = 0;

  @override
  Future<bool> persistIntermediateRefinement({
    required int jobId,
    required int noteId,
    required int expectedRevision,
    required String resolvedTitle,
    required AiProcessResult result,
  }) {
    intermediateRefinementPersistCount++;
    return super.persistIntermediateRefinement(
      jobId: jobId,
      noteId: noteId,
      expectedRevision: expectedRevision,
      resolvedTitle: resolvedTitle,
      result: result,
    );
  }

  @override
  Future<bool> persistSuccess({
    required int jobId,
    required int noteId,
    required int expectedRevision,
    required String resolvedTitle,
    required AiProcessResult result,
  }) {
    successPersistCount++;
    return super.persistSuccess(
      jobId: jobId,
      noteId: noteId,
      expectedRevision: expectedRevision,
      resolvedTitle: resolvedTitle,
      result: result,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiNoteProcessor', () {
    late AppDatabase db;
    late _TrackingAiRepository aiRepository;
    late NotesRepository notesRepository;
    late Directory attachmentsRoot;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      aiRepository = _TrackingAiRepository(db);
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

    test('diagnostics exclude private action clauses and free-form model text',
        () async {
      const privateValues = <String>[
        'private-source-sentinel',
        'private-date-sentinel',
        'private-location-sentinel',
        'private-repeat-sentinel',
        'private-warning-sentinel',
        'private-decision-sentinel',
        'private-destination-sentinel',
        'private-suggestion-repeat-sentinel',
      ];
      final noteId = await notesRepository.addNote(
        'Private test',
        'Remember to call someone tomorrow.',
      );
      final inference = _CapturingNoteInference(AiProcessResult.success(
        refinedText: 'Remember to call someone tomorrow.',
        hasActions: true,
        actionClauses: <AiActionClause>[
          AiActionClause(
            sourceText: privateValues[0],
            dateTimeText: privateValues[1],
            locationText: privateValues[2],
            repeatText: privateValues[3],
            kindHint: AiSuggestionKind.task,
            confidence: 0.8,
          ),
        ],
        warnings: <String>[privateValues[4]],
        decisionReason: privateValues[5],
        suggestions: <AiSuggestionDraft>[
          AiSuggestionDraft(
            kind: AiSuggestionKind.task,
            title: 'Call someone',
            suggestedDestination: privateValues[6],
            repeatPattern: privateValues[7],
            dueAt: DateTime.utc(2031, 11, 12, 14, 35),
          ),
        ],
      ));
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
      );
      await processor.queueAndProcess(noteId, waitForCompletion: true);
      final events =
          AppDiagnosticsService.instance.recentEvents(scope: 'ai.note');
      final resultEvents = events.where((event) =>
          event.event == 'refine_only_result_received' ||
          event.event == 'explicit_command_result_received');
      expect(resultEvents, isNotEmpty);
      final encoded = jsonEncode(events.map((event) => event.data).toList());
      for (final value in privateValues) {
        expect(encoded, isNot(contains(value)));
      }
      final raw = resultEvents.last.data['rawResult'] as Map<String, Object?>;
      expect(raw['actionClauseCount'], 1);
      expect(raw['warningCount'], 1);
      expect(encoded, isNot(contains('2031-11-12T14:35')));
    });

    test('diagnostics exclude raw inference failures', () async {
      const privateError = 'private-error-sentinel';
      final noteId = await notesRepository.addNote(
        'Private test',
        'A personal thought that needs refinement.',
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: _CapturingNoteInference(AiProcessResult.failure(
          stage: 'private-stage-sentinel',
          error: privateError,
        )),
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
      );
      await processor.queueAndProcess(noteId, waitForCompletion: true);
      final events =
          AppDiagnosticsService.instance.recentEvents(scope: 'ai.note');
      expect(events.where((event) => event.event == 'ai_refinement_failed'),
          isNotEmpty);
      expect(jsonEncode(events.map((event) => event.data).toList()),
          isNot(contains(privateError)));
      expect(jsonEncode(events.map((event) => event.data).toList()),
          isNot(contains('private-stage-sentinel')));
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

    test('drops OCR lines already present in the note body before prompting',
        () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_ocr_dedupe_note_body',
      );
      addTearDown(() async {
        if (await tempDirectory.exists()) {
          await tempDirectory.delete(recursive: true);
        }
      });
      final sourceImage = File(p.join(tempDirectory.path, 'receipt.jpg'));
      await sourceImage.writeAsBytes(const <int>[1, 3, 3, 7]);

      final noteId = await notesRepository.addNote(
        'Meeting Scan',
        'Team sync Friday 18:00 room B',
        attachmentSourcePaths: <String>[sourceImage.path],
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(refinedText: 'Team sync Friday 18:00 room B'),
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
      expect(payload['input_text'], 'Team sync Friday 18:00 room B');
      expect(payload.containsKey('ocr_text'), isFalse);
    });

    test('keeps only new OCR lines that are not already in the note body',
        () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_ocr_partial_dedupe',
      );
      addTearDown(() async {
        if (await tempDirectory.exists()) {
          await tempDirectory.delete(recursive: true);
        }
      });
      final sourceImage = File(p.join(tempDirectory.path, 'flyer.jpg'));
      await sourceImage.writeAsBytes(const <int>[2, 4, 6, 8]);

      final noteId = await notesRepository.addNote(
        'New Note',
        'Team sync Friday 18:00 room B',
        attachmentSourcePaths: <String>[sourceImage.path],
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(refinedText: 'Team sync Friday 18:00 room B'),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        photoTextExtractor: const _FakeNotePhotoTextExtractor(
          text: 'Team sync Friday 18:00 room B\nBring projector cable',
        ),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final payload =
          jsonDecode(inference.requestPayloads.first) as Map<String, dynamic>;
      expect(payload['ocr_text'], 'Bring projector cable');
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

    test(
        'uses a note-oriented image-only source mode when the note body is empty',
        () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_image_only_note',
      );
      addTearDown(() async {
        if (await tempDirectory.exists()) {
          await tempDirectory.delete(recursive: true);
        }
      });
      final sourceImage = File(p.join(tempDirectory.path, 'object.jpg'));
      await sourceImage.writeAsBytes(const <int>[9, 8, 7, 6]);

      final noteId = await notesRepository.addNote(
        'New Note',
        '',
        attachmentSourcePaths: <String>[sourceImage.path],
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(refinedText: 'Photo attached.'),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        photoTextExtractor: const _FakeNotePhotoTextExtractor(text: ''),
        runtimeCapabilitiesResolver: () => const AiRuntimeCapabilities(
          supportsTextChat: true,
          supportsTextNoteRefine: true,
          supportsImageChat: false,
          supportsImageNoteRefine: true,
        ),
        imageInputPreprocessor: _FakeAiImageInputPreprocessor(
          image: AiImageInput(
            path: '/tmp/object.jpg',
            bytes: Uint8List.fromList(const <int>[9, 8, 7, 6]),
            mimeType: 'image/jpeg',
            width: 0,
            height: 0,
          ),
        ),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final payload = jsonDecode(inference.lastMultimodalRequest!.textPayload)
          as Map<String, dynamic>;
      expect(payload['input_text'], isEmpty);
      expect(payload['note_source_mode'], 'image_only');
    });

    test('filters noisy OCR into compact note evidence before prompting',
        () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_ocr_evidence_filter',
      );
      addTearDown(() async {
        if (await tempDirectory.exists()) {
          await tempDirectory.delete(recursive: true);
        }
      });
      final sourceImage = File(p.join(tempDirectory.path, 'worksheet.jpg'));
      await sourceImage.writeAsBytes(const <int>[4, 2, 4, 2]);

      final noteId = await notesRepository.addNote(
        'New Note',
        '',
        attachmentSourcePaths: <String>[sourceImage.path],
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
            refinedText: 'Distributed Systems exercise note'),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        photoTextExtractor: const _FakeNotePhotoTextExtractor(
          text:
              'Distributed Systems\nExercise Sheet 5\nTuesday 11:45 - 13:15\n!! @@ ##\n2nd Assessed Exercise\nDistributed Systems',
        ),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final payload =
          jsonDecode(inference.requestPayloads.first) as Map<String, dynamic>;
      expect(payload['note_source_mode'], 'image_evidence_only');
      expect(payload['ocr_text'], contains('Distributed Systems'));
      expect(payload['ocr_text'], contains('Tuesday 11:45 - 13:15'));
      expect(payload['ocr_text'], isNot(contains('!! @@ ##')));
      expect(payload['image_evidence_summary'], isNotNull);
      expect(
        payload['image_evidence_summary'],
        contains('Tuesday 11:45 - 13:15'),
      );
    });

    test('uses multimodal note inference when image note capability is enabled',
        () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_multimodal_note',
      );
      addTearDown(() async {
        if (await tempDirectory.exists()) {
          await tempDirectory.delete(recursive: true);
        }
      });
      final sourceImage = File(p.join(tempDirectory.path, 'object.jpg'));
      await sourceImage.writeAsBytes(const <int>[9, 8, 7, 6]);

      final noteId = await notesRepository.addNote(
        'Object note',
        'describe this image',
        attachmentSourcePaths: <String>[sourceImage.path],
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(refinedText: 'Describe this image'),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        photoTextExtractor: const _FakeNotePhotoTextExtractor(text: ''),
        runtimeCapabilitiesResolver: () => const AiRuntimeCapabilities(
          supportsTextChat: true,
          supportsTextNoteRefine: true,
          supportsImageChat: false,
          supportsImageNoteRefine: true,
        ),
        imageInputPreprocessor: _FakeAiImageInputPreprocessor(
          image: AiImageInput(
            path: '/tmp/object.jpg',
            bytes: Uint8List.fromList(const <int>[9, 8, 7, 6]),
            mimeType: 'image/jpeg',
            width: 0,
            height: 0,
          ),
        ),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      expect(inference.multimodalCallCount, greaterThanOrEqualTo(1));
      expect(inference.lastMultimodalRequest, isNotNull);
      expect(inference.lastMultimodalRequest!.images, hasLength(1));
      final payload = jsonDecode(inference.lastMultimodalRequest!.textPayload)
          as Map<String, dynamic>;
      expect(payload['input_text'], 'describe this image');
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
      expect(aiRepository.intermediateRefinementPersistCount, 0);
      expect(aiRepository.successPersistCount, 1);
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
      expect(aiRepository.intermediateRefinementPersistCount, 0);
      expect(aiRepository.successPersistCount, 1);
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
          hasActions: true,
          actionClauses: const <AiActionClause>[
            AiActionClause(
              kindHint: AiSuggestionKind.event,
              sourceText: 'meeting tomorrow at 10 about the visa documents',
              dateTimeText: 'tomorrow at 10',
              confidence: 0.81,
            ),
            AiActionClause(
              kindHint: AiSuggestionKind.task,
              sourceText: 'call Diana about the missing passport copy',
              confidence: 0.74,
            ),
          ],
        ),
        AiProcessResult.success(
          refinedText:
              'Meeting tomorrow at 10 about the visa documents and client handoff, call Diana about the missing passport copy, and review the supporting files before leaving',
          suggestions: <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Meeting tomorrow at 10',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              startAt: DateTime(2026, 4, 26, 10),
              endAt: DateTime(2026, 4, 26, 11),
              extractedText: 'meeting tomorrow at 10 about the visa documents',
            ),
            const AiSuggestionDraft(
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

      expect(inference.requestPayloads.length, greaterThanOrEqualTo(2));
      final refinePayload =
          jsonDecode(inference.requestPayloads.first) as Map<String, dynamic>;
      final extractPayload =
          jsonDecode(inference.requestPayloads[1]) as Map<String, dynamic>;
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
      expect(extractPayload['has_actions'], isTrue);
      expect(extractPayload['action_context'], isA<List<dynamic>>());
      final actionContext = extractPayload['action_context'] as List<dynamic>;
      expect(actionContext.length, greaterThanOrEqualTo(2));
      expect(
        actionContext
            .whereType<Map<dynamic, dynamic>>()
            .map((item) => item['source_text'])
            .whereType<String>(),
        contains('meeting tomorrow at 10 about the visa documents'),
      );
      expect(aiRepository.intermediateRefinementPersistCount, 1);
      expect(aiRepository.successPersistCount, 1);
    });

    test(
        'reruns action analysis on refined text before extraction gating when the raw note was typo-heavy',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meting tomorow 10 with sara and cal diana after',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Meeting tomorrow at 10 with Sara. Call Diana after.',
          noteIntentClass: NoteIntentClass.passiveNote,
        ),
        AiProcessResult.success(
          refinedText: 'Meeting tomorrow at 10 with Sara. Call Diana after.',
          suggestions: <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Meeting tomorrow at 10 with Sara',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              startAt: DateTime(2026, 4, 26, 10),
              endAt: DateTime(2026, 4, 26, 11),
              extractedText: 'meeting tomorrow at 10 with sara',
            ),
            const AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana after',
              category: AiCategory.task,
              suggestedDestination: 'today',
              extractedText: 'call Diana after',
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
      final extractPayload =
          jsonDecode(inference.requestPayloads.last) as Map<String, dynamic>;
      final suggestions = await aiRepository.watchPendingSuggestions().first;

      expect(extractPayload['operation_mode'], 'extract_actions');
      expect(extractPayload['allowed_kinds'],
          containsAll(<String>['event', 'task']));
      expect(suggestions.where((item) => item.kind == 'event'), isNotEmpty);
      expect(suggestions.where((item) => item.kind == 'task'), isNotEmpty);
    });

    test(
        'runs extraction from refine-pass action clauses even when initial analysis missed allowed kinds',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'idea maybe later but also call Diana tomorrow',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Idea for later. Call Diana tomorrow.',
          noteIntentClass: NoteIntentClass.actionableMixed,
          hasActions: true,
          actionClauses: const <AiActionClause>[
            AiActionClause(
              kindHint: AiSuggestionKind.task,
              sourceText: 'call Diana tomorrow',
              dateTimeText: 'tomorrow',
              confidence: 0.72,
            ),
          ],
        ),
        AiProcessResult.success(
          refinedText: 'Idea for later. Call Diana tomorrow.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana tomorrow',
              category: AiCategory.task,
              suggestedDestination: 'today',
              extractedText: 'call Diana tomorrow',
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
      final extractPayload =
          jsonDecode(inference.requestPayloads.last) as Map<String, dynamic>;
      expect(extractPayload['operation_mode'], 'extract_actions');
      expect(extractPayload['allowed_kinds'], contains('task'));
      expect((extractPayload['action_context'] as List<dynamic>).length, 1);
    });

    test(
        'runs compact extraction when refine marks actionable mixed but no specific kinds are available',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'this note needs ai recovery',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Send Diana the updated presentation tomorrow.',
          noteIntentClass: NoteIntentClass.actionableMixed,
        ),
        AiProcessResult.success(
          refinedText: 'Send Diana the updated presentation tomorrow.',
          noteIntentClass: NoteIntentClass.actionableMixed,
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Send Diana the updated presentation',
              category: AiCategory.task,
              suggestedDestination: 'today',
              extractedText: 'send Diana the updated presentation tomorrow',
            ),
          ],
        ),
      ]);
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: _NoActionHybridSafePolicy(),
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 50),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      expect(inference.requestPayloads, hasLength(2));
      final extractPayload =
          jsonDecode(inference.requestPayloads.last) as Map<String, dynamic>;
      final note = await notesRepository.getNoteById(noteId);

      expect(extractPayload['operation_mode'], 'extract_actions');
      expect(
        extractPayload['allowed_kinds'],
        containsAll(<String>['task', 'event', 'routine']),
      );
      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
    });

    test(
        'runs compact extraction when the refine result is actionable mixed without action clauses',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'idea maybe later but also call Diana tomorrow',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Idea for later. Call Diana tomorrow.',
          noteIntentClass: NoteIntentClass.actionableMixed,
          hasActions: true,
          actionClauses: const <AiActionClause>[],
        ),
        AiProcessResult.success(
          refinedText: 'Idea for later. Call Diana tomorrow.',
          noteIntentClass: NoteIntentClass.actionableMixed,
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana tomorrow',
              category: AiCategory.task,
              suggestedDestination: 'week',
              extractedText: 'call Diana tomorrow',
            ),
          ],
        ),
      ]);
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: _NoActionHybridSafePolicy(),
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 50),
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      expect(inference.requestPayloads, hasLength(2));
      final extractPayload =
          jsonDecode(inference.requestPayloads.last) as Map<String, dynamic>;
      expect(extractPayload['operation_mode'], 'extract_actions');
      expect(
        extractPayload['allowed_kinds'],
        containsAll(<String>['task', 'event', 'routine']),
      );
    });

    test(
        'runs action extraction when refine-only downgrades actionable note to passive',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10 about the launch plan, call Diana about the missing slides, and review the checklist before the client update',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText:
              'Meeting tomorrow at 10 about the launch plan. Call Diana about the missing slides. Review the checklist before the client update.',
          noteIntentClass: NoteIntentClass.passiveNote,
        ),
        AiProcessResult.success(
          refinedText:
              'Meeting tomorrow at 10 about the launch plan. Call Diana about the missing slides. Review the checklist before the client update.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Meeting tomorrow at 10',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              extractedText: 'meeting tomorrow at 10 about the launch plan',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana about the missing slides',
              category: AiCategory.task,
              suggestedDestination: 'week',
              extractedText: 'call Diana about the missing slides',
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

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(inference.requestPayloads, hasLength(2));
      final extractPayload =
          jsonDecode(inference.requestPayloads.last) as Map<String, dynamic>;
      expect(extractPayload['operation_mode'], 'extract_actions');
      expect(suggestions.where((item) => item.kind == 'event'), isNotEmpty);
      expect(suggestions.where((item) => item.kind == 'task'), isNotEmpty);
    });

    test(
        'retries a borderline large note with a reduced LiteRT payload after context-window overflow',
        () async {
      final originalText = List<String>.filled(
        48,
        'The quiet library corner still feels like the right place to revisit this notebook idea because the opening paragraph should stay personal and reflective.',
      ).join(' ');
      final noteId = await notesRepository.addNote('Large Note', originalText);
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.failure(
          stage: 'native',
          error:
              'LiteRT-LM note prompt is too large for current context window.',
        ),
        AiProcessResult.success(
          refinedText:
              'The quiet library corner still feels like the right place to revisit this notebook idea.',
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
      final firstPayload =
          jsonDecode(inference.requestPayloads.first) as Map<String, dynamic>;
      final secondPayload =
          jsonDecode(inference.requestPayloads.last) as Map<String, dynamic>;
      final note = await notesRepository.getNoteById(noteId);

      expect(firstPayload['input_text'], originalText);
      expect(
        secondPayload['input_text'] as String,
        contains('[Middle of long note omitted for local AI context safety.]'),
      );
      expect(
        (secondPayload['input_text'] as String).length,
        lessThan((firstPayload['input_text'] as String).length),
      );
      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(
        note.refinedText,
        'The quiet library corner still feels like the right place to revisit this notebook idea.',
      );
    });

    test('uses a reduced LiteRT payload immediately for obviously huge notes',
        () async {
      final originalText = List<String>.filled(
        96,
        'The quiet library corner still feels like the right place to revisit this notebook idea because the opening paragraph should stay personal and reflective.',
      ).join(' ');
      final noteId = await notesRepository.addNote('Huge Note', originalText);
      final inference = _CapturingNoteInference(
        AiProcessResult.success(refinedText: 'Refined huge note.'),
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
      final payload =
          jsonDecode(inference.requestPayloads.first) as Map<String, dynamic>;
      final promptText = payload['input_text'] as String;

      expect(
        promptText,
        contains('[Middle of long note omitted for local AI context safety.]'),
      );
      expect(promptText.length, lessThan(originalText.length));
    });

    test(
        'does not accept label-only extraction when analysis expected action kinds',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'prepare the budget notes for tomorrow morning and send the update to Mira before the planning meeting',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText:
              'Prepare the budget notes for tomorrow morning and send the update to Mira before the planning meeting.',
          noteIntentClass: NoteIntentClass.passiveNote,
        ),
        AiProcessResult.success(
          refinedText:
              'Prepare the budget notes for tomorrow morning and send the update to Mira before the planning meeting.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.label,
              title: 'Work',
              category: AiCategory.work,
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

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(inference.requestPayloads, hasLength(2));
      expect(suggestions.where((item) => item.kind == 'label'), isNotEmpty);
      expect(suggestions.where((item) => item.kind == 'task'), isNotEmpty);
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

    test('recovers confirmation suggestions for short obvious action notes',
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
      expect(suggestions.where((item) => item.kind == 'event'), isNotEmpty);
      expect(suggestions.where((item) => item.kind == 'task'), isNotEmpty);
    });

    test('parses multiline explicit note command at the start of the note',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'ai make task\nbuy milk tomorrow',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Buy milk tomorrow.',
          commandIntent: AiCommandIntent.makeTask,
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy milk tomorrow',
              category: AiCategory.shopping,
              commandIntent: AiCommandIntent.makeTask,
              extractedText: 'buy milk tomorrow',
            ),
          ],
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: _NoActionHybridSafePolicy(),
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
      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(payload['operation_mode'], 'execute_command');
      expect(payload['input_text'], 'buy milk tomorrow');
      expect(
        suggestions
            .where((item) => item.kind == 'task')
            .map((item) => item.title),
        contains('Buy milk tomorrow'),
      );
    });

    test(
        'recovers an all-day event schedule from an explicit calendar date in the note',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'company offsite on 30/12/2026',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Company offsite on 30/12/2026.',
        ),
        AiProcessResult.success(
          refinedText: 'Company offsite on 30/12/2026.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Company offsite',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              extractedText: 'company offsite on 30/12/2026',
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

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      final event = suggestions.where((item) => item.kind == 'event').single;
      final metadata = AiSuggestionDraft.decodeMetadataJson(event.metadataJson);

      expect(event.dueAt, DateTime(2026, 12, 30));
      expect(event.startAt, isNull);
      expect(event.endAt, DateTime(2026, 12, 31));
      expect(AiSuggestionDraft.parseAllDay(metadata['all_day']), isTrue);
    });

    test(
        'compact event date_text time_text becomes a scheduled event suggestion',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'team sync tomorrow at 10 with Sara in room B',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Team sync tomorrow at 10 with Sara in room B.',
          noteIntentClass: NoteIntentClass.actionableMixed,
          hasActions: true,
          actionClauses: const <AiActionClause>[
            AiActionClause(
              kindHint: AiSuggestionKind.event,
              sourceText: 'team sync tomorrow at 10 with Sara in room B',
              dateTimeText: 'tomorrow at 10',
              locationText: 'room B',
              confidence: 0.85,
            ),
          ],
        ),
        AiProcessResult.fromActionExtractionResponse(
          '{"suggestions":[{"kind":"event","title":"Team sync with Sara","category":"event","date_text":"tomorrow","time_text":"10:00","location":"room B"}]}',
          fallbackCommandIntent: AiCommandIntent.none,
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
      final eventSuggestion =
          suggestions.firstWhere((item) => item.kind == 'event');
      final metadata =
          AiSuggestionDraft.decodeMetadataJson(eventSuggestion.metadataJson);

      expect(eventSuggestion.startAt ?? eventSuggestion.dueAt, isNotNull);
      expect(eventSuggestion.endAt, isNotNull);
      expect(AiSuggestionDraft.parseAllDay(metadata['all_day']), isNot(true));
    });

    test('deduplicates overlapping event suggestions on the same schedule',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'team sync tomorrow at 10 with Sara in room B',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Team sync tomorrow at 10 with Sara in room B.',
        ),
        AiProcessResult.success(
          refinedText: 'Team sync tomorrow at 10 with Sara in room B.',
          suggestions: <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Team sync with Sara',
              details: 'room B',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              startAt: DateTime(2026, 4, 26, 10),
              endAt: DateTime(2026, 4, 26, 11),
              extractedText: 'team sync tomorrow at 10 with Sara in room B',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Team sync with Sara in room B',
              details: 'team sync room B',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              startAt: DateTime(2026, 4, 26, 10),
              endAt: DateTime(2026, 4, 26, 11),
              extractedText: 'team sync tomorrow at 10 with Sara',
            ),
          ],
        ),
      ]);
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        currentLanguageCodeResolver: () => 'de',
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(suggestions.where((item) => item.kind == 'event'), hasLength(1));
    });

    test('compact event without schedule is rejected', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'team sync with Sara sometime later',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Team sync with Sara sometime later.',
          noteIntentClass: NoteIntentClass.actionableMixed,
          hasActions: true,
          actionClauses: const <AiActionClause>[
            AiActionClause(
              kindHint: AiSuggestionKind.event,
              sourceText: 'team sync with Sara sometime later',
              confidence: 0.63,
            ),
          ],
        ),
        AiProcessResult.fromActionExtractionResponse(
          '{"suggestions":[{"kind":"event","title":"Team sync with Sara","category":"event"}]}',
          fallbackCommandIntent: AiCommandIntent.none,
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
      expect(suggestions.where((item) => item.kind == 'event'), isEmpty);
    });

    test('drops calendar suggestions that still have no structured schedule',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'plan the annual meetup someday',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Plan the annual meetup someday.',
        ),
        AiProcessResult.success(
          refinedText: 'Plan the annual meetup someday.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Annual meetup',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              extractedText: 'annual meetup',
            ),
          ],
        ),
      ]);
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        currentLanguageCodeResolver: () => 'de',
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(suggestions.where((item) => item.kind == 'event'), isEmpty);
    });

    test('keeps all task suggestions for a short multi-action list', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'buy milk, buy eggs, buy bread',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Buy milk, buy eggs, and buy bread.',
        ),
        AiProcessResult.success(
          refinedText: 'Buy milk, buy eggs, and buy bread.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy milk',
              category: AiCategory.shopping,
              extractedText: 'buy milk',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy eggs',
              category: AiCategory.shopping,
              extractedText: 'buy eggs',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy bread',
              category: AiCategory.shopping,
              extractedText: 'buy bread',
            ),
          ],
        ),
      ]);
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        currentLanguageCodeResolver: () => 'de',
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(
        suggestions
            .where((item) => item.kind == 'task')
            .map((item) => item.title),
        containsAll(const <String>['Buy milk', 'Buy eggs', 'Buy bread']),
      );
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

    test('recovers safe action drafts when action extraction is malformed',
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
      final recoveredSuggestion = suggestions
          .firstWhere((item) => item.kind == 'event' || item.kind == 'task');
      final metadata = AiSuggestionDraft.decodeMetadataJson(
          recoveredSuggestion.metadataJson);

      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(note.refinedText, contains('Meeting tomorrow at 10'));
      expect(note.aiError, isNull);
      expect(suggestions.where((item) => item.kind != 'label'), isNotEmpty);
      expect(metadata['recovered_action_suggestions'], isTrue);
      expect(metadata['action_extract_failure_stage'], 'parse');
      expect(inference.requestPayloads, hasLength(2));
    });

    test('recovered action diagnostics exclude an unknown extraction stage',
        () async {
      const privateStage = 'private-extraction-stage-sentinel';
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10, call Diana about the passport copy',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText:
              'Meeting tomorrow at 10. Call Diana about the passport copy.',
        ),
        AiProcessResult.failure(
          stage: privateStage,
          error: 'Synthetic model failure.',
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
      final recoveredSuggestion = suggestions
          .firstWhere((item) => item.kind == 'event' || item.kind == 'task');
      final metadata = AiSuggestionDraft.decodeMetadataJson(
          recoveredSuggestion.metadataJson);

      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(note.refinedText, contains('Meeting tomorrow at 10'));
      expect(note.aiError, isNull);
      expect(suggestions.where((item) => item.kind != 'label'), isNotEmpty);
      expect(metadata['recovered_action_suggestions'], isTrue);
      expect(metadata['action_extract_failure_stage'], privateStage);
      final events =
          AppDiagnosticsService.instance.recentEvents(scope: 'ai.note');
      expect(jsonEncode(events.map((event) => event.data).toList()),
          isNot(contains(privateStage)));
      final recoveredEvent =
          events.lastWhere((event) => event.event == 'ai_refinement_succeeded');
      expect(recoveredEvent.data['actionExtractFailureStage'], 'unknown');
      expect(inference.requestPayloads, hasLength(2));
    });

    test(
        'recovers pending action suggestions after watchdog-expired extraction timeout',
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
      final recoveredTask =
          suggestions.firstWhere((item) => item.kind == 'task');
      final recoveredEvent =
          suggestions.firstWhere((item) => item.kind == 'event');
      final taskMetadata =
          AiSuggestionDraft.decodeMetadataJson(recoveredTask.metadataJson);
      final eventMetadata =
          AiSuggestionDraft.decodeMetadataJson(recoveredEvent.metadataJson);
      final actionableCount =
          suggestions.where((item) => item.kind != 'label').length;

      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(note.refinedText, contains('Meeting tomorrow at 10'));
      expect(note.aiError, isNull);
      expect(suggestions.where((item) => item.kind == 'event'), isNotEmpty);
      expect(suggestions.where((item) => item.kind == 'task'), isNotEmpty);
      expect(recoveredEvent.startAt ?? recoveredEvent.dueAt, isNotNull);
      expect(taskMetadata['recovered_action_suggestions'], isTrue);
      expect(taskMetadata['action_recovery_source'], 'fallback_suggestions');
      expect(taskMetadata['action_recovery_count'], actionableCount);
      expect(taskMetadata['action_extract_failure_stage'], 'timeout');
      expect(eventMetadata['recovered_action_suggestions'], isTrue);
      expect(eventMetadata['action_recovery_source'], 'fallback_suggestions');
      expect(eventMetadata['action_recovery_count'], actionableCount);
      expect(eventMetadata['action_extract_failure_stage'], 'timeout');
      expect(inference.lastDelayedRequestTimeout, isNotNull);
      expect(inference.requestPayloads, hasLength(4));
    });

    test(
        'extends refine and extraction watchdog budgets after prior runtime timeout pressure',
        () async {
      final firstNoteId = await notesRepository.addNote(
        'Timeout note',
        'this note should fail once',
      );
      final secondNoteId = await notesRepository.addNote(
        'Action note',
        'meeting tomorrow at 10, call Diana',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.failure(
          stage: 'timeout',
          error:
              'AI note processing exceeded the note time budget and did not stop cleanly.',
        ),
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
              suggestedDestination: 'today',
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

      await processor.queueAndProcess(firstNoteId, waitForCompletion: true);
      await processor.queueAndProcess(secondNoteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(secondNoteId);
      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(inference.requestTimeouts, hasLength(3));
      expect(inference.requestTimeouts[0], const Duration(seconds: 45));
      expect(inference.requestTimeouts[1], const Duration(seconds: 50));
      expect(inference.requestTimeouts[2], const Duration(seconds: 45));
    });

    test(
        'recovers an event after extraction timeout only when schedule normalization succeeds',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'company offsite on 30/12/2026',
      );
      final inference = _DelayedSequencedNoteInference(
        results: <AiProcessResult>[
          AiProcessResult.success(
            refinedText: 'Company offsite on 30/12/2026.',
          ),
          AiProcessResult.failure(
            stage: 'parse',
            error: 'AI returned invalid JSON.',
            recoveredFromPartialResponse: true,
          ),
          AiProcessResult.success(
            refinedText: 'Company offsite on 30/12/2026.',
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
      final event = suggestions.firstWhere((item) => item.kind == 'event');
      final metadata = AiSuggestionDraft.decodeMetadataJson(event.metadataJson);

      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(event.dueAt, DateTime(2026, 12, 30));
      expect(event.startAt, isNull);
      expect(event.endAt, DateTime(2026, 12, 31));
      expect(AiSuggestionDraft.parseAllDay(metadata['all_day']), isTrue);
      expect(metadata['recovered_action_suggestions'], isTrue);
      expect(metadata['action_extract_failure_stage'], 'timeout');
    });

    test(
        'keeps refined text but fails when extraction timeout leaves event drafts without schedule',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting with Diana next month',
      );
      final inference = _DelayedSequencedNoteInference(
        results: <AiProcessResult>[
          AiProcessResult.success(
            refinedText: 'Meeting with Diana next month.',
          ),
          AiProcessResult.failure(
            stage: 'parse',
            error: 'AI returned invalid JSON.',
            recoveredFromPartialResponse: true,
          ),
          AiProcessResult.success(
            refinedText: 'Meeting with Diana next month.',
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
      expect(note.refinedText, contains('Meeting with Diana next month'));
      expect(note.aiError, contains('did not finish'));
      expect(suggestions.where((item) => item.kind == 'event'), isEmpty);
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
      final eventSuggestion =
          suggestions.where((item) => item.kind == 'event').single;

      expect(note, isNotNull);
      expect(
        note!.refinedText!.toLowerCase(),
        contains('meeting tomorrow at 10'),
      );
      expect(note.aiStatus, AiNoteStatus.succeeded);
      expect(suggestions.where((item) => item.kind == 'event'), isNotEmpty);
      expect(suggestions.where((item) => item.kind == 'task'), isNotEmpty);
      expect(eventSuggestion.startAt ?? eventSuggestion.dueAt, isNotNull);
    });

    test('deduplicates repeated task suggestions before persistence', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'buy milk',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Buy milk.',
        ),
        AiProcessResult.success(
          refinedText: 'Buy milk.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy milk',
              category: AiCategory.shopping,
              suggestedDestination: 'today',
              extractedText: 'buy milk',
              confidence: 0.94,
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy milk',
              category: AiCategory.shopping,
              suggestedDestination: 'today',
              extractedText: 'buy milk',
              confidence: 0.79,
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

      final suggestions = await aiRepository.watchPendingSuggestions().first;

      expect(suggestions.where((item) => item.kind == 'task'), hasLength(1));
    });

    test('deduplicates repeated event suggestions with the same schedule',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10 with Diana',
      );
      final startAt = DateTime(2026, 4, 16, 10);
      final endAt = DateTime(2026, 4, 16, 11);
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Meeting tomorrow at 10 with Diana.',
        ),
        AiProcessResult.success(
          refinedText: 'Meeting tomorrow at 10 with Diana.',
          suggestions: <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Meeting with Diana',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              extractedText: 'meeting tomorrow at 10 with Diana',
              startAt: startAt,
              endAt: endAt,
              confidence: 0.93,
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.event,
              title: 'Meeting with Diana',
              category: AiCategory.event,
              suggestedDestination: 'calendar',
              extractedText: 'meeting tomorrow at 10 with Diana',
              startAt: startAt,
              endAt: endAt,
              confidence: 0.72,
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

      final suggestions = await aiRepository.watchPendingSuggestions().first;

      expect(suggestions.where((item) => item.kind == 'event'), hasLength(1));
    });

    test('preserves distinct shopping items after deduplication', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'buy milk, eggs, bread',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Buy milk, eggs, and bread.',
        ),
        AiProcessResult.success(
          refinedText: 'Buy milk, eggs, and bread.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy milk',
              category: AiCategory.shopping,
              suggestedDestination: 'today',
              extractedText: 'buy milk',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy eggs',
              category: AiCategory.shopping,
              suggestedDestination: 'today',
              extractedText: 'buy eggs',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy bread',
              category: AiCategory.shopping,
              suggestedDestination: 'today',
              extractedText: 'buy bread',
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

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(
        suggestions
            .where((item) => item.kind == 'task')
            .map((item) => item.title),
        containsAll(const <String>['Buy milk', 'Buy eggs', 'Buy bread']),
      );
      expect(suggestions.where((item) => item.kind == 'task'), hasLength(3));
    });

    test('deduplicates repeated label suggestions before persistence',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'office market printer paper',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Office market printer paper.',
        ),
        AiProcessResult.success(
          refinedText: 'Office market printer paper.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.label,
              title: 'Work',
              category: AiCategory.work,
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.label,
              title: 'work.',
              category: AiCategory.work,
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

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(suggestions.where((item) => item.kind == 'label'), hasLength(1));
    });

    test(
        'deduplicates repeated task suggestions even when extracted text differs',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'idea maybe later but also call Diana tomorrow',
      );
      final inference = _SequencedNoteInference(<AiProcessResult>[
        AiProcessResult.success(
          refinedText: 'Idea for later. Call Diana tomorrow.',
          noteIntentClass: NoteIntentClass.actionableMixed,
          hasActions: true,
          actionClauses: const <AiActionClause>[],
        ),
        AiProcessResult.success(
          refinedText: 'Idea for later. Call Diana tomorrow.',
          noteIntentClass: NoteIntentClass.actionableMixed,
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana tomorrow',
              category: AiCategory.task,
              suggestedDestination: 'week',
              extractedText: 'call Diana tomorrow',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana tomorrow.',
              category: AiCategory.task,
              suggestedDestination: 'week',
              extractedText: 'remember to call Diana tomorrow about it',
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

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      expect(suggestions.where((item) => item.kind == 'task'), hasLength(1));
    });

    test('recovers a missing event when model returns only the task', () async {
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
        isNotEmpty,
      );
      expect(
        suggestions
            .where((item) => item.kind == 'task')
            .map((item) => item.title),
        contains('Call Diana'),
      );
    });

    test('recovers task suggestions from preparation wording', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'we should prepare slides for client review',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'We should prepare slides for client review.',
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
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(suggestions.where((item) => item.kind == 'task'), isNotEmpty);
      expect(suggestions.where((item) => item.kind == 'label'), isNotEmpty);
    });

    test('keeps passive meeting thoughts note-only with a label', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting thoughts were strange today',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Meeting thoughts were strange today.',
          noteIntentClass: NoteIntentClass.passiveNote,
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
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(suggestions.where((item) => item.kind == 'event'), isEmpty);
      expect(suggestions.where((item) => item.kind == 'task'), isEmpty);
      expect(suggestions.where((item) => item.kind == 'label'), isNotEmpty);
    });

    test('adds fallback title category and label for generic passive notes',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'blue note',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Blue note.',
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
      expect(note!.title, 'Blue note.');
      expect(note.aiPrimaryCategory, 'personal');
      expect(suggestions.where((item) => item.kind == 'label'), isNotEmpty);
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

    test('adds arabic category label titles when arabic is selected', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'client project presentation in the office',
      );
      final inference = _CapturingNoteInference(
        AiProcessResult.success(
          refinedText: 'Client project presentation in the office.',
        ),
      );
      final processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        currentLanguageCodeResolver: () => 'ar',
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final suggestions = await aiRepository.watchPendingSuggestions().first;
      final labelSuggestion =
          suggestions.where((item) => item.kind == 'label').single;

      expect(labelSuggestion.title, 'عمل');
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
