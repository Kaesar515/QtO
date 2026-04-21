import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/ai_failure_policy.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/application/ai_prompt_versions.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/note_intent_class.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_strength.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_surface_state.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/domain/routine_schedule.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/platform/note_photo_text_extractor.dart';

export 'package:mind_flow/ai/application/ai_prompt_versions.dart'
    show aiPromptVersion;

const _defaultNewNoteTitle = 'New Note';
const _maxPromptImageAttachments = 4;
const _maxPromptImageCharsPerAttachment = 900;
const _maxPromptImageCharsTotal = 2400;
const _maxSoftSuggestionsInternal = 6;
const String _operationModeRefineOnly = 'refine_only_note';
const String _operationModeActionExtract = 'extract_actions';
const String _operationModeExplicitCommand = 'execute_command';
const int _maxQueuedNoteJobs = 6;
const Duration _refineOnlyWatchdog = Duration(seconds: 45);
const Duration _largeRefineOnlyWatchdog = Duration(seconds: 90);
const Duration _actionExtractWatchdog = Duration(seconds: 35);
const Duration _largeActionExtractWatchdog = Duration(seconds: 60);
const Duration _explicitCommandWatchdog = Duration(seconds: 90);
const Duration _largeExplicitCommandWatchdog = Duration(minutes: 3);
const Duration _cancelDrainGrace = Duration(seconds: 8);
const Duration _watchdogResultSettleGrace = Duration(seconds: 2);
const Duration _queueDiagnosticsMinInterval = Duration(milliseconds: 750);

Future<String> _defaultActiveModelFileNameResolver() async {
  return aiActiveModelName;
}

final aiNoteProcessorProvider = Provider<AiNoteProcessor>((ref) {
  final aiRepository = ref.watch(aiRepositoryProvider);
  final runtimeManager = ref.watch(aiRuntimeManagerProvider);
  return AiNoteProcessor(
    aiRepository: aiRepository,
    orchestrator: runtimeManager,
    commandDetector: CommandDetector(),
    hybridSafePolicy: const HybridSafePolicy(),
    photoTextExtractor: ref.watch(notePhotoTextExtractorProvider),
    activeModelFileNameResolver: runtimeManager.getActiveModelFileName,
    requestActiveInferenceCancel:
        runtimeManager.requestBackgroundRefinementYield,
  );
});

final queueNoteAiProvider = Provider<Future<void> Function(int noteId)>((ref) {
  final processor = ref.watch(aiNoteProcessorProvider);
  return processor.queueAndProcess;
});

final aiNoteQueueStatusProvider = StreamProvider.autoDispose<AiNoteQueueStatus>(
  (ref) {
    return ref.watch(aiNoteProcessorProvider).watchQueueStatus();
  },
);

class AiNoteQueueStatus {
  const AiNoteQueueStatus({
    required this.queuedCount,
    required this.activeCount,
    required this.maxQueuedCount,
    this.activeNoteId,
    this.activeStage,
    this.activeAttempt,
    this.activeQueuedAt,
    this.activeStartedAt,
    this.activeElapsedMs,
    this.activeModelFileName,
    this.activeModelDisplayName,
    this.queuedNoteIds = const <int>[],
    this.lastTransitionAt,
    this.isPaused = false,
    this.pauseReason,
  });

  final int queuedCount;
  final int activeCount;
  final int maxQueuedCount;
  final int? activeNoteId;
  final String? activeStage;
  final int? activeAttempt;
  final DateTime? activeQueuedAt;
  final DateTime? activeStartedAt;
  final int? activeElapsedMs;
  final String? activeModelFileName;
  final String? activeModelDisplayName;
  final List<int> queuedNoteIds;
  final DateTime? lastTransitionAt;
  final bool isPaused;
  final String? pauseReason;
}

