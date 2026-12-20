import 'package:mind_flow/ai/ai_diagnostic_metadata.dart';
import 'package:mind_flow/domain/calendar_date.dart';
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_image_input_preprocessor.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/ai_background_drain_policy.dart';
import 'package:mind_flow/ai/application/ai_background_drain_session.dart';
import 'package:mind_flow/ai/application/ai_failure_policy.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/application/event_handoff_payload_builder.dart';
import 'package:mind_flow/ai/application/ai_prompt_versions.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/ai_runtime_capabilities.dart';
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
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';
import 'package:mind_flow/ui/state/locale_preferences.dart';

export 'package:mind_flow/ai/application/ai_prompt_versions.dart'
    show aiPromptVersion;

const _defaultNewNoteTitle = 'New Note';
const _maxPromptImageAttachments = 4;
const _maxPromptImageCharsPerAttachment = 900;
const _maxPromptImageCharsTotal = 2400;
const _liteRtContextTrimWarning = 'input_truncated_for_litert_context';
const _liteRtContextOmittedMarker =
    '[Middle of long note omitted for local AI context safety.]';
const _maxSoftSuggestionsInternal = 6;
const String _operationModeRefineOnly = 'refine_only_note';
const String _operationModeActionExtract = 'extract_actions';
const String _operationModeExplicitCommand = 'execute_command';
const String _noteSourceModeTextOnly = 'text_only';
const String _noteSourceModeTextPlusImageEvidence = 'text_plus_image_evidence';
const String _noteSourceModeImageEvidenceOnly = 'image_evidence_only';
const String _noteSourceModeImageOnly = 'image_only';
const String _noteSourceModeAttachmentOnly = 'attachment_only';
const Duration _refineOnlyWatchdog = Duration(seconds: 45);
const Duration _largeRefineOnlyWatchdog = Duration(seconds: 90);
const Duration _actionExtractWatchdog = Duration(seconds: 35);
const Duration _largeActionExtractWatchdog = Duration(seconds: 60);
const Duration _explicitCommandWatchdog = Duration(seconds: 90);
const Duration _largeExplicitCommandWatchdog = Duration(minutes: 3);
const Duration _cancelDrainGrace = Duration(seconds: 8);
const Duration _watchdogResultSettleGrace = Duration(seconds: 2);
const Duration _runtimePressureWatchdogStep = Duration(seconds: 5);
const Duration _actionExtractPressureWatchdogBonus = Duration(seconds: 5);
const Duration _memoryPressureWatchdogBonus = Duration(seconds: 10);
const Duration _queueDiagnosticsMinInterval = Duration(milliseconds: 750);
const Duration _defaultBackgroundDrainMaxDuration = Duration(seconds: 75);
final RegExp _imageEvidenceDateOrTimePattern = RegExp(
  r'\b('
  r'\d{1,2}[:.]\d{2}|'
  r'\d{1,2}\s*-\s*\d{1,2}|'
  r'today|tomorrow|tonight|'
  r'mon(day)?|tue(s|sday)?|wed(nesday)?|thu(rs|rsday)?|fri(day)?|sat(urday)?|sun(day)?|'
  r'montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|'
  r'jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec|'
  r'januar|februar|marz|maerz|april|mai|juni|juli|august|september|oktober|november|dezember|'
  r'uhr'
  r')\b',
  caseSensitive: false,
);
const Set<String> _imageEvidenceKeywords = <String>{
  'upload',
  'submit',
  'bring',
  'call',
  'email',
  'review',
  'meeting',
  'appointment',
  'deadline',
  'due',
  'exam',
  'exercise',
  'sheet',
  'solution',
  'class',
  'lecture',
  'seminar',
  'room',
  'hall',
  'doctor',
  'clinic',
  'passport',
  'visa',
  'invoice',
  'auftrag',
  'abgabe',
  'losung',
  'loesung',
  'bringe',
  'anrufen',
  'treffen',
  'raum',
  'uhr',
  'klausur',
  'vorlesung',
  'blatt',
};
typedef AiBackgroundDrainModeChanged = Future<void> Function(
    bool active, String reason);

class _AiPromptBudget {
  const _AiPromptBudget({
    required this.maxPrimaryContentChars,
    required this.maxImageContextChars,
    required this.maxTotalPayloadChars,
  });

  final int maxPrimaryContentChars;
  final int maxImageContextChars;
  final int maxTotalPayloadChars;
}

class _PreparedAiPayload {
  const _PreparedAiPayload({
    required this.payload,
    required this.reduced,
  });

  final String payload;
  final bool reduced;
}

class AiNoteRuntimePressureConfig {
  const AiNoteRuntimePressureConfig({
    this.longJobThreshold = const Duration(seconds: 25),
    this.fastRecoveryThreshold = const Duration(seconds: 8),
    this.baseRetryDelay = const Duration(seconds: 3),
    this.elevatedRetryDelay = const Duration(seconds: 7),
    this.runtimeFailureRetryDelay = const Duration(seconds: 10),
    this.longJobCooldown = const Duration(seconds: 4),
    this.queuePressureCooldown = const Duration(seconds: 6),
    this.runtimeFailureCooldown = const Duration(seconds: 10),
    this.memoryPressureCooldown = const Duration(seconds: 45),
    this.queuePressureThreshold = 3,
    this.maxPressureLevel = 3,
    this.sequentialRuntimeReleaseMinPressureLevel = 2,
    this.sequentialRuntimeReleaseMinHeavyStreak = 2,
    this.sequentialRuntimeReleaseMinGap = const Duration(seconds: 45),
  });

  final Duration longJobThreshold;
  final Duration fastRecoveryThreshold;
  final Duration baseRetryDelay;
  final Duration elevatedRetryDelay;
  final Duration runtimeFailureRetryDelay;
  final Duration longJobCooldown;
  final Duration queuePressureCooldown;
  final Duration runtimeFailureCooldown;
  final Duration memoryPressureCooldown;
  final int queuePressureThreshold;
  final int maxPressureLevel;
  final int sequentialRuntimeReleaseMinPressureLevel;
  final int sequentialRuntimeReleaseMinHeavyStreak;
  final Duration sequentialRuntimeReleaseMinGap;
}

class DisabledAiModeEntry {
  const DisabledAiModeEntry({
    required this.immediateOwnedNoteIds,
    required this.settledOwnedNoteIds,
  });

  final Set<int> immediateOwnedNoteIds;
  final Future<Set<int>> settledOwnedNoteIds;
}

Future<String> _defaultActiveModelFileNameResolver() async {
  return aiActiveModelName;
}

String _defaultCurrentLanguageCodeResolver() {
  return PlatformDispatcher.instance.locale.languageCode.toLowerCase();
}

AiRuntimeCapabilities _defaultRuntimeCapabilitiesResolver() {
  return const AiRuntimeCapabilities(
    supportsTextChat: true,
    supportsTextNoteRefine: true,
    supportsImageChat: false,
    supportsImageNoteRefine: false,
  );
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
    imageInputPreprocessor: ref.watch(aiImageInputPreprocessorProvider),
    runtimeCapabilitiesResolver: () => ref.read(aiRuntimeCapabilitiesProvider),
    activeModelFileNameResolver: runtimeManager.getActiveModelFileName,
    requestActiveInferenceCancel:
        runtimeManager.requestBackgroundRefinementYield,
    pauseBackgroundRefinement: runtimeManager.pauseBackgroundRefinement,
    onBackgroundDrainModeChanged: runtimeManager.setHiddenBackgroundDrainActive,
    releaseBackgroundRuntimeResources:
        runtimeManager.releaseBackgroundResources,
    aiEnabledResolver: () => ref.read(aiWorkAllowedProvider),
    currentLanguageCodeResolver: () =>
        (ref.read(appLocaleProvider) ?? PlatformDispatcher.instance.locale)
            .languageCode
            .toLowerCase(),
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
    this.queuedNoteIdSet = const <int>{},
    this.lastTransitionAt,
    this.isPaused = false,
    this.pauseReason,
    this.runtimePressureLevel = 0,
    this.runtimeCooldownRemainingMs,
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
  final Set<int> queuedNoteIdSet;
  final DateTime? lastTransitionAt;
  final bool isPaused;
  final String? pauseReason;
  final int runtimePressureLevel;
  final int? runtimeCooldownRemainingMs;
}

