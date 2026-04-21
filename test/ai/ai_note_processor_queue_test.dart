import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_job_status.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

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
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    throw StateError('queue exploded');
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

class _RouteTimeoutNoteInference implements NoteInference {
  int callCount = 0;

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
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

    test('keeps overflowed queued notes retryable when the queue gets too deep',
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
      expect(firstQueued!.aiStatus, AiNoteStatus.retrying);
      expect(firstQueued.aiError, contains('AI queue is full right now'));

      final firstJob = await aiRepository.getJobForNoteRevision(
        noteId: queuedNoteIds.first,
        noteRevision: firstQueued.aiRevision,
      );
      expect(firstJob, isNotNull);
      expect(firstJob!.status, AiJobStatus.discarded.value);
      expect(firstJob.errorStage, 'queue_backpressure');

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

      for (var index = 0; index < 10; index++) {
        await allowQueueToAdvance();
        if (yieldingInference.callCount >= 3) {
          break;
        }
      }

      expect(yieldingInference.callCount, 3);
      Note? note;
      for (var index = 0; index < 10; index++) {
        await allowQueueToAdvance();
        note = await notesRepository.getNoteById(noteId);
        if (note?.aiStatus == AiNoteStatus.succeeded) {
          break;
        }
      }
      expect(note!.aiStatus, AiNoteStatus.succeeded);
      expect(note.refinedText, 'Call Sara tomorrow and prepare the report');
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
      expect(note.aiError, contains('took too long'));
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
  });
}