class AiNoteProcessor {
  static final RegExp _genericBulletPrefix = RegExp(r'^[\-\*\u2022\s]+');
  static final RegExp _promptLeakPrefix = RegExp(
    r'^(requested|request|requested title|title|command|command intent|prompt version|now|now iso)\s*:',
    caseSensitive: false,
  );
  static final RegExp _sentenceSplitPattern = RegExp(
    r'(?:\r?\n)+|(?<=[.!?])\s+|,\s+(?=also\b)',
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
  static final RegExp _workCategoryPattern = RegExp(
    r'\b(work|office|client|project|meeting|presentation|slides|deck|deadline|manager|team|email|arbeit|büro|buero|kunde|projekt|präsentation|praesentation|manager|besprechung|работа|клиент|проект|презентация|команда)\b|(?:\bعمل\b|\bمكتب\b|\bعميل\b|\bمشروع\b|\bعرض\b|\bفريق\b)',
    caseSensitive: false,
  );
  static final RegExp _studyCategoryPattern = RegExp(
    r'\b(study|exam|lecture|class|chapter|course|assignment|homework|university|school|professor|db|studium|lernen|prüfung|prufung|vorlesung|kapitel|kurs|hausaufgabe|universität|universitaet|schule|professor|учеба|учёба|экзамен|лекция|курс|глава|домашнее задание|университет|школа|профессор)\b|(?:\bدراسة\b|\bامتحان\b|\bمحاضرة\b|\bفصل\b|\bجامعة\b|\bمدرسة\b|\bبروفيسور\b)',
    caseSensitive: false,
  );
  static final RegExp _personalCategoryPattern = RegExp(
    r'\b(life|journal|diary|family|mom|dad|friend|health|visa|doctor|dentist|home|personal|leben|tagebuch|familie|freund|gesundheit|visum|zuhause|persönlich|persoenlich|жизнь|дневник|семья|друг|здоровье|виза|дом|личное)\b|(?:\bحياة\b|\bمذكرات\b|\bعائلة\b|\bصديق\b|\bصحة\b|\bفيزا\b|\bبيت\b|\bشخصي\b)',
    caseSensitive: false,
  );

  final AiRepository aiRepository;
  final NoteInference orchestrator;
  final CommandDetector commandDetector;
  final HybridSafePolicy hybridSafePolicy;
  final NotePhotoTextExtractor photoTextExtractor;
  final Future<String> Function() activeModelFileNameResolver;
  final Future<bool> Function(String reason)? requestActiveInferenceCancel;
  final Duration Function({
    required String operationMode,
    required int inputChars,
    required int requestPayloadChars,
  })? watchdogTimeoutResolver;
  final ListQueue<int> _queuedNoteOrder = ListQueue<int>();
  final Map<int, _QueuedNoteWork> _queuedWorkByNoteId =
      <int, _QueuedNoteWork>{};
  final StreamController<AiNoteQueueStatus> _queueStatusController =
      StreamController<AiNoteQueueStatus>.broadcast();
  _QueuedNoteWork? _activeWork;
  int? _activeNoteId;
  bool _isDrainingQueue = false;
  DateTime? _lastQueueDiagnosticsAt;
  String? _lastQueueDiagnosticsSignature;

  AiNoteProcessor({
    required this.aiRepository,
    required this.orchestrator,
    required this.commandDetector,
    required this.hybridSafePolicy,
    NotePhotoTextExtractor? photoTextExtractor,
    Future<String> Function()? activeModelFileNameResolver,
    this.requestActiveInferenceCancel,
    this.watchdogTimeoutResolver,
  })  : photoTextExtractor =
            photoTextExtractor ?? const NotePhotoTextExtractor(),
        activeModelFileNameResolver =
            activeModelFileNameResolver ?? _defaultActiveModelFileNameResolver;

  AiNoteQueueStatus get currentQueueStatus {
    final activeWork = _activeWork;
    final now = DateTime.now();
    final activeModelFileName =
        activeWork == null ? null : _queuedModelFileName(activeWork.queued);
    return AiNoteQueueStatus(
      queuedCount: _queuedNoteOrder.length,
      activeCount: _activeNoteId == null ? 0 : 1,
      activeNoteId: _activeNoteId,
      activeStage: activeWork?.stage,
      activeAttempt: activeWork?.attempt,
      activeQueuedAt: activeWork?.enqueuedAt,
      activeStartedAt: activeWork?.startedAt,
      activeElapsedMs: activeWork?.elapsedMs(now),
      activeModelFileName: activeModelFileName,
      activeModelDisplayName: activeModelFileName == null
          ? null
          : _resolveModelDisplayName(activeModelFileName),
      queuedNoteIds: _queuedNoteOrder.toList(growable: false),
      lastTransitionAt: activeWork?.updatedAt,
      maxQueuedCount: _maxQueuedNoteJobs,
      isPaused: activeWork?.shouldRequeueAfterCompletion ?? false,
      pauseReason: activeWork?.requeueReason,
    );
  }

  Stream<AiNoteQueueStatus> watchQueueStatus() async* {
    yield currentQueueStatus;
    yield* _queueStatusController.stream;
  }

  Future<void> recoverInterruptedNoteWork({
    String reason = 'app_resume',
  }) async {
    if (_activeNoteId != null || _queuedNoteOrder.isNotEmpty) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'recovery_skipped',
          data: <String, Object?>{
            'reason': reason,
            'activeNoteId': _activeNoteId,
            'queueDepth': _queuedNoteOrder.length,
          },
        ),
      );
      return;
    }

    final recoveredNoteIds = await aiRepository.recoverInterruptedNoteJobs(
      reason: reason,
    );
    if (recoveredNoteIds.isEmpty) {
      return;
    }
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'recovery_requeued',
        data: <String, Object?>{
          'reason': reason,
          'noteCount': recoveredNoteIds.length,
          'noteIds': recoveredNoteIds,
        },
      ),
    );
    for (final noteId in recoveredNoteIds) {
      await queueAndProcess(noteId);
    }
  }

  Future<bool> yieldActiveBackgroundWorkForChat({
    String reason = 'chat_priority',
  }) async {
    final work = _activeWork;
    final noteId = _activeNoteId;
    if (work == null || noteId == null) {
      return false;
    }
    work.requestRequeue(reason);
    work.markStage('yielding_for_chat');
    _emitQueueStatus();
    final cancelRequested =
        await requestActiveInferenceCancel?.call(reason) ?? false;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'active_note_yield_requested',
        data: <String, Object?>{
          'noteId': noteId,
          'jobId': work.queued.jobId,
          'reason': reason,
          'cancelRequested': cancelRequested,
        },
      ),
    );
    return cancelRequested;
  }

  Future<int> cancelQueuedNoteIds(
    Set<int> noteIds, {
    String reason = 'cancelled',
  }) async {
    if (noteIds.isEmpty) {
      return 0;
    }
    final normalizedReason = reason.trim().isEmpty ? 'cancelled' : reason;
    var cancelled = 0;
    for (final noteId in noteIds) {
      final queuedWork = _queuedWorkByNoteId.remove(noteId);
      if (queuedWork == null) {
        continue;
      }
      _queuedNoteOrder.remove(noteId);
      await aiRepository.discardQueuedJob(
        queuedWork.queued.jobId,
        reason: normalizedReason,
      );
      queuedWork.complete();
      cancelled++;
    }

    final activeWork = _activeWork;
    final activeNoteId = _activeNoteId;
    var activeCancelRequested = false;
    if (activeWork != null &&
        activeNoteId != null &&
        noteIds.contains(activeNoteId)) {
      activeWork.requestNoRequeue();
      activeWork.markStage('cancelling');
      _emitQueueStatus();
      await aiRepository.discardQueuedJob(
        activeWork.queued.jobId,
        reason: normalizedReason,
      );
      activeCancelRequested =
          await requestActiveInferenceCancel?.call(normalizedReason) ?? false;
      cancelled++;
    }

    _emitQueueStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'queued_notes_cancelled',
        data: <String, Object?>{
          'reason': normalizedReason,
          'requestedNoteCount': noteIds.length,
          'cancelledCount': cancelled,
          'activeCancelRequested': activeCancelRequested,
          'queueDepth': _queuedNoteOrder.length,
        },
      ),
    );
    return cancelled;
  }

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
    final commandAnalysis = HybridSafeAnalysis(
      noteIntentClass: analysis.noteIntentClass,
      decisionReason: analysis.decisionReason,
      allowedKinds: _allowedKindsForCommand(commandIntent),
      fallbackSuggestions: analysis.fallbackSuggestions,
    );
    final requestPayload = _buildAiRequestPayload(
      operationMode: _operationModeExplicitCommand,
      text: normalizedContent,
      imageTextContext: const <ExtractedNotePhotoText>[],
      commandIntent: commandIntent,
      analysis: commandAnalysis,
      requestedTitle: requestedTitle,
      promptVersion: '$aiPromptVersion-chat-action',
    );

    final aiResult = await orchestrator.processNote(
      requestPayload,
      fallbackCommandIntent: commandIntent,
    );
    final normalizedResult = _normalizeResult(
      _strictifyRecoveredSuggestionResult(
        aiResult,
        commandIntent: commandIntent,
        preservedRefinement: null,
      ),
      commandIntent: commandIntent,
      originalContent: normalizedContent,
      currentTitle: requestedTitle,
      analysis: commandAnalysis,
    );
    if (normalizedResult.isSuccess) {
      return normalizedResult;
    }
    return normalizedResult;
  }

  Future<void> queueAndProcess(int noteId, {bool waitForCompletion = false}) {
    return _queueAndSchedule(noteId, waitForCompletion: waitForCompletion);
  }

  Future<void> _queueAndSchedule(
    int noteId, {
    required bool waitForCompletion,
  }) async {
    final activeWork = _activeWork;
    if (activeWork != null && _activeNoteId == noteId) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'queue_coalesced',
          data: <String, Object?>{
            'noteId': noteId,
            'reason': 'already_processing',
            'queueDepth': _queuedNoteOrder.length,
            'activeCount': 1,
          },
        ),
      );
      if (waitForCompletion) {
        return activeWork.done;
      }
      return;
    }
    final existingWork = _queuedWorkByNoteId[noteId];
    if (existingWork != null) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'queue_coalesced',
          data: <String, Object?>{
            'noteId': noteId,
            'reason': 'already_queued',
            'queueDepth': _queuedNoteOrder.length,
            'activeCount': _activeNoteId == null ? 0 : 1,
          },
        ),
      );
      if (waitForCompletion) {
        return existingWork.done;
      }
      return;
    }

    final activeModelFileName = await activeModelFileNameResolver();
    final queued = await _queueNoteJob(
      noteId,
      modelFileName: activeModelFileName,
    );
    if (queued == null) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'queue_skipped',
          data: <String, Object?>{'noteId': noteId, 'reason': 'note_not_found'},
        ),
      );
      return;
    }

    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'queued',
        data: <String, Object?>{
          'noteId': queued.note.id,
          'jobId': queued.jobId,
          'modelFileName': activeModelFileName,
          'modelDisplayName': _resolveModelDisplayName(activeModelFileName),
          'noteRevision': queued.note.aiRevision,
          'titleChars': queued.note.title.length,
          'originalTextChars': queued.note.originalText.length,
          'queueDepth': _queuedNoteOrder.length,
          'activeCount': _activeNoteId == null ? 0 : 1,
        },
      ),
    );

    final work = _QueuedNoteWork(queued);
    await _enqueueQueuedWork(work);
    if (waitForCompletion) {
      return work.done;
    }
  }

  Future<QueuedAiNote?> _queueNoteJob(
    int noteId, {
    required String modelFileName,
  }) async {
    return aiRepository.queueExistingNote(
      noteId: noteId,
      modelName: modelFileName,
      promptVersion: aiPromptVersion,
    );
  }

  Future<void> _enqueueQueuedWork(_QueuedNoteWork work) async {
    final noteId = work.queued.note.id;
    final existing = _queuedWorkByNoteId[noteId];
    if (existing != null) {
      await aiRepository.discardQueuedJob(
        existing.queued.jobId,
        reason: 'superseded_in_queue',
      );
      existing.complete();
    } else {
      _queuedNoteOrder.addLast(noteId);
    }

    _queuedWorkByNoteId[noteId] = work;
    await _enforceQueueLimit(retainNewestNoteId: noteId);
    _emitQueueStatus();
    _logQueueStateChanged(noteId: noteId);
    _scheduleQueueDrain();
  }

  void _emitQueueStatus() {
    if (!_queueStatusController.isClosed) {
      _queueStatusController.add(currentQueueStatus);
    }
  }

  void _logQueueStateChanged({required int noteId}) {
    final status = currentQueueStatus;
    final signature = [
      status.queuedCount,
      status.activeCount,
      status.activeNoteId ?? 'none',
      status.activeStage ?? 'idle',
      status.activeAttempt ?? 'none',
      status.isPaused,
      status.pauseReason ?? '',
    ].join('|');
    final now = DateTime.now();
    final lastLoggedAt = _lastQueueDiagnosticsAt;
    if (_lastQueueDiagnosticsSignature == signature &&
        lastLoggedAt != null &&
        now.difference(lastLoggedAt) < _queueDiagnosticsMinInterval) {
      return;
    }
    _lastQueueDiagnosticsAt = now;
    _lastQueueDiagnosticsSignature = signature;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'queue_state_changed',
        data: <String, Object?>{
          'noteId': noteId,
          'queueDepth': status.queuedCount,
          'queuedNoteCount': status.queuedNoteIds.length,
          'activeCount': status.activeCount,
          'activeNoteId': status.activeNoteId,
          'activeStage': status.activeStage,
          'activeAttempt': status.activeAttempt,
          'activeElapsedMs': status.activeElapsedMs,
          'maxQueueDepth': status.maxQueuedCount,
          'isPaused': status.isPaused,
          'pauseReason': status.pauseReason,
        },
      ),
    );
  }

  void _scheduleQueueDrain() {
    if (_isDrainingQueue) {
      return;
    }
    unawaited(_drainQueue());
  }

  Future<void> _drainQueue() async {
    if (_isDrainingQueue) {
      return;
    }

    _isDrainingQueue = true;
    try {
      while (_queuedNoteOrder.isNotEmpty) {
        final noteId = _queuedNoteOrder.removeFirst();
        final work = _queuedWorkByNoteId.remove(noteId);
        if (work == null) {
          continue;
        }

        try {
          _activeWork = work;
          _activeNoteId = work.queued.note.id;
          work.markStage('starting', attempt: 0);
          _emitQueueStatus();
          _logQueueStateChanged(noteId: work.queued.note.id);
          await _processQueuedNote(work, attempt: 0);
        } catch (error) {
          work.markStage('scheduler_exception');
          _emitQueueStatus();
          await aiRepository.persistFailure(
            jobId: work.queued.jobId,
            noteId: work.queued.note.id,
            expectedRevision: work.queued.note.aiRevision,
            stage: 'scheduler_exception',
            error: 'AI processing stopped unexpectedly. Please try again.',
            rawError: '$error',
          );
        } finally {
          final shouldRequeue = work.shouldRequeueAfterCompletion;
          final requeueReason = work.requeueReason;
          final requeueNoteId = work.queued.note.id;
          _activeWork = null;
          _activeNoteId = null;
          _emitQueueStatus();
          work.complete();
          if (shouldRequeue) {
            unawaited(
              AppDiagnosticsService.instance.logEvent(
                scope: 'ai.note',
                event: 'active_note_requeue_scheduled',
                data: <String, Object?>{
                  'noteId': requeueNoteId,
                  'reason': requeueReason,
                },
              ),
            );
            await _queueAndSchedule(requeueNoteId, waitForCompletion: false);
          }
        }
      }
    } finally {
      _isDrainingQueue = false;
      if (_queuedNoteOrder.isNotEmpty) {
        _scheduleQueueDrain();
      }
    }
  }

  Future<void> _enforceQueueLimit({required int retainNewestNoteId}) async {
    while (_queuedNoteOrder.length > _maxQueuedNoteJobs) {
      final overflowNoteId = _queuedNoteOrder.firstWhere(
        (candidateId) => candidateId != retainNewestNoteId,
        orElse: () => _queuedNoteOrder.first,
      );
      _queuedNoteOrder.remove(overflowNoteId);
      final overflowWork = _queuedWorkByNoteId.remove(overflowNoteId);
      if (overflowWork == null) {
        continue;
      }

      await aiRepository.discardQueuedJob(
        overflowWork.queued.jobId,
        reason: 'queue_backpressure',
      );
      await aiRepository.markNoteRetrying(
        noteId: overflowWork.queued.note.id,
        expectedRevision: overflowWork.queued.note.aiRevision,
        message:
            'AI queue is full right now. This note was held for manual retry instead of failed.',
      );
      overflowWork.complete();
      _emitQueueStatus();
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'queue_job_deferred',
          data: <String, Object?>{
            'noteId': overflowWork.queued.note.id,
            'jobId': overflowWork.queued.jobId,
            'queueDepth': _queuedNoteOrder.length,
            'maxQueueDepth': _maxQueuedNoteJobs,
            'status': 'retryable',
          },
        ),
      );
    }
  }

  Future<List<ExtractedNotePhotoText>> _extractImageTextContext(
    int noteId,
  ) async {
    final attachmentPaths = await aiRepository.getAttachmentPathsForNote(
      noteId,
    );
    if (attachmentPaths.isEmpty) {
      return const <ExtractedNotePhotoText>[];
    }

    final extracted = await photoTextExtractor.extractTextFromImages(
      attachmentPaths,
    );
    if (extracted.isEmpty) {
      return const <ExtractedNotePhotoText>[];
    }

    final limited = <ExtractedNotePhotoText>[];
    var remainingChars = _maxPromptImageCharsTotal;
    for (final item in extracted.take(_maxPromptImageAttachments)) {
      final truncatedText = _truncateForPrompt(
        item.text.trim(),
        maxChars: remainingChars < _maxPromptImageCharsPerAttachment
            ? remainingChars
            : _maxPromptImageCharsPerAttachment,
      );
      if (truncatedText.isEmpty) {
        continue;
      }
      limited.add(
        ExtractedNotePhotoText(
          filePath: item.filePath,
          fileName: item.fileName,
          text: truncatedText,
        ),
      );
      remainingChars -= truncatedText.length;
      if (remainingChars <= 0) {
        break;
      }
    }
    return limited;
  }

  Future<void> _processQueuedNote(
    _QueuedNoteWork work, {
    required int attempt,
  }) async {
    final queued = work.queued;
    final totalWatch = Stopwatch()..start();
    work.markStage('processing', attempt: attempt);
    _emitQueueStatus();
    await aiRepository.markJobProcessing(
      jobId: queued.jobId,
      noteId: queued.note.id,
      noteRevision: queued.note.aiRevision,
    );

    final detection = commandDetector.detect(queued.note.originalText);
    final normalizedContent = (detection['content'] as String?)?.trim() ?? '';
    final primaryContent = normalizedContent.isEmpty
        ? queued.note.originalText.trim()
        : normalizedContent;
    final commandIntent = detection['intent'] is AiCommandIntent
        ? detection['intent'] as AiCommandIntent
        : AiCommandIntent.none;
    final imageTextContext = await _extractImageTextContext(queued.note.id);
    final supportingImageContent = _composeSupportingImageText(
      imageTextContext,
    );
    final analysis = _analysisForNote(
      primaryContent: primaryContent,
      supportingImageContent: supportingImageContent,
      currentTitle: queued.note.title,
      commandIntent: commandIntent,
    );
    final queueWaitMs =
        DateTime.now().difference(work.enqueuedAt).inMilliseconds;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'processing_started',
        data: <String, Object?>{
          'noteId': queued.note.id,
          'jobId': queued.jobId,
          'attempt': attempt,
          'queueWaitMs': queueWaitMs,
          'noteRevision': queued.note.aiRevision,
          'titleChars': queued.note.title.length,
          'originalTextChars': queued.note.originalText.length,
          'normalizedPrimaryContentChars': primaryContent.length,
          'supportingImageContentChars': supportingImageContent.length,
          'imageTextAttachmentCount': imageTextContext.length,
          'commandIntent': commandIntent.value,
          'allowedKinds': analysis.allowedKinds
              .map((item) => item.value)
              .toList(growable: false),
        },
      ),
    );
    if (!commandIntent.isNone) {
      final requestPayload = _buildAiRequestPayload(
        operationMode: _operationModeExplicitCommand,
        text: primaryContent,
        imageTextContext: imageTextContext,
        commandIntent: commandIntent,
        analysis: analysis,
        requestedTitle: queued.note.title,
      );
      final inferenceWatch = Stopwatch()..start();
      final watchdogTimeout = _watchdogTimeoutFor(
        operationMode: _operationModeExplicitCommand,
        inputChars: primaryContent.length + supportingImageContent.length,
        requestPayloadChars: requestPayload.length,
      );
      work.markStage('inference', attempt: attempt);
      _emitQueueStatus();
      final aiResult = await _runNoteInferenceWithWatchdog(
        work: work,
        queued: queued,
        attempt: attempt,
        requestPayload: requestPayload,
        fallbackCommandIntent: commandIntent,
        operationMode: _operationModeExplicitCommand,
        timeout: watchdogTimeout,
      );
      final strictAiResult = _strictifyRecoveredSuggestionResult(
        aiResult,
        commandIntent: commandIntent,
        preservedRefinement: null,
      );
      final normalizedResult = _normalizeResult(
        strictAiResult,
        commandIntent: commandIntent,
        originalContent: primaryContent,
        currentTitle: queued.note.title,
        analysis: analysis,
        supportingContent: supportingImageContent,
      );
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'explicit_command_result_received',
          data: <String, Object?>{
            'noteId': queued.note.id,
            'jobId': queued.jobId,
            'attempt': attempt,
            'queueWaitMs': queueWaitMs,
            'inferenceMs': inferenceWatch.elapsedMilliseconds,
            'watchdogTimeoutMs': watchdogTimeout.inMilliseconds,
            'rawResult': _resultToLog(aiResult),
            'normalizedResult': _resultToLog(normalizedResult),
          },
        ),
      );

      if (!normalizedResult.isSuccess) {
        await _handleQueuedFailure(
          work: work,
          queued: queued,
          attempt: attempt,
          result: normalizedResult,
          elapsedMs: totalWatch.elapsedMilliseconds,
          commandIntent: commandIntent,
        );
        return;
      }

      work.markStage('persisting_success', attempt: attempt);
      _emitQueueStatus();
      await _persistQueuedSuccess(
        queued: queued,
        result: normalizedResult,
        elapsedMs: totalWatch.elapsedMilliseconds,
        eventName: 'ai_refinement_succeeded',
        phaseTimings: <String, Object?>{
          'queueWaitMs': queueWaitMs,
          'explicitCommand': true,
          'inferenceMs': inferenceWatch.elapsedMilliseconds,
        },
      );
      return;
    }

    final refineRequestPayload = _buildAiRequestPayload(
      operationMode: _operationModeRefineOnly,
      text: primaryContent,
      imageTextContext: imageTextContext,
      commandIntent: commandIntent,
      analysis: analysis,
      requestedTitle: queued.note.title,
    );
    final refineWatch = Stopwatch()..start();
    final refineWatchdogTimeout = _watchdogTimeoutFor(
      operationMode: _operationModeRefineOnly,
      inputChars: primaryContent.length + supportingImageContent.length,
      requestPayloadChars: refineRequestPayload.length,
    );
    work.markStage('refine_only', attempt: attempt);
    _emitQueueStatus();
    final refineResult = await _runNoteInferenceWithWatchdog(
      work: work,
      queued: queued,
      attempt: attempt,
      requestPayload: refineRequestPayload,
      fallbackCommandIntent: commandIntent,
      operationMode: _operationModeRefineOnly,
      timeout: refineWatchdogTimeout,
    );
    final normalizedRefineResult = _normalizeResult(
      refineResult,
      commandIntent: commandIntent,
      originalContent: primaryContent,
      currentTitle: queued.note.title,
      analysis: analysis,
      supportingContent: supportingImageContent,
      allowSuggestions: false,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'refine_only_result_received',
        data: <String, Object?>{
          'noteId': queued.note.id,
          'jobId': queued.jobId,
          'attempt': attempt,
          'queueWaitMs': queueWaitMs,
          'inferenceMs': refineWatch.elapsedMilliseconds,
          'watchdogTimeoutMs': refineWatchdogTimeout.inMilliseconds,
          'rawResult': _resultToLog(refineResult),
          'normalizedResult': _resultToLog(normalizedRefineResult),
        },
      ),
    );

    if (!normalizedRefineResult.isSuccess) {
      await _handleQueuedFailure(
        work: work,
        queued: queued,
        attempt: attempt,
        result: normalizedRefineResult,
        elapsedMs: totalWatch.elapsedMilliseconds,
        commandIntent: commandIntent,
      );
      return;
    }

    work.markStage('persisting_partial', attempt: attempt);
    _emitQueueStatus();
    await aiRepository.persistIntermediateRefinement(
      noteId: queued.note.id,
      expectedRevision: queued.note.aiRevision,
      resolvedTitle: _resolveRefinedTitle(
        aiRefinedTitle: normalizedRefineResult.refinedTitle,
        refinedText: normalizedRefineResult.refinedText!,
        currentTitle: queued.note.title,
        originalContent: primaryContent,
      ),
      result: normalizedRefineResult,
    );

    final simpleActionResult = _completeSimpleActionableNote(
      refineResult: normalizedRefineResult,
      analysis: analysis,
      originalContent: primaryContent,
      currentTitle: queued.note.title,
      supportingContent: supportingImageContent,
      commandIntent: commandIntent,
    );
    if (simpleActionResult != null) {
      work.markStage('persisting_success', attempt: attempt);
      _emitQueueStatus();
      await _persistQueuedSuccess(
        queued: queued,
        result: simpleActionResult,
        elapsedMs: totalWatch.elapsedMilliseconds,
        eventName: 'ai_refinement_succeeded',
        phaseTimings: <String, Object?>{
          'queueWaitMs': queueWaitMs,
          'refineOnlyMs': refineWatch.elapsedMilliseconds,
          'staged': true,
          'actionExtractRan': false,
          'simpleActionPath': true,
        },
      );
      return;
    }

    if (!_shouldRunActionExtraction(
      analysis: analysis,
      refineResult: normalizedRefineResult,
    )) {
      final completedRefineResult =
          _restoreCategoryLabelSuggestion(normalizedRefineResult);
      work.markStage('persisting_success', attempt: attempt);
      _emitQueueStatus();
      await _persistQueuedSuccess(
        queued: queued,
        result: completedRefineResult,
        elapsedMs: totalWatch.elapsedMilliseconds,
        eventName: 'ai_refinement_succeeded',
        phaseTimings: <String, Object?>{
          'queueWaitMs': queueWaitMs,
          'refineOnlyMs': refineWatch.elapsedMilliseconds,
          'staged': true,
          'actionExtractRan': false,
        },
      );
      return;
    }

    final extractionSourceText = normalizedRefineResult.refinedText!;
    final extractRequestPayload = _buildAiRequestPayload(
      operationMode: _operationModeActionExtract,
      text: extractionSourceText,
      imageTextContext: imageTextContext,
      commandIntent: commandIntent,
      analysis: analysis,
      requestedTitle: queued.note.title,
    );
    final actionExtractWatch = Stopwatch()..start();
    final actionExtractWatchdogTimeout = _watchdogTimeoutFor(
      operationMode: _operationModeActionExtract,
      inputChars: extractionSourceText.length + supportingImageContent.length,
      requestPayloadChars: extractRequestPayload.length,
    );
    work.markStage('action_extract', attempt: attempt);
    _emitQueueStatus();
    final extractResult = await _runNoteInferenceWithWatchdog(
      work: work,
      queued: queued,
      attempt: attempt,
      requestPayload: extractRequestPayload,
      fallbackCommandIntent: commandIntent,
      operationMode: _operationModeActionExtract,
      timeout: actionExtractWatchdogTimeout,
    );
    final strictExtractResult = _strictifyRecoveredSuggestionResult(
      extractResult,
      commandIntent: commandIntent,
      preservedRefinement: normalizedRefineResult,
    );
    final normalizedExtractResult = _normalizeResult(
      strictExtractResult,
      commandIntent: commandIntent,
      originalContent: primaryContent,
      currentTitle: queued.note.title,
      analysis: analysis,
      supportingContent: supportingImageContent,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'action_extract_result_received',
        data: <String, Object?>{
          'noteId': queued.note.id,
          'jobId': queued.jobId,
          'attempt': attempt,
          'queueWaitMs': queueWaitMs,
          'inferenceMs': actionExtractWatch.elapsedMilliseconds,
          'watchdogTimeoutMs': actionExtractWatchdogTimeout.inMilliseconds,
          'rawResult': _resultToLog(extractResult),
          'normalizedResult': _resultToLog(normalizedExtractResult),
        },
      ),
    );

    if (!normalizedExtractResult.isSuccess) {
      await _handleQueuedFailure(
        work: work,
        queued: queued,
        attempt: attempt,
        result: normalizedExtractResult.copyWith(
          refinedText: normalizedRefineResult.refinedText,
          refinedTitle: normalizedRefineResult.refinedTitle,
          primaryKind: normalizedExtractResult.primaryKind ??
              normalizedRefineResult.primaryKind,
          primaryCategory: normalizedExtractResult.primaryCategory ??
              normalizedRefineResult.primaryCategory,
          confidence: normalizedExtractResult.confidence ??
              normalizedRefineResult.confidence,
          noteIntentClass: normalizedExtractResult.noteIntentClass ??
              normalizedRefineResult.noteIntentClass,
          decisionReason: normalizedExtractResult.decisionReason ??
              normalizedRefineResult.decisionReason,
        ),
        elapsedMs: totalWatch.elapsedMilliseconds,
        commandIntent: commandIntent,
      );
      return;
    }

    final finalizedResult = normalizedExtractResult.copyWith(
      refinedText: normalizedRefineResult.refinedText,
      refinedTitle: normalizedRefineResult.refinedTitle ??
          normalizedExtractResult.refinedTitle,
      primaryKind: normalizedExtractResult.primaryKind ??
          normalizedRefineResult.primaryKind,
      primaryCategory: normalizedExtractResult.primaryCategory ??
          normalizedRefineResult.primaryCategory,
      confidence: normalizedExtractResult.confidence ??
          normalizedRefineResult.confidence,
      noteIntentClass: normalizedExtractResult.noteIntentClass ??
          normalizedRefineResult.noteIntentClass,
      decisionReason: normalizedExtractResult.decisionReason ??
          normalizedRefineResult.decisionReason,
    );

    work.markStage('persisting_success', attempt: attempt);
    _emitQueueStatus();
    await _persistQueuedSuccess(
      queued: queued,
      result: finalizedResult,
      elapsedMs: totalWatch.elapsedMilliseconds,
      eventName: 'ai_refinement_succeeded',
      phaseTimings: <String, Object?>{
        'queueWaitMs': queueWaitMs,
        'refineOnlyMs': refineWatch.elapsedMilliseconds,
        'actionExtractMs': actionExtractWatch.elapsedMilliseconds,
        'staged': true,
        'actionExtractRan': true,
      },
    );
  }

  HybridSafeAnalysis _analysisForNote({
    required String primaryContent,
    required String supportingImageContent,
    required String currentTitle,
    required AiCommandIntent commandIntent,
  }) {
    if (!commandIntent.isNone) {
      return HybridSafeAnalysis(
        noteIntentClass: NoteIntentClass.explicitCommand,
        decisionReason: '',
        allowedKinds: _allowedKindsForCommand(commandIntent),
        fallbackSuggestions: const <AiSuggestionDraft>[],
      );
    }

    final combinedSource = _mergeSourceContext(
      primaryContent,
      supportingImageContent,
    );
    final analyzed = hybridSafePolicy.analyze(
      text: combinedSource,
      currentTitle: currentTitle,
      commandIntent: commandIntent,
    );
    return HybridSafeAnalysis(
      noteIntentClass: analyzed.noteIntentClass,
      decisionReason: analyzed.decisionReason,
      allowedKinds: analyzed.allowedKinds,
      fallbackSuggestions: analyzed.fallbackSuggestions,
      ruleFastPathEligible: analyzed.ruleFastPathEligible,
    );
  }

  String _buildAiRequestPayload({
    required String operationMode,
    required String text,
    required List<ExtractedNotePhotoText> imageTextContext,
    required AiCommandIntent commandIntent,
    required HybridSafeAnalysis analysis,
    required String requestedTitle,
    String? promptVersion,
  }) {
    final payload = <String, Object?>{
      'operation_mode': operationMode,
      'command_intent': commandIntent.value,
      'note_intent_class': analysis.noteIntentClass.value,
      'requested_title': requestedTitle,
      'prompt_version': promptVersion ?? aiPromptVersion,
      'timezone_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
      'now_iso': DateTime.now().toIso8601String(),
    };
    final ocrText = imageTextContext
        .map((item) => item.text.trim())
        .where((item) => item.isNotEmpty)
        .join('\n');
    if (ocrText.isNotEmpty) {
      payload['ocr_text'] = ocrText;
    }

    switch (operationMode) {
      case _operationModeRefineOnly:
        payload['input_text'] = text;
        break;
      case _operationModeActionExtract:
        payload['refined_text'] = text;
        payload['allowed_kinds'] = analysis.allowedKinds
            .map((item) => item.value)
            .toList(growable: false);
        break;
      case _operationModeExplicitCommand:
        payload['input_text'] = text;
        payload['allowed_kinds'] = analysis.allowedKinds
            .map((item) => item.value)
            .toList(growable: false);
        break;
      default:
        payload['input_text'] = text;
        break;
    }

    return jsonEncode(payload);
  }

  bool _shouldRunActionExtraction({
    required HybridSafeAnalysis analysis,
    required AiProcessResult refineResult,
  }) {
    final effectiveIntentClass =
        refineResult.noteIntentClass ?? analysis.noteIntentClass;
    return effectiveIntentClass == NoteIntentClass.actionableMixed &&
        analysis.allowedKinds.isNotEmpty;
  }

  AiProcessResult? _completeSimpleActionableNote({
    required AiProcessResult refineResult,
    required HybridSafeAnalysis analysis,
    required String originalContent,
    required String currentTitle,
    required String supportingContent,
    required AiCommandIntent commandIntent,
  }) {
    if (!_shouldUseSimpleActionPath(
      analysis: analysis,
      refineResult: refineResult,
      supportingContent: supportingContent,
    )) {
      return null;
    }

    final fallbackResult = AiProcessResult.success(
      refinedText: refineResult.refinedText!,
      refinedTitle: refineResult.refinedTitle,
      suggestedColorIndex: refineResult.suggestedColorIndex,
      primaryKind: refineResult.primaryKind,
      primaryCategory: refineResult.primaryCategory,
      confidence: refineResult.confidence,
      commandIntent: commandIntent,
      suggestions: analysis.fallbackSuggestions,
      warnings: refineResult.warnings,
      noteIntentClass: refineResult.noteIntentClass ?? analysis.noteIntentClass,
      decisionReason: refineResult.decisionReason,
    );
    final normalized = _normalizeResult(
      fallbackResult,
      commandIntent: commandIntent,
      originalContent: originalContent,
      currentTitle: currentTitle,
      analysis: analysis,
      supportingContent: supportingContent,
    );
    final hasActionableSuggestions = normalized.suggestions.any(
      (suggestion) => suggestion.kind != AiSuggestionKind.label,
    );
    return hasActionableSuggestions ? normalized : null;
  }

  bool _shouldUseSimpleActionPath({
    required HybridSafeAnalysis analysis,
    required AiProcessResult refineResult,
    required String supportingContent,
  }) {
    final effectiveIntentClass =
        refineResult.noteIntentClass ?? analysis.noteIntentClass;
    if (effectiveIntentClass != NoteIntentClass.actionableMixed) {
      return false;
    }
    if (supportingContent.trim().isNotEmpty ||
        !analysis.ruleFastPathEligible ||
        analysis.fallbackSuggestions.isEmpty) {
      return false;
    }
    final actionableSuggestions = analysis.fallbackSuggestions
        .where((suggestion) => suggestion.kind != AiSuggestionKind.label)
        .toList(growable: false);
    if (actionableSuggestions.isEmpty) {
      return false;
    }
    if (actionableSuggestions.length == 1) {
      return true;
    }
    return _isSimpleShoppingFallbackSet(actionableSuggestions);
  }

  bool _isSimpleShoppingFallbackSet(List<AiSuggestionDraft> suggestions) {
    if (suggestions.isEmpty || suggestions.length > 3) {
      return false;
    }
    return suggestions.every(
      (suggestion) =>
          suggestion.kind == AiSuggestionKind.task &&
          (suggestion.category == AiCategory.shopping ||
              _looksLikeShoppingContent(
                suggestion.extractedText ?? suggestion.title,
              )),
    );
  }

  AiProcessResult _strictifyRecoveredSuggestionResult(
    AiProcessResult result, {
    required AiCommandIntent commandIntent,
    required AiProcessResult? preservedRefinement,
  }) {
    if (!result.recoveredFromPartialResponse) {
      return result;
    }

    final message = commandIntent.isNone
        ? 'AI returned incomplete action suggestions.'
        : 'AI returned an incomplete command result.';
    return result.copyWith(
      stage: 'parse',
      error: message,
      refinedText: preservedRefinement?.refinedText ?? result.refinedText,
      refinedTitle: preservedRefinement?.refinedTitle ?? result.refinedTitle,
      primaryKind: preservedRefinement?.primaryKind ?? result.primaryKind,
      primaryCategory:
          preservedRefinement?.primaryCategory ?? result.primaryCategory,
      confidence: preservedRefinement?.confidence ?? result.confidence,
      noteIntentClass:
          preservedRefinement?.noteIntentClass ?? result.noteIntentClass,
      decisionReason:
          preservedRefinement?.decisionReason ?? result.decisionReason,
      suggestions: const <AiSuggestionDraft>[],
    );
  }

  Future<AiProcessResult> _runNoteInference({
    required String requestPayload,
    required AiCommandIntent fallbackCommandIntent,
    required Duration requestTimeout,
    required Duration cancelDrainTimeout,
  }) {
    return orchestrator.processNote(
      requestPayload,
      fallbackCommandIntent: fallbackCommandIntent,
      requestTimeout: requestTimeout,
      cancelDrainTimeout: cancelDrainTimeout,
    );
  }

  Future<AiProcessResult> _runNoteInferenceWithWatchdog({
    required _QueuedNoteWork work,
    required QueuedAiNote queued,
    required int attempt,
    required String requestPayload,
    required AiCommandIntent fallbackCommandIntent,
    required String operationMode,
    required Duration timeout,
  }) async {
    var watchdogElapsed = false;
    Timer? watchdogTimer;
    watchdogTimer = Timer(timeout, () {
      watchdogElapsed = true;
      work.markStage('cancelling', attempt: attempt);
      _emitQueueStatus();
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'watchdog_budget_elapsed',
          data: <String, Object?>{
            'noteId': queued.note.id,
            'jobId': queued.jobId,
            'attempt': attempt,
            'operationMode': operationMode,
            'timeoutMs': timeout.inMilliseconds,
            'requestPayloadChars': requestPayload.length,
          },
        ),
      );
    });
    final inferenceFuture = _runNoteInference(
      requestPayload: requestPayload,
      fallbackCommandIntent: fallbackCommandIntent,
      requestTimeout: timeout,
      cancelDrainTimeout: _cancelDrainGrace,
    );
    try {
      final hardTimeout =
          timeout + _cancelDrainGrace + _watchdogResultSettleGrace;
      final result = await inferenceFuture.timeout(hardTimeout);
      if (!watchdogElapsed) {
        return result;
      }
      if (result.stage == 'timeout') {
        work.markStage('timeout', attempt: attempt);
        _emitQueueStatus();
      } else if (_looksLikeCancellation(result)) {
        work.markStage('cancelled', attempt: attempt);
        _emitQueueStatus();
      }
      final normalizedResult = _normalizeWatchdogTriggeredResult(
        result,
        operationMode: operationMode,
      );
      if (normalizedResult.stage == 'timeout' && result.stage != 'timeout') {
        work.markStage('timeout', attempt: attempt);
        _emitQueueStatus();
      } else if (normalizedResult.stage == 'cancelled' &&
          !_looksLikeCancellation(result)) {
        work.markStage('cancelled', attempt: attempt);
        _emitQueueStatus();
      }
      return normalizedResult;
    } on TimeoutException {
      final cancelRequested =
          await requestActiveInferenceCancel?.call('note_watchdog_timeout') ??
              false;
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'watchdog_timeout_forced_failure',
          data: <String, Object?>{
            'noteId': queued.note.id,
            'jobId': queued.jobId,
            'attempt': attempt,
            'operationMode': operationMode,
            'timeoutMs': timeout.inMilliseconds,
            'cancelDrainGraceMs': _cancelDrainGrace.inMilliseconds,
            'resultSettleGraceMs': _watchdogResultSettleGrace.inMilliseconds,
            'hardTimeoutMs':
                (timeout + _cancelDrainGrace + _watchdogResultSettleGrace)
                    .inMilliseconds,
            'requestPayloadChars': requestPayload.length,
            'cancelRequested': cancelRequested,
          },
        ),
      );
      work.requestNoRequeue();
      work.markStage('timeout', attempt: attempt);
      _emitQueueStatus();
      return AiProcessResult.failure(
        stage: 'timeout',
        error:
            'AI note processing exceeded the note time budget and did not stop cleanly.',
      );
    } finally {
      watchdogTimer.cancel();
    }
  }

  AiProcessResult _normalizeWatchdogTriggeredResult(
    AiProcessResult result, {
    required String operationMode,
  }) {
    if (result.isSuccess) {
      return result;
    }
    if (result.stage == 'timeout') {
      return result.copyWith(recoveredFromPartialResponse: false);
    }
    if (_looksLikeCancellation(result)) {
      return result.copyWith(
        stage: 'cancelled',
        recoveredFromPartialResponse: false,
      );
    }
    final lowerError = result.error?.toLowerCase() ?? '';
    if (result.stage == 'parse' ||
        result.recoveredFromPartialResponse ||
        lowerError.contains('invalid json') ||
        lowerError.contains('empty response') ||
        lowerError.contains('incomplete action suggestions') ||
        lowerError.contains('incomplete command result')) {
      return result.copyWith(
        stage: 'timeout',
        error: _watchdogTimeoutMessage(operationMode),
        recoveredFromPartialResponse: false,
      );
    }
    return result;
  }

  String _watchdogTimeoutMessage(String operationMode) {
    switch (operationMode) {
      case _operationModeActionExtract:
        return 'AI action extraction reached the note time budget.';
      case _operationModeExplicitCommand:
        return 'AI command execution reached the note time budget.';
      case _operationModeRefineOnly:
      default:
        return 'AI note refinement reached the note time budget.';
    }
  }

  Duration _watchdogTimeoutFor({
    required String operationMode,
    required int inputChars,
    required int requestPayloadChars,
  }) {
    final override = watchdogTimeoutResolver;
    if (override != null) {
      return override(
        operationMode: operationMode,
        inputChars: inputChars,
        requestPayloadChars: requestPayloadChars,
      );
    }
    final isLarge = inputChars >= 5000 || requestPayloadChars >= 9000;
    if (operationMode == _operationModeRefineOnly) {
      return isLarge ? _largeRefineOnlyWatchdog : _refineOnlyWatchdog;
    }
    if (operationMode == _operationModeActionExtract) {
      return isLarge ? _largeActionExtractWatchdog : _actionExtractWatchdog;
    }
    return isLarge ? _largeExplicitCommandWatchdog : _explicitCommandWatchdog;
  }

  Future<void> _persistQueuedSuccess({
    required QueuedAiNote queued,
    required AiProcessResult result,
    required int elapsedMs,
    required String eventName,
    Map<String, Object?> phaseTimings = const <String, Object?>{},
  }) async {
    final resolvedTitle = _shouldAdoptAiTitle(queued.note.title, result)
        ? result.refinedTitle!
        : queued.note.title;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: eventName,
        data: <String, Object?>{
          'noteId': queued.note.id,
          'jobId': queued.jobId,
          'modelFileName': _queuedModelFileName(queued),
          'modelDisplayName': _resolveModelDisplayName(
            _queuedModelFileName(queued),
          ),
          'elapsedMs': elapsedMs,
          'resolvedTitleChars': resolvedTitle.length,
          ...phaseTimings,
          'result': _resultToLog(result),
        },
      ),
    );
    final persisted = await aiRepository.persistSuccess(
      jobId: queued.jobId,
      noteId: queued.note.id,
      expectedRevision: queued.note.aiRevision,
      resolvedTitle: resolvedTitle,
      result: result,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'persist_success_result',
        data: <String, Object?>{
          'noteId': queued.note.id,
          'jobId': queued.jobId,
          'modelFileName': _queuedModelFileName(queued),
          'modelDisplayName': _resolveModelDisplayName(
            _queuedModelFileName(queued),
          ),
          'persisted': persisted,
          'resolvedTitleChars': resolvedTitle.length,
          'refinedTextChars': result.refinedText?.length,
          'suggestionCount': result.suggestions.length,
          'primaryKind': result.primaryKind?.value,
          'primaryCategory': result.primaryCategory?.value,
        },
      ),
    );
  }

  Future<void> _handleQueuedFailure({
    required _QueuedNoteWork work,
    required QueuedAiNote queued,
    required int attempt,
    required AiProcessResult result,
    required int elapsedMs,
    required AiCommandIntent commandIntent,
  }) async {
    if (work.shouldRequeueAfterCompletion && _looksLikeCancellation(result)) {
      work.markStage('yielded_for_chat', attempt: attempt);
      _emitQueueStatus();
      await aiRepository.discardQueuedJob(
        queued.jobId,
        reason: work.requeueReason ?? 'yielded_for_chat',
      );
      await aiRepository.markNoteRetrying(
        noteId: queued.note.id,
        expectedRevision: queued.note.aiRevision,
        message: 'AI paused this note for chat and will retry it.',
      );
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'ai_refinement_yielded',
          data: <String, Object?>{
            'noteId': queued.note.id,
            'jobId': queued.jobId,
            'elapsedMs': elapsedMs,
            'stage': result.stage,
            'error': result.error,
            'requeueReason': work.requeueReason,
          },
        ),
      );
      return;
    }

    final friendlyError = AiFailurePolicy.friendlyFailureMessage(
      result,
      hasExplicitCommand: !commandIntent.isNone,
    );
    if (AiFailurePolicy.shouldRetryOnce(result, attempt: attempt)) {
      work.markStage('retry_wait', attempt: attempt + 1);
      _emitQueueStatus();
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'ai_refinement_retrying',
          data: <String, Object?>{
            'noteId': queued.note.id,
            'jobId': queued.jobId,
            'modelFileName': _queuedModelFileName(queued),
            'modelDisplayName': _resolveModelDisplayName(
              _queuedModelFileName(queued),
            ),
            'elapsedMs': elapsedMs,
            'stage': result.stage,
            'error': result.error,
            'friendlyError': friendlyError,
          },
        ),
      );
      await aiRepository.markNoteRetrying(
        noteId: queued.note.id,
        expectedRevision: queued.note.aiRevision,
        message: '$friendlyError Retrying once...',
      );
      await Future<void>.delayed(const Duration(seconds: 3));
      return _processQueuedNote(work, attempt: attempt + 1);
    }

    work.markStage('persisting_failure', attempt: attempt);
    _emitQueueStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'ai_refinement_failed',
        data: <String, Object?>{
          'noteId': queued.note.id,
          'jobId': queued.jobId,
          'modelFileName': _queuedModelFileName(queued),
          'modelDisplayName': _resolveModelDisplayName(
            _queuedModelFileName(queued),
          ),
          'elapsedMs': elapsedMs,
          'stage': result.stage,
          'error': result.error,
          'friendlyError': friendlyError,
          'result': _resultToLog(result),
        },
      ),
    );
    final persisted = await aiRepository.persistFailure(
      jobId: queued.jobId,
      noteId: queued.note.id,
      expectedRevision: queued.note.aiRevision,
      stage: result.stage,
      error: friendlyError,
      rawError: result.error,
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'persist_failure_result',
        data: <String, Object?>{
          'noteId': queued.note.id,
          'jobId': queued.jobId,
          'modelFileName': _queuedModelFileName(queued),
          'modelDisplayName': _resolveModelDisplayName(
            _queuedModelFileName(queued),
          ),
          'persisted': persisted,
          'stage': result.stage,
          'friendlyError': friendlyError,
          'rawError': result.error,
        },
      ),
    );
  }

  bool _looksLikeCancellation(AiProcessResult result) {
    final error = result.error?.toLowerCase() ?? '';
    return result.stage == 'cancelled' ||
        result.stage == 'timeout' ||
        (result.stage == 'prompt_decode' &&
            error.contains('failed to decode prompt')) ||
        error.contains('cancelled') ||
        error.contains('canceled') ||
        error.contains('abort');
  }

  String _queuedModelFileName(QueuedAiNote queued) {
    final modelName = queued.modelName.trim();
    if (modelName.isNotEmpty) {
      return modelName;
    }
    return aiActiveModelName;
  }

  String _resolveModelDisplayName(String modelFileName) {
    return managedModelDefinitionByFileName(modelFileName)?.displayName ??
        modelFileName;
  }

  String _composeSupportingImageText(
    List<ExtractedNotePhotoText> extractedImages,
  ) {
    return extractedImages
        .map((item) => item.text.trim())
        .where((item) => item.isNotEmpty)
        .join('\n');
  }

  String _mergeSourceContext(String primaryContent, String supportingContent) {
    return [
      primaryContent.trim(),
      supportingContent.trim(),
    ].where((item) => item.isNotEmpty).join('\n');
  }

  String _truncateForPrompt(String input, {required int maxChars}) {
    final normalized = input.trim();
    if (normalized.isEmpty || maxChars <= 0) {
      return '';
    }
    if (normalized.length <= maxChars) {
      return normalized;
    }
    if (maxChars <= 3) {
      return normalized.substring(0, maxChars);
    }
    return '${normalized.substring(0, maxChars - 3).trimRight()}...';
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
    String supportingContent = '',
    bool allowSuggestions = true,
  }) {
    if (!result.isSuccess) {
      return result.copyWith(
        noteIntentClass: analysis.noteIntentClass,
        decisionReason:
            analysis.decisionReason.isEmpty ? null : analysis.decisionReason,
      );
    }

    final combinedSource = _mergeSourceContext(
      originalContent,
      supportingContent,
    );
    final resolvedIntentClass =
        result.noteIntentClass ?? analysis.noteIntentClass;
    final refinementSource =
        originalContent.trim().isNotEmpty ? originalContent : combinedSource;
    final normalizedRefinedText = _normalizeRefinedText(
      result.refinedText!,
      originalContent: refinementSource,
      commandIntent: commandIntent,
      noteIntentClass: resolvedIntentClass,
    );
    final normalizedSuggestions = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : result.suggestions.isNotEmpty
            ? result.suggestions
                .map(
                  (item) => item.commandIntent.isNone && !commandIntent.isNone
                      ? item.copyWith(commandIntent: commandIntent)
                      : item,
                )
                .toList(growable: false)
            : const <AiSuggestionDraft>[];
    final sanitizedSuggestions = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : _sanitizeSuggestions(
            suggestions: normalizedSuggestions,
            refinedText: normalizedRefinedText,
            originalContent: originalContent,
            supportingContent: supportingContent,
            currentTitle: currentTitle,
            commandIntent: commandIntent,
          );
    final validatedSuggestions = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : _validateSuggestionsStrictly(
            suggestions: sanitizedSuggestions,
            analysis: analysis,
            originalContent: originalContent,
            supportingContent: supportingContent,
            refinedText: normalizedRefinedText,
            commandIntent: commandIntent,
          );
    final completedSuggestions = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : commandIntent.isNone
            ? _resolveSoftSuggestions(
                aiSuggestions: validatedSuggestions,
                analysis: analysis,
              )
            : validatedSuggestions;
    final inferredPrimaryCategory = _resolvePrimaryCategory(
      analysis: analysis,
      originalContent: combinedSource,
      refinedText: normalizedRefinedText,
      suggestions: completedSuggestions,
      result: result,
    );
    final completedSuggestionsWithLabel = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : commandIntent.isNone
            ? _ensureCategoryLabelSuggestion(
                suggestions: completedSuggestions,
                inferredPrimaryCategory: inferredPrimaryCategory,
              )
            : completedSuggestions;
    final decisionReason = _resolveDecisionReason(
      analysis: analysis,
      suggestions: completedSuggestionsWithLabel,
      commandIntent: commandIntent,
    );
    final hasActionableSuggestions = completedSuggestionsWithLabel.any(
      (suggestion) => suggestion.kind != AiSuggestionKind.label,
    );
    final inferredColorIndex = !commandIntent.isNone || hasActionableSuggestions
        ? _colorIndexForCategory(inferredPrimaryCategory)
        : null;
    final normalizedColorIndex = _sanitizeNoteColorIndex(
      result.suggestedColorIndex ?? inferredColorIndex,
    );
    final primaryKind = completedSuggestionsWithLabel.isNotEmpty
        ? completedSuggestionsWithLabel.first.kind
        : result.primaryKind;
    final primaryCategory = completedSuggestionsWithLabel.isNotEmpty
        ? (completedSuggestionsWithLabel.first.category ??
            inferredPrimaryCategory ??
            result.primaryCategory)
        : (inferredPrimaryCategory ?? result.primaryCategory);
    final normalizedRefinedTitle = _resolveRefinedTitle(
      aiRefinedTitle: result.refinedTitle,
      refinedText: normalizedRefinedText,
      currentTitle: currentTitle,
      originalContent: originalContent,
    );

    return AiProcessResult.success(
      refinedText: normalizedRefinedText,
      refinedTitle: normalizedRefinedTitle,
      suggestedColorIndex: normalizedColorIndex,
      primaryKind: primaryKind,
      primaryCategory: primaryCategory,
      confidence: result.confidence,
      commandIntent:
          result.commandIntent.isNone ? commandIntent : result.commandIntent,
      suggestions: completedSuggestionsWithLabel,
      warnings: result.warnings,
      noteIntentClass: resolvedIntentClass,
      decisionReason: result.decisionReason ?? decisionReason,
    );
  }

  List<AiSuggestionDraft> _resolveSoftSuggestions({
    required List<AiSuggestionDraft> aiSuggestions,
    required HybridSafeAnalysis analysis,
  }) {
    if (analysis.allowedKinds.isEmpty) {
      return const [];
    }

    final filteredAiSuggestions = aiSuggestions
        .where((item) => analysis.allowedKinds.contains(item.kind))
        .take(_maxSoftSuggestionsInternal)
        .map(
          (item) => item.copyWith(
            strength: SuggestionStrength.soft,
            surfaceState: SuggestionSurfaceState.noteOnly,
          ),
        )
        .toList(growable: true);

    filteredAiSuggestions.sort((a, b) {
      final byKind = _suggestionRank(a).compareTo(_suggestionRank(b));
      if (byKind != 0) {
        return byKind;
      }
      return (b.confidence ?? 0).compareTo(a.confidence ?? 0);
    });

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

  int _suggestionRank(AiSuggestionDraft suggestion) {
    switch (suggestion.kind) {
      case AiSuggestionKind.event:
        return 0;
      case AiSuggestionKind.task:
        return 1;
      case AiSuggestionKind.routine:
        return 2;
      case AiSuggestionKind.label:
        return 3;
    }
  }

  String _resolveSuggestionTitle({
    required String refinedText,
    required String currentTitle,
    required String originalContent,
  }) {
    final firstLine = refinedText
        .split('\n')
        .map((line) => line.replaceAll(_genericBulletPrefix, '').trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => '');
    if (firstLine.isNotEmpty) return _compactTitle(firstLine);
    if (currentTitle.trim().isNotEmpty &&
        currentTitle != _defaultNewNoteTitle) {
      return _compactTitle(currentTitle.trim());
    }
    final fallbackLine = originalContent
        .trim()
        .split('\n')
        .map((line) => line.trim())
        .firstWhere(
          (line) => line.isNotEmpty,
          orElse: () => _defaultNewNoteTitle,
        );
    return _compactTitle(fallbackLine);
  }

  String _resolveRefinedTitle({
    required String? aiRefinedTitle,
    required String refinedText,
    required String currentTitle,
    required String originalContent,
  }) {
    final normalizedAiTitle = aiRefinedTitle?.trim();
    if (normalizedAiTitle != null &&
        normalizedAiTitle.isNotEmpty &&
        normalizedAiTitle.toLowerCase() != _defaultNewNoteTitle.toLowerCase()) {
      return _compactTitle(normalizedAiTitle);
    }
    return _resolveSuggestionTitle(
      refinedText: refinedText,
      currentTitle: currentTitle,
      originalContent: originalContent,
    );
  }

  bool _shouldAdoptAiTitle(String requestedTitle, AiProcessResult result) {
    return (requestedTitle.isEmpty || requestedTitle == _defaultNewNoteTitle) &&
        result.refinedTitle != null &&
        result.refinedTitle!.isNotEmpty;
  }

  AiCategory? _resolvePrimaryCategory({
    required HybridSafeAnalysis analysis,
    required String originalContent,
    required String refinedText,
    required List<AiSuggestionDraft> suggestions,
    required AiProcessResult result,
  }) {
    final inferredPassiveCategory = _inferPassiveContentCategory(
      '$originalContent\n$refinedText'.trim(),
    );
    if (inferredPassiveCategory == AiCategory.personal ||
        inferredPassiveCategory == AiCategory.study ||
        inferredPassiveCategory == AiCategory.work) {
      return inferredPassiveCategory;
    }
    final actionableSuggestion = suggestions.firstWhere(
      (suggestion) => suggestion.kind != AiSuggestionKind.label,
      orElse: () =>
          const AiSuggestionDraft(kind: AiSuggestionKind.label, title: ''),
    );
    if (actionableSuggestion.title.isEmpty && inferredPassiveCategory != null) {
      return inferredPassiveCategory;
    }

    for (final suggestion in suggestions) {
      if (suggestion.category != null) {
        return suggestion.category;
      }
    }
    if (result.primaryCategory != null) {
      return result.primaryCategory;
    }
    if (analysis.noteIntentClass == NoteIntentClass.ideaNote) {
      return AiCategory.idea;
    }

    return inferredPassiveCategory;
  }

  AiCategory? _inferPassiveContentCategory(String content) {
    final combined = content.trim();
    if (combined.isEmpty) {
      return null;
    }
    final lowerCombined = combined.toLowerCase();
    if (_personalCategoryPattern.hasMatch(combined) ||
        _containsCategoryCue(lowerCombined, const <String>[
          ' life',
          ' journal',
          ' diary',
          ' family',
          ' friend',
          ' health',
          ' visa',
          ' personal',
        ])) {
      return AiCategory.personal;
    }
    if (_studyCategoryPattern.hasMatch(combined) ||
        _containsCategoryCue(lowerCombined, const <String>[
          'study',
          'exam',
          'chapter',
          'course',
          'class',
          'lecture',
          'school',
          'university',
          ' professor',
          ' db',
        ])) {
      return AiCategory.study;
    }
    if (_looksLikeShoppingContent(combined)) {
      return AiCategory.shopping;
    }
    if (_workCategoryPattern.hasMatch(combined) ||
        _containsCategoryCue(lowerCombined, const <String>[
          ' work',
          ' office',
          ' client',
          ' project',
          ' presentation',
          ' deadline',
          ' manager',
          ' team',
          ' email',
        ])) {
      return AiCategory.work;
    }
    return null;
  }

  bool _containsCategoryCue(String lowerCombined, List<String> cues) {
    return cues.any((cue) => lowerCombined.contains(cue));
  }

  bool _looksLikeShoppingContent(String text) {
    final normalized = text.trim().toLowerCase();
    if (normalized.isEmpty) {
      return false;
    }
    if (RegExp(
      r'\b(shopping|groceries|grocery|milk|eggs|bread|store|market|einkauf|einkaufen|lebensmittel|milch|eier|brot|laden|markt|магазин|покупки|продукты|молоко|яйца|хлеб|рынок)\b|(?:\bشراء\b|\bتسوق\b|\bبقالة\b|\bحليب\b|\bبيض\b|\bخبز\b|\bسوق\b)',
      caseSensitive: false,
    ).hasMatch(normalized)) {
      return true;
    }
    for (final clause in _extractCandidateClauses(normalized)) {
      if (_looksLikeShoppingClause(clause)) {
        return true;
      }
    }
    return false;
  }

  bool _looksLikeShoppingClause(String text) {
    final shoppingLeadPattern = RegExp(
      r'^(buy|pick up|pickup|grab|get|kaufen|hol|besorg|купить|взять|اشتر|اشتري|هات)\b',
      caseSensitive: false,
    );
    if (!shoppingLeadPattern.hasMatch(text)) {
      return false;
    }
    final tail = text
        .replaceFirst(shoppingLeadPattern, '')
        .replaceAll(RegExp(r'[^a-z0-9\s-]'), ' ')
        .trim();
    if (tail.isEmpty) {
      return false;
    }
    if (RegExp(
      r'^(but|and|or|if|because|when|while|although|though|that|this|these|those|i|you|he|she|we|they|it|my|your|his|her|our|their)\b',
      caseSensitive: false,
    ).hasMatch(tail)) {
      return false;
    }
    if (RegExp(
      r'\b(is|are|am|was|were|be|been|being|should|need|needs|needed|must|have|has|had|do|does|did|work|works|working|feel|feels|felt|think|thinks|thought|say|says|said|call|calls|called|email|emails|text|texts|review|reviews|finish|finishes|submit|submits|remember|remembers|ask|asks|check|checks|book|books|pay|pays|prepare|prepares|follow)\b',
      caseSensitive: false,
    ).hasMatch(tail)) {
      return false;
    }
    final words = tail
        .split(RegExp(r'\s+'))
        .where((item) => item.length > 1)
        .toList(growable: false);
    return words.isNotEmpty && words.length <= 4;
  }

  List<AiSuggestionDraft> _ensureCategoryLabelSuggestion({
    required List<AiSuggestionDraft> suggestions,
    required AiCategory? inferredPrimaryCategory,
  }) {
    final category = inferredPrimaryCategory;
    if (category == null || !_shouldCreateCategoryLabel(category)) {
      return suggestions;
    }

    final alreadyHasLabel = suggestions.any(
      (item) => item.kind == AiSuggestionKind.label,
    );
    if (alreadyHasLabel) {
      return suggestions;
    }

    final colorIndex = _colorIndexForCategory(category);
    return <AiSuggestionDraft>[
      ...suggestions,
      AiSuggestionDraft(
        kind: AiSuggestionKind.label,
        title: _labelTitleForCategory(category),
        category: category,
        suggestedDestination: 'note_label',
        colorIndex: colorIndex,
        metadataJson: AiSuggestionDraft.buildMetadataJson(
          colorIndex: colorIndex,
        ),
        strength: SuggestionStrength.soft,
        surfaceState: SuggestionSurfaceState.noteOnly,
      ),
    ];
  }

  AiProcessResult _restoreCategoryLabelSuggestion(AiProcessResult result) {
    final suggestions = _ensureCategoryLabelSuggestion(
      suggestions: result.suggestions,
      inferredPrimaryCategory: result.primaryCategory,
    );
    if (suggestions.length == result.suggestions.length) {
      return result;
    }
    return result.copyWith(
      suggestions: suggestions,
      primaryKind: suggestions.first.kind,
      primaryCategory: suggestions.first.category ?? result.primaryCategory,
    );
  }

  bool _shouldCreateCategoryLabel(AiCategory category) {
    switch (category) {
      case AiCategory.work:
      case AiCategory.study:
      case AiCategory.shopping:
      case AiCategory.idea:
      case AiCategory.personal:
        return true;
      case AiCategory.task:
      case AiCategory.event:
      case AiCategory.routine:
        return false;
    }
  }

  String _labelTitleForCategory(AiCategory category) {
    switch (category) {
      case AiCategory.work:
        return 'Work';
      case AiCategory.study:
        return 'Study';
      case AiCategory.shopping:
        return 'Shopping';
      case AiCategory.idea:
        return 'Ideas';
      case AiCategory.personal:
        return 'Personal';
      case AiCategory.task:
        return 'Task';
      case AiCategory.event:
        return 'Event';
      case AiCategory.routine:
        return 'Routine';
    }
  }

  int? _colorIndexForCategory(AiCategory? category) {
    switch (category) {
      case AiCategory.personal:
        return 1;
      case AiCategory.shopping:
        return 2;
      case AiCategory.routine:
        return 3;
      case AiCategory.work:
      case AiCategory.study:
      case AiCategory.idea:
        return 4;
      case AiCategory.event:
        return 5;
      case AiCategory.task:
      case null:
        return null;
    }
  }

  List<AiSuggestionDraft> _sanitizeSuggestions({
    required List<AiSuggestionDraft> suggestions,
    required String refinedText,
    required String originalContent,
    required String supportingContent,
    required String currentTitle,
    required AiCommandIntent commandIntent,
  }) {
    final combinedSource = _mergeSourceContext(
      originalContent,
      supportingContent,
    );
    final explicitMonth = _extractExplicitMonth(combinedSource);

    return suggestions.map((suggestion) {
      final sourceReference = [
        suggestion.extractedText?.trim(),
        originalContent.trim(),
        supportingContent.trim(),
      ].whereType<String>().where((item) => item.isNotEmpty).join('\n');
      final fallbackSource = suggestion.extractedText?.trim().isNotEmpty == true
          ? suggestion.extractedText!.trim()
          : combinedSource;
      final titleNeedsFallback = _isGenericSuggestionTitle(suggestion.title) ||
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
          !_hasMeaningfulSourceOverlap(
            normalizedDetails,
            sourceReference,
          )) {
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
      final normalizedTaskBucket = _sanitizeTaskBucket(
        suggestion: suggestion,
        dueAt: dueAt,
        startAt: startAt,
        sourceReference: sourceReference,
      );
      final normalizedTaskPriority = _sanitizeTaskPriority(
        suggestion: suggestion,
        sourceReference: sourceReference,
        dueAt: dueAt ?? startAt,
        destination:
            normalizedTaskBucket?.value ?? suggestion.suggestedDestination,
      );
      final normalizedRepeatDays = _sanitizeRepeatDays(
        suggestion.repeatDays,
        sourceReference: sourceReference,
      );
      final normalizedRepeatPattern = _sanitizeRepeatPattern(
        suggestion: suggestion,
        repeatDays: normalizedRepeatDays,
        sourceReference: sourceReference,
      );

      return AiSuggestionDraft(
        kind: suggestion.kind,
        title: normalizedTitle,
        details: normalizedDetails,
        category: normalizedCategory,
        commandIntent: suggestion.commandIntent,
        suggestedDestination:
            normalizedTaskBucket?.value ?? suggestion.suggestedDestination,
        dueAt: dueAt,
        startAt: startAt,
        endAt: endAt,
        repeatPattern: normalizedRepeatPattern.trim().isEmpty
            ? null
            : normalizedRepeatPattern,
        repeatDays: normalizedRepeatDays,
        taskPriority: normalizedTaskPriority,
        taskBucket: normalizedTaskBucket,
        colorIndex: _sanitizeNoteColorIndex(suggestion.colorIndex),
        confidence: suggestion.confidence,
        extractedText: suggestion.extractedText,
        metadataJson: AiSuggestionDraft.buildMetadataJson(
          existingMetadataJson: suggestion.metadataJson,
          taskPriority: normalizedTaskPriority,
          taskBucket: normalizedTaskBucket,
          repeatDays: normalizedRepeatDays,
          colorIndex: _sanitizeNoteColorIndex(suggestion.colorIndex),
        ),
        strength: suggestion.strength,
        surfaceState: suggestion.surfaceState,
      );
    }).toList(growable: false);
  }

  List<AiSuggestionDraft> _validateSuggestionsStrictly({
    required List<AiSuggestionDraft> suggestions,
    required HybridSafeAnalysis analysis,
    required String originalContent,
    required String supportingContent,
    required String refinedText,
    required AiCommandIntent commandIntent,
  }) {
    final combinedSource = _mergeSourceContext(
      _mergeSourceContext(originalContent, supportingContent),
      refinedText,
    ).toLowerCase();

    return suggestions.where((suggestion) {
      if (!commandIntent.isNone) {
        return analysis.allowedKinds.contains(suggestion.kind);
      }
      if (!analysis.allowedKinds.contains(suggestion.kind)) {
        return false;
      }

      final evidence = [
        suggestion.title,
        suggestion.details,
        suggestion.extractedText,
      ].whereType<String>().join(' ');
      if (!_hasMeaningfulSourceOverlap(evidence, combinedSource)) {
        return false;
      }

      final confidence = suggestion.confidence;
      if (confidence != null && confidence < 0.45) {
        return false;
      }

      switch (suggestion.kind) {
        case AiSuggestionKind.event:
          return suggestion.startAt != null ||
              suggestion.endAt != null ||
              _eventCuePattern.hasMatch(combinedSource);
        case AiSuggestionKind.routine:
          return suggestion.repeatPattern != null ||
              suggestion.repeatDays.isNotEmpty ||
              _routineCuePattern.hasMatch(combinedSource);
        case AiSuggestionKind.task:
          return true;
        case AiSuggestionKind.label:
          return suggestion.category != null;
      }
    }).toList(growable: false);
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

  TaskPlacement? _sanitizeTaskBucket({
    required AiSuggestionDraft suggestion,
    required DateTime? dueAt,
    required DateTime? startAt,
    required String sourceReference,
  }) {
    if (suggestion.kind != AiSuggestionKind.task) {
      return null;
    }

    final explicitBucket = suggestion.taskBucket ??
        AiSuggestionDraft.parseTaskBucket(suggestion.suggestedDestination);
    if (explicitBucket != null) {
      if (explicitBucket == TaskPlacement.backlog) {
        return _inferTaskBucket(sourceReference, dueAt: dueAt ?? startAt);
      }
      return explicitBucket;
    }

    return _inferTaskBucket(sourceReference, dueAt: dueAt ?? startAt);
  }

  TaskPriority? _sanitizeTaskPriority({
    required AiSuggestionDraft suggestion,
    required String sourceReference,
    required DateTime? dueAt,
    required String? destination,
  }) {
    if (suggestion.kind != AiSuggestionKind.task) {
      return null;
    }
    return suggestion.taskPriority ??
        _inferTaskPriority(
          sourceReference,
          destination: destination,
          dueAt: dueAt,
        );
  }

  String _sanitizeRepeatPattern({
    required AiSuggestionDraft suggestion,
    required List<int> repeatDays,
    required String sourceReference,
  }) {
    if (suggestion.kind != AiSuggestionKind.routine) {
      return suggestion.repeatPattern ?? '';
    }

    if (suggestion.repeatPattern != null &&
        suggestion.repeatPattern!.trim().isNotEmpty) {
      final normalized = normalizeRoutineRepeatPattern(
        suggestion.repeatPattern!,
      );
      if (normalized == 'selected_days' && repeatDays.isEmpty) {
        return 'weekly';
      }
      if (normalized == 'weekly' && repeatDays.isEmpty) {
        final inferredWeeklyDays = AiSuggestionDraft.parseRepeatDays(
          sourceReference,
        );
        if (inferredWeeklyDays.isNotEmpty) {
          return 'selected_days';
        }
      }
      return normalized;
    }

    return _inferRoutineSchedule(sourceReference).$1;
  }

  List<int> _sanitizeRepeatDays(
    List<int> repeatDays, {
    required String sourceReference,
  }) {
    if (repeatDays.isNotEmpty) {
      return repeatDays;
    }
    return _inferRoutineSchedule(sourceReference).$2;
  }

  TaskPlacement _inferTaskBucket(String source, {DateTime? dueAt}) {
    final lower = source.toLowerCase();
    if (lower.contains('today') ||
        lower.contains('tonight') ||
        lower.contains('asap') ||
        lower.contains('right away')) {
      return TaskPlacement.today;
    }
    if (lower.contains('tomorrow') || lower.contains('this week')) {
      return TaskPlacement.week;
    }
    if (dueAt != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final dueDay = DateTime(dueAt.year, dueAt.month, dueAt.day);
      if (dueDay == today) {
        return TaskPlacement.today;
      }
      if (dueDay.isAfter(today) &&
          dueDay.isBefore(today.add(const Duration(days: 7)))) {
        return TaskPlacement.week;
      }
      return TaskPlacement.scheduled;
    }
    if (RegExp(
      r'\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday|next week)\b',
      caseSensitive: false,
    ).hasMatch(source)) {
      return TaskPlacement.week;
    }
    return TaskPlacement.today;
  }

  TaskPriority? _inferTaskPriority(
    String source, {
    required String? destination,
    DateTime? dueAt,
  }) {
    final lower = source.toLowerCase();
    if (RegExp(
      r'\b(urgent|asap|critical|must do|must-do|immediately)\b',
    ).hasMatch(lower)) {
      return TaskPriority.mustDo;
    }
    if (RegExp(
      r'\b(optional|later|someday|low priority|if possible)\b',
    ).hasMatch(lower)) {
      return TaskPriority.lowPriority;
    }
    if (RegExp(r'\b(want to|would like to|nice to have)\b').hasMatch(lower)) {
      return TaskPriority.wantToDo;
    }
    if (destination == TaskPlacement.today.value ||
        lower.contains('today') ||
        lower.contains('tomorrow')) {
      return TaskPriority.important;
    }
    if (dueAt != null) {
      final now = DateTime.now();
      if (!dueAt.isAfter(now.add(const Duration(days: 1)))) {
        return TaskPriority.important;
      }
    }
    return null;
  }

  (String, List<int>) _inferRoutineSchedule(String source) {
    final lower = source.toLowerCase();
    if (lower.contains('weekdays')) {
      return ('weekdays', const <int>[]);
    }

    final repeatDays = AiSuggestionDraft.parseRepeatDays(source);
    if (repeatDays.length > 1) {
      return ('selected_days', repeatDays);
    }
    if (repeatDays.length == 1) {
      return ('weekly', repeatDays);
    }
    if (lower.contains('weekly') || lower.contains('every week')) {
      return ('weekly', const <int>[]);
    }
    return ('daily', const <int>[]);
  }

  int? _sanitizeNoteColorIndex(int? colorIndex) {
    if (colorIndex == null) return null;
    if (colorIndex < 1 || colorIndex > 5) {
      return null;
    }
    return colorIndex;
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
      final normalizedLine = line.replaceAll(_genericBulletPrefix, '').trim();
      if (normalizedLine.isEmpty ||
          _promptLeakPrefix.hasMatch(normalizedLine)) {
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
      final formattedPassiveRefinement =
          noteIntentClass == NoteIntentClass.actionableMixed
              ? _formatActionablePassiveRefinement(passiveRefinement)
              : passiveRefinement;
      return _isSafePassiveRefinement(
        original: originalContent,
        refined: formattedPassiveRefinement,
        allowStructuredFormatting:
            noteIntentClass == NoteIntentClass.ideaNote ||
                noteIntentClass == NoteIntentClass.actionableMixed,
      )
          ? formattedPassiveRefinement
          : originalContent.trim();
    }

    return deduped.join('\n');
  }

  String _formatActionablePassiveRefinement(String refinement) {
    final normalized = refinement.trim();
    if (normalized.isEmpty || !normalized.contains('\n')) {
      final clauses = _extractCandidateClauses(normalized);
      if (clauses.length >= 2 && clauses.length <= 6) {
        return clauses
            .map((clause) => '- ${_sentenceCase(clause.trim())}')
            .join('\n');
      }
      return normalized;
    }

    final lines = normalized
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
    if (lines.length <= 1) {
      return normalized;
    }

    return lines.map((line) {
      final cleaned = line.trim();
      if (cleaned.isEmpty) {
        return cleaned;
      }
      final withSentenceCase = cleaned[0].toUpperCase() + cleaned.substring(1);
      final hasTerminalPunctuation = RegExp(
        r'[.!?]$',
      ).hasMatch(withSentenceCase);
      final finalized =
          hasTerminalPunctuation ? withSentenceCase : '$withSentenceCase.';
      return '- $finalized';
    }).join('\n');
  }

  String _sentenceCase(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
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
    if (trimmedRefined.length >
        (trimmedOriginal.length * maxLengthMultiplier) + maxLengthDelta) {
      return false;
    }

    final originalWords = _tokenizeMeaningfulWords(trimmedOriginal);
    final refinedWords = _tokenizeMeaningfulWords(trimmedRefined);
    if (originalWords.isEmpty || refinedWords.isEmpty) {
      return trimmedRefined.length <= trimmedOriginal.length + 16;
    }

    final overlapCount = refinedWords.where(originalWords.contains).length;
    final extraWords = refinedWords.difference(originalWords);
    if (extraWords.length > 2) {
      return false;
    }

    final minimumOverlap =
        originalWords.length < 3 ? 1 : (originalWords.length / 2).ceil();
    return overlapCount >= minimumOverlap;
  }

  Map<String, Object?> _resultToLog(AiProcessResult result) {
    return <String, Object?>{
      'stage': result.stage,
      'isSuccess': result.isSuccess,
      'error': result.error,
      'refinedTitleChars': result.refinedTitle?.length,
      'refinedTextChars': result.refinedText?.length,
      'suggestedColorIndex': result.suggestedColorIndex,
      'primaryKind': result.primaryKind?.value,
      'primaryCategory': result.primaryCategory?.value,
      'confidence': result.confidence,
      'commandIntent': result.commandIntent.value,
      'warnings': result.warnings,
      'noteIntentClass': result.noteIntentClass?.value,
      'decisionReason': result.decisionReason,
      'rawResponseChars': result.rawResponse?.length,
      'recoveredFromPartialResponse': result.recoveredFromPartialResponse,
      'suggestions':
          result.suggestions.map(_suggestionDraftToLog).toList(growable: false),
    };
  }

  Map<String, Object?> _suggestionDraftToLog(AiSuggestionDraft suggestion) {
    return <String, Object?>{
      'kind': suggestion.kind.value,
      'titleChars': suggestion.title.length,
      'detailsChars': suggestion.details?.length,
      'category': suggestion.category?.value,
      'commandIntent': suggestion.commandIntent.value,
      'suggestedDestination': suggestion.suggestedDestination,
      'dueAt': suggestion.dueAt?.toIso8601String(),
      'startAt': suggestion.startAt?.toIso8601String(),
      'endAt': suggestion.endAt?.toIso8601String(),
      'repeatPattern': suggestion.repeatPattern,
      'repeatDays': suggestion.repeatDays,
      'taskPriority': suggestion.taskPriority?.value,
      'taskBucket': suggestion.taskBucket?.value,
      'colorIndex': suggestion.colorIndex,
      'confidence': suggestion.confidence,
      'extractedTextChars': suggestion.extractedText?.length,
      'metadataJsonChars': suggestion.metadataJson?.length,
      'strength': suggestion.strength.value,
      'surfaceState': suggestion.surfaceState.value,
    };
  }
}

class _QueuedNoteWork {
  _QueuedNoteWork(this.queued)
      : enqueuedAt = DateTime.now(),
        updatedAt = DateTime.now();

  final QueuedAiNote queued;
  final DateTime enqueuedAt;
  final Completer<void> _completer = Completer<void>();
  String? _requeueReason;
  bool _requeueAfterCompletion = false;
  String stage = 'queued';
  int attempt = 0;
  DateTime? startedAt;
  DateTime updatedAt;

  Future<void> get done => _completer.future;
  String? get requeueReason => _requeueReason;
  bool get shouldRequeueAfterCompletion => _requeueAfterCompletion;

  void requestRequeue(String reason) {
    _requeueAfterCompletion = true;
    final normalized = reason.trim();
    _requeueReason = normalized.isEmpty ? 'chat_priority' : normalized;
    updatedAt = DateTime.now();
  }

  void requestNoRequeue() {
    _requeueAfterCompletion = false;
    _requeueReason = null;
    updatedAt = DateTime.now();
  }

  void markStage(String value, {int? attempt}) {
    final normalized = value.trim();
    if (normalized.isNotEmpty) {
      stage = normalized;
    }
    if (attempt != null) {
      this.attempt = attempt;
    }
    startedAt ??= DateTime.now();
    updatedAt = DateTime.now();
  }

  int? elapsedMs(DateTime now) {
    final started = startedAt;
    if (started == null) {
      return null;
    }
    return now.difference(started).inMilliseconds;
  }

  void complete() {
    if (_completer.isCompleted) {
      return;
    }
    _completer.complete();
  }
}