class AiNoteProcessor {
  static const _refineOnlyPromptBudget = _AiPromptBudget(
    maxPrimaryContentChars: 2800,
    maxImageContextChars: 700,
    maxTotalPayloadChars: 4300,
  );
  static const _actionExtractPromptBudget = _AiPromptBudget(
    maxPrimaryContentChars: 2400,
    maxImageContextChars: 500,
    maxTotalPayloadChars: 3600,
  );
  static const _explicitCommandPromptBudget = _AiPromptBudget(
    maxPrimaryContentChars: 2600,
    maxImageContextChars: 600,
    maxTotalPayloadChars: 3800,
  );
  static final RegExp _genericBulletPrefix = RegExp(r'^[\-\*\u2022\s]+');
  static final RegExp _promptLeakPrefix = RegExp(
    r'^(requested|request|requested title|title|command|command intent|prompt version|now|now iso)\s*:',
    caseSensitive: false,
  );
  static final RegExp _sentenceSplitPattern = RegExp(
    r'(?:\r?\n)+|(?<=[.!?])\s+|,\s+(?=also\b)',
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
  final AiImageInputPreprocessor? imageInputPreprocessor;
  final AiRuntimeCapabilities Function() runtimeCapabilitiesResolver;
  final Future<String> Function() activeModelFileNameResolver;
  final String Function() currentLanguageCodeResolver;
  final bool Function() aiEnabledResolver;
  final Future<bool> Function(String reason)? requestActiveInferenceCancel;
  final AiBackgroundPauseHandle Function(String reason)?
      pauseBackgroundRefinement;
  final AiBackgroundDrainModeChanged? onBackgroundDrainModeChanged;
  final Future<void> Function(String reason)? releaseBackgroundRuntimeResources;
  final Duration Function({
    required String operationMode,
    required int inputChars,
    required int requestPayloadChars,
  })? watchdogTimeoutResolver;
  final AiNoteRuntimePressureConfig runtimePressureConfig;
  final Duration cancelDrainGraceOverride;
  final Duration watchdogResultSettleGraceOverride;
  final AiBackgroundDrainPolicy _backgroundDrainPolicy =
      const AiBackgroundDrainPolicy();
  final ListQueue<int> _queuedNoteOrder = ListQueue<int>();
  final Map<int, _QueuedNoteWork> _queuedWorkByNoteId =
      <int, _QueuedNoteWork>{};
  final StreamController<AiNoteQueueStatus> _queueStatusController =
      StreamController<AiNoteQueueStatus>.broadcast();
  _QueuedNoteWork? _activeWork;
  int? _activeNoteId;
  Future<void>? _nativeNoteDrainFuture;
  int? _nativeNoteDrainNoteId;
  bool _isDrainingQueue = false;
  DateTime? _lastQueueDiagnosticsAt;
  String? _lastQueueDiagnosticsSignature;
  String? _lastEmittedQueueUiSignature;
  int _runtimePressureLevel = 0;
  String? _runtimePressureReason;
  DateTime? _runtimeCooldownUntil;
  bool _memoryPressureBackoffActive = false;
  AiBackgroundPauseHandle? _runtimePressurePauseHandle;
  bool _backgroundDrainMode = false;
  AiBackgroundDrainSession? _backgroundDrainSession;
  Timer? _backgroundDrainDeadlineTimer;
  bool _backgroundRuntimeReleased = false;
  bool _runtimeCooldownRuntimeReleased = false;
  bool _runtimeResourcesPreparedForNextNote = false;
  int _sustainedRuntimePressureNoteStreak = 0;
  DateTime? _lastRuntimePressureResourceReleaseAt;
  bool _manualRuntimeProcessingBlocked = false;
  String? _manualRuntimeProcessingBlockReason;
  bool _aiModeDisabled = false;
  int _aiModeGeneration = 0;
  int _activeAdmissions = 0;
  Completer<void>? _admissionSettledCompleter;
  Set<int> _admissionObservedNoteIds = <int>{};
  Future<Set<int>>? _disabledAiModeSettleFuture;

  bool get _isBackgroundDrainPaused =>
      _backgroundDrainMode &&
      _activeNoteId == null &&
      _nativeNoteDrainFuture == null &&
      _queuedNoteOrder.isNotEmpty &&
      !_backgroundDrainDecision().allowNextHiddenStart;

  bool get _isQueueDrainBlocked =>
      _isBackgroundDrainPaused || _manualRuntimeProcessingBlocked;

  AiNoteProcessor({
    required this.aiRepository,
    required this.orchestrator,
    required this.commandDetector,
    required this.hybridSafePolicy,
    NotePhotoTextExtractor? photoTextExtractor,
    this.imageInputPreprocessor,
    AiRuntimeCapabilities Function()? runtimeCapabilitiesResolver,
    Future<String> Function()? activeModelFileNameResolver,
    String Function()? currentLanguageCodeResolver,
    bool Function()? aiEnabledResolver,
    this.requestActiveInferenceCancel,
    this.pauseBackgroundRefinement,
    this.onBackgroundDrainModeChanged,
    this.releaseBackgroundRuntimeResources,
    this.watchdogTimeoutResolver,
    Duration? cancelDrainGraceOverride,
    Duration? watchdogResultSettleGraceOverride,
    this.runtimePressureConfig = const AiNoteRuntimePressureConfig(),
  })  : photoTextExtractor =
            photoTextExtractor ?? const NotePhotoTextExtractor(),
        runtimeCapabilitiesResolver =
            runtimeCapabilitiesResolver ?? _defaultRuntimeCapabilitiesResolver,
        activeModelFileNameResolver =
            activeModelFileNameResolver ?? _defaultActiveModelFileNameResolver,
        currentLanguageCodeResolver =
            currentLanguageCodeResolver ?? _defaultCurrentLanguageCodeResolver,
        aiEnabledResolver = aiEnabledResolver ?? (() => true),
        cancelDrainGraceOverride =
            cancelDrainGraceOverride ?? _cancelDrainGrace,
        watchdogResultSettleGraceOverride =
            watchdogResultSettleGraceOverride ?? _watchdogResultSettleGrace;

  AiBackgroundDrainSession? get backgroundDrainSession =>
      _backgroundDrainSession;

  DisabledAiModeEntry enterDisabledAiMode({
    String reason = 'ai_disabled_by_user',
  }) {
    final immediateOwnedNoteIds = <int>{
      ..._queuedWorkByNoteId.keys,
      ..._queuedNoteOrder,
      ..._admissionObservedNoteIds,
      if (_activeNoteId != null) _activeNoteId!,
    };
    if (_aiModeDisabled && _disabledAiModeSettleFuture != null) {
      return DisabledAiModeEntry(
        immediateOwnedNoteIds: immediateOwnedNoteIds,
        settledOwnedNoteIds: _disabledAiModeSettleFuture!,
      );
    }

    _aiModeDisabled = true;
    _aiModeGeneration += 1;
    _activeWork?.requestNoRequeue();
    final cancelFuture = _activeWork == null
        ? Future<bool>.value(false)
        : requestActiveInferenceCancel?.call(reason) ??
            Future<bool>.value(false);

    final queuedWork = _queuedWorkByNoteId.values.toList(growable: false);
    _queuedWorkByNoteId.clear();
    _queuedNoteOrder.clear();
    for (final work in queuedWork) {
      unawaited(
        aiRepository.discardQueuedJob(
          work.queued.jobId,
          reason: reason,
        ),
      );
      work.complete();
    }

    _emitQueueStatus();
    _disabledAiModeSettleFuture = _settleDisabledAiMode(
      immediateOwnedNoteIds,
      cancelFuture: cancelFuture,
      reason: reason,
    );
    return DisabledAiModeEntry(
      immediateOwnedNoteIds: immediateOwnedNoteIds,
      settledOwnedNoteIds: _disabledAiModeSettleFuture!,
    );
  }

  void exitDisabledAiMode() {
    _aiModeDisabled = false;
    _aiModeGeneration += 1;
    _disabledAiModeSettleFuture = null;
    _admissionObservedNoteIds = <int>{};
    if (_queuedNoteOrder.isNotEmpty) {
      _scheduleQueueDrain();
    }
  }

  AiNoteQueueStatus get currentQueueStatus {
    final activeWork = _activeWork;
    final now = DateTime.now();
    final backgroundDecision = _backgroundDrainDecision(now);
    final activeModelFileName =
        activeWork == null ? null : _queuedModelFileName(activeWork.queued);
    final cooldownRemainingMs = _runtimeCooldownRemainingMs(now);
    final requeuePauseActive =
        activeWork?.shouldRequeueAfterCompletion ?? false;
    final cooldownPauseActive =
        cooldownRemainingMs != null && cooldownRemainingMs > 0;
    final backgroundPauseActive = _isBackgroundDrainPaused;
    final manualRuntimePauseActive = _manualRuntimeProcessingBlocked;
    final pauseReason = requeuePauseActive
        ? activeWork?.requeueReason
        : cooldownPauseActive
            ? _runtimePressureReason
            : manualRuntimePauseActive
                ? _manualRuntimeProcessingBlockReason
                : backgroundPauseActive
                    ? backgroundDecision.reason
                    : null;
    return AiNoteQueueStatus(
      queuedNoteIds: _queuedNoteOrder.toList(growable: false),
      queuedNoteIdSet: _queuedNoteOrder.toSet(),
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
      lastTransitionAt: activeWork?.updatedAt,
      maxQueuedCount: 0,
      isPaused: requeuePauseActive ||
          cooldownPauseActive ||
          backgroundPauseActive ||
          manualRuntimePauseActive,
      pauseReason: pauseReason,
      runtimePressureLevel: _runtimePressureLevel,
      runtimeCooldownRemainingMs: cooldownRemainingMs,
    );
  }

  Stream<AiNoteQueueStatus> watchQueueStatus() async* {
    yield currentQueueStatus;
    yield* _queueStatusController.stream;
  }

  Future<void> recoverInterruptedNoteWork({
    String reason = 'app_resume',
  }) async {
    if (_aiModeDisabled || !aiEnabledResolver()) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'recovery_skipped',
          data: <String, Object?>{
            'reason': reason,
            'skipReason': 'ai_disabled',
          },
        ),
      );
      return;
    }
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

    final generation = _aiModeGeneration;
    final recoveredNoteIds = await aiRepository.recoverInterruptedNoteJobs(
      reason: reason,
    );
    if (recoveredNoteIds.isEmpty) {
      return;
    }
    if (_aiModeDisabled ||
        generation != _aiModeGeneration ||
        !aiEnabledResolver()) {
      await aiRepository.dismissPendingNoteWorkForDisabledAi(
        forcedNoteIds: recoveredNoteIds.toSet(),
        reason: 'ai_disabled_by_user',
      );
      return;
    }
    final previousAppSession =
        AppDiagnosticsService.instance.lastRecoveredAppSessionSnapshot;
    final previousSnapshot = previousAppSession?['previousSnapshot'];
    final previousSnapshotMap = previousSnapshot is Map<String, Object?>
        ? previousSnapshot
        : previousSnapshot is Map
            ? <String, Object?>{
                for (final entry in previousSnapshot.entries)
                  '${entry.key}': entry.value,
              }
            : null;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'recovery_requeued',
        data: <String, Object?>{
          'reason': reason,
          'noteCount': recoveredNoteIds.length,
          'noteIds': recoveredNoteIds,
          if (previousAppSession != null)
            'previousRecoveryKind': previousAppSession['recoveryKind'],
          if (previousSnapshotMap != null) ...<String, Object?>{
            'previousHiddenBackgroundDrainActive':
                previousSnapshotMap['hiddenBackgroundDrainActive'],
            'previousHiddenBackgroundDrainReason':
                previousSnapshotMap['hiddenBackgroundDrainReason'],
            'previousHiddenBackgroundDrainStopReason':
                previousSnapshotMap['hiddenBackgroundDrainStopReason'],
            'previousHiddenBackgroundDrainStartedAt':
                previousSnapshotMap['hiddenBackgroundDrainStartedAt'],
            'previousHiddenBackgroundDrainStoppedAt':
                previousSnapshotMap['hiddenBackgroundDrainStoppedAt'],
          },
        },
      ),
    );
    for (final noteId in recoveredNoteIds) {
      if (_aiModeDisabled ||
          generation != _aiModeGeneration ||
          !aiEnabledResolver()) {
        await aiRepository.dismissPendingNoteWorkForDisabledAi(
          forcedNoteIds: recoveredNoteIds.toSet(),
          reason: 'ai_disabled_by_user',
        );
        return;
      }
      await queueAndProcess(noteId);
    }
  }

  Future<bool> yieldActiveBackgroundWorkForChat({
    String reason = 'chat_priority',
  }) async {
    return yieldActiveBackgroundWork(reason: reason);
  }

  Future<bool> yieldActiveBackgroundWork({
    String reason = 'manual_runtime_unload',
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

  Future<void> setManualRuntimeProcessingBlocked(
    bool blocked, {
    String? reason,
  }) async {
    final normalizedReason = reason?.trim();
    final nextReason = blocked
        ? (normalizedReason == null || normalizedReason.isEmpty
            ? 'AI is unloaded until you load it again.'
            : normalizedReason)
        : null;
    final changed = _manualRuntimeProcessingBlocked != blocked ||
        _manualRuntimeProcessingBlockReason != nextReason;
    _manualRuntimeProcessingBlocked = blocked;
    _manualRuntimeProcessingBlockReason = nextReason;
    if (!changed) {
      return;
    }
    _emitQueueStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: blocked
            ? 'manual_runtime_block_enabled'
            : 'manual_runtime_block_disabled',
        data: <String, Object?>{
          if (nextReason != null) 'reason': nextReason,
          'queueDepth': _queuedNoteOrder.length,
          'activeNoteId': _activeNoteId,
        },
      ),
    );
    if (!blocked && _queuedNoteOrder.isNotEmpty) {
      _scheduleQueueDrain();
    }
  }

  Future<void> enterBackgroundDrainMode({
    String reason = 'app_background',
    int maxTotalBackgroundNotes = 3,
    Duration maxDuration = _defaultBackgroundDrainMaxDuration,
  }) async {
    _backgroundDrainDeadlineTimer?.cancel();
    _backgroundDrainMode = true;
    await onBackgroundDrainModeChanged?.call(true, reason);
    final maxTotalNotes = maxTotalBackgroundNotes.clamp(0, 3);
    final activeAlreadyRunning = _activeNoteId != null;
    final remainingAdditionalStarts =
        (maxTotalNotes - (activeAlreadyRunning ? 1 : 0)).clamp(0, 3);
    _backgroundDrainSession = AiBackgroundDrainSession(
      reason: reason,
      maxTotalNotes: maxTotalNotes,
      activeCountedInBudget: activeAlreadyRunning,
      remainingAdditionalStarts: remainingAdditionalStarts,
      startedAt: DateTime.now(),
      maxDuration: maxDuration,
    );
    _backgroundDrainDeadlineTimer = Timer(maxDuration, () {
      unawaited(
        failClosedBackgroundDrain(reason: 'time_budget_elapsed'),
      );
    });
    _recordBackgroundDrainSessionContext();
    _backgroundRuntimeReleased = false;
    _emitQueueStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'background_drain_enabled',
        data: <String, Object?>{
          'reason': reason,
          'maxTotalNotes': maxTotalNotes,
          'activeCountedInBudget': activeAlreadyRunning,
          'remainingAdditionalStarts': remainingAdditionalStarts,
          'maxDurationMs': maxDuration.inMilliseconds,
          'queueDepth': _queuedNoteOrder.length,
          'activeNoteId': _activeNoteId,
        },
      ),
    );
    unawaited(
      AppDiagnosticsService.instance.recordAppSessionSnapshot(
        phase: 'background_drain_started',
        data: <String, Object?>{
          'queueDepth': _queuedNoteOrder.length,
          'activeNoteId': _activeNoteId,
        },
      ),
    );
    _scheduleQueueDrain();
  }

  Future<void> failClosedBackgroundDrain({
    String reason = 'foreground_service_unavailable',
  }) async {
    final normalizedReason = reason.trim().isEmpty
        ? 'foreground_service_unavailable'
        : reason.trim();
    _backgroundDrainDeadlineTimer?.cancel();
    _backgroundDrainDeadlineTimer = null;
    final wasBackground = _backgroundDrainMode;
    _backgroundDrainMode = true;
    final existingSession = _backgroundDrainSession;
    if (existingSession == null) {
      _backgroundDrainSession = AiBackgroundDrainSession(
        reason: normalizedReason,
        maxTotalNotes: 0,
        activeCountedInBudget: _activeNoteId != null,
        remainingAdditionalStarts: 0,
        startedAt: DateTime.now(),
        maxDuration: Duration.zero,
        stopReason: normalizedReason,
      );
    } else {
      _backgroundDrainSession = existingSession.copyWith(
        remainingAdditionalStarts: 0,
        stopReason: normalizedReason,
      );
    }
    _recordBackgroundDrainSessionContext();
    if (!wasBackground) {
      await onBackgroundDrainModeChanged?.call(true, normalizedReason);
    }

    final activeWork = _activeWork;
    var cancelRequested = false;
    var cancelFailed = false;
    if (activeWork != null) {
      activeWork.requestRequeue(normalizedReason);
      activeWork.markStage('background_fail_closed');
      _emitQueueStatus();
      try {
        cancelRequested =
            await requestActiveInferenceCancel?.call(normalizedReason) ?? false;
      } catch (_) {
        cancelRequested = false;
        cancelFailed = true;
      }
    }
    _emitQueueStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'background_drain_failed_closed',
        data: <String, Object?>{
          'reason': normalizedReason,
          'activeNoteId': _activeNoteId,
          'queueDepth': _queuedNoteOrder.length,
          'cancelRequested': cancelRequested,
          'cancelFailed': cancelFailed,
        },
      ),
    );
    await _maybeReleaseBackgroundRuntimeIfIdle();
  }

  Future<void> resumeForegroundProcessing({
    String reason = 'app_resumed',
  }) async {
    _backgroundDrainDeadlineTimer?.cancel();
    _backgroundDrainDeadlineTimer = null;
    final wasBackground = _backgroundDrainMode;
    if (wasBackground) {
      await onBackgroundDrainModeChanged?.call(false, reason);
    }
    if (wasBackground) {
      _markBackgroundDrainStopped('app_resumed');
    }
    _backgroundDrainMode = false;
    _backgroundDrainSession = null;
    _backgroundRuntimeReleased = false;
    _clearBackgroundDrainSessionContext();
    _emitQueueStatus();
    if (wasBackground) {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'background_drain_disabled',
          data: <String, Object?>{
            'reason': reason,
            'queueDepth': _queuedNoteOrder.length,
            'activeNoteId': _activeNoteId,
          },
        ),
      );
    }
    _scheduleQueueDrain();
  }

  Future<void> handleMemoryPressure({
    String reason = 'System memory pressure detected.',
  }) async {
    final failClosedBackgroundWork = _backgroundDrainMode;
    if (_backgroundDrainMode && _backgroundDrainSession != null) {
      _backgroundDrainSession = _backgroundDrainSession!.copyWith(
        memoryPressureSeen: true,
        stopReason: 'memory_pressure',
      );
    }
    _runtimePressureLevel = runtimePressureConfig.maxPressureLevel;
    _runtimePressureReason = reason;
    if (_activeNoteId != null || _queuedNoteOrder.isNotEmpty) {
      _memoryPressureBackoffActive = true;
      _armRuntimeCooldown(
        duration: runtimePressureConfig.memoryPressureCooldown,
        reason: reason,
        trigger: 'memory_pressure',
        elapsedMs: 0,
      );
    } else {
      _emitQueueStatus();
    }
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'memory_pressure_backoff_armed',
        data: <String, Object?>{
          'reason': reason,
          'queueDepth': _queuedNoteOrder.length,
          'activeNoteId': _activeNoteId,
          'cooldownMs':
              runtimePressureConfig.memoryPressureCooldown.inMilliseconds,
          'pressureLevel': _runtimePressureLevel,
        },
      ),
    );
    if (failClosedBackgroundWork) {
      await failClosedBackgroundDrain(reason: 'memory_pressure');
    }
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
      noteSourceMode: _noteSourceModeTextOnly,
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
    final generation = _aiModeGeneration;
    _beginAdmission(noteId);
    try {
      if (_aiModeDisabled ||
          generation != _aiModeGeneration ||
          !aiEnabledResolver()) {
        await aiRepository.dismissNoteWorkForDisabledAi(
          noteId: noteId,
          reason: 'ai_disabled_queue_guard',
        );
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.note',
            event: 'queue_skipped',
            data: <String, Object?>{
              'noteId': noteId,
              'reason': 'ai_disabled',
            },
          ),
        );
        return;
      }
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
      if (_aiModeDisabled ||
          generation != _aiModeGeneration ||
          !aiEnabledResolver()) {
        await aiRepository.dismissNoteWorkForDisabledAi(
          noteId: noteId,
          reason: 'ai_disabled_queue_guard',
        );
        return;
      }
      final queued = await _queueNoteJob(
        noteId,
        modelFileName: activeModelFileName,
      );
      if (queued == null) {
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.note',
            event: 'queue_skipped',
            data: <String, Object?>{
              'noteId': noteId,
              'reason': 'note_not_found'
            },
          ),
        );
        return;
      }
      if (_aiModeDisabled ||
          generation != _aiModeGeneration ||
          !aiEnabledResolver()) {
        await aiRepository.dismissNoteWorkForDisabledAi(
          noteId: noteId,
          reason: 'ai_disabled_queue_guard',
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
    } finally {
      _endAdmission(noteId);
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
    _emitQueueStatus();
    _logQueueStateChanged(noteId: noteId);
    _scheduleQueueDrain();
  }

  void _beginAdmission(int noteId) {
    _activeAdmissions += 1;
    _admissionObservedNoteIds = <int>{
      ..._admissionObservedNoteIds,
      noteId,
    };
    _admissionSettledCompleter ??= Completer<void>();
  }

  void _endAdmission(int noteId) {
    if (_activeAdmissions > 0) {
      _activeAdmissions -= 1;
    }
    if (_activeAdmissions == 0) {
      _admissionSettledCompleter?.complete();
      _admissionSettledCompleter = null;
      if (!_aiModeDisabled) {
        _admissionObservedNoteIds = <int>{};
      }
    }
  }

  Future<Set<int>> _settleDisabledAiMode(
    Set<int> immediateOwnedNoteIds, {
    required Future<bool> cancelFuture,
    required String reason,
  }) async {
    final settledIds = <int>{...immediateOwnedNoteIds};
    try {
      final admissionSettled = _admissionSettledCompleter?.future;
      if (admissionSettled != null) {
        await admissionSettled.timeout(const Duration(seconds: 2));
      }
    } on TimeoutException {
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'disabled_mode_admission_settle_timeout',
          data: <String, Object?>{
            'reason': reason,
          },
        ),
      );
    }
    settledIds.addAll(_admissionObservedNoteIds);
    settledIds.addAll(_queuedWorkByNoteId.keys);
    if (_activeNoteId != null) {
      settledIds.add(_activeNoteId!);
    }
    final staleQueuedWork = _queuedWorkByNoteId.values.toList(growable: false);
    _queuedWorkByNoteId.clear();
    _queuedNoteOrder.clear();
    for (final work in staleQueuedWork) {
      await aiRepository.discardQueuedJob(
        work.queued.jobId,
        reason: reason,
      );
      work.complete();
    }
    await cancelFuture;
    _emitQueueStatus();
    return settledIds;
  }

  void _emitQueueStatus() {
    final status = currentQueueStatus;
    final signature = _queueUiSignature(status);
    if (_lastEmittedQueueUiSignature == signature ||
        _queueStatusController.isClosed) {
      return;
    }
    _lastEmittedQueueUiSignature = signature;
    _queueStatusController.add(status);
  }

  String _queueUiSignature(AiNoteQueueStatus status) {
    final activeElapsedBucket = status.activeElapsedMs == null
        ? 'none'
        : status.activeElapsedMs! ~/ 5000;
    final cooldownBucket = status.runtimeCooldownRemainingMs == null
        ? 'none'
        : ((status.runtimeCooldownRemainingMs! + 999) ~/ 1000);
    return [
      status.queuedCount,
      status.activeCount,
      status.activeNoteId ?? 'none',
      status.activeStage ?? 'idle',
      status.activeAttempt ?? 'none',
      status.queuedNoteIds.join(','),
      status.isPaused,
      status.pauseReason ?? '',
      status.runtimePressureLevel,
      cooldownBucket,
      activeElapsedBucket,
    ].join('|');
  }

  void _logQueueStateChanged({required int noteId}) {
    final status = currentQueueStatus;
    final backgroundSession = _backgroundDrainSession;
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
          'backgroundDrainMode': _backgroundDrainMode,
          'backgroundDrainStopReason': backgroundSession?.stopReason,
          'backgroundDrainMaxTotalNotes': backgroundSession?.maxTotalNotes,
          'backgroundDrainActiveCountedInBudget':
              backgroundSession?.activeCountedInBudget,
          'backgroundDrainRemainingAdditionalStarts':
              backgroundSession?.remainingAdditionalStarts,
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

  Future<void> _requeueExistingWork(_QueuedNoteWork work) async {
    final noteId = work.queued.note.id;
    if (!_queuedWorkByNoteId.containsKey(noteId)) {
      _queuedWorkByNoteId[noteId] = work;
      _queuedNoteOrder.addFirst(noteId);
    }
    _emitQueueStatus();
    _logQueueStateChanged(noteId: noteId);
  }

  Future<void> _drainQueue() async {
    if (_isDrainingQueue) {
      return;
    }

    _isDrainingQueue = true;
    try {
      while (_queuedNoteOrder.isNotEmpty) {
        if (_aiModeDisabled || !aiEnabledResolver()) {
          _emitQueueStatus();
          break;
        }
        await _waitForPendingNativeNoteDrainIfNeeded();
        await _waitForRuntimeCooldownIfNeeded();
        if (_isQueueDrainBlocked) {
          await _applyBackgroundDrainPauseIfNeeded();
          _emitQueueStatus();
          break;
        }
        await _prepareRuntimeResourcesForNextNoteIfNeeded();
        if (_isQueueDrainBlocked) {
          await _applyBackgroundDrainPauseIfNeeded();
          _emitQueueStatus();
          break;
        }
        final noteId = _queuedNoteOrder.removeFirst();
        final work = _queuedWorkByNoteId.remove(noteId);
        if (work == null) {
          continue;
        }
        if (_isQueueDrainBlocked) {
          _queuedWorkByNoteId[noteId] = work;
          _queuedNoteOrder.addFirst(noteId);
          _emitQueueStatus();
          break;
        }
        var requeueExistingWork = false;
        var requeueNewJob = false;
        var requeueReason = '';
        final requeueNoteId = work.queued.note.id;

        try {
          _consumeBackgroundDrainStartIfNeeded();
          _runtimeResourcesPreparedForNextNote = false;
          _activeWork = work;
          _activeNoteId = work.queued.note.id;
          work.markStage('starting', attempt: 0);
          _emitQueueStatus();
          _logQueueStateChanged(noteId: work.queued.note.id);
          await _processQueuedNote(work, attempt: 0);
        } on AiThermalBlockedException catch (error) {
          work.requestRequeue(error.pauseReason);
          work.markStage('thermal_paused');
          _runtimeCooldownUntil = error.blockedUntil ??
              DateTime.now().add(const Duration(minutes: 1));
          _runtimePressureReason = error.message;
          await aiRepository.markJobQueuedForThermalPause(
            jobId: work.queued.jobId,
            noteId: work.queued.note.id,
            expectedRevision: work.queued.note.aiRevision,
            message:
                'AI paused because the device is cooling down. It will continue automatically.',
          );
          _emitQueueStatus();
          unawaited(
            AppDiagnosticsService.instance.logEvent(
              scope: 'ai.note',
              event: 'thermal_pause_requeued',
              data: <String, Object?>{
                'noteId': work.queued.note.id,
                'jobId': work.queued.jobId,
                'blockedUntil': error.blockedUntil?.toIso8601String(),
                'reason': error.message,
                'level': error.level?.name,
              },
            ),
          );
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
          requeueReason = work.requeueReason ?? '';
          final postFailureRuntimeReleaseReason =
              work.postFailureRuntimeReleaseReason;
          final postFailureRuntimeReleaseStage =
              work.postFailureRuntimeReleaseStage;
          final shouldThermalRequeue =
              shouldRequeue && requeueReason == 'thermal_cooldown';
          requeueExistingWork = shouldThermalRequeue;
          requeueNewJob = shouldRequeue && !shouldThermalRequeue;
          _activeWork = null;
          _activeNoteId = null;
          _emitQueueStatus();
          if (postFailureRuntimeReleaseReason != null &&
              postFailureRuntimeReleaseStage != null) {
            await _releaseRuntimeResourcesAfterFailureIfNeeded(
              reason: postFailureRuntimeReleaseReason,
              stage: postFailureRuntimeReleaseStage,
            );
          }
          if (!requeueExistingWork) {
            work.complete();
          }
        }
        if (requeueExistingWork) {
          work.resetForRequeue();
          await _requeueExistingWork(work);
          continue;
        }
        if (requeueNewJob) {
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
    } finally {
      _isDrainingQueue = false;
      _releaseRuntimeCooldownPauseHandleIfIdle();
      await _maybeReleaseBackgroundRuntimeIfIdle();
      if (_queuedNoteOrder.isNotEmpty && !_isQueueDrainBlocked) {
        _scheduleQueueDrain();
      }
    }
  }

  Future<void> _maybeReleaseBackgroundRuntimeIfIdle() async {
    if (!_backgroundDrainMode ||
        _backgroundRuntimeReleased ||
        _activeNoteId != null ||
        _nativeNoteDrainFuture != null ||
        (_queuedNoteOrder.isNotEmpty && !_isBackgroundDrainPaused)) {
      return;
    }
    if (_queuedNoteOrder.isEmpty) {
      _markBackgroundDrainStopped('queue_empty');
    }
    _backgroundRuntimeReleased = true;
    await releaseBackgroundRuntimeResources?.call(
      _backgroundDrainSession?.stopReason ??
          _backgroundDrainSession?.reason ??
          'app_background_idle',
    );
  }

  AiBackgroundDrainPolicyDecision _backgroundDrainDecision([DateTime? now]) {
    final session = _backgroundDrainSession;
    if (!_backgroundDrainMode || session == null) {
      return const AiBackgroundDrainPolicyDecision(
        allowNextHiddenStart: true,
        reason: 'Background drain is inactive.',
      );
    }
    return _backgroundDrainPolicy.evaluate(
      session: session,
      hasQueuedNotes: _queuedNoteOrder.isNotEmpty,
      manualRuntimeBlocked: _manualRuntimeProcessingBlocked,
      cooldownActive: _runtimeCooldownRemainingMs(now) != null,
      cooldownReason: _runtimePressureReason,
      now: now,
    );
  }

  Future<void> _applyBackgroundDrainPauseIfNeeded() async {
    if (!_backgroundDrainMode) {
      return;
    }
    final decision = _backgroundDrainDecision();
    if (decision.allowNextHiddenStart) {
      return;
    }
    if (decision.stopReason != null) {
      _markBackgroundDrainStopped(decision.stopReason!);
    }
  }

  void _consumeBackgroundDrainStartIfNeeded() {
    final session = _backgroundDrainSession;
    if (!_backgroundDrainMode || session == null) {
      return;
    }
    if (session.remainingAdditionalStarts <= 0) {
      return;
    }
    _backgroundDrainSession = session.copyWith(
      remainingAdditionalStarts: session.remainingAdditionalStarts - 1,
    );
  }

  void _markBackgroundDrainStopped(String reason) {
    final session = _backgroundDrainSession;
    if (session == null) {
      return;
    }
    final normalizedReason = reason.trim().isEmpty ? 'manual_stop' : reason;
    if (session.stopReason == normalizedReason) {
      return;
    }
    _backgroundDrainSession = session.copyWith(stopReason: normalizedReason);
    _recordBackgroundDrainSessionContext();
    final elapsedMs =
        DateTime.now().difference(session.startedAt).inMilliseconds;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'background_drain_stopped',
        data: <String, Object?>{
          'reason': session.reason,
          'stopReason': normalizedReason,
          'elapsedMs': elapsedMs,
          'queueDepth': _queuedNoteOrder.length,
          'activeNoteId': _activeNoteId,
          'maxTotalNotes': session.maxTotalNotes,
          'activeCountedInBudget': session.activeCountedInBudget,
          'remainingAdditionalStarts': session.remainingAdditionalStarts,
          'memoryPressureSeen': session.memoryPressureSeen,
        },
      ),
    );
    unawaited(
      AppDiagnosticsService.instance.recordAppSessionSnapshot(
        phase: 'background_drain_stopped',
        data: <String, Object?>{
          'queueDepth': _queuedNoteOrder.length,
          'activeNoteId': _activeNoteId,
          'hiddenBackgroundDrainStopReason': normalizedReason,
        },
      ),
    );
  }

  void _recordBackgroundDrainSessionContext() {
    final session = _backgroundDrainSession;
    if (!_backgroundDrainMode || session == null) {
      return;
    }
    AppDiagnosticsService.instance.setAppSessionContext(<String, Object?>{
      'hiddenBackgroundDrainActive': true,
      'hiddenBackgroundDrainReason': session.reason,
      'hiddenBackgroundDrainStartedAt': session.startedAt.toIso8601String(),
      'hiddenBackgroundDrainMaxDurationMs': session.maxDuration.inMilliseconds,
      'hiddenBackgroundDrainActiveCountedInBudget':
          session.activeCountedInBudget,
      'hiddenBackgroundDrainMaxTotalNotes': session.maxTotalNotes,
      'hiddenBackgroundDrainRemainingAdditionalStarts':
          session.remainingAdditionalStarts,
      'hiddenBackgroundDrainMemoryPressureSeen': session.memoryPressureSeen,
      'hiddenBackgroundDrainStopReason': session.stopReason,
      'hiddenBackgroundDrainStoppedAt':
          session.stopReason == null ? null : DateTime.now().toIso8601String(),
    });
  }

  void _clearBackgroundDrainSessionContext() {
    AppDiagnosticsService.instance.clearAppSessionContextKeys(const <String>[
      'hiddenBackgroundDrainActive',
      'hiddenBackgroundDrainReason',
      'hiddenBackgroundDrainStartedAt',
      'hiddenBackgroundDrainMaxDurationMs',
      'hiddenBackgroundDrainActiveCountedInBudget',
      'hiddenBackgroundDrainMaxTotalNotes',
      'hiddenBackgroundDrainRemainingAdditionalStarts',
      'hiddenBackgroundDrainMemoryPressureSeen',
      'hiddenBackgroundDrainStopReason',
      'hiddenBackgroundDrainStoppedAt',
    ]);
  }

  int? _runtimeCooldownRemainingMs([DateTime? now]) {
    final cooldownUntil = _runtimeCooldownUntil;
    if (cooldownUntil == null) {
      return null;
    }
    final remainingMs =
        cooldownUntil.difference(now ?? DateTime.now()).inMilliseconds;
    if (remainingMs <= 0) {
      return null;
    }
    return remainingMs;
  }

  Future<void> _waitForRuntimeCooldownIfNeeded() async {
    final remainingMs = _runtimeCooldownRemainingMs();
    if (remainingMs == null) {
      _clearRuntimeCooldownState(clearPressure: false);
      return;
    }
    await _releaseRuntimeResourcesForCooldownIfNeeded(
      reason: _runtimePressureReason ??
          'AI is cooling down briefly after heavy work.',
    );
    final reason = _runtimePressureReason ??
        'AI is cooling down briefly after heavy work.';
    _runtimePressurePauseHandle ??= pauseBackgroundRefinement?.call(reason);
    _emitQueueStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'runtime_backoff_wait_started',
        data: <String, Object?>{
          'waitMs': remainingMs,
          'reason': reason,
          'queueDepth': _queuedNoteOrder.length,
          'pressureLevel': _runtimePressureLevel,
        },
      ),
    );
    await Future<void>.delayed(Duration(milliseconds: remainingMs));
    _memoryPressureBackoffActive = false;
    _clearRuntimeCooldownState(clearPressure: false);
    _emitQueueStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'runtime_backoff_wait_finished',
        data: <String, Object?>{
          'reason': reason,
          'queueDepth': _queuedNoteOrder.length,
          'pressureLevel': _runtimePressureLevel,
        },
      ),
    );
  }

  Future<void> _releaseRuntimeResourcesForCooldownIfNeeded({
    required String reason,
  }) async {
    if (_runtimeCooldownRuntimeReleased ||
        _activeNoteId != null ||
        _nativeNoteDrainFuture != null) {
      return;
    }
    _runtimeCooldownRuntimeReleased = true;
    await _releaseRuntimeResourcesBeforeNextNoteIfNeeded(
      reason: 'runtime_cooldown:$reason',
      startedEvent: 'runtime_backoff_runtime_release_started',
      finishedEvent: 'runtime_backoff_runtime_release_finished',
      failedEvent: 'runtime_backoff_runtime_release_failed',
    );
  }

  Future<void> _prepareRuntimeResourcesForNextNoteIfNeeded() async {
    if (_runtimePressureLevel <= 0 ||
        _runtimeResourcesPreparedForNextNote ||
        _activeNoteId != null ||
        _nativeNoteDrainFuture != null) {
      return;
    }
    if (!_shouldReleaseRuntimeResourcesBeforeNextNote()) {
      return;
    }
    final reason =
        _runtimePressureReason ?? 'AI is recovering from earlier heavy work.';
    await _releaseRuntimeResourcesBeforeNextNoteIfNeeded(
      reason: 'runtime_pressure_resume:$reason',
      startedEvent: 'runtime_pressure_resume_runtime_release_started',
      finishedEvent: 'runtime_pressure_resume_runtime_release_finished',
      failedEvent: 'runtime_pressure_resume_runtime_release_failed',
    );
  }

  Future<void> _releaseRuntimeResourcesAfterFailureIfNeeded({
    required String reason,
    required String stage,
  }) async {
    if (releaseBackgroundRuntimeResources == null ||
        _activeNoteId != null ||
        _nativeNoteDrainFuture != null) {
      return;
    }
    await _releaseRuntimeResourcesBeforeNextNoteIfNeeded(
      reason: reason,
      startedEvent: 'runtime_failure_runtime_release_started',
      finishedEvent: 'runtime_failure_runtime_release_finished',
      failedEvent: 'runtime_failure_runtime_release_failed',
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'runtime_failure_runtime_release_marked',
        data: <String, Object?>{
          'reason': reason,
          'stage': diagnosticAiStage(stage),
          'stageChars': stage.length,
          'queueDepth': _queuedNoteOrder.length,
          'pressureLevel': _runtimePressureLevel,
        },
      ),
    );
  }

  Future<void> _releaseRuntimeResourcesBeforeNextNoteIfNeeded({
    required String reason,
    required String startedEvent,
    required String finishedEvent,
    required String failedEvent,
  }) async {
    if (_runtimeResourcesPreparedForNextNote ||
        releaseBackgroundRuntimeResources == null ||
        _activeNoteId != null ||
        _nativeNoteDrainFuture != null) {
      return;
    }
    _runtimeResourcesPreparedForNextNote = true;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: startedEvent,
        data: <String, Object?>{
          'reason': reason,
          'queueDepth': _queuedNoteOrder.length,
          'pressureLevel': _runtimePressureLevel,
          'memoryPressureBackoffActive': _memoryPressureBackoffActive,
        },
      ),
    );
    try {
      await releaseBackgroundRuntimeResources!.call(reason);
      _lastRuntimePressureResourceReleaseAt = DateTime.now();
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: finishedEvent,
          data: <String, Object?>{
            'reason': reason,
            'queueDepth': _queuedNoteOrder.length,
            'pressureLevel': _runtimePressureLevel,
            'memoryPressureBackoffActive': _memoryPressureBackoffActive,
          },
        ),
      );
    } catch (error, stackTrace) {
      _runtimeResourcesPreparedForNextNote = false;
      unawaited(
        AppDiagnosticsService.instance.logError(
          scope: 'ai.note',
          event: failedEvent,
          error: error,
          stackTrace: stackTrace,
          data: <String, Object?>{
            'reason': reason,
            'queueDepth': _queuedNoteOrder.length,
            'pressureLevel': _runtimePressureLevel,
            'memoryPressureBackoffActive': _memoryPressureBackoffActive,
          },
        ),
      );
    }
  }

  void _applyRuntimePressureFromOutcome({
    required AiProcessResult result,
    required int elapsedMs,
    required bool willRetry,
  }) {
    if (_memoryPressureBackoffActive) {
      _emitQueueStatus();
      return;
    }
    final hasQueuedFollowup = _queuedNoteOrder.isNotEmpty || willRetry;
    final runtimeFailure = _countsAsRuntimePressureFailure(result);
    final longJob =
        elapsedMs >= runtimePressureConfig.longJobThreshold.inMilliseconds;
    final queuePressure =
        _queuedNoteOrder.length >= runtimePressureConfig.queuePressureThreshold;

    if (!runtimeFailure && !longJob && !queuePressure) {
      _relieveRuntimePressure(elapsedMs: elapsedMs);
      return;
    }
    _sustainedRuntimePressureNoteStreak++;

    final nextLevel = (_runtimePressureLevel + 1).clamp(
      1,
      runtimePressureConfig.maxPressureLevel,
    );
    String reason;
    Duration cooldown = Duration.zero;
    String trigger;
    if (runtimeFailure) {
      reason = 'AI slowed note work down after runtime trouble on this device.';
      cooldown = runtimePressureConfig.runtimeFailureCooldown;
      trigger = 'runtime_failure';
    } else if (queuePressure) {
      reason = 'AI is cooling down briefly because several notes are waiting.';
      cooldown = runtimePressureConfig.queuePressureCooldown;
      trigger = 'queue_pressure';
    } else {
      reason = 'AI is cooling down briefly after a heavy note run.';
      cooldown = runtimePressureConfig.longJobCooldown;
      trigger = 'long_job';
    }

    _runtimePressureLevel = nextLevel;
    _runtimePressureReason = reason;
    if (hasQueuedFollowup && cooldown > Duration.zero) {
      _armRuntimeCooldown(
        duration: cooldown,
        reason: reason,
        trigger: trigger,
        elapsedMs: elapsedMs,
      );
    } else {
      _emitQueueStatus();
    }
  }

  void _relieveRuntimePressure({required int elapsedMs}) {
    if (_runtimePressureLevel <= 0) {
      _clearRuntimeCooldownState(clearPressure: true);
      return;
    }
    final recoveredQuickly = elapsedMs <=
            runtimePressureConfig.fastRecoveryThreshold.inMilliseconds &&
        _queuedNoteOrder.length < runtimePressureConfig.queuePressureThreshold;
    if (!recoveredQuickly) {
      _clearRuntimeCooldownState(clearPressure: false);
      return;
    }
    if (_sustainedRuntimePressureNoteStreak > 0) {
      _sustainedRuntimePressureNoteStreak--;
    }
    _runtimePressureLevel--;
    if (_runtimePressureLevel <= 0) {
      _clearRuntimeCooldownState(clearPressure: true);
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'runtime_pressure_recovered',
          data: <String, Object?>{
            'elapsedMs': elapsedMs,
            'queueDepth': _queuedNoteOrder.length,
          },
        ),
      );
      return;
    }
    _clearRuntimeCooldownState(clearPressure: false);
    _emitQueueStatus();
  }

  void _armRuntimeCooldown({
    required Duration duration,
    required String reason,
    required String trigger,
    required int elapsedMs,
  }) {
    final nextUntil = DateTime.now().add(duration);
    if (_runtimeCooldownUntil == null ||
        nextUntil.isAfter(_runtimeCooldownUntil!)) {
      _runtimeCooldownUntil = nextUntil;
    }
    _runtimePressureReason = reason;
    _runtimePressurePauseHandle ??= pauseBackgroundRefinement?.call(reason);
    _emitQueueStatus();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'runtime_backoff_armed',
        data: <String, Object?>{
          'trigger': trigger,
          'reason': reason,
          'cooldownMs': duration.inMilliseconds,
          'elapsedMs': elapsedMs,
          'queueDepth': _queuedNoteOrder.length,
          'pressureLevel': _runtimePressureLevel,
        },
      ),
    );
  }

  void _clearRuntimeCooldownState({required bool clearPressure}) {
    _runtimeCooldownUntil = null;
    _runtimeCooldownRuntimeReleased = false;
    _runtimePressurePauseHandle?.release();
    _runtimePressurePauseHandle = null;
    if (clearPressure) {
      _runtimePressureLevel = 0;
      _runtimePressureReason = null;
      _sustainedRuntimePressureNoteStreak = 0;
    }
  }

  bool _shouldReleaseRuntimeResourcesBeforeNextNote() {
    if (_runtimePressureLevel <
        runtimePressureConfig.sequentialRuntimeReleaseMinPressureLevel) {
      return false;
    }
    if (_sustainedRuntimePressureNoteStreak <
        runtimePressureConfig.sequentialRuntimeReleaseMinHeavyStreak) {
      return false;
    }
    final lastReleaseAt = _lastRuntimePressureResourceReleaseAt;
    if (lastReleaseAt == null) {
      return true;
    }
    return DateTime.now().difference(lastReleaseAt) >=
        runtimePressureConfig.sequentialRuntimeReleaseMinGap;
  }

  void _releaseRuntimeCooldownPauseHandleIfIdle() {
    if (_queuedNoteOrder.isEmpty &&
        _activeNoteId == null &&
        _nativeNoteDrainFuture == null) {
      _memoryPressureBackoffActive = false;
      _clearRuntimeCooldownState(clearPressure: false);
      _emitQueueStatus();
    }
  }

  void _trackNativeNoteDrainFuture({
    required int noteId,
    required Future<AiProcessResult> inferenceFuture,
  }) {
    final drainFuture = inferenceFuture.then<void>(
      (_) {},
      onError: (_, __) {},
    );
    _nativeNoteDrainFuture = drainFuture;
    _nativeNoteDrainNoteId = noteId;
    drainFuture.whenComplete(() {
      if (!identical(_nativeNoteDrainFuture, drainFuture)) {
        return;
      }
      _nativeNoteDrainFuture = null;
      _nativeNoteDrainNoteId = null;
      _emitQueueStatus();
      _logQueueStateChanged(noteId: noteId);
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'native_drain_settled',
          data: <String, Object?>{
            'noteId': noteId,
          },
        ),
      );
    });
  }

  Future<void> _waitForPendingNativeNoteDrainIfNeeded() async {
    final drainFuture = _nativeNoteDrainFuture;
    final drainingNoteId = _nativeNoteDrainNoteId;
    if (drainFuture == null) {
      return;
    }
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.note',
        event: 'native_drain_wait_started',
        data: <String, Object?>{
          'noteId': drainingNoteId,
          'queueDepth': _queuedNoteOrder.length,
        },
      ),
    );
    await drainFuture;
  }

  Duration _retryDelayFor(AiProcessResult result) {
    if (_countsAsRuntimePressureFailure(result)) {
      return runtimePressureConfig.runtimeFailureRetryDelay;
    }
    if (_runtimePressureLevel > 0) {
      return runtimePressureConfig.elevatedRetryDelay;
    }
    return runtimePressureConfig.baseRetryDelay;
  }

  bool _countsAsRuntimePressureFailure(AiProcessResult result) {
    final error = result.error?.toLowerCase() ?? '';
    return result.stage == 'timeout' ||
        result.stage == 'cancelled' ||
        result.stage == 'runtime_resting' ||
        (result.stage == 'process_note' &&
            (error.contains('failed to decode prompt') ||
                error.contains('cancelled') ||
                error.contains('canceled') ||
                error.contains('abort'))) ||
        error.contains('[route=');
  }

  Future<List<ExtractedNotePhotoText>> _extractImageTextContext(
    Iterable<String> attachmentPaths,
  ) async {
    final normalizedPaths = attachmentPaths.toList(growable: false);
    if (normalizedPaths.isEmpty) {
      return const <ExtractedNotePhotoText>[];
    }

    final extracted = await photoTextExtractor.extractTextFromImages(
      normalizedPaths,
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

  Future<List<AiImageInput>> _prepareImageInputs(
    Iterable<String> attachmentPaths,
  ) async {
    final runtimeCapabilities = runtimeCapabilitiesResolver();
    if (!runtimeCapabilities.supportsImageNoteRefine ||
        imageInputPreprocessor == null) {
      return const <AiImageInput>[];
    }
    final limitedPaths = attachmentPaths.take(_maxPromptImageAttachments);
    return imageInputPreprocessor!.prepareMany(limitedPaths);
  }

  Future<void> _processQueuedNote(
    _QueuedNoteWork work, {
    required int attempt,
  }) async {
    final queued = work.queued;
    final totalWatch = Stopwatch()..start();
    work.markStage('processing', attempt: attempt);
    _emitQueueStatus();
    final markedProcessing = attempt == 0
        ? await aiRepository.markJobProcessing(
            jobId: queued.jobId,
            noteId: queued.note.id,
            noteRevision: queued.note.aiRevision,
          )
        : true;
    if (!markedProcessing || _aiModeDisabled || !aiEnabledResolver()) {
      work.complete();
      return;
    }

    final detection = commandDetector.detect(queued.note.originalText);
    final normalizedContent = (detection['content'] as String?)?.trim() ?? '';
    final primaryContent = normalizedContent.isEmpty
        ? queued.note.originalText.trim()
        : normalizedContent;
    final commandIntent = detection['intent'] is AiCommandIntent
        ? detection['intent'] as AiCommandIntent
        : AiCommandIntent.none;
    final attachmentPaths = await aiRepository.getAttachmentPathsForNote(
      queued.note.id,
    );
    final rawImageTextContext = await _extractImageTextContext(attachmentPaths);
    final preparedImageInputs = await _prepareImageInputs(attachmentPaths);
    final imageTextContext = _curateImageTextContext(_distinctImageTextContext(
      primaryContent: primaryContent,
      extractedImages: rawImageTextContext,
    ));
    final noteSourceMode = _resolveNoteSourceMode(
      primaryContent: primaryContent,
      imageTextContext: imageTextContext,
      hasAttachments: attachmentPaths.isNotEmpty,
      hasPreparedImages: preparedImageInputs.isNotEmpty,
    );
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
          'rawImageTextAttachmentCount': rawImageTextContext.length,
          'imageTextAttachmentCount': imageTextContext.length,
          'dedupedImageTextAttachmentCount': imageTextContext.length,
          'preparedImageInputCount': preparedImageInputs.length,
          'usedVision': preparedImageInputs.isNotEmpty,
          'commandIntent': commandIntent.value,
          'allowedKinds': analysis.allowedKinds
              .map((item) => item.value)
              .toList(growable: false),
        },
      ),
    );
    if (!commandIntent.isNone) {
      var preparedPayload = _prepareAiRequestPayload(
        operationMode: _operationModeExplicitCommand,
        text: primaryContent,
        imageTextContext: imageTextContext,
        noteSourceMode: noteSourceMode,
        commandIntent: commandIntent,
        analysis: analysis,
        requestedTitle: queued.note.title,
      );
      final inferenceWatch = Stopwatch()..start();
      final watchdogTimeout = _watchdogTimeoutFor(
        operationMode: _operationModeExplicitCommand,
        inputChars: primaryContent.length + supportingImageContent.length,
        requestPayloadChars: preparedPayload.payload.length,
      );
      work.markStage('inference', attempt: attempt);
      _emitQueueStatus();
      var aiResult = await _runNoteInferenceWithWatchdog(
        work: work,
        queued: queued,
        attempt: attempt,
        requestPayload: preparedPayload.payload,
        multimodalRequest: _buildMultimodalRequest(
          preparedPayload.payload,
          preparedImageInputs,
        ),
        fallbackCommandIntent: commandIntent,
        operationMode: _operationModeExplicitCommand,
        timeout: watchdogTimeout,
      );
      if (_isLiteRtContextWindowOverflow(aiResult) &&
          !preparedPayload.reduced) {
        preparedPayload = _prepareAiRequestPayload(
          operationMode: _operationModeExplicitCommand,
          text: primaryContent,
          imageTextContext: imageTextContext,
          noteSourceMode: noteSourceMode,
          commandIntent: commandIntent,
          analysis: analysis,
          requestedTitle: queued.note.title,
          forceReduced: true,
        );
        aiResult = await _runNoteInferenceWithWatchdog(
          work: work,
          queued: queued,
          attempt: attempt,
          requestPayload: preparedPayload.payload,
          multimodalRequest: _buildMultimodalRequest(
            preparedPayload.payload,
            preparedImageInputs,
          ),
          fallbackCommandIntent: commandIntent,
          operationMode: _operationModeExplicitCommand,
          timeout: watchdogTimeout,
        );
      }
      aiResult = _withLiteRtContextTrimWarning(
        aiResult,
        reduced: preparedPayload.reduced,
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
        final trackRuntimePressure = !(work.shouldRequeueAfterCompletion &&
            _looksLikeCancellation(normalizedResult));
        if (trackRuntimePressure) {
          _applyRuntimePressureFromOutcome(
            result: normalizedResult,
            elapsedMs: totalWatch.elapsedMilliseconds,
            willRetry: AiFailurePolicy.shouldRetryOnce(
              normalizedResult,
              attempt: attempt,
            ),
          );
        }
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

      _applyRuntimePressureFromOutcome(
        result: normalizedResult,
        elapsedMs: totalWatch.elapsedMilliseconds,
        willRetry: false,
      );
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

    var preparedRefinePayload = _prepareAiRequestPayload(
      operationMode: _operationModeRefineOnly,
      text: primaryContent,
      imageTextContext: imageTextContext,
      noteSourceMode: noteSourceMode,
      commandIntent: commandIntent,
      analysis: analysis,
      requestedTitle: queued.note.title,
    );
    final refineWatch = Stopwatch()..start();
    final refineWatchdogTimeout = _watchdogTimeoutFor(
      operationMode: _operationModeRefineOnly,
      inputChars: primaryContent.length + supportingImageContent.length,
      requestPayloadChars: preparedRefinePayload.payload.length,
    );
    work.markStage('refine_only', attempt: attempt);
    _emitQueueStatus();
    var refineResult = await _runNoteInferenceWithWatchdog(
      work: work,
      queued: queued,
      attempt: attempt,
      requestPayload: preparedRefinePayload.payload,
      multimodalRequest: _buildMultimodalRequest(
        preparedRefinePayload.payload,
        preparedImageInputs,
      ),
      fallbackCommandIntent: commandIntent,
      operationMode: _operationModeRefineOnly,
      timeout: refineWatchdogTimeout,
    );
    if (_isLiteRtContextWindowOverflow(refineResult) &&
        !preparedRefinePayload.reduced) {
      preparedRefinePayload = _prepareAiRequestPayload(
        operationMode: _operationModeRefineOnly,
        text: primaryContent,
        imageTextContext: imageTextContext,
        noteSourceMode: noteSourceMode,
        commandIntent: commandIntent,
        analysis: analysis,
        requestedTitle: queued.note.title,
        forceReduced: true,
      );
      refineResult = await _runNoteInferenceWithWatchdog(
        work: work,
        queued: queued,
        attempt: attempt,
        requestPayload: preparedRefinePayload.payload,
        multimodalRequest: _buildMultimodalRequest(
          preparedRefinePayload.payload,
          preparedImageInputs,
        ),
        fallbackCommandIntent: commandIntent,
        operationMode: _operationModeRefineOnly,
        timeout: refineWatchdogTimeout,
      );
    }
    refineResult = _withLiteRtContextTrimWarning(
      refineResult,
      reduced: preparedRefinePayload.reduced,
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
          ..._actionRoutingLog(
            preAnalysis: analysis,
            effectiveAnalysis: analysis,
            refineResult: refineResult,
          ),
        },
      ),
    );

    if (!normalizedRefineResult.isSuccess) {
      final trackRuntimePressure = !(work.shouldRequeueAfterCompletion &&
          _looksLikeCancellation(normalizedRefineResult));
      if (trackRuntimePressure) {
        _applyRuntimePressureFromOutcome(
          result: normalizedRefineResult,
          elapsedMs: totalWatch.elapsedMilliseconds,
          willRetry: AiFailurePolicy.shouldRetryOnce(
            normalizedRefineResult,
            attempt: attempt,
          ),
        );
      }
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

    final resolvedRefinedTitle = _resolveRefinedTitle(
      aiRefinedTitle: normalizedRefineResult.refinedTitle,
      refinedText: normalizedRefineResult.refinedText!,
      currentTitle: queued.note.title,
      originalContent: primaryContent,
    );
    final postRefineAnalysis = _analysisForNote(
      primaryContent: normalizedRefineResult.refinedText!,
      supportingImageContent: supportingImageContent,
      currentTitle: resolvedRefinedTitle,
      commandIntent: commandIntent,
    );
    final routingAnalysis = _mergeAnalyses(
      preAnalysis: analysis,
      postAnalysis: postRefineAnalysis,
    );

    final simpleActionResult = _completeSimpleActionableNote(
      refineResult: normalizedRefineResult,
      analysis: routingAnalysis,
      originalContent: primaryContent,
      currentTitle: queued.note.title,
      supportingContent: supportingImageContent,
      commandIntent: commandIntent,
    );
    if (simpleActionResult != null) {
      _applyRuntimePressureFromOutcome(
        result: simpleActionResult,
        elapsedMs: totalWatch.elapsedMilliseconds,
        willRetry: false,
      );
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
          ..._actionRoutingLog(
            preAnalysis: analysis,
            postAnalysis: postRefineAnalysis,
            effectiveAnalysis: routingAnalysis,
            refineResult: normalizedRefineResult,
            actionExtractDecision: 'simple_action_path',
            actionExtractSkippedReason: 'simple_action_recovery',
          ),
        },
      );
      return;
    }

    final shouldRunActionExtraction = _shouldRunActionExtraction(
      analysis: routingAnalysis,
      refineResult: normalizedRefineResult,
    );

    if (!shouldRunActionExtraction) {
      final completedRefineResult =
          _restoreCategoryLabelSuggestion(normalizedRefineResult);
      _applyRuntimePressureFromOutcome(
        result: completedRefineResult,
        elapsedMs: totalWatch.elapsedMilliseconds,
        willRetry: false,
      );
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
          ..._actionRoutingLog(
            preAnalysis: analysis,
            postAnalysis: postRefineAnalysis,
            effectiveAnalysis: routingAnalysis,
            refineResult: normalizedRefineResult,
            actionExtractDecision: 'skipped',
            actionExtractSkippedReason: _actionExtractionSkippedReason(
              analysis: routingAnalysis,
              refineResult: normalizedRefineResult,
            ),
          ),
        },
      );
      return;
    }

    work.markStage('persisting_partial', attempt: attempt);
    _emitQueueStatus();
    final persistPartialWatch = Stopwatch()..start();
    await aiRepository.persistIntermediateRefinement(
      jobId: queued.jobId,
      noteId: queued.note.id,
      expectedRevision: queued.note.aiRevision,
      resolvedTitle: resolvedRefinedTitle,
      result: normalizedRefineResult,
    );
    final persistPartialMs = persistPartialWatch.elapsedMilliseconds;

    final extractionSourceText = normalizedRefineResult.refinedText!;
    var preparedExtractPayload = _prepareActionExtractPayload(
      refinedText: extractionSourceText,
      imageTextContext: imageTextContext,
      noteSourceMode: noteSourceMode,
      commandIntent: commandIntent,
      analysis: routingAnalysis,
      refineResult: normalizedRefineResult,
      requestedTitle: queued.note.title,
    );
    final actionExtractWatch = Stopwatch()..start();
    final actionExtractWatchdogTimeout = _watchdogTimeoutFor(
      operationMode: _operationModeActionExtract,
      inputChars: extractionSourceText.length + supportingImageContent.length,
      requestPayloadChars: preparedExtractPayload.payload.length,
    );
    work.markStage('action_extract', attempt: attempt);
    _emitQueueStatus();
    var extractResult = await _runNoteInferenceWithWatchdog(
      work: work,
      queued: queued,
      attempt: attempt,
      requestPayload: preparedExtractPayload.payload,
      multimodalRequest: _buildMultimodalRequest(
        preparedExtractPayload.payload,
        preparedImageInputs,
      ),
      fallbackCommandIntent: commandIntent,
      operationMode: _operationModeActionExtract,
      timeout: actionExtractWatchdogTimeout,
    );
    if (_isLiteRtContextWindowOverflow(extractResult) &&
        !preparedExtractPayload.reduced) {
      preparedExtractPayload = _prepareActionExtractPayload(
        refinedText: extractionSourceText,
        imageTextContext: imageTextContext,
        noteSourceMode: noteSourceMode,
        commandIntent: commandIntent,
        analysis: routingAnalysis,
        refineResult: normalizedRefineResult,
        requestedTitle: queued.note.title,
        forceReduced: true,
      );
      extractResult = await _runNoteInferenceWithWatchdog(
        work: work,
        queued: queued,
        attempt: attempt,
        requestPayload: preparedExtractPayload.payload,
        multimodalRequest: _buildMultimodalRequest(
          preparedExtractPayload.payload,
          preparedImageInputs,
        ),
        fallbackCommandIntent: commandIntent,
        operationMode: _operationModeActionExtract,
        timeout: actionExtractWatchdogTimeout,
      );
    }
    extractResult = _withLiteRtContextTrimWarning(
      extractResult,
      reduced: preparedExtractPayload.reduced,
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
      analysis: routingAnalysis,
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
          ..._actionRoutingLog(
            preAnalysis: analysis,
            postAnalysis: postRefineAnalysis,
            effectiveAnalysis: routingAnalysis,
            refineResult: normalizedRefineResult,
            actionExtractDecision: 'ran',
          ),
        },
      ),
    );

    if (!normalizedExtractResult.isSuccess) {
      final failedExtractResult = normalizedExtractResult.copyWith(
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
      );
      final willRetry = AiFailurePolicy.shouldRetryOnce(
        failedExtractResult,
        attempt: attempt,
      );
      if (!willRetry) {
        final recoveredResult = _recoverActionSuggestionsAfterExtractFailure(
          failedResult: failedExtractResult,
          refineResult: normalizedRefineResult,
          analysis: routingAnalysis,
          originalContent: primaryContent,
          supportingContent: supportingImageContent,
          currentTitle: queued.note.title,
          commandIntent: commandIntent,
        );
        if (recoveredResult != null) {
          _applyRuntimePressureFromOutcome(
            result: recoveredResult,
            elapsedMs: totalWatch.elapsedMilliseconds,
            willRetry: false,
          );
          work.markStage('persisting_success', attempt: attempt);
          _emitQueueStatus();
          await _persistQueuedSuccess(
            queued: queued,
            result: recoveredResult,
            elapsedMs: totalWatch.elapsedMilliseconds,
            eventName: 'ai_refinement_succeeded',
            phaseTimings: <String, Object?>{
              'queueWaitMs': queueWaitMs,
              'refineOnlyMs': refineWatch.elapsedMilliseconds,
              'persistPartialMs': persistPartialMs,
              'actionExtractMs': actionExtractWatch.elapsedMilliseconds,
              'staged': true,
              'actionExtractRan': true,
              'actionRecoveryUsed': true,
              'actionExtractFailureStage':
                  diagnosticAiStage(failedExtractResult.stage),
              'actionExtractFailureStageChars':
                  failedExtractResult.stage.length,
              ..._actionRoutingLog(
                preAnalysis: analysis,
                postAnalysis: postRefineAnalysis,
                effectiveAnalysis: routingAnalysis,
                refineResult: normalizedRefineResult,
                actionExtractDecision: 'recovered_after_failure',
              ),
            },
          );
          return;
        }
      }
      final trackRuntimePressure = !(work.shouldRequeueAfterCompletion &&
          _looksLikeCancellation(failedExtractResult));
      if (trackRuntimePressure) {
        _applyRuntimePressureFromOutcome(
          result: failedExtractResult,
          elapsedMs: totalWatch.elapsedMilliseconds,
          willRetry: willRetry,
        );
      }
      await _handleQueuedFailure(
        work: work,
        queued: queued,
        attempt: attempt,
        result: failedExtractResult,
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

    _applyRuntimePressureFromOutcome(
      result: finalizedResult,
      elapsedMs: totalWatch.elapsedMilliseconds,
      willRetry: false,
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
        'persistPartialMs': persistPartialMs,
        'actionExtractMs': actionExtractWatch.elapsedMilliseconds,
        'staged': true,
        'actionExtractRan': true,
        ..._actionRoutingLog(
          preAnalysis: analysis,
          postAnalysis: postRefineAnalysis,
          effectiveAnalysis: routingAnalysis,
          refineResult: normalizedRefineResult,
          actionExtractDecision: 'ran',
        ),
      },
    );
  }

  AiProcessResult? _recoverActionSuggestionsAfterExtractFailure({
    required AiProcessResult failedResult,
    required AiProcessResult refineResult,
    required HybridSafeAnalysis analysis,
    required String originalContent,
    required String supportingContent,
    required String currentTitle,
    required AiCommandIntent commandIntent,
  }) {
    if (!commandIntent.isNone ||
        analysis.noteIntentClass != NoteIntentClass.actionableMixed ||
        !analysis.actionEvidence.hasClearAction ||
        analysis.actionEvidence.blockedByPassiveReflection) {
      return null;
    }

    final fallbackSuggestions = analysis.fallbackSuggestions
        .where((suggestion) => suggestion.kind != AiSuggestionKind.label)
        .toList(growable: false);
    if (fallbackSuggestions.isEmpty) {
      return null;
    }

    final recoveredSuggestions = _decorateRecoveredActionSuggestions(
      suggestions: fallbackSuggestions,
      failureStage: failedResult.stage,
      recoverySource: 'fallback_suggestions',
    );
    final recoveryWarningSuffix = recoveredSuggestions
        .where((suggestion) => suggestion.kind != AiSuggestionKind.label)
        .length;
    final recoveryWarnings = <String>{
      ...refineResult.warnings,
      ...failedResult.warnings,
      'recovered_action_suggestions',
      'action_recovery_source:fallback_suggestions',
      'action_recovery_count:$recoveryWarningSuffix',
      'action_extract_failure_stage:${failedResult.stage}',
    }.toList(growable: false);
    final normalizedRecoveredResult = _normalizeResult(
      AiProcessResult.success(
        refinedText: refineResult.refinedText!,
        refinedTitle: refineResult.refinedTitle,
        suggestedColorIndex: refineResult.suggestedColorIndex,
        primaryKind: refineResult.primaryKind,
        primaryCategory: refineResult.primaryCategory,
        confidence: failedResult.confidence ?? refineResult.confidence,
        commandIntent: commandIntent,
        suggestions: recoveredSuggestions,
        warnings: recoveryWarnings,
        noteIntentClass: analysis.noteIntentClass,
        decisionReason: refineResult.decisionReason,
        hasActions: true,
        actionClauses: refineResult.actionClauses,
      ),
      commandIntent: commandIntent,
      originalContent: originalContent,
      currentTitle: currentTitle,
      analysis: analysis,
      supportingContent: supportingContent,
    );

    final recoveredActionSuggestions = normalizedRecoveredResult.suggestions
        .where((suggestion) => suggestion.kind != AiSuggestionKind.label)
        .toList(growable: false);
    if (recoveredActionSuggestions.isEmpty) {
      return null;
    }

    return normalizedRecoveredResult.copyWith(
      warnings: <String>{
        ...normalizedRecoveredResult.warnings,
        'recovered_action_suggestions',
        'action_recovery_source:fallback_suggestions',
        'action_recovery_count:${recoveredActionSuggestions.length}',
        'action_extract_failure_stage:${failedResult.stage}',
      }.toList(growable: false),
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
    return hybridSafePolicy.analyze(
      text: combinedSource,
      currentTitle: currentTitle,
      commandIntent: commandIntent,
    );
  }

  HybridSafeAnalysis _mergeAnalyses({
    required HybridSafeAnalysis preAnalysis,
    required HybridSafeAnalysis postAnalysis,
  }) {
    if (preAnalysis.noteIntentClass == NoteIntentClass.explicitCommand) {
      return preAnalysis;
    }
    final mergedAllowedKinds = <AiSuggestionKind>{
      ...preAnalysis.allowedKinds,
      ...postAnalysis.allowedKinds,
      ...preAnalysis.actionEvidence.kinds,
      ...postAnalysis.actionEvidence.kinds,
    };
    final mergedFallbackSuggestions = _mergeFallbackSuggestions(
      preAnalysis.fallbackSuggestions,
      postAnalysis.fallbackSuggestions,
    );
    final mergedEvidence = HybridActionEvidence(
      kinds: <AiSuggestionKind>{
        ...preAnalysis.actionEvidence.kinds,
        ...postAnalysis.actionEvidence.kinds,
      },
      candidateClauseCount: preAnalysis.actionEvidence.candidateClauseCount +
          postAnalysis.actionEvidence.candidateClauseCount,
      fallbackDraftCount: mergedFallbackSuggestions
          .where((item) => item.kind != AiSuggestionKind.label)
          .length,
      blockedByPassiveReflection:
          preAnalysis.actionEvidence.blockedByPassiveReflection &&
              postAnalysis.actionEvidence.blockedByPassiveReflection,
      strength: _maxEvidenceStrength(
        preAnalysis.actionEvidence.strength,
        postAnalysis.actionEvidence.strength,
      ),
    );
    final mergedIntentClass = mergedEvidence.hasAnyAction
        ? NoteIntentClass.actionableMixed
        : postAnalysis.noteIntentClass == NoteIntentClass.ideaNote
            ? postAnalysis.noteIntentClass
            : preAnalysis.noteIntentClass;
    return HybridSafeAnalysis(
      noteIntentClass: mergedIntentClass,
      decisionReason: mergedIntentClass == NoteIntentClass.actionableMixed
          ? ''
          : (postAnalysis.decisionReason.isNotEmpty
              ? postAnalysis.decisionReason
              : preAnalysis.decisionReason),
      allowedKinds: mergedAllowedKinds,
      fallbackSuggestions: mergedFallbackSuggestions,
      ruleFastPathEligible:
          preAnalysis.ruleFastPathEligible || postAnalysis.ruleFastPathEligible,
      actionEvidence: mergedEvidence,
    );
  }

  List<AiSuggestionDraft> _mergeFallbackSuggestions(
    List<AiSuggestionDraft> primary,
    List<AiSuggestionDraft> secondary,
  ) {
    final merged = <AiSuggestionDraft>[];
    final seen = <String>{};
    for (final suggestion in <AiSuggestionDraft>[...primary, ...secondary]) {
      final key = _suggestionRecoveryKey(suggestion);
      if (!seen.add(key)) {
        continue;
      }
      merged.add(suggestion);
      if (merged.length >= _maxSoftSuggestionsInternal) {
        break;
      }
    }
    merged.sort((a, b) {
      final byKind = _suggestionRank(a).compareTo(_suggestionRank(b));
      if (byKind != 0) {
        return byKind;
      }
      return (b.confidence ?? 0).compareTo(a.confidence ?? 0);
    });
    return merged;
  }

  HybridActionEvidenceStrength _maxEvidenceStrength(
    HybridActionEvidenceStrength left,
    HybridActionEvidenceStrength right,
  ) {
    if (left == HybridActionEvidenceStrength.clear ||
        right == HybridActionEvidenceStrength.clear) {
      return HybridActionEvidenceStrength.clear;
    }
    if (left == HybridActionEvidenceStrength.weak ||
        right == HybridActionEvidenceStrength.weak) {
      return HybridActionEvidenceStrength.weak;
    }
    return HybridActionEvidenceStrength.none;
  }

  _AiPromptBudget _promptBudgetForOperation(String operationMode) {
    switch (operationMode) {
      case _operationModeActionExtract:
        return _actionExtractPromptBudget;
      case _operationModeExplicitCommand:
        return _explicitCommandPromptBudget;
      case _operationModeRefineOnly:
      default:
        return _refineOnlyPromptBudget;
    }
  }

  _PreparedAiPayload _prepareAiRequestPayload({
    required String operationMode,
    required String text,
    required List<ExtractedNotePhotoText> imageTextContext,
    required String noteSourceMode,
    required AiCommandIntent commandIntent,
    required HybridSafeAnalysis analysis,
    required String requestedTitle,
    String? promptVersion,
    bool forceReduced = false,
  }) {
    final budget = _promptBudgetForOperation(operationMode);
    final reduced = forceReduced ||
        _shouldReduceLiteRtPayloadImmediately(
          text: text,
          imageTextContext: imageTextContext,
          budget: budget,
        );
    return _PreparedAiPayload(
      payload: _buildAiRequestPayload(
        operationMode: operationMode,
        text: reduced
            ? _fitTextToLiteRtBudget(
                text,
                maxChars: budget.maxPrimaryContentChars,
              )
            : text,
        imageTextContext: reduced
            ? _fitImageTextContextToLiteRtBudget(
                imageTextContext,
                maxChars: budget.maxImageContextChars,
              )
            : imageTextContext,
        noteSourceMode: noteSourceMode,
        commandIntent: commandIntent,
        analysis: analysis,
        requestedTitle: requestedTitle,
        promptVersion: promptVersion,
      ),
      reduced: reduced,
    );
  }

  _PreparedAiPayload _prepareActionExtractPayload({
    required String refinedText,
    required List<ExtractedNotePhotoText> imageTextContext,
    required String noteSourceMode,
    required AiCommandIntent commandIntent,
    required HybridSafeAnalysis analysis,
    required AiProcessResult refineResult,
    required String requestedTitle,
    bool forceReduced = false,
  }) {
    final budget = _promptBudgetForOperation(_operationModeActionExtract);
    final reduced = forceReduced ||
        _shouldReduceLiteRtPayloadImmediately(
          text: refinedText,
          imageTextContext: imageTextContext,
          budget: budget,
        );
    return _PreparedAiPayload(
      payload: _buildActionExtractPayload(
        refinedText: reduced
            ? _fitTextToLiteRtBudget(
                refinedText,
                maxChars: budget.maxPrimaryContentChars,
              )
            : refinedText,
        imageTextContext: reduced
            ? _fitImageTextContextToLiteRtBudget(
                imageTextContext,
                maxChars: budget.maxImageContextChars,
              )
            : imageTextContext,
        noteSourceMode: noteSourceMode,
        commandIntent: commandIntent,
        analysis: analysis,
        refineResult: refineResult,
        requestedTitle: requestedTitle,
      ),
      reduced: reduced,
    );
  }

  bool _shouldReduceLiteRtPayloadImmediately({
    required String text,
    required List<ExtractedNotePhotoText> imageTextContext,
    required _AiPromptBudget budget,
  }) {
    final normalizedText = text.trim();
    final imageChars = imageTextContext.fold<int>(
      0,
      (total, item) => total + item.text.trim().length,
    );
    final combinedChars = normalizedText.length + imageChars;
    return normalizedText.length > (budget.maxPrimaryContentChars * 3) ||
        imageChars > (budget.maxImageContextChars * 3) ||
        combinedChars > (budget.maxTotalPayloadChars * 3);
  }

  String _fitTextToLiteRtBudget(
    String text, {
    required int maxChars,
  }) {
    final normalized = text.trim();
    if (normalized.length <= maxChars) {
      return normalized;
    }

    final headChars = (maxChars * 0.55).floor();
    final tailChars = (maxChars * 0.2).floor();
    final clauseBudget = maxChars -
        headChars -
        tailChars -
        _liteRtContextOmittedMarker.length -
        8;
    final clauses = _extractCandidateClauses(normalized);
    final prioritizedClauses = clauses
        .where((clause) => clause.length <= 180)
        .take(3)
        .toList(growable: false);
    final clauseText = _truncateForPrompt(
      prioritizedClauses.join('\n'),
      maxChars: clauseBudget > 0 ? clauseBudget : 0,
    );
    final head = normalized.substring(0, headChars.clamp(0, normalized.length));
    final tailStart = normalized.length - tailChars.clamp(0, normalized.length);
    final tail = tailStart <= 0 ? normalized : normalized.substring(tailStart);

    final parts = <String>[
      head.trimRight(),
      _liteRtContextOmittedMarker,
      if (clauseText.isNotEmpty) clauseText.trim(),
      tail.trimLeft(),
    ].where((item) => item.isNotEmpty).toList(growable: false);

    return parts.join('\n\n');
  }

  List<ExtractedNotePhotoText> _fitImageTextContextToLiteRtBudget(
    List<ExtractedNotePhotoText> imageTextContext, {
    required int maxChars,
  }) {
    var remainingChars = maxChars;
    final fitted = <ExtractedNotePhotoText>[];
    for (final item in imageTextContext) {
      if (remainingChars <= 0) {
        break;
      }
      final trimmed =
          _truncateForPrompt(item.text.trim(), maxChars: remainingChars);
      if (trimmed.isEmpty) {
        continue;
      }
      fitted.add(
        ExtractedNotePhotoText(
          filePath: item.filePath,
          fileName: item.fileName,
          text: trimmed,
        ),
      );
      remainingChars -= trimmed.length;
    }
    return fitted;
  }

  bool _isLiteRtContextWindowOverflow(AiProcessResult result) {
    final lowerError = result.error?.toLowerCase() ?? '';
    return lowerError.contains('too large for current context window') ||
        lowerError.contains('context window');
  }

  AiProcessResult _withLiteRtContextTrimWarning(
    AiProcessResult result, {
    required bool reduced,
  }) {
    if (!reduced || !result.isSuccess) {
      return result;
    }
    return result.copyWith(
      warnings: <String>{
        ...result.warnings,
        _liteRtContextTrimWarning,
      }.toList(growable: false),
    );
  }

  String _buildAiRequestPayload({
    required String operationMode,
    required String text,
    required List<ExtractedNotePhotoText> imageTextContext,
    required String noteSourceMode,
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
      'note_source_mode': noteSourceMode,
    };
    final ocrText = imageTextContext
        .map((item) => item.text.trim())
        .where((item) => item.isNotEmpty)
        .join('\n');
    final imageEvidenceSummary = _buildImageEvidenceSummary(imageTextContext);
    if (ocrText.isNotEmpty) {
      payload['ocr_text'] = ocrText;
    }
    if (imageEvidenceSummary != null) {
      payload['image_evidence_summary'] = imageEvidenceSummary;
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

  String _buildActionExtractPayload({
    required String refinedText,
    required List<ExtractedNotePhotoText> imageTextContext,
    required String noteSourceMode,
    required AiCommandIntent commandIntent,
    required HybridSafeAnalysis analysis,
    required AiProcessResult refineResult,
    required String requestedTitle,
  }) {
    final payload = <String, Object?>{
      'operation_mode': _operationModeActionExtract,
      'command_intent': commandIntent.value,
      'note_intent_class': _effectiveIntentClass(
        analysis: analysis,
        result: refineResult,
      ).value,
      'requested_title': requestedTitle,
      'prompt_version': aiPromptVersion,
      'timezone_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
      'now_iso': DateTime.now().toIso8601String(),
      'note_source_mode': noteSourceMode,
      'refined_text': refinedText,
      'allowed_kinds': _effectiveAllowedKinds(
        analysis: analysis,
        result: refineResult,
      ).map((item) => item.value).toList(growable: false),
      'has_actions': refineResult.hasActions,
      'action_context': _buildActionContext(
        analysis: analysis,
        refineResult: refineResult,
      ),
    };
    final ocrText = imageTextContext
        .map((item) => item.text.trim())
        .where((item) => item.isNotEmpty)
        .join('\n');
    final imageEvidenceSummary = _buildImageEvidenceSummary(imageTextContext);
    if (ocrText.isNotEmpty) {
      payload['ocr_text'] = ocrText;
    }
    if (imageEvidenceSummary != null) {
      payload['image_evidence_summary'] = imageEvidenceSummary;
    }
    return jsonEncode(payload);
  }

  bool _shouldRunActionExtraction({
    required HybridSafeAnalysis analysis,
    required AiProcessResult refineResult,
  }) {
    if (_isPassiveFalsePositiveBlock(
      analysis: analysis,
      refineResult: refineResult,
    )) {
      return false;
    }
    final effectiveAllowedKinds = _effectiveAllowedKinds(
      analysis: analysis,
      result: refineResult,
    );
    if (_analysisRequiresActionExtraction(analysis) &&
        effectiveAllowedKinds.isNotEmpty) {
      return true;
    }
    final effectiveIntentClass =
        _effectiveIntentClass(analysis: analysis, result: refineResult);
    if (effectiveIntentClass != NoteIntentClass.actionableMixed) {
      return false;
    }
    if (refineResult.noteIntentClass == NoteIntentClass.actionableMixed) {
      return true;
    }
    if (effectiveAllowedKinds.isNotEmpty) {
      return true;
    }
    return refineResult.hasActions == true;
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
      noteIntentClass: _effectiveIntentClass(
        analysis: analysis,
        result: refineResult,
      ),
      decisionReason: refineResult.decisionReason,
      hasActions: refineResult.hasActions,
      actionClauses: refineResult.actionClauses,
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
        _effectiveIntentClass(analysis: analysis, result: refineResult);
    if (effectiveIntentClass != NoteIntentClass.actionableMixed) {
      return false;
    }
    if (!analysis.actionEvidence.hasClearAction) {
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
    if (preservedRefinement != null &&
        result.error == null &&
        (result.refinedText == null || result.refinedText!.isEmpty)) {
      if (result.recoveredFromPartialResponse && result.suggestions.isEmpty) {
        final message = commandIntent.isNone
            ? 'AI returned incomplete action suggestions.'
            : 'AI returned an incomplete command result.';
        return result.copyWith(
          stage: 'parse',
          error: message,
          refinedText: preservedRefinement.refinedText,
          refinedTitle: preservedRefinement.refinedTitle,
          primaryKind: preservedRefinement.primaryKind,
          primaryCategory: preservedRefinement.primaryCategory,
          confidence: preservedRefinement.confidence,
          noteIntentClass: preservedRefinement.noteIntentClass,
          decisionReason: preservedRefinement.decisionReason,
          suggestions: const <AiSuggestionDraft>[],
          warnings: <String>{
            ...preservedRefinement.warnings,
            ...result.warnings,
            'preserved_refinement_used',
          }.toList(growable: false),
        );
      }
      return AiProcessResult.success(
        refinedText: preservedRefinement.refinedText!,
        refinedTitle: result.refinedTitle ?? preservedRefinement.refinedTitle,
        suggestedColorIndex: result.suggestedColorIndex ??
            preservedRefinement.suggestedColorIndex,
        primaryKind: result.primaryKind ?? preservedRefinement.primaryKind,
        primaryCategory:
            result.primaryCategory ?? preservedRefinement.primaryCategory,
        confidence: result.confidence ?? preservedRefinement.confidence,
        commandIntent: result.commandIntent,
        suggestions: result.suggestions,
        warnings: <String>{
          ...preservedRefinement.warnings,
          ...result.warnings,
          'preserved_refinement_used',
        }.toList(growable: false),
        noteIntentClass:
            result.noteIntentClass ?? preservedRefinement.noteIntentClass,
        decisionReason:
            result.decisionReason ?? preservedRefinement.decisionReason,
        rawResponse: result.rawResponse,
        recoveredFromPartialResponse: result.recoveredFromPartialResponse,
        hasActions: result.hasActions ?? preservedRefinement.hasActions,
        actionClauses: result.actionClauses.isNotEmpty
            ? result.actionClauses
            : preservedRefinement.actionClauses,
      );
    }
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
    AiMultimodalRequest? multimodalRequest,
    required AiCommandIntent fallbackCommandIntent,
    required Duration requestTimeout,
    required Duration cancelDrainTimeout,
  }) {
    if (multimodalRequest != null &&
        multimodalRequest.hasImages &&
        orchestrator is MultimodalNoteInference) {
      return (orchestrator as MultimodalNoteInference).processMultimodalNote(
        multimodalRequest,
        fallbackCommandIntent: fallbackCommandIntent,
        requestTimeout: requestTimeout,
        cancelDrainTimeout: cancelDrainTimeout,
      );
    }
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
    AiMultimodalRequest? multimodalRequest,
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
      multimodalRequest: multimodalRequest,
      fallbackCommandIntent: fallbackCommandIntent,
      requestTimeout: timeout,
      cancelDrainTimeout: cancelDrainGraceOverride,
    );
    _trackNativeNoteDrainFuture(
      noteId: queued.note.id,
      inferenceFuture: inferenceFuture,
    );
    try {
      final hardTimeout = timeout +
          cancelDrainGraceOverride +
          watchdogResultSettleGraceOverride;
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
            'cancelDrainGraceMs': cancelDrainGraceOverride.inMilliseconds,
            'resultSettleGraceMs':
                watchdogResultSettleGraceOverride.inMilliseconds,
            'hardTimeoutMs': (timeout +
                    cancelDrainGraceOverride +
                    watchdogResultSettleGraceOverride)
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

  AiMultimodalRequest? _buildMultimodalRequest(
    String textPayload,
    List<AiImageInput> imageInputs,
  ) {
    if (imageInputs.isEmpty) {
      return null;
    }
    return AiMultimodalRequest(
      textPayload: textPayload,
      images: imageInputs,
    );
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
    late final Duration baseTimeout;
    if (operationMode == _operationModeRefineOnly) {
      baseTimeout = isLarge ? _largeRefineOnlyWatchdog : _refineOnlyWatchdog;
    } else if (operationMode == _operationModeActionExtract) {
      baseTimeout =
          isLarge ? _largeActionExtractWatchdog : _actionExtractWatchdog;
    } else {
      baseTimeout =
          isLarge ? _largeExplicitCommandWatchdog : _explicitCommandWatchdog;
    }
    return baseTimeout + _watchdogPressureBonusFor(operationMode);
  }

  Duration _watchdogPressureBonusFor(String operationMode) {
    var bonus = Duration.zero;
    if (_runtimePressureLevel > 0) {
      bonus += _runtimePressureWatchdogStep * _runtimePressureLevel;
    }
    if (_memoryPressureBackoffActive) {
      bonus += _memoryPressureWatchdogBonus;
    }
    if (operationMode == _operationModeActionExtract &&
        (_runtimePressureLevel > 0 || _memoryPressureBackoffActive)) {
      bonus += _actionExtractPressureWatchdogBonus;
    }
    return bonus;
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
    final persistSuccessWatch = Stopwatch()..start();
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
          ...phaseTimings,
          'persistSuccessMs': persistSuccessWatch.elapsedMilliseconds,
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
            'stage': diagnosticAiStage(result.stage),
            'stageChars': result.stage.length,
            'hasError': result.error != null,
            'errorChars': result.error?.length,
            'requeueReason': work.requeueReason,
          },
        ),
      );
      return;
    }

    if (result.stage == 'runtime_resting' && attempt == 0) {
      final retryDelay = runtimePressureConfig.runtimeFailureCooldown;
      const retryMessage =
          'AI runtime is resetting after the last note problem. QtO will retry this note in a moment.';
      work.markStage('runtime_rest_wait', attempt: attempt + 1);
      _emitQueueStatus();
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.note',
          event: 'ai_refinement_runtime_rest_retrying',
          data: <String, Object?>{
            'noteId': queued.note.id,
            'jobId': queued.jobId,
            'elapsedMs': elapsedMs,
            'stage': diagnosticAiStage(result.stage),
            'stageChars': result.stage.length,
            'hasError': result.error != null,
            'errorChars': result.error?.length,
            'retryDelayMs': retryDelay.inMilliseconds,
          },
        ),
      );
      await aiRepository.markNoteRetrying(
        noteId: queued.note.id,
        expectedRevision: queued.note.aiRevision,
        message: retryMessage,
      );
      await Future<void>.delayed(retryDelay);
      return _processQueuedNote(work, attempt: attempt + 1);
    }

    final friendlyError = AiFailurePolicy.friendlyFailureMessage(
      result,
      hasExplicitCommand: !commandIntent.isNone,
    );
    if (AiFailurePolicy.shouldRetryOnce(result, attempt: attempt)) {
      final retryDelay = _retryDelayFor(result);
      final retryMessage = retryDelay > runtimePressureConfig.baseRetryDelay
          ? '$friendlyError Cooling the AI briefly before retrying...'
          : '$friendlyError Retrying once...';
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
            'stage': diagnosticAiStage(result.stage),
            'stageChars': result.stage.length,
            'hasError': result.error != null,
            'errorChars': result.error?.length,
            'friendlyError': friendlyError,
            'retryDelayMs': retryDelay.inMilliseconds,
            'runtimePressureLevel': _runtimePressureLevel,
          },
        ),
      );
      await aiRepository.markNoteRetrying(
        noteId: queued.note.id,
        expectedRevision: queued.note.aiRevision,
        message: retryMessage,
      );
      await Future<void>.delayed(retryDelay);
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
          'stage': diagnosticAiStage(result.stage),
          'stageChars': result.stage.length,
          'hasError': result.error != null,
          'errorChars': result.error?.length,
          'friendlyError': friendlyError,
          'result': _resultToLog(result),
        },
      ),
    );
    final postFailureRuntimeReleaseReason =
        _postFailureRuntimeReleaseReason(result);
    if (postFailureRuntimeReleaseReason != null) {
      work.requestPostFailureRuntimeRelease(
        reason: postFailureRuntimeReleaseReason,
        stage: result.stage,
      );
    }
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
          'stage': diagnosticAiStage(result.stage),
          'stageChars': result.stage.length,
          'friendlyError': friendlyError,
          'hasRawError': result.error != null,
          'rawErrorChars': result.error?.length,
        },
      ),
    );
  }

  String? _postFailureRuntimeReleaseReason(AiProcessResult result) {
    final lowerError = result.error?.toLowerCase() ?? '';
    if (result.stage == 'runtime_resting') {
      return 'runtime_failure:runtime_resting';
    }
    if (result.stage != 'timeout') {
      return null;
    }
    if (lowerError.contains('cancellation did not finish') ||
        lowerError.contains('did not stop cleanly')) {
      return 'runtime_failure:timeout_stuck_cancel';
    }
    return null;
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

  String _resolveNoteSourceMode({
    required String primaryContent,
    required List<ExtractedNotePhotoText> imageTextContext,
    required bool hasAttachments,
    required bool hasPreparedImages,
  }) {
    final hasPrimaryContent = primaryContent.trim().isNotEmpty;
    final hasImageEvidence = imageTextContext.any(
      (item) => item.text.trim().isNotEmpty,
    );
    if (hasPrimaryContent && hasImageEvidence) {
      return _noteSourceModeTextPlusImageEvidence;
    }
    if (hasPrimaryContent) {
      return _noteSourceModeTextOnly;
    }
    if (hasImageEvidence) {
      return _noteSourceModeImageEvidenceOnly;
    }
    if (hasPreparedImages) {
      return _noteSourceModeImageOnly;
    }
    if (hasAttachments) {
      return _noteSourceModeAttachmentOnly;
    }
    return _noteSourceModeTextOnly;
  }

  String? _buildImageEvidenceSummary(
    List<ExtractedNotePhotoText> imageTextContext,
  ) {
    final lines = <String>[];
    final seen = <String>{};
    for (final item in imageTextContext) {
      for (final rawLine in const LineSplitter().convert(item.text)) {
        final line = rawLine.trim();
        if (line.isEmpty) {
          continue;
        }
        final normalized = _normalize(line);
        if (normalized.isEmpty || !seen.add(normalized)) {
          continue;
        }
        if (_isStructuredImageEvidenceLine(line)) {
          lines.add(line);
        }
      }
    }
    if (lines.isEmpty) {
      for (final item in imageTextContext) {
        for (final rawLine in const LineSplitter().convert(item.text)) {
          final line = rawLine.trim();
          final normalized = _normalize(line);
          if (line.isEmpty || normalized.isEmpty || !seen.add(normalized)) {
            continue;
          }
          if (!_looksLikeNoiseImageTextLine(line)) {
            lines.add(line);
          }
        }
      }
    }
    if (lines.isEmpty) {
      return null;
    }
    return _truncateForPrompt(
      lines.take(4).join(' | '),
      maxChars: 280,
    );
  }

  List<ExtractedNotePhotoText> _curateImageTextContext(
    List<ExtractedNotePhotoText> extractedImages,
  ) {
    if (extractedImages.isEmpty) {
      return extractedImages;
    }
    final curated = <ExtractedNotePhotoText>[];
    var remainingChars = _maxPromptImageCharsTotal;
    for (final item in extractedImages) {
      if (remainingChars <= 0) {
        break;
      }
      final allLines = const LineSplitter()
          .convert(item.text)
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .where((line) => !_looksLikeNoiseImageTextLine(line))
          .toList(growable: false);
      if (allLines.isEmpty) {
        continue;
      }
      final prioritizedLines =
          allLines.where(_isNoteWorthyImageTextLine).toList(growable: false);
      final selectedSource = prioritizedLines.isNotEmpty
          ? prioritizedLines
          : allLines.where((line) => line.length >= 12).toList(growable: false);
      final selectedLines = (selectedSource.isNotEmpty
              ? selectedSource
              : allLines.take(1).toList(growable: false))
          .take(4)
          .toList(growable: false);
      final joined = _truncateForPrompt(
        selectedLines.join('\n'),
        maxChars: remainingChars < _maxPromptImageCharsPerAttachment
            ? remainingChars
            : _maxPromptImageCharsPerAttachment,
      );
      if (joined.isEmpty) {
        continue;
      }
      curated.add(
        ExtractedNotePhotoText(
          filePath: item.filePath,
          fileName: item.fileName,
          text: joined,
        ),
      );
      remainingChars -= joined.length;
    }
    return curated;
  }

  bool _isNoteWorthyImageTextLine(String line) {
    if (_looksLikeNoiseImageTextLine(line)) {
      return false;
    }
    if (_isStructuredImageEvidenceLine(line)) {
      return true;
    }
    final words = _tokenizeMeaningfulWords(line);
    return line.length >= 14 && words.length >= 2;
  }

  bool _isStructuredImageEvidenceLine(String line) {
    if (_imageEvidenceDateOrTimePattern.hasMatch(line)) {
      return true;
    }
    final normalized = _normalize(line);
    return _imageEvidenceKeywords.any(normalized.contains);
  }

  bool _looksLikeNoiseImageTextLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      return true;
    }
    final alphaNumericChars = RegExp(
      r'[A-Za-z0-9\u00C0-\u024F\u0400-\u04FF\u0600-\u06FF]',
    ).allMatches(trimmed).length;
    if (alphaNumericChars == 0) {
      return true;
    }
    return trimmed.length >= 4 && alphaNumericChars * 2 < trimmed.length;
  }

  List<ExtractedNotePhotoText> _distinctImageTextContext({
    required String primaryContent,
    required List<ExtractedNotePhotoText> extractedImages,
  }) {
    if (extractedImages.isEmpty) {
      return extractedImages;
    }
    final normalizedPrimaryContent = _normalize(primaryContent);
    final seenNormalizedLines = <String>{};
    final distinct = <ExtractedNotePhotoText>[];
    for (final item in extractedImages) {
      final filteredLines = const LineSplitter()
          .convert(item.text)
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .where((line) {
        final normalizedLine = _normalize(line);
        if (normalizedLine.isEmpty) {
          return false;
        }
        if (normalizedPrimaryContent.contains(normalizedLine)) {
          return false;
        }
        return seenNormalizedLines.add(normalizedLine);
      }).toList(growable: false);
      if (filteredLines.isEmpty) {
        continue;
      }
      distinct.add(
        ExtractedNotePhotoText(
          filePath: item.filePath,
          fileName: item.fileName,
          text: filteredLines.join('\n'),
        ),
      );
    }
    return distinct;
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
        _effectiveIntentClass(analysis: analysis, result: result);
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
    final actionRecoveredSuggestions = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : _mergeRecoveredActionSuggestions(
            aiSuggestions: normalizedSuggestions,
            analysis: analysis,
            commandIntent: commandIntent,
          );
    final recoveredActionSuggestions =
        actionRecoveredSuggestions.length > normalizedSuggestions.length;
    final sanitizedSuggestions = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : _sanitizeSuggestions(
            suggestions: actionRecoveredSuggestions,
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
            allowedKindsOverride: _effectiveAllowedKinds(
              analysis: analysis,
              result: result,
            ),
            originalContent: originalContent,
            supportingContent: supportingContent,
            refinedText: normalizedRefinedText,
            commandIntent: commandIntent,
          );
    final dedupedValidatedSuggestions = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : _dedupeSuggestions(validatedSuggestions);
    final completedSuggestions = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : commandIntent.isNone
            ? _resolveSoftSuggestions(
                aiSuggestions: dedupedValidatedSuggestions,
                analysis: analysis,
                result: result,
              )
            : dedupedValidatedSuggestions;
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
    final finalSuggestions = !allowSuggestions
        ? const <AiSuggestionDraft>[]
        : _normalizeRecoveredSuggestionMetadata(
            _dedupeSuggestions(completedSuggestionsWithLabel),
          );
    final dedupeInputCount =
        !allowSuggestions ? 0 : completedSuggestionsWithLabel.length;
    final dedupeOutputCount = !allowSuggestions ? 0 : finalSuggestions.length;
    final dedupedSuggestionCount =
        allowSuggestions ? dedupeInputCount - dedupeOutputCount : 0;
    final decisionReason = _resolveDecisionReason(
      analysis: analysis,
      suggestions: finalSuggestions,
      commandIntent: commandIntent,
    );
    final hasActionableSuggestions = finalSuggestions.any(
      (suggestion) => suggestion.kind != AiSuggestionKind.label,
    );
    final inferredColorIndex = !commandIntent.isNone || hasActionableSuggestions
        ? _colorIndexForCategory(inferredPrimaryCategory)
        : null;
    final normalizedColorIndex = _sanitizeNoteColorIndex(
      result.suggestedColorIndex ?? inferredColorIndex,
    );
    final primaryKind = finalSuggestions.isNotEmpty
        ? finalSuggestions.first.kind
        : result.primaryKind;
    final primaryCategory = finalSuggestions.isNotEmpty
        ? (finalSuggestions.first.category ??
            inferredPrimaryCategory ??
            result.primaryCategory)
        : (inferredPrimaryCategory ?? result.primaryCategory);
    final normalizedRefinedTitle = _resolveRefinedTitle(
      aiRefinedTitle: result.refinedTitle,
      refinedText: normalizedRefinedText,
      currentTitle: currentTitle,
      originalContent: originalContent,
    );
    final normalizedWarnings = <String>{
      ...result.warnings,
      if (_modelDowngradedActionability(analysis: analysis, result: result))
        'actionability_downgraded_to_passive',
      if (recoveredActionSuggestions) 'recovered_action_suggestions',
      if (allowSuggestions) 'dedupe_input_count:$dedupeInputCount',
      if (allowSuggestions) 'dedupe_output_count:$dedupeOutputCount',
      if (dedupedSuggestionCount > 0)
        'deduped_suggestion_count:$dedupedSuggestionCount',
    }.toList(growable: false);

    return AiProcessResult.success(
      refinedText: normalizedRefinedText,
      refinedTitle: normalizedRefinedTitle,
      suggestedColorIndex: normalizedColorIndex,
      primaryKind: primaryKind,
      primaryCategory: primaryCategory,
      confidence: result.confidence,
      commandIntent:
          result.commandIntent.isNone ? commandIntent : result.commandIntent,
      suggestions: finalSuggestions,
      warnings: normalizedWarnings,
      noteIntentClass: resolvedIntentClass,
      decisionReason: result.decisionReason ?? decisionReason,
      hasActions: result.hasActions,
      actionClauses: result.actionClauses,
    );
  }

  bool _analysisRequiresActionExtraction(HybridSafeAnalysis analysis) {
    return analysis.noteIntentClass == NoteIntentClass.actionableMixed &&
        analysis.actionEvidence.hasAnyAction;
  }

  Set<AiSuggestionKind> _effectiveAllowedKinds({
    required HybridSafeAnalysis analysis,
    required AiProcessResult result,
  }) {
    final effectiveIntentClass =
        _effectiveIntentClass(analysis: analysis, result: result);
    final kinds = _specificAllowedKinds(
      analysis: analysis,
      result: result,
    );
    if (kinds.isEmpty &&
        effectiveIntentClass == NoteIntentClass.actionableMixed) {
      kinds.addAll(const <AiSuggestionKind>{
        AiSuggestionKind.task,
        AiSuggestionKind.event,
        AiSuggestionKind.routine,
      });
    }
    return kinds;
  }

  List<Map<String, Object?>> _buildActionContext({
    required HybridSafeAnalysis analysis,
    required AiProcessResult refineResult,
  }) {
    final clauses = <Map<String, Object?>>[];
    for (final clause in refineResult.actionClauses) {
      clauses.add(clause.toJson());
      if (clauses.length >= 5) {
        return clauses;
      }
    }
    if (clauses.isNotEmpty) {
      return clauses;
    }
    for (final suggestion in analysis.fallbackSuggestions) {
      if (suggestion.kind == AiSuggestionKind.label) {
        continue;
      }
      final source = suggestion.extractedText?.trim().isNotEmpty == true
          ? suggestion.extractedText!.trim()
          : suggestion.title.trim();
      if (source.isEmpty) {
        continue;
      }
      clauses.add(<String, Object?>{
        'source_text': source.length <= 160
            ? source
            : source.substring(0, 160).trimRight(),
        'kind_hint': suggestion.kind.value,
        'date_time_text': null,
        'location_text': null,
        'repeat_text': suggestion.repeatPattern,
        'confidence': suggestion.confidence,
      });
      if (clauses.length >= 5) {
        break;
      }
    }
    return clauses;
  }

  Set<AiSuggestionKind> _specificAllowedKinds({
    required HybridSafeAnalysis analysis,
    required AiProcessResult result,
  }) {
    final kinds = <AiSuggestionKind>{
      ...analysis.allowedKinds,
      ...analysis.actionEvidence.kinds,
    };
    for (final clause in result.actionClauses) {
      if (clause.kindHint != null &&
          clause.kindHint != AiSuggestionKind.label) {
        kinds.add(clause.kindHint!);
      }
    }
    if (result.primaryKind != null &&
        result.primaryKind != AiSuggestionKind.label) {
      kinds.add(result.primaryKind!);
    }
    return kinds;
  }

  NoteIntentClass _effectiveIntentClass({
    required HybridSafeAnalysis analysis,
    required AiProcessResult result,
  }) {
    if (_modelDowngradedActionability(analysis: analysis, result: result)) {
      return analysis.noteIntentClass;
    }
    return result.noteIntentClass ?? analysis.noteIntentClass;
  }

  bool _modelDowngradedActionability({
    required HybridSafeAnalysis analysis,
    required AiProcessResult result,
  }) {
    return _analysisRequiresActionExtraction(analysis) &&
        result.noteIntentClass == NoteIntentClass.passiveNote;
  }

  bool _isPassiveFalsePositiveBlock({
    required HybridSafeAnalysis analysis,
    required AiProcessResult refineResult,
  }) {
    if (!analysis.actionEvidence.blockedByPassiveReflection) {
      return false;
    }
    if (analysis.actionEvidence.hasClearAction) {
      return false;
    }
    final specificKinds = _specificAllowedKinds(
      analysis: analysis,
      result: refineResult,
    );
    if (specificKinds.isNotEmpty) {
      return false;
    }
    return refineResult.noteIntentClass != NoteIntentClass.actionableMixed &&
        refineResult.hasActions != true;
  }

  String _actionExtractionSkippedReason({
    required HybridSafeAnalysis analysis,
    required AiProcessResult refineResult,
  }) {
    if (_isPassiveFalsePositiveBlock(
      analysis: analysis,
      refineResult: refineResult,
    )) {
      return 'passive_false_positive_block';
    }
    final specificKinds = _specificAllowedKinds(
      analysis: analysis,
      result: refineResult,
    );
    if (_effectiveIntentClass(analysis: analysis, result: refineResult) !=
        NoteIntentClass.actionableMixed) {
      if (refineResult.noteIntentClass == NoteIntentClass.actionableMixed ||
          refineResult.hasActions == true) {
        return 'model_actionable_but_no_specific_kind';
      }
      return 'no_action_evidence';
    }
    if (specificKinds.isEmpty) {
      return 'model_actionable_but_no_specific_kind';
    }
    if (_shouldUseSimpleActionPath(
      analysis: analysis,
      refineResult: refineResult,
      supportingContent: '',
    )) {
      return 'simple_action_recovery';
    }
    return 'not_required';
  }

  Map<String, Object?> _actionRoutingLog({
    required HybridSafeAnalysis preAnalysis,
    required HybridSafeAnalysis effectiveAnalysis,
    HybridSafeAnalysis? postAnalysis,
    required AiProcessResult refineResult,
    String? actionExtractDecision,
    String? actionExtractSkippedReason,
  }) {
    final fallbackActionCount = effectiveAnalysis.fallbackSuggestions
        .where((suggestion) => suggestion.kind != AiSuggestionKind.label)
        .length;
    final effectiveAllowedKinds = _effectiveAllowedKinds(
      analysis: effectiveAnalysis,
      result: refineResult,
    );
    return <String, Object?>{
      'analysisIntentClass': preAnalysis.noteIntentClass.value,
      'analysisAllowedKinds': preAnalysis.allowedKinds
          .map((item) => item.value)
          .toList(growable: false),
      'analysisEvidenceStrength': preAnalysis.actionEvidence.strength.value,
      'analysisEvidenceKinds': preAnalysis.actionEvidence.kinds
          .map((item) => item.value)
          .toList(growable: false),
      'analysisCandidateClauseCount':
          preAnalysis.actionEvidence.candidateClauseCount,
      'analysisBlockedByPassiveReflection':
          preAnalysis.actionEvidence.blockedByPassiveReflection,
      'postAnalysisIntentClass': postAnalysis?.noteIntentClass.value,
      'postAnalysisAllowedKinds': postAnalysis?.allowedKinds
          .map((item) => item.value)
          .toList(growable: false),
      'postAnalysisEvidenceStrength':
          postAnalysis?.actionEvidence.strength.value,
      'postAnalysisEvidenceKinds': postAnalysis?.actionEvidence.kinds
          .map((item) => item.value)
          .toList(growable: false),
      'postAnalysisCandidateClauseCount':
          postAnalysis?.actionEvidence.candidateClauseCount,
      'postAnalysisBlockedByPassiveReflection':
          postAnalysis?.actionEvidence.blockedByPassiveReflection,
      'modelIntentClass': refineResult.noteIntentClass?.value,
      'effectiveIntentClass': _effectiveIntentClass(
        analysis: effectiveAnalysis,
        result: refineResult,
      ).value,
      'effectiveAllowedKinds': effectiveAllowedKinds
          .map((item) => item.value)
          .toList(growable: false),
      'effectiveEvidenceStrength':
          effectiveAnalysis.actionEvidence.strength.value,
      'effectiveEvidenceKinds': effectiveAnalysis.actionEvidence.kinds
          .map((item) => item.value)
          .toList(growable: false),
      'effectiveCandidateClauseCount':
          effectiveAnalysis.actionEvidence.candidateClauseCount,
      'effectiveBlockedByPassiveReflection':
          effectiveAnalysis.actionEvidence.blockedByPassiveReflection,
      'refineHasActions': refineResult.hasActions,
      'refineActionClauseCount': refineResult.actionClauses.length,
      'actionExtractDecision': actionExtractDecision,
      'actionExtractSkippedReason': actionExtractSkippedReason,
      'fallbackActionCount': fallbackActionCount,
      'actionabilityDowngraded': _modelDowngradedActionability(
        analysis: effectiveAnalysis,
        result: refineResult,
      ),
    };
  }

  List<AiSuggestionDraft> _mergeRecoveredActionSuggestions({
    required List<AiSuggestionDraft> aiSuggestions,
    required HybridSafeAnalysis analysis,
    required AiCommandIntent commandIntent,
  }) {
    if (!commandIntent.isNone ||
        analysis.noteIntentClass != NoteIntentClass.actionableMixed ||
        analysis.fallbackSuggestions.isEmpty) {
      return aiSuggestions;
    }

    final merged = aiSuggestions.toList(growable: true);
    final existingActionKinds = merged
        .where((suggestion) => suggestion.kind != AiSuggestionKind.label)
        .map((suggestion) => suggestion.kind)
        .toSet();
    final existingKeys = merged.map(_suggestionRecoveryKey).toSet();

    for (final fallback in analysis.fallbackSuggestions) {
      if (fallback.kind == AiSuggestionKind.label) {
        continue;
      }
      if (existingActionKinds.contains(fallback.kind)) {
        continue;
      }
      final key = _suggestionRecoveryKey(fallback);
      if (!existingKeys.add(key)) {
        continue;
      }
      merged.add(fallback);
      existingActionKinds.add(fallback.kind);
    }
    return merged;
  }

  List<AiSuggestionDraft> _decorateRecoveredActionSuggestions({
    required List<AiSuggestionDraft> suggestions,
    required String failureStage,
    required String recoverySource,
  }) {
    final recoveryCount = suggestions
        .where((suggestion) => suggestion.kind != AiSuggestionKind.label)
        .length;
    return suggestions
        .map(
          (suggestion) => suggestion.kind == AiSuggestionKind.label
              ? suggestion
              : suggestion.copyWith(
                  metadataJson: _appendRecoveryMetadata(
                    existingMetadataJson: suggestion.metadataJson,
                    recoverySource: recoverySource,
                    recoveryCount: recoveryCount,
                    failureStage: failureStage,
                  ),
                ),
        )
        .toList(growable: false);
  }

  String _appendRecoveryMetadata({
    required String? existingMetadataJson,
    required String recoverySource,
    required int recoveryCount,
    required String failureStage,
  }) {
    final metadata = <String, Object?>{
      ...AiSuggestionDraft.decodeMetadataJson(existingMetadataJson),
      'recovered_action_suggestions': true,
      'action_recovery_source': recoverySource,
      'action_recovery_count': recoveryCount,
      'action_extract_failure_stage': failureStage,
    };
    return jsonEncode(metadata);
  }

  String _suggestionRecoveryKey(AiSuggestionDraft suggestion) {
    final source = suggestion.extractedText?.trim().isNotEmpty == true
        ? suggestion.extractedText!.trim()
        : suggestion.title.trim();
    return '${suggestion.kind.value}:${source.toLowerCase()}';
  }

  List<AiSuggestionDraft> _resolveSoftSuggestions({
    required List<AiSuggestionDraft> aiSuggestions,
    required HybridSafeAnalysis analysis,
    required AiProcessResult result,
  }) {
    final allowedKinds = _effectiveAllowedKinds(
      analysis: analysis,
      result: result,
    );
    if (allowedKinds.isEmpty) {
      return const [];
    }

    final filteredAiSuggestions = aiSuggestions
        .where((item) => allowedKinds.contains(item.kind))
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

  List<AiSuggestionDraft> _dedupeSuggestions(
    List<AiSuggestionDraft> suggestions,
  ) {
    if (suggestions.length < 2) {
      return suggestions;
    }

    final deduped = <String, AiSuggestionDraft>{};
    for (final suggestion in suggestions) {
      final key = _dedupeKeyForSuggestion(suggestion);
      final existingKey = deduped.containsKey(key)
          ? key
          : _findExistingDuplicateKey(deduped, suggestion);
      if (existingKey == null) {
        deduped[key] = suggestion;
        continue;
      }
      deduped[existingKey] = _mergeDuplicateSuggestions(
        deduped[existingKey]!,
        suggestion,
      );
    }
    return deduped.values.toList(growable: false);
  }

  List<AiSuggestionDraft> _normalizeRecoveredSuggestionMetadata(
    List<AiSuggestionDraft> suggestions,
  ) {
    final actionableCount = suggestions
        .where((suggestion) => suggestion.kind != AiSuggestionKind.label)
        .length;
    if (actionableCount == 0) {
      return suggestions;
    }

    return suggestions.map((suggestion) {
      final metadata =
          AiSuggestionDraft.decodeMetadataJson(suggestion.metadataJson);
      if (metadata['recovered_action_suggestions'] != true) {
        return suggestion;
      }
      return suggestion.copyWith(
        metadataJson: _appendRecoveryMetadata(
          existingMetadataJson: suggestion.metadataJson,
          recoverySource: metadata['action_recovery_source']?.toString() ??
              'fallback_suggestions',
          recoveryCount: actionableCount,
          failureStage:
              metadata['action_extract_failure_stage']?.toString() ?? 'unknown',
        ),
      );
    }).toList(growable: false);
  }

  String _dedupeKeyForSuggestion(AiSuggestionDraft suggestion) {
    final semanticText = _normalizeSuggestionSemanticText(suggestion);
    final scheduleKey = _strictScheduleKey(suggestion);
    final categoryKey = suggestion.category?.value ?? '';
    return [
      suggestion.kind.value,
      semanticText,
      categoryKey,
      scheduleKey,
    ].join('::');
  }

  String _normalizeSuggestionSemanticText(AiSuggestionDraft suggestion) {
    final normalizedTitle = _normalize(suggestion.title);
    if (normalizedTitle.isNotEmpty) {
      return normalizedTitle;
    }
    final extracted = suggestion.extractedText?.trim();
    if (extracted != null && extracted.isNotEmpty) {
      return _normalize(extracted);
    }
    return normalizedTitle;
  }

  String? _findExistingDuplicateKey(
    Map<String, AiSuggestionDraft> deduped,
    AiSuggestionDraft candidate,
  ) {
    for (final entry in deduped.entries) {
      if (_suggestionsShouldCollapse(entry.value, candidate)) {
        return entry.key;
      }
    }
    return null;
  }

  bool _suggestionsShouldCollapse(
    AiSuggestionDraft left,
    AiSuggestionDraft right,
  ) {
    if (left.kind != right.kind) {
      return false;
    }
    if (left.category != right.category) {
      return false;
    }
    if (left.kind == AiSuggestionKind.event) {
      return _eventSemanticMatch(left, right) &&
          _eventScheduleCompatible(left, right) &&
          _detailsCompatible(left.details, right.details);
    }
    return _dedupeKeyForSuggestion(left) == _dedupeKeyForSuggestion(right);
  }

  bool _eventSemanticMatch(
    AiSuggestionDraft left,
    AiSuggestionDraft right,
  ) {
    final leftText = _normalizeSuggestionSemanticText(left);
    final rightText = _normalizeSuggestionSemanticText(right);
    if (leftText.isEmpty || rightText.isEmpty) {
      return false;
    }
    return leftText == rightText ||
        leftText.contains(rightText) ||
        rightText.contains(leftText);
  }

  bool _eventScheduleCompatible(
    AiSuggestionDraft left,
    AiSuggestionDraft right,
  ) {
    if (_strictScheduleKey(left) == _strictScheduleKey(right)) {
      return true;
    }
    final leftAnchor = left.startAt ?? left.dueAt;
    final rightAnchor = right.startAt ?? right.dueAt;
    if (leftAnchor == null || rightAnchor == null) {
      return false;
    }
    if (!_sameCalendarDay(leftAnchor, rightAnchor)) {
      return false;
    }
    if (left.isAllDay ||
        right.isAllDay ||
        left.startAt == null ||
        right.startAt == null) {
      return true;
    }
    return left.startAt == right.startAt && left.endAt == right.endAt;
  }

  bool _sameCalendarDay(DateTime left, DateTime right) {
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day;
  }

  bool _detailsCompatible(String? left, String? right) {
    final normalizedLeft = _normalize(left ?? '');
    final normalizedRight = _normalize(right ?? '');
    if (normalizedLeft.isEmpty || normalizedRight.isEmpty) {
      return true;
    }
    return normalizedLeft == normalizedRight ||
        normalizedLeft.contains(normalizedRight) ||
        normalizedRight.contains(normalizedLeft);
  }

  String _strictScheduleKey(AiSuggestionDraft suggestion) {
    return [
      suggestion.dueAt?.toIso8601String() ?? '',
      suggestion.startAt?.toIso8601String() ?? '',
      suggestion.endAt?.toIso8601String() ?? '',
      suggestion.isAllDay ? 'all_day' : '',
      suggestion.repeatPattern ?? '',
      suggestion.repeatDays.join(','),
    ].join('|');
  }

  String _normalize(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r"""[\.,!?:;()\[\]\{\}"']+"""), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  AiSuggestionDraft _mergeDuplicateSuggestions(
    AiSuggestionDraft left,
    AiSuggestionDraft right,
  ) {
    final preferred = _suggestionMergeScore(right) > _suggestionMergeScore(left)
        ? right
        : left;
    final fallback = identical(preferred, left) ? right : left;

    return AiSuggestionDraft(
      kind: preferred.kind,
      title:
          preferred.title.trim().isNotEmpty ? preferred.title : fallback.title,
      details: _pickLongerText(preferred.details, fallback.details),
      category: preferred.category ?? fallback.category,
      commandIntent: preferred.commandIntent.isNone
          ? fallback.commandIntent
          : preferred.commandIntent,
      suggestedDestination:
          preferred.suggestedDestination ?? fallback.suggestedDestination,
      dueAt: preferred.dueAt ?? fallback.dueAt,
      startAt: preferred.startAt ?? fallback.startAt,
      endAt: preferred.endAt ?? fallback.endAt,
      repeatPattern: preferred.repeatPattern ?? fallback.repeatPattern,
      repeatDays: preferred.repeatDays.isNotEmpty
          ? preferred.repeatDays
          : fallback.repeatDays,
      taskPriority: preferred.taskPriority ?? fallback.taskPriority,
      taskBucket: preferred.taskBucket ?? fallback.taskBucket,
      colorIndex: preferred.colorIndex ?? fallback.colorIndex,
      confidence:
          _pickHigherConfidence(preferred.confidence, fallback.confidence),
      extractedText: _pickLongerText(
        preferred.extractedText,
        fallback.extractedText,
      ),
      metadataJson: _mergeSuggestionMetadata(
        preferred.metadataJson,
        fallback.metadataJson,
      ),
      strength: _pickStrongerStrength(preferred.strength, fallback.strength),
      surfaceState: _pickStrongerSurfaceState(
        preferred.surfaceState,
        fallback.surfaceState,
      ),
    );
  }

  int _suggestionMergeScore(AiSuggestionDraft suggestion) {
    return (suggestion.details?.trim().isNotEmpty == true ? 6 : 0) +
        (suggestion.extractedText?.trim().isNotEmpty == true ? 5 : 0) +
        (suggestion.category != null ? 4 : 0) +
        (suggestion.hasSchedule ? 4 : 0) +
        (suggestion.repeatPattern?.trim().isNotEmpty == true ? 3 : 0) +
        (suggestion.repeatDays.isNotEmpty ? 3 : 0) +
        (suggestion.metadataJson?.trim().isNotEmpty == true ? 2 : 0) +
        ((suggestion.confidence ?? 0) * 100).round();
  }

  String? _pickLongerText(String? left, String? right) {
    final normalizedLeft = left?.trim();
    final normalizedRight = right?.trim();
    if (normalizedLeft == null || normalizedLeft.isEmpty) {
      return normalizedRight;
    }
    if (normalizedRight == null || normalizedRight.isEmpty) {
      return normalizedLeft;
    }
    return normalizedRight.length > normalizedLeft.length
        ? normalizedRight
        : normalizedLeft;
  }

  double? _pickHigherConfidence(double? left, double? right) {
    if (left == null) return right;
    if (right == null) return left;
    return right > left ? right : left;
  }

  String? _mergeSuggestionMetadata(String? left, String? right) {
    final merged = <String, Object?>{
      ...AiSuggestionDraft.decodeMetadataJson(left),
      ...AiSuggestionDraft.decodeMetadataJson(right),
    };
    if (merged.isEmpty) {
      return null;
    }
    return jsonEncode(merged);
  }

  SuggestionStrength _pickStrongerStrength(
    SuggestionStrength left,
    SuggestionStrength right,
  ) {
    return _strengthRank(right) < _strengthRank(left) ? right : left;
  }

  int _strengthRank(SuggestionStrength strength) {
    switch (strength) {
      case SuggestionStrength.explicit:
        return 0;
      case SuggestionStrength.soft:
        return 1;
    }
  }

  SuggestionSurfaceState _pickStrongerSurfaceState(
    SuggestionSurfaceState left,
    SuggestionSurfaceState right,
  ) {
    return _surfaceStateRank(right) < _surfaceStateRank(left) ? right : left;
  }

  int _surfaceStateRank(SuggestionSurfaceState state) {
    switch (state) {
      case SuggestionSurfaceState.inbox:
        return 0;
      case SuggestionSurfaceState.noteOnly:
        return 1;
    }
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

    return inferredPassiveCategory ?? AiCategory.personal;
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
      case AiCategory.task:
      case AiCategory.event:
      case AiCategory.routine:
        return true;
    }
  }

  String _labelTitleForCategory(AiCategory category) {
    return localizedAiCategoryLabel(
      category,
      languageCode: currentLanguageCodeResolver(),
    );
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
      final normalizedEventSchedule = _normalizeEventSchedule(
        suggestion: suggestion,
        dueAt: dueAt,
        startAt: startAt,
        endAt: endAt,
        sourceReference: sourceReference,
        fallbackSource: fallbackSource,
      );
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
        dueAt: normalizedEventSchedule.dueAt,
        startAt: normalizedEventSchedule.startAt,
        endAt: normalizedEventSchedule.endAt,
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
          allDay: normalizedEventSchedule.allDay,
        ),
        strength: suggestion.strength,
        surfaceState: suggestion.surfaceState,
      );
    }).toList(growable: false);
  }

  _NormalizedEventSchedule _normalizeEventSchedule({
    required AiSuggestionDraft suggestion,
    required DateTime? dueAt,
    required DateTime? startAt,
    required DateTime? endAt,
    required String sourceReference,
    required String fallbackSource,
  }) {
    final metadata =
        AiSuggestionDraft.decodeMetadataJson(suggestion.metadataJson);
    final explicitAllDay =
        AiSuggestionDraft.parseAllDay(metadata['all_day']) ?? false;
    if (suggestion.kind != AiSuggestionKind.event) {
      return _NormalizedEventSchedule(
        dueAt: dueAt,
        startAt: startAt,
        endAt: endAt,
        allDay: explicitAllDay,
      );
    }
    if (dueAt != null || startAt != null || endAt != null || explicitAllDay) {
      return _NormalizedEventSchedule(
        dueAt: dueAt,
        startAt: startAt,
        endAt: endAt,
        allDay: explicitAllDay,
      );
    }

    final resolvedPayload = EventHandoffPayloadBuilder.build(
      title: suggestion.title,
      suggestionDetails: suggestion.details,
      extractedText: suggestion.extractedText,
      startAt: startAt,
      dueAt: dueAt,
      endAt: endAt,
      sourceNoteRefinedText: fallbackSource,
      sourceNoteOriginalText: sourceReference,
    );
    if (resolvedPayload.startAt == null) {
      return const _NormalizedEventSchedule();
    }
    if (resolvedPayload.isAllDay) {
      return _NormalizedEventSchedule(
        dueAt: resolvedPayload.startAt,
        endAt: resolvedPayload.endAt,
        allDay: true,
      );
    }
    return _NormalizedEventSchedule(
      dueAt: dueAt ?? resolvedPayload.startAt,
      startAt: resolvedPayload.startAt,
      endAt: resolvedPayload.endAt,
    );
  }

  List<AiSuggestionDraft> _validateSuggestionsStrictly({
    required List<AiSuggestionDraft> suggestions,
    required HybridSafeAnalysis analysis,
    required Set<AiSuggestionKind> allowedKindsOverride,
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
      if (!allowedKindsOverride.contains(suggestion.kind)) {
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
          return _eventHasStructuredSchedule(suggestion);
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

  bool _eventHasStructuredSchedule(AiSuggestionDraft suggestion) {
    return suggestion.startAt != null ||
        suggestion.endAt != null ||
        suggestion.dueAt != null ||
        suggestion.isAllDay;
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
          dueDay.isBefore(today.shiftCalendarDays(7))) {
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
      'stage': diagnosticAiStage(result.stage),
      'stageChars': result.stage.length,
      'isSuccess': result.isSuccess,
      'hasError': result.error != null,
      'errorChars': result.error?.length,
      'refinedTitleChars': result.refinedTitle?.length,
      'refinedTextChars': result.refinedText?.length,
      'suggestedColorIndex': result.suggestedColorIndex,
      'primaryKind': result.primaryKind?.value,
      'primaryCategory': result.primaryCategory?.value,
      'confidence': result.confidence,
      'commandIntent': result.commandIntent.value,
      'warningCount': result.warnings.length,
      'warningChars': result.warnings
          .map((warning) => warning.length)
          .toList(growable: false),
      'noteIntentClass': result.noteIntentClass?.value,
      'decisionReasonChars': result.decisionReason?.length,
      'rawResponseChars': result.rawResponse?.length,
      'recoveredFromPartialResponse': result.recoveredFromPartialResponse,
      'hasActions': result.hasActions,
      'actionClauseCount': result.actionClauses.length,
      // Clauses and free-form model explanations can echo private note text.
      // Diagnostics retain structural evidence; persisted user results stay intact.
      'actionClauses': result.actionClauses
          .map((item) => <String, Object?>{
                'kindHint': item.kindHint?.value,
                'sourceTextChars': item.sourceText.length,
                'dateTimeTextChars': item.dateTimeText?.length,
                'locationTextChars': item.locationText?.length,
                'repeatTextChars': item.repeatText?.length,
                'confidence': item.confidence,
              })
          .toList(growable: false),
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
      'suggestedDestinationChars': suggestion.suggestedDestination?.length,
      'hasDueAt': suggestion.dueAt != null,
      'hasStartAt': suggestion.startAt != null,
      'hasEndAt': suggestion.endAt != null,
      'allDay': suggestion.isAllDay,
      'repeatPatternChars': suggestion.repeatPattern?.length,
      'repeatDayCount': suggestion.repeatDays.length,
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
  String? _postFailureRuntimeReleaseReason;
  String? _postFailureRuntimeReleaseStage;
  bool _requeueAfterCompletion = false;
  String stage = 'queued';
  int attempt = 0;
  DateTime? startedAt;
  DateTime updatedAt;

  Future<void> get done => _completer.future;
  String? get requeueReason => _requeueReason;
  bool get shouldRequeueAfterCompletion => _requeueAfterCompletion;
  String? get postFailureRuntimeReleaseReason =>
      _postFailureRuntimeReleaseReason;
  String? get postFailureRuntimeReleaseStage => _postFailureRuntimeReleaseStage;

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

  void requestPostFailureRuntimeRelease({
    required String reason,
    required String stage,
  }) {
    _postFailureRuntimeReleaseReason = reason;
    _postFailureRuntimeReleaseStage = stage;
    updatedAt = DateTime.now();
  }

  void resetForRequeue() {
    _requeueAfterCompletion = false;
    _requeueReason = null;
    _postFailureRuntimeReleaseReason = null;
    _postFailureRuntimeReleaseStage = null;
    stage = 'queued';
    attempt = 0;
    startedAt = null;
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

class _NormalizedEventSchedule {
  final DateTime? dueAt;
  final DateTime? startAt;
  final DateTime? endAt;
  final bool allDay;

  const _NormalizedEventSchedule({
    this.dueAt,
    this.startAt,
    this.endAt,
    this.allDay = false,
  });
}
