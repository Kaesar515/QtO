import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_job_status.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

Future<void> _waitForCondition(
  bool Function() condition, {
  Duration timeout = const Duration(milliseconds: 250),
  Duration pollInterval = const Duration(milliseconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TestFailure('Condition not reached within $timeout.');
    }
    await Future<void>.delayed(pollInterval);
  }
}

class _BlockingNoteInference implements NoteInference {
  final List<String> requestPayloads = <String>[];
  final List<Completer<void>> _gates = <Completer<void>>[];
  int activeCalls = 0;
  int maxActiveCalls = 0;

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
    activeCalls++;
    if (activeCalls > maxActiveCalls) {
      maxActiveCalls = activeCalls;
    }
    final gate = Completer<void>();
    _gates.add(gate);
    await gate.future;
    activeCalls--;
    return AiProcessResult.success(refinedText: 'Clean note');
  }

  void releaseNext() {
    final gate = _gates.removeAt(0);
    if (!gate.isCompleted) {
      gate.complete();
    }
  }
}

class _ThrowingNoteInference implements NoteInference {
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
    throw StateError('queue exploded');
  }
}

class _ThermalPauseThenSuccessNoteInference implements NoteInference {
  _ThermalPauseThenSuccessNoteInference({
    required this.blockedUntil,
  });

  final DateTime blockedUntil;
  int callCount = 0;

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
    callCount++;
    if (callCount == 1) {
      throw AiThermalBlockedException(
        message:
            'Device is cooling down until ${blockedUntil.toIso8601String()}.',
        blockedUntil: blockedUntil,
        pauseReason: 'thermal_cooldown',
      );
    }
    return AiProcessResult.success(refinedText: 'Call Sara tomorrow');
  }
}

class _YieldingNoteInference implements NoteInference {
  int callCount = 0;
  final Completer<void> cancelGate = Completer<void>();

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
    callCount++;
    if (callCount == 1) {
      await cancelGate.future;
      return AiProcessResult.failure(
        stage: 'cancelled',
        error: 'Inference cancelled',
      );
    }
    return AiProcessResult.success(
      refinedText: 'Call Sara tomorrow and prepare the report',
    );
  }

  void cancel() {
    if (!cancelGate.isCompleted) {
      cancelGate.complete();
    }
  }
}

class _LateCancelTailNoteInference implements NoteInference {
  final Completer<void> _cancelRequested = Completer<void>();
  final Completer<void> firstSettled = Completer<void>();
  final Completer<void> secondStarted = Completer<void>();
  int callCount = 0;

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
    callCount++;
    if (callCount == 1) {
      await _cancelRequested.future;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      if (!firstSettled.isCompleted) {
        firstSettled.complete();
      }
      return AiProcessResult.failure(
        stage: 'cancelled',
        error: 'Inference cancelled after late native drain tail.',
      );
    }
    if (!secondStarted.isCompleted) {
      secondStarted.complete();
    }
    return AiProcessResult.success(refinedText: 'Second note completed');
  }

  void requestCancel() {
    if (!_cancelRequested.isCompleted) {
      _cancelRequested.complete();
    }
  }
}

class _RouteTimeoutNoteInference implements NoteInference {
  int callCount = 0;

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
    callCount++;
    return AiProcessResult.failure(
      stage: 'timeout',
      error:
          'AI note processing reached the note time budget. [route=llama_cpu; lane=background; model=gemma-4-e2b-it-q4_k_m]',
    );
  }
}

class _DelayedSuccessNoteInference implements NoteInference {
  _DelayedSuccessNoteInference(this.delays);

  final List<Duration> delays;
  final List<String> requestPayloads = <String>[];
  int callCount = 0;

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
    final index = callCount++;
    final delay = index < delays.length ? delays[index] : Duration.zero;
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    return AiProcessResult.success(refinedText: 'Clean note ${index + 1}');
  }
}

class _TimeoutThenSuccessNoteInference implements NoteInference {
  int callCount = 0;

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
    callCount++;
    if (callCount == 1) {
      return AiProcessResult.failure(
        stage: 'timeout',
        error: 'AI note processing reached the note time budget.',
      );
    }
    return AiProcessResult.success(refinedText: 'Recovered note');
  }
}

class _RuntimeRestThenSuccessNoteInference implements NoteInference {
  int callCount = 0;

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
    callCount++;
    if (callCount == 1) {
      return AiProcessResult.failure(
        stage: 'runtime_resting',
        error:
            'QtO is resting the AI runtime after a note timeout did not stop cleanly.',
      );
    }
    return AiProcessResult.success(refinedText: 'Recovered after rest');
  }
}

class _StuckTimeoutThenSuccessNoteInference implements NoteInference {
  int callCount = 0;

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
    callCount++;
    if (callCount == 1) {
      return AiProcessResult.failure(
        stage: 'timeout',
        error:
            'AI note processing exceeded the note time budget and did not stop cleanly.',
      );
    }
    return AiProcessResult.success(refinedText: 'Should not retry');
  }
}

class _TimeoutThenRuntimeRestThenSuccessNoteInference implements NoteInference {
  int callCount = 0;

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
    callCount++;
    if (callCount == 1) {
      return AiProcessResult.failure(
        stage: 'timeout',
        error:
            'AI note processing exceeded the note time budget and did not stop cleanly.',
      );
    }
    if (callCount == 2) {
      return AiProcessResult.failure(
        stage: 'runtime_resting',
        error:
            'QtO is resting the AI runtime after a note timeout did not stop cleanly.',
      );
    }
    return AiProcessResult.success(refinedText: 'Recovered after runtime rest');
  }
}

void main() {
  group('AiNoteProcessor queue', () {
    late AppDatabase db;
    late AiRepository aiRepository;
    late NotesRepository notesRepository;
    late _BlockingNoteInference inference;
    late AiNoteProcessor processor;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      aiRepository = AiRepository(db);
      notesRepository = NotesRepository(db);
      inference = _BlockingNoteInference();
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
      );
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> allowQueueToAdvance() {
      return Future<void>.delayed(const Duration(milliseconds: 25));
    }

    test('processes note jobs one at a time in queue order', () async {
      final firstNoteId = await notesRepository.addNote('First', 'first task');
      final secondNoteId =
          await notesRepository.addNote('Second', 'second task');

      final firstFuture =
          processor.queueAndProcess(firstNoteId, waitForCompletion: true);
      await allowQueueToAdvance();
      final secondFuture =
          processor.queueAndProcess(secondNoteId, waitForCompletion: true);
      await allowQueueToAdvance();

      expect(inference.requestPayloads, hasLength(1));
      expect(inference.maxActiveCalls, 1);

      inference.releaseNext();
      await allowQueueToAdvance();

      expect(inference.requestPayloads, hasLength(2));
      expect(inference.maxActiveCalls, 1);

      inference.releaseNext();
      await Future.wait<void>(<Future<void>>[firstFuture, secondFuture]);

      final jobs = await (db.select(db.aiJobs)
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
      expect(
        jobs.map((job) => job.status),
        everyElement(AiJobStatus.succeeded.value),
      );
    });

    test(
        'does not start the next note until a watchdog-cancelled native note settles',
        () async {
      final inference = _LateCancelTailNoteInference();
      final cancelReasons = <String>[];
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        requestActiveInferenceCancel: (reason) async {
          cancelReasons.add(reason);
          inference.requestCancel();
          return true;
        },
        watchdogTimeoutResolver: ({
          required String operationMode,
          required int inputChars,
          required int requestPayloadChars,
        }) =>
            const Duration(milliseconds: 20),
        cancelDrainGraceOverride: const Duration(milliseconds: 20),
        watchdogResultSettleGraceOverride: const Duration(milliseconds: 10),
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
          runtimeFailureCooldown: Duration(milliseconds: 4),
        ),
      );

      final firstNoteId = await notesRepository.addNote('First', 'first task');
      final secondNoteId =
          await notesRepository.addNote('Second', 'second task');

      final firstFuture =
          processor.queueAndProcess(firstNoteId, waitForCompletion: true);
      final secondFuture =
          processor.queueAndProcess(secondNoteId, waitForCompletion: true);

      await _waitForCondition(
        () => cancelReasons.isNotEmpty,
        timeout: const Duration(milliseconds: 400),
      );

      expect(cancelReasons, contains('note_watchdog_timeout'));
      expect(inference.callCount, 1);
      expect(inference.secondStarted.isCompleted, isFalse);

      await inference.firstSettled.future;
      await _waitForCondition(
        () => inference.callCount == 2,
        timeout: const Duration(milliseconds: 250),
      );
      await inference.secondStarted.future;
      await Future.wait<void>(<Future<void>>[firstFuture, secondFuture]);

      final firstNote = await notesRepository.getNoteById(firstNoteId);
      final secondNote = await notesRepository.getNoteById(secondNoteId);

      expect(firstNote, isNotNull);
      expect(secondNote, isNotNull);
      expect(firstNote!.aiStatus, AiNoteStatus.failed);
      expect(secondNote!.aiStatus, AiNoteStatus.succeeded);
    });

    test('coalesces an older queued retry for the same note', () async {
      final blockerNoteId =
          await notesRepository.addNote('Blocker', 'block me');
      final targetNoteId = await notesRepository.addNote(
        'Target',
        'there is a lot to improve in the app experience because the onboarding still feels confusing for new users and needs cleanup',
      );

      final blockerFuture =
          processor.queueAndProcess(blockerNoteId, waitForCompletion: true);
      await allowQueueToAdvance();

      final firstTargetFuture =
          processor.queueAndProcess(targetNoteId, waitForCompletion: true);
      await allowQueueToAdvance();

      final targetNote = await notesRepository.getNoteById(targetNoteId);
      await notesRepository.updateNote(
        targetNote!.copyWith(
          originalText:
              'there is a lot to improve in the app architecture because the onboarding still feels confusing for new users and needs cleanup',
        ),
      );

      final replacementTargetFuture =
          processor.queueAndProcess(targetNoteId, waitForCompletion: true);
      await allowQueueToAdvance();

      expect(inference.requestPayloads, hasLength(1));

      final queuedTargetJobs = await (db.select(db.aiJobs)
            ..where((t) => t.noteId.equals(targetNoteId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
      expect(queuedTargetJobs, hasLength(1));
      expect(
        queuedTargetJobs.map((job) => job.status),
        everyElement(AiJobStatus.queued.value),
      );

      inference.releaseNext();
      await allowQueueToAdvance();

      expect(inference.requestPayloads, hasLength(2));
      expect(
        inference.requestPayloads.last,
        contains('app experience'),
      );

      inference.releaseNext();
      await Future.wait<void>(<Future<void>>[
        blockerFuture,
        firstTargetFuture,
        replacementTargetFuture,
      ]);

      final finishedTargetJobs = await (db.select(db.aiJobs)
            ..where((t) => t.noteId.equals(targetNoteId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
      expect(finishedTargetJobs, hasLength(1));
      expect(finishedTargetJobs.single.status, AiJobStatus.succeeded.value);
      expect(inference.maxActiveCalls, 1);
    });

    test('returns immediately for UI callers while note AI keeps running',
        () async {
      final noteId = await notesRepository.addNote(
        'Quick',
        'there is a lot to improve and I should make a task to improve the release checklist before next week',
      );

      await processor.queueAndProcess(noteId);
      await allowQueueToAdvance();

      expect(inference.requestPayloads, hasLength(1));

      final jobs = await (db.select(db.aiJobs)
            ..where((t) => t.noteId.equals(noteId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
      expect(jobs, isNotEmpty);
      expect(
        jobs.last.status,
        anyOf(AiJobStatus.queued.value, AiJobStatus.processing.value),
      );

      inference.releaseNext();
      await allowQueueToAdvance();
    });

    test(
        'keeps deeply queued notes alive instead of pushing them to manual retry',
        () async {
      final blockerNoteId =
          await notesRepository.addNote('Blocker', 'block me');
      await processor.queueAndProcess(blockerNoteId, waitForCompletion: false);
      await allowQueueToAdvance();

      final queuedNoteIds = <int>[];
      for (var index = 0; index < 40; index++) {
        final noteId = await notesRepository.addNote(
          'Queued $index',
          'body $index',
        );
        queuedNoteIds.add(noteId);
        await processor.queueAndProcess(noteId, waitForCompletion: false);
      }
      await allowQueueToAdvance();

      final firstQueued =
          await notesRepository.getNoteById(queuedNoteIds.first);
      expect(firstQueued, isNotNull);
      expect(firstQueued!.aiStatus, AiNoteStatus.queued);
      expect(firstQueued.aiError, isNull);

      final firstJob = await aiRepository.getJobForNoteRevision(
        noteId: queuedNoteIds.first,
        noteRevision: firstQueued.aiRevision,
      );
      expect(firstJob, isNotNull);
      expect(firstJob!.status, AiJobStatus.queued.value);
      expect(firstJob.errorStage, isNull);
      expect(processor.currentQueueStatus.queuedCount, greaterThan(6));

      inference.releaseNext();
      await allowQueueToAdvance();
    });

    test('cancels queued notes before scenario cleanup deletes them', () async {
      final blockerNoteId =
          await notesRepository.addNote('Blocker', 'block me');
      await processor.queueAndProcess(blockerNoteId, waitForCompletion: false);
      await allowQueueToAdvance();

      final queuedNoteId = await notesRepository.addNote(
        'Queued cleanup',
        'cancel me before deletion',
      );
      await processor.queueAndProcess(queuedNoteId, waitForCompletion: false);
      await allowQueueToAdvance();

      final cancelled = await processor.cancelQueuedNoteIds(
        {queuedNoteId},
        reason: 'test_cleanup',
      );

      expect(cancelled, 1);
      final queuedNote = await notesRepository.getNoteById(queuedNoteId);
      expect(queuedNote, isNotNull);
      final queuedJob = await aiRepository.getJobForNoteRevision(
        noteId: queuedNoteId,
        noteRevision: queuedNote!.aiRevision,
      );
      expect(queuedJob, isNotNull);
      expect(queuedJob!.status, AiJobStatus.discarded.value);
      expect(queuedJob.errorStage, 'test_cleanup');

      inference.releaseNext();
      await allowQueueToAdvance();
    });

    test('marks the note failed when the queue crashes mid-processing',
        () async {
      final noteId = await notesRepository.addNote(
        'Broken',
        'there is a lot to improve and I should make a task to improve the release checklist before next week',
      );
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: _ThrowingNoteInference(),
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);
      await allowQueueToAdvance();

      final note = await notesRepository.getNoteById(noteId);
      final job = await aiRepository.getJobForNoteRevision(
        noteId: noteId,
        noteRevision: note!.aiRevision,
      );

      expect(note.aiStatus, 'failed');
      expect(note.aiError, contains('Please try again'));
      expect(job, isNotNull);
      expect(job!.status, AiJobStatus.failed.value);
      expect(job.errorStage, 'scheduler_exception');
    });

    test(
        'pauses a thermally blocked note and resumes the same queued job later',
        () async {
      final blockedUntil =
          DateTime.now().add(const Duration(milliseconds: 700));
      final thermalInference = _ThermalPauseThenSuccessNoteInference(
        blockedUntil: blockedUntil,
      );
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: thermalInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          longJobThreshold: Duration(milliseconds: 100),
          fastRecoveryThreshold: Duration(milliseconds: 100),
          longJobCooldown: Duration(milliseconds: 1),
          queuePressureCooldown: Duration(milliseconds: 1),
          runtimeFailureCooldown: Duration(milliseconds: 1),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
          queuePressureThreshold: 3,
        ),
      );
      final noteId = await notesRepository.addNote(
        'Thermal pause',
        'call Sara tomorrow',
      );

      final completion =
          processor.queueAndProcess(noteId, waitForCompletion: true);

      await _waitForCondition(
        () =>
            thermalInference.callCount == 1 &&
            processor.currentQueueStatus.isPaused,
        timeout: const Duration(milliseconds: 450),
      );

      final pausedNote = await notesRepository.getNoteById(noteId);
      expect(pausedNote, isNotNull);
      expect(pausedNote!.aiStatus, AiNoteStatus.queued);
      expect(
        pausedNote.aiError,
        contains('It will continue automatically'),
      );

      final pausedJobs = await (db.select(db.aiJobs)
            ..where((t) => t.noteId.equals(noteId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
      expect(pausedJobs, hasLength(1));
      expect(pausedJobs.single.status, AiJobStatus.queued.value);
      expect(pausedJobs.single.errorStage, 'thermal_pause');
      expect(pausedJobs.single.noteRevision, pausedNote.aiRevision);

      await completion;
      expect(thermalInference.callCount, greaterThanOrEqualTo(2));

      final note = await notesRepository.getNoteById(noteId);
      final jobs = await (db.select(db.aiJobs)
            ..where((t) => t.noteId.equals(noteId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();

      expect(thermalInference.callCount, 2);
      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(note.aiRevision, pausedNote.aiRevision);
      expect(jobs, hasLength(1));
      expect(jobs.single.status, AiJobStatus.succeeded.value);
    });

    test('yields an active note for chat and requeues it', () async {
      final yieldingInference = _YieldingNoteInference();
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: yieldingInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        requestActiveInferenceCancel: (_) async {
          yieldingInference.cancel();
          return true;
        },
      );
      final noteId = await notesRepository.addNote(
        'Yield me',
        'call Sara tomorrow and prepare the report',
      );

      final firstRun =
          processor.queueAndProcess(noteId, waitForCompletion: true);
      await allowQueueToAdvance();

      expect(yieldingInference.callCount, 1);
      expect(
        await processor.yieldActiveBackgroundWorkForChat(
          reason: 'test_chat',
        ),
        isTrue,
      );
      await firstRun;

      Note? note;
      for (var index = 0; index < 20; index++) {
        await allowQueueToAdvance();
        note = await notesRepository.getNoteById(noteId);
        if (yieldingInference.callCount >= 2 &&
            note?.aiStatus == AiNoteStatus.succeeded) {
          break;
        }
      }

      for (var index = 0; index < 10; index++) {
        await allowQueueToAdvance();
        note = await notesRepository.getNoteById(noteId);
        if (note?.aiStatus == AiNoteStatus.succeeded) {
          break;
        }
      }
      expect(yieldingInference.callCount, greaterThanOrEqualTo(2));
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(note.refinedText, 'Call Sara tomorrow and prepare the report');
    });

    test('holds queued note work while AI is manually unloaded', () async {
      final noteId = await notesRepository.addNote(
        'Blocked while unloaded',
        'call Sara tomorrow and prepare the report',
      );

      await processor.setManualRuntimeProcessingBlocked(
        true,
        reason: 'AI is unloaded until you load it again.',
      );
      await processor.queueAndProcess(noteId);
      await allowQueueToAdvance();

      expect(inference.requestPayloads, isEmpty);
      expect(processor.currentQueueStatus.queuedCount, 1);
      expect(processor.currentQueueStatus.isPaused, isTrue);
      expect(
        processor.currentQueueStatus.pauseReason,
        contains('AI is unloaded'),
      );

      await processor.setManualRuntimeProcessingBlocked(false);
      await allowQueueToAdvance();

      expect(inference.requestPayloads, hasLength(1));
      inference.releaseNext();
      await allowQueueToAdvance();

      final note = await notesRepository.getNoteById(noteId);
      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
    });

    test('yields an active note for runtime unload and keeps it queued',
        () async {
      final yieldingInference = _YieldingNoteInference();
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: yieldingInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        requestActiveInferenceCancel: (_) async {
          yieldingInference.cancel();
          return true;
        },
      );
      final firstNoteId = await notesRepository.addNote(
        'Unload me',
        'call Sara tomorrow and prepare the report',
      );
      final secondNoteId = await notesRepository.addNote(
        'Stay queued',
        'prepare the report after the call',
      );

      final firstRun =
          processor.queueAndProcess(firstNoteId, waitForCompletion: true);
      await allowQueueToAdvance();
      await processor.queueAndProcess(secondNoteId);
      await allowQueueToAdvance();

      await processor.setManualRuntimeProcessingBlocked(
        true,
        reason: 'AI is unloaded until you load it again.',
      );

      expect(
        await processor.yieldActiveBackgroundWork(
          reason: 'manual_runtime_unload',
        ),
        isTrue,
      );
      await allowQueueToAdvance();

      expect(yieldingInference.callCount, 1);
      expect(processor.currentQueueStatus.queuedCount, 2);
      expect(processor.currentQueueStatus.activeCount, 0);
      expect(processor.currentQueueStatus.isPaused, isTrue);

      await processor.setManualRuntimeProcessingBlocked(false);
      await allowQueueToAdvance();

      expect(yieldingInference.callCount, greaterThanOrEqualTo(2));
      yieldingInference.cancel();
      await firstRun;
    });

    test('does not retry a known-route timeout blindly', () async {
      final timeoutInference = _RouteTimeoutNoteInference();
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: timeoutInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
      );
      final noteId = await notesRepository.addNote(
        'Known route timeout',
        'call Sara tomorrow and prepare the report',
      );

      await processor.queueAndProcess(noteId, waitForCompletion: true);
      await allowQueueToAdvance();

      final note = await notesRepository.getNoteById(noteId);
      final job = await aiRepository.getJobForNoteRevision(
        noteId: noteId,
        noteRevision: note!.aiRevision,
      );

      expect(timeoutInference.callCount, 1);
      expect(note.aiStatus, AiNoteStatus.failed);
      expect(note.aiError, contains('runtime is struggling'));
      expect(job, isNotNull);
      expect(job!.status, AiJobStatus.failed.value);
    });

    test('recovers interrupted processing notes on startup', () async {
      final noteId = await notesRepository.addNote(
        'Interrupted',
        'life is hard lol',
      );
      final queued = await aiRepository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model.gguf',
        promptVersion: aiPromptVersion,
      );
      await aiRepository.markJobProcessing(
        jobId: queued!.jobId,
        noteId: noteId,
        noteRevision: queued.note.aiRevision,
      );

      await processor.recoverInterruptedNoteWork(reason: 'test_startup');

      for (var index = 0; index < 10; index++) {
        await allowQueueToAdvance();
        if (inference.requestPayloads.isNotEmpty) {
          break;
        }
      }

      expect(inference.requestPayloads, hasLength(1));
      inference.releaseNext();
      await allowQueueToAdvance();

      final note = await notesRepository.getNoteById(noteId);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      final jobs = await (db.select(db.aiJobs)
            ..where((t) => t.noteId.equals(noteId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
      expect(jobs.first.status, AiJobStatus.discarded.value);
      expect(jobs.last.status, AiJobStatus.succeeded.value);
    });

    test('does not recover trashed interrupted notes on startup', () async {
      final noteId = await notesRepository.addNote(
        'Interrupted trash',
        'finish release notes and check timing logs',
      );
      final queued = await aiRepository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model.gguf',
        promptVersion: aiPromptVersion,
      );
      await aiRepository.markJobProcessing(
        jobId: queued!.jobId,
        noteId: noteId,
        noteRevision: queued.note.aiRevision,
      );
      await notesRepository.moveToTrash(noteId);

      await processor.recoverInterruptedNoteWork(reason: 'test_startup');
      await allowQueueToAdvance();

      expect(inference.requestPayloads, isEmpty);
      final jobs = await (db.select(db.aiJobs)
            ..where((t) => t.noteId.equals(noteId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
      expect(jobs, hasLength(1));
      expect(jobs.single.status, AiJobStatus.processing.value);
    });

    test('hidden drain counts the active note inside the 3-total-note budget',
        () async {
      final firstNoteId = await notesRepository.addNote('First', 'first');

      await processor.queueAndProcess(firstNoteId, waitForCompletion: false);
      await allowQueueToAdvance();

      await processor.enterBackgroundDrainMode(
        reason: 'test_background',
        maxTotalBackgroundNotes: 3,
      );

      expect(
        processor.backgroundDrainSession,
        isNotNull,
      );
      expect(processor.backgroundDrainSession!.maxTotalNotes, 3);
      expect(processor.backgroundDrainSession!.activeCountedInBudget, isTrue);
      expect(processor.backgroundDrainSession!.remainingAdditionalStarts, 2);
    });

    test('hidden drain without an active note keeps 3 remaining starts',
        () async {
      await processor.enterBackgroundDrainMode(
        reason: 'test_background',
        maxTotalBackgroundNotes: 3,
      );

      expect(processor.backgroundDrainSession, isNotNull);
      expect(processor.backgroundDrainSession!.maxTotalNotes, 3);
      expect(processor.backgroundDrainSession!.activeCountedInBudget, isFalse);
      expect(processor.backgroundDrainSession!.remainingAdditionalStarts, 3);
    });

    test('memory pressure stops new hidden starts for the current drain window',
        () async {
      final releasedReasons = <String>[];
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          memoryPressureCooldown: Duration(milliseconds: 25),
        ),
        releaseBackgroundRuntimeResources: (reason) async {
          releasedReasons.add(reason);
        },
      );

      final firstNoteId = await notesRepository.addNote('First', 'first');
      final secondNoteId = await notesRepository.addNote('Second', 'second');

      await processor.queueAndProcess(firstNoteId, waitForCompletion: false);
      await allowQueueToAdvance();
      await processor.queueAndProcess(secondNoteId, waitForCompletion: false);
      await allowQueueToAdvance();
      await processor.enterBackgroundDrainMode(reason: 'test_background');

      await processor.handleMemoryPressure(reason: 'test memory pressure');
      inference.releaseNext();
      await _waitForCondition(
        () => releasedReasons.contains('memory_pressure'),
        timeout: const Duration(milliseconds: 250),
      );

      expect(inference.requestPayloads, hasLength(1));
      expect(
          processor.currentQueueStatus.queuedNoteIds, contains(secondNoteId));
      expect(processor.currentQueueStatus.isPaused, isTrue);
      expect(
        processor.currentQueueStatus.pauseReason,
        'Background drain stopped after memory pressure.',
      );
      expect(releasedReasons, contains('memory_pressure'));
    });

    test('expired hidden drain time budget stops the next hidden note start',
        () async {
      final releasedReasons = <String>[];
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        releaseBackgroundRuntimeResources: (reason) async {
          releasedReasons.add(reason);
        },
      );

      final firstNoteId = await notesRepository.addNote('First', 'first');
      final secondNoteId = await notesRepository.addNote('Second', 'second');

      await processor.queueAndProcess(firstNoteId, waitForCompletion: false);
      await allowQueueToAdvance();
      await processor.queueAndProcess(secondNoteId, waitForCompletion: false);
      await allowQueueToAdvance();
      await processor.enterBackgroundDrainMode(
        reason: 'test_background',
        maxDuration: Duration.zero,
      );

      inference.releaseNext();
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(inference.requestPayloads, hasLength(1));
      expect(
          processor.currentQueueStatus.queuedNoteIds, contains(secondNoteId));
      expect(processor.currentQueueStatus.isPaused, isTrue);
      expect(
        processor.currentQueueStatus.pauseReason,
        'Background drain time budget elapsed.',
      );
      expect(releasedReasons, contains('time_budget_elapsed'));
    });

    test('hidden drain deadline cancels and requeues the active inference',
        () async {
      final cancelReasons = <String>[];
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        requestActiveInferenceCancel: (reason) async {
          cancelReasons.add(reason);
          inference.releaseNext();
          return true;
        },
      );
      final noteId = await notesRepository.addNote('First', 'first');
      await processor.queueAndProcess(noteId, waitForCompletion: false);
      await allowQueueToAdvance();

      await processor.enterBackgroundDrainMode(
        reason: 'test_background',
        maxDuration: const Duration(milliseconds: 10),
      );
      await _waitForCondition(
        () => cancelReasons.contains('time_budget_elapsed'),
      );
      await _waitForCondition(
        () => processor.currentQueueStatus.queuedNoteIds.contains(noteId),
      );

      expect(cancelReasons, <String>['time_budget_elapsed']);
      expect(processor.currentQueueStatus.isPaused, isTrue);
      expect(
        processor.backgroundDrainSession?.stopReason,
        'time_budget_elapsed',
      );
    });

    test('discarded queued note stays trashed and never starts processing',
        () async {
      final blockerNoteId =
          await notesRepository.addNote('Blocker', 'block me');
      await processor.queueAndProcess(blockerNoteId, waitForCompletion: false);
      await allowQueueToAdvance();

      final queuedNoteId =
          await notesRepository.addNote('Queued trash', 'trash me');
      await processor.queueAndProcess(queuedNoteId, waitForCompletion: false);
      await allowQueueToAdvance();
      final queuedNote = await notesRepository.getNoteById(queuedNoteId);
      expect(queuedNote, isNotNull);
      final queuedRevision = queuedNote!.aiRevision;

      await processor.cancelQueuedNoteIds(
        {queuedNoteId},
        reason: 'note_trashed',
      );
      await notesRepository.moveToTrash(queuedNoteId);

      inference.releaseNext();
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(inference.requestPayloads, hasLength(1));
      final trashedNote = await notesRepository.getNoteById(queuedNoteId);
      final queuedJob = await aiRepository.getJobForNoteRevision(
        noteId: queuedNoteId,
        noteRevision: queuedRevision,
      );
      expect(trashedNote, isNotNull);
      expect(trashedNote!.trashedAt, isNotNull);
      expect(queuedJob, isNotNull);
      expect(queuedJob!.status, AiJobStatus.discarded.value);
      expect(queuedJob.errorStage, 'note_trashed');
    });

    test('cools down briefly before starting the next heavy queued note',
        () async {
      final delayedInference = _DelayedSuccessNoteInference(<Duration>[
        const Duration(milliseconds: 30),
        Duration.zero,
      ]);
      final releasedReasons = <String>[];
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: delayedInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        releaseBackgroundRuntimeResources: (reason) async {
          releasedReasons.add(reason);
        },
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          longJobThreshold: Duration(milliseconds: 20),
          fastRecoveryThreshold: Duration(milliseconds: 100),
          longJobCooldown: Duration(milliseconds: 40),
          queuePressureCooldown: Duration(milliseconds: 40),
          runtimeFailureCooldown: Duration(milliseconds: 40),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
          queuePressureThreshold: 1,
        ),
      );

      final firstNoteId = await notesRepository.addNote('Heavy 1', 'first');
      final secondNoteId = await notesRepository.addNote('Heavy 2', 'second');

      final firstFuture =
          processor.queueAndProcess(firstNoteId, waitForCompletion: true);
      final secondFuture =
          processor.queueAndProcess(secondNoteId, waitForCompletion: true);

      await _waitForCondition(
        () =>
            delayedInference.requestPayloads.length == 1 &&
            processor.currentQueueStatus.isPaused,
        timeout: const Duration(milliseconds: 600),
      );
      expect(delayedInference.requestPayloads, hasLength(1));
      expect(processor.currentQueueStatus.isPaused, isTrue);
      expect(processor.currentQueueStatus.runtimePressureLevel, greaterThan(0));
      await _waitForCondition(
        () => releasedReasons.any(
          (reason) => reason.startsWith('runtime_cooldown:'),
        ),
        timeout: const Duration(milliseconds: 600),
      );
      expect(
        releasedReasons.any(
          (reason) => reason.startsWith('runtime_cooldown:'),
        ),
        isTrue,
      );

      await _waitForCondition(
        () => delayedInference.requestPayloads.length == 2,
      );
      expect(delayedInference.requestPayloads, hasLength(2));

      await Future.wait<void>(<Future<void>>[firstFuture, secondFuture]);
      await _waitForCondition(
        () =>
            processor.currentQueueStatus.runtimePressureLevel == 0 &&
            processor.currentQueueStatus.runtimeCooldownRemainingMs == null,
        timeout: const Duration(milliseconds: 250),
      );
      expect(processor.currentQueueStatus.runtimePressureLevel, 0);
      expect(processor.currentQueueStatus.runtimeCooldownRemainingMs, isNull);
    });

    test(
        'releases runtime resources before the next sequential note only after sustained heavy pressure',
        () async {
      final delayedInference = _DelayedSuccessNoteInference(<Duration>[
        const Duration(milliseconds: 30),
        const Duration(milliseconds: 30),
        Duration.zero,
      ]);
      final releasedReasons = <String>[];
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: delayedInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        releaseBackgroundRuntimeResources: (reason) async {
          releasedReasons.add(reason);
        },
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          longJobThreshold: Duration(milliseconds: 20),
          fastRecoveryThreshold: Duration(milliseconds: 100),
          longJobCooldown: Duration(milliseconds: 40),
          queuePressureCooldown: Duration(milliseconds: 40),
          runtimeFailureCooldown: Duration(milliseconds: 40),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
          queuePressureThreshold: 3,
          sequentialRuntimeReleaseMinPressureLevel: 2,
          sequentialRuntimeReleaseMinHeavyStreak: 2,
          sequentialRuntimeReleaseMinGap: Duration.zero,
        ),
      );

      final firstNoteId = await notesRepository.addNote('Heavy 1', 'first');
      final secondNoteId = await notesRepository.addNote('Heavy 2', 'second');
      final thirdNoteId = await notesRepository.addNote('Heavy 3', 'third');

      await processor.queueAndProcess(firstNoteId, waitForCompletion: true);
      expect(processor.currentQueueStatus.runtimePressureLevel, greaterThan(0));
      expect(releasedReasons, isEmpty);

      await processor.queueAndProcess(secondNoteId, waitForCompletion: true);
      expect(releasedReasons, isEmpty);

      await processor.queueAndProcess(thirdNoteId, waitForCompletion: true);
      expect(
        releasedReasons,
        contains(
          startsWith(
            'runtime_pressure_resume:AI is cooling down briefly after a heavy note run.',
          ),
        ),
      );
    });

    test(
        'does not release runtime resources before every pressured sequential note',
        () async {
      final delayedInference = _DelayedSuccessNoteInference(<Duration>[
        const Duration(milliseconds: 30),
        const Duration(milliseconds: 30),
        const Duration(milliseconds: 30),
      ]);
      final releasedReasons = <String>[];
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: delayedInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        releaseBackgroundRuntimeResources: (reason) async {
          releasedReasons.add(reason);
        },
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          longJobThreshold: Duration(milliseconds: 20),
          fastRecoveryThreshold: Duration(milliseconds: 100),
          longJobCooldown: Duration(milliseconds: 40),
          queuePressureCooldown: Duration(milliseconds: 40),
          runtimeFailureCooldown: Duration(milliseconds: 40),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
          queuePressureThreshold: 3,
          sequentialRuntimeReleaseMinPressureLevel: 1,
          sequentialRuntimeReleaseMinHeavyStreak: 1,
          sequentialRuntimeReleaseMinGap: Duration(minutes: 5),
        ),
      );

      final firstNoteId = await notesRepository.addNote('Heavy 1', 'first');
      final secondNoteId = await notesRepository.addNote('Heavy 2', 'second');
      final thirdNoteId = await notesRepository.addNote('Heavy 3', 'third');

      await processor.queueAndProcess(firstNoteId, waitForCompletion: true);
      await processor.queueAndProcess(secondNoteId, waitForCompletion: true);
      await processor.queueAndProcess(thirdNoteId, waitForCompletion: true);

      final resumeReasons = releasedReasons
          .where(
            (reason) => reason.startsWith('runtime_pressure_resume:'),
          )
          .toList();
      expect(resumeReasons, hasLength(1));
    });

    test('adds a cooling message before retrying after runtime trouble',
        () async {
      final timeoutInference = _TimeoutThenSuccessNoteInference();
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: timeoutInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          longJobThreshold: Duration(milliseconds: 100),
          fastRecoveryThreshold: Duration(milliseconds: 100),
          longJobCooldown: Duration(milliseconds: 1),
          queuePressureCooldown: Duration(milliseconds: 1),
          runtimeFailureCooldown: Duration(milliseconds: 1),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 30),
          queuePressureThreshold: 3,
        ),
      );
      final noteId = await notesRepository.addNote(
        'Retry note',
        'call Sara tomorrow and prepare the report',
      );

      final completion =
          processor.queueAndProcess(noteId, waitForCompletion: true);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final retryingNote = await notesRepository.getNoteById(noteId);
      expect(retryingNote, isNotNull);
      expect(retryingNote!.aiStatus, AiNoteStatus.retrying);
      expect(retryingNote.aiError, contains('Cooling the AI briefly'));

      await completion;
      await Future<void>.delayed(const Duration(milliseconds: 40));

      final recoveredNote = await notesRepository.getNoteById(noteId);
      expect(timeoutInference.callCount, 2);
      expect(recoveredNote!.aiStatus, AiNoteStatus.succeeded);
    });

    test(
        'memory pressure pauses queued follow-up note starts until cooldown ends',
        () async {
      final delayedInference = _BlockingNoteInference();
      final releasedReasons = <String>[];
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: delayedInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        releaseBackgroundRuntimeResources: (reason) async {
          releasedReasons.add(reason);
        },
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          memoryPressureCooldown: Duration(milliseconds: 800),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
        ),
      );

      final firstNoteId = await notesRepository.addNote('First', 'first');
      final secondNoteId = await notesRepository.addNote('Second', 'second');

      await processor.queueAndProcess(firstNoteId, waitForCompletion: false);
      await allowQueueToAdvance();
      await processor.queueAndProcess(secondNoteId, waitForCompletion: false);
      await allowQueueToAdvance();

      await processor.handleMemoryPressure(reason: 'test memory pressure');
      expect(processor.currentQueueStatus.isPaused, isTrue);
      expect(processor.currentQueueStatus.pauseReason, 'test memory pressure');

      delayedInference.releaseNext();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(delayedInference.requestPayloads, hasLength(1));
      expect(
        releasedReasons,
        contains('runtime_cooldown:test memory pressure'),
      );

      await _waitForCondition(
        () => delayedInference.requestPayloads.length == 2,
        timeout: const Duration(milliseconds: 1200),
      );
      expect(delayedInference.requestPayloads, hasLength(2));

      delayedInference.releaseNext();
      await allowQueueToAdvance();
    });

    test(
        'runtime resting failures retry the active note before queued follow-up notes continue',
        () async {
      final restingInference = _RuntimeRestThenSuccessNoteInference();
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: restingInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          runtimeFailureCooldown: Duration(milliseconds: 40),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
        ),
      );

      final firstNoteId = await notesRepository.addNote('Rested 1', 'first');
      final secondNoteId = await notesRepository.addNote('Rested 2', 'second');

      final firstFuture =
          processor.queueAndProcess(firstNoteId, waitForCompletion: true);
      final secondFuture =
          processor.queueAndProcess(secondNoteId, waitForCompletion: true);

      await _waitForCondition(
        () =>
            restingInference.callCount == 1 &&
            processor.currentQueueStatus.activeStage == 'runtime_rest_wait',
        timeout: const Duration(milliseconds: 600),
      );
      expect(restingInference.callCount, 1);
      expect(processor.currentQueueStatus.activeStage, 'runtime_rest_wait');

      await _waitForCondition(
        () => restingInference.callCount == 3,
        timeout: const Duration(milliseconds: 600),
      );

      await Future.wait<void>(<Future<void>>[firstFuture, secondFuture]);
    });

    test(
        'runtime resting retries the same note once before surfacing a final failure',
        () async {
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: _RuntimeRestThenSuccessNoteInference(),
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          runtimeFailureCooldown: Duration(milliseconds: 40),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
        ),
      );

      final noteId = await notesRepository.addNote('Rested once', 'first');

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final note = await notesRepository.getNoteById(noteId);
      expect(note, isNotNull);
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(note.aiError, isNull);
    });

    test(
        'runtime resting after a prior stuck timeout waits and retries instead of failing the next note immediately',
        () async {
      final inference = _TimeoutThenRuntimeRestThenSuccessNoteInference();
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: inference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          runtimeFailureCooldown: Duration(milliseconds: 40),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
        ),
      );

      final firstNoteId = await notesRepository.addNote('Timeout first', 'one');
      final secondNoteId =
          await notesRepository.addNote('Resting second', 'two');

      final firstFuture =
          processor.queueAndProcess(firstNoteId, waitForCompletion: true);
      final secondFuture =
          processor.queueAndProcess(secondNoteId, waitForCompletion: true);

      await Future.wait<void>(<Future<void>>[firstFuture, secondFuture]);

      final firstNote = await notesRepository.getNoteById(firstNoteId);
      final secondNote = await notesRepository.getNoteById(secondNoteId);

      expect(firstNote, isNotNull);
      expect(secondNote, isNotNull);
      expect(firstNote!.aiStatus, AiNoteStatus.failed);
      expect(secondNote!.aiStatus, AiNoteStatus.succeeded);
      expect(secondNote.aiError, isNull);
      expect(inference.callCount, 3);
    });

    test('severe stuck timeout does not retry and releases runtime resources',
        () async {
      final releasedReasons = <String>[];
      final timeoutInference = _StuckTimeoutThenSuccessNoteInference();
      processor = AiNoteProcessor(
        aiRepository: aiRepository,
        orchestrator: timeoutInference,
        commandDetector: CommandDetector(),
        hybridSafePolicy: const HybridSafePolicy(),
        activeModelFileNameResolver: () async => 'test-model.gguf',
        releaseBackgroundRuntimeResources: (reason) async {
          releasedReasons.add(reason);
        },
        runtimePressureConfig: const AiNoteRuntimePressureConfig(
          runtimeFailureCooldown: Duration(milliseconds: 40),
          baseRetryDelay: Duration(milliseconds: 1),
          elevatedRetryDelay: Duration(milliseconds: 2),
          runtimeFailureRetryDelay: Duration(milliseconds: 3),
        ),
      );

      final noteId = await notesRepository.addNote('Stuck timeout', 'first');

      await processor.queueAndProcess(noteId, waitForCompletion: true);

      final failedNote = await notesRepository.getNoteById(noteId);
      expect(timeoutInference.callCount, 1);
      expect(failedNote, isNotNull);
      expect(failedNote!.aiStatus, AiNoteStatus.failed);
      expect(
        releasedReasons,
        contains('runtime_failure:timeout_stuck_cancel'),
      );
    });
  });
}
