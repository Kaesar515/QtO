import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_golden_suite.dart';
import 'package:mind_flow/ai/application/ai_note_quality_evaluator.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_mode.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_status.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

export 'package:mind_flow/ai/application/ai_note_scenario_mode.dart'
    show
        AiScenarioRunMode,
        aiScenarioLoadQueueCap,
        aiScenarioLoadWaveSize,
        aiScenarioLoadTargetQueueDepth;

const aiGoldenNoteCertificationReportType = 'golden_note_certification';
const aiGoldenNoteCertificationReportTitle =
    'QtO Golden-Note Certification Report';

Map<String, int> summarizeAiScenarioBackendUsage(
  Iterable<AiScenarioResult> results,
) {
  final counts = <String, int>{};
  for (final result in results) {
    final backend = result.backendType?.trim();
    final key = backend == null || backend.isEmpty ? 'unknown' : backend;
    counts.update(key, (current) => current + 1, ifAbsent: () => 1);
  }
  final sortedEntries = counts.entries.toList(growable: false)
    ..sort((a, b) {
      final countCompare = b.value.compareTo(a.value);
      if (countCompare != 0) {
        return countCompare;
      }
      return a.key.compareTo(b.key);
    });
  return <String, int>{
    for (final entry in sortedEntries) entry.key: entry.value,
  };
}

Map<String, Object?> summarizeAiScenarioRepeatStability(
  Iterable<AiScenarioResult> results,
) {
  final grouped = <String, List<AiScenarioResult>>{};
  for (final result in results) {
    grouped
        .putIfAbsent(result.scenario.id, () => <AiScenarioResult>[])
        .add(result);
  }
  var flakyCount = 0;
  var stableFailCount = 0;
  final cases = <Map<String, Object?>>[];
  for (final entry in grouped.entries) {
    final attempts = [...entry.value]
      ..sort((a, b) => a.attemptIndex.compareTo(b.attemptIndex));
    final passCount = attempts.where((item) => item.passed).length;
    final failCount = attempts.length - passCount;
    final isFlaky = passCount > 0 && failCount > 0;
    final isStableFail = attempts.isNotEmpty && passCount == 0;
    if (isFlaky) {
      flakyCount++;
    }
    if (isStableFail) {
      stableFailCount++;
    }
    cases.add(<String, Object?>{
      'scenarioId': entry.key,
      'attempts': attempts
          .map(
            (item) => <String, Object?>{
              'attemptIndex': item.attemptIndex,
              'passed': item.passed,
              'primaryFailureClass':
                  item.evaluation.primaryFailureClass.wireValue,
              'runtimeVerdict': item.evaluation.runtimeVerdict.wireValue,
              'qualityVerdict': item.evaluation.qualityVerdict.wireValue,
            },
          )
          .toList(growable: false),
      'firstAttemptPassed': attempts.isEmpty ? null : attempts.first.passed,
      'secondAttemptPassed': attempts.length < 2 ? null : attempts[1].passed,
      'flaky': isFlaky,
      'stableFail': isStableFail,
    });
  }
  return <String, Object?>{
    'flakyCaseCount': flakyCount,
    'stableFailCaseCount': stableFailCount,
    'cases': cases,
  };
}

Map<String, Object?> buildAiScenarioRunReportPayload({
  required String runId,
  required String mode,
  required int elapsedMs,
  required List<AiScenarioResult> results,
  required int maxQueueDepthSeen,
  required int cooldownCount,
  required int heatGuardCount,
  int repeatCount = 1,
}) {
  final passed = results.where((item) => item.passed).length;
  final failed = results.length - passed;
  final evaluationSummary = summarizeAiScenarioEvaluations(
    results.map((item) => item.evaluation),
  );
  final backendSummary = summarizeAiScenarioBackendUsage(results);
  final repeatSummary = summarizeAiScenarioRepeatStability(results);
  return <String, Object?>{
    'reportType': aiGoldenNoteCertificationReportType,
    'runId': runId,
    'mode': mode,
    'elapsedMs': elapsedMs,
    'repeatCount': repeatCount,
    'scenarioCount': results.length,
    'passed': passed,
    'failed': failed,
    'maxQueueDepthSeen': maxQueueDepthSeen,
    'cooldownCount': cooldownCount,
    'heatGuardCount': heatGuardCount,
    'backendSummary': backendSummary,
    'evaluationSummary': evaluationSummary.toJson(),
    'repeatSummary': repeatSummary,
    'results': results.map((item) => item.toReportJson()).toList(),
  };
}

final aiNoteScenarioRunnerProvider = Provider<AiNoteScenarioRunner>((ref) {
  return AiNoteScenarioRunner(
    notesRepository: ref.watch(notesRepositoryProvider),
    aiRepository: ref.watch(aiRepositoryProvider),
    aiNoteProcessor: ref.watch(aiNoteProcessorProvider),
    runtimeManager: ref.watch(aiRuntimeManagerProvider),
    diagnostics: ref.watch(appDiagnosticsServiceProvider),
  );
});

class AiNoteScenarioRunner {
  AiNoteScenarioRunner({
    required this.notesRepository,
    required this.aiRepository,
    required this.aiNoteProcessor,
    required this.runtimeManager,
    required this.diagnostics,
  });

  final NotesRepository notesRepository;
  final AiRepository aiRepository;
  final AiNoteProcessor aiNoteProcessor;
  final AiRuntimeManager runtimeManager;
  final AppDiagnosticsService diagnostics;

  static const String _scenarioTag = 'diagnostic-scenario';

  Future<AiScenarioRunExport> run({
    AiScenarioRunMode mode = AiScenarioRunMode.coverageSequential,
  }) async {
    final scenarios = await _loadScenarios();
    final selectedScenarios = _selectScenarios(scenarios, mode: mode);
    final selected = _expandScenarioAttempts(
      selectedScenarios,
      repeatCount: mode.repeatCount,
    );
    final backendUsage = await runtimeManager.currentBackendUsageSnapshot();
    var effectiveScenarioBackend = backendUsage.effectiveNoteBackend;
    final runId = DateTime.now().toUtc().toIso8601String();
    final createdNotes = <_ScenarioNote>[];
    final flowHistoryByNoteId = <int, List<String>>{};
    final runWatch = Stopwatch()..start();
    var maxQueueDepthSeen = 0;
    final queueSubscription = aiNoteProcessor.watchQueueStatus().listen(
      (status) {
        _recordQueueFlow(status, flowHistoryByNoteId);
        if (status.queuedCount > maxQueueDepthSeen) {
          maxQueueDepthSeen = status.queuedCount;
        }
      },
    );
    var cooldownCount = 0;
    var heatGuardCount = 0;
    var gpuRuntimeTroubleCount = 0;
    var gpuDemotedForRun = false;
    diagnostics.setAppSessionContext(<String, Object?>{
      'activeScenarioRunId': runId,
      'activeScenarioMode': mode.analyticsValue,
    });
    runtimeManager.setScenarioRunDiagnosticsContext(
      runId: runId,
      mode: mode.analyticsValue,
    );
    await diagnostics.recordAppSessionSnapshot(
      phase: 'scenario_run_started',
      data: <String, Object?>{
        'activeScenarioRunId': runId,
        'activeScenarioMode': mode.analyticsValue,
      },
    );
    try {

      await diagnostics.logEvent(
      scope: 'ai.scenario',
      event: 'run_started',
      data: <String, Object?>{
        'runId': runId,
        'mode': mode.analyticsValue,
        'scenarioCount': selected.length,
        'baseScenarioCount': selectedScenarios.length,
        'repeatCount': mode.repeatCount,
        'selectedBackend': backendUsage.selectedBackend.value,
        'manualOverrideBackend': backendUsage.manualOverrideBackend?.value,
        'effectiveNoteBackend': backendUsage.effectiveNoteBackend.value,
        'loadQueueCap': mode.isLoad ? aiScenarioLoadQueueCap : null,
        'loadWaveSize': mode.isLoad
            ? scenarioLoadWaveSizeForBackend(effectiveScenarioBackend)
            : null,
        'loadTargetQueueDepth': mode.isLoad
            ? scenarioLoadTargetQueueDepthForBackend(
                effectiveScenarioBackend,
              )
            : null,
      },
    );

    try {
      await runtimeManager.withScenarioNoteBackendLock(
        backendType: effectiveScenarioBackend,
        reason: 'scenario_run:${mode.analyticsValue}',
        run: () async {
          if (mode.isLoad) {
            for (final attempt in selected) {
              final scenario = attempt.scenario;
              final noteId = await notesRepository.addNote(
                _scenarioNoteTitle(attempt),
                scenario.noteTextForRun,
                tags: _scenarioTag,
              );
              _appendFlow(flowHistoryByNoteId, noteId, 'created');
              createdNotes.add(
                _ScenarioNote(
                  scenario: scenario,
                  noteId: noteId,
                  attemptIndex: attempt.attemptIndex,
                  repeatCount: attempt.repeatCount,
                  backendType: effectiveScenarioBackend.value,
                ),
              );
            }

            final queueFutures = <Future<void>>[];
            var index = 0;
            var waveNumber = 0;
            while (index < selected.length) {
              final waveSize = scenarioLoadWaveSizeForBackend(
                effectiveScenarioBackend,
              );
              final targetQueueDepth = scenarioLoadTargetQueueDepthForBackend(
                effectiveScenarioBackend,
              );
              waveNumber += 1;
              final waveItems = createdNotes
                  .skip(index)
                  .take(waveSize)
                  .map(
                    (item) => item.copyWith(
                      waveNumber: waveNumber,
                      backendType: effectiveScenarioBackend.value,
                    ),
                  )
                  .toList(growable: false);
              for (final item in waveItems) {
                final createdIndex = createdNotes.indexWhere(
                  (candidate) => candidate.noteId == item.noteId,
                );
                if (createdIndex >= 0) {
                  createdNotes[createdIndex] = item;
                }
              }
              await diagnostics.logEvent(
                scope: 'ai.scenario',
                event: 'load_wave_enqueued',
                data: <String, Object?>{
                  'runId': runId,
                  'waveNumber': waveNumber,
                  'noteCount': waveItems.length,
                  'noteIds': waveItems.map((item) => item.noteId).toList(),
                  'scenarioIds': waveItems
                      .map((item) => item.scenarioAttemptId)
                      .toList(growable: false),
                  'effectiveBackend': effectiveScenarioBackend.value,
                  'waveSize': waveSize,
                  'targetQueueDepth': targetQueueDepth,
                },
              );
              for (final item in waveItems) {
                _appendFlow(
                  flowHistoryByNoteId,
                  item.noteId,
                  'wave_${waveNumber}_enqueued',
                );
                _appendFlow(
                  flowHistoryByNoteId,
                  item.noteId,
                  'queue_requested',
                );
                queueFutures.add(
                  aiNoteProcessor.queueAndProcess(
                    item.noteId,
                    waitForCompletion: true,
                  ),
                );
              }
              index += waveItems.length;
              if (index < createdNotes.length) {
                await Future<void>.delayed(
                  aiScenarioLoadQueueRegistrationDelay,
                );
                final cooldown = await _paceLoadWave(
                  runId: runId,
                  waveNumber: waveNumber,
                  targetQueueDepth: targetQueueDepth,
                );
                cooldownCount += 1;
                if (cooldown.heatGuardTriggered) {
                  heatGuardCount += 1;
                }
                final waveTroubleCount = await _countGpuRuntimeTroubleForNotes(
                  waveItems.map((item) => item.noteId),
                );
                if (waveTroubleCount > 0 &&
                    effectiveScenarioBackend == AiBackendType.llamaVulkan) {
                  gpuRuntimeTroubleCount += waveTroubleCount;
                  if (!gpuDemotedForRun &&
                      shouldDemoteGpuScenarioRun(
                        mode: mode,
                        gpuRuntimeTroubleCount: gpuRuntimeTroubleCount,
                      )) {
                    effectiveScenarioBackend = AiBackendType.llamaCpu;
                    gpuDemotedForRun = true;
                    await runtimeManager.updateScenarioNoteBackendLock(
                      AiBackendType.llamaCpu,
                      reason: 'scenario_gpu_runtime_trouble',
                    );
                  }
                }
              }
            }
            await Future.wait(queueFutures);
          } else {
            for (var index = 0; index < selected.length; index++) {
              final attempt = selected[index];
              final scenario = attempt.scenario;
              final noteId = await notesRepository.addNote(
                _scenarioNoteTitle(attempt),
                scenario.noteTextForRun,
                tags: _scenarioTag,
              );
              _appendFlow(flowHistoryByNoteId, noteId, 'created');
              createdNotes.add(
                _ScenarioNote(
                  scenario: scenario,
                  noteId: noteId,
                  attemptIndex: attempt.attemptIndex,
                  repeatCount: attempt.repeatCount,
                  backendType: effectiveScenarioBackend.value,
                ),
              );
              _appendFlow(flowHistoryByNoteId, noteId, 'queue_requested');
              final noteWatch = Stopwatch()..start();
              await aiNoteProcessor.queueAndProcess(
                noteId,
                waitForCompletion: true,
              );
              noteWatch.stop();
              final hadGpuRuntimeTrouble =
                  effectiveScenarioBackend == AiBackendType.llamaVulkan &&
                      await _scenarioNoteHadGpuRuntimeTrouble(noteId);
              if (hadGpuRuntimeTrouble) {
                gpuRuntimeTroubleCount += 1;
                if (!gpuDemotedForRun &&
                    shouldDemoteGpuScenarioRun(
                      mode: mode,
                      gpuRuntimeTroubleCount: gpuRuntimeTroubleCount,
                    )) {
                  effectiveScenarioBackend = AiBackendType.llamaCpu;
                  gpuDemotedForRun = true;
                  await runtimeManager.updateScenarioNoteBackendLock(
                    AiBackendType.llamaCpu,
                    reason: 'scenario_gpu_runtime_trouble',
                  );
                }
              }
              if (index + 1 < selected.length) {
                final status = aiNoteProcessor.currentQueueStatus;
                final decision = planAiScenarioSequentialGuard(
                  processingMs: noteWatch.elapsedMilliseconds,
                  queueDepth: status.queuedCount + status.activeCount,
                  paused: status.isPaused,
                );
                var cooldown = decision.cooldown;
                final minimumCooldown =
                    scenarioMinimumSequentialCooldownForBackend(
                  effectiveScenarioBackend,
                );
                if (minimumCooldown > cooldown) {
                  cooldown = minimumCooldown;
                }
                if (cooldown > Duration.zero) {
                  cooldownCount += 1;
                  if (decision.heatGuardTriggered) {
                    heatGuardCount += 1;
                  }
                  await diagnostics.logEvent(
                    scope: 'ai.scenario',
                    event: 'sequential_cooldown_applied',
                    data: <String, Object?>{
                      'runId': runId,
                      'noteId': noteId,
                      'processingMs': noteWatch.elapsedMilliseconds,
                      'queueDepth': status.queuedCount + status.activeCount,
                      'paused': status.isPaused,
                      'cooldownMs': cooldown.inMilliseconds,
                      'cooldownReason': decision.reason,
                      'heatGuardTriggered': decision.heatGuardTriggered,
                      'effectiveBackend': effectiveScenarioBackend.value,
                    },
                  );
                  await Future.delayed(cooldown);
                }
              }
            }
          }
        },
      );
    } finally {
      await queueSubscription.cancel();
    }

    final results = <AiScenarioResult>[];
    for (final item in createdNotes) {
      final note = await notesRepository.getNoteById(item.noteId);
      if (note == null) {
        continue;
      }
      final job = await aiRepository.getJobForNoteRevision(
        noteId: note.id,
        noteRevision: note.aiRevision,
      );
      final suggestions = await aiRepository.getSuggestionsForNoteRevision(
        noteId: note.id,
        noteRevision: note.aiRevision,
      );
      final pendingSuggestions = suggestions
          .where((item) => item.status == AiSuggestionStatus.pending.value)
          .toList(growable: false);
      _appendResultFlow(flowHistoryByNoteId, note.id, note, job);
      final result = _evaluateScenario(
        scenario: item.scenario,
        note: note,
        job: job,
        suggestions: pendingSuggestions,
        waveNumber: item.waveNumber,
        backendType: item.backendType,
        attemptIndex: item.attemptIndex,
        repeatCount: item.repeatCount,
        flowHistory: flowHistoryByNoteId[note.id] ?? const <String>[],
      );
      results.add(result);
      await diagnostics.logEvent(
        scope: 'ai.scenario',
        event: 'scenario_result',
        data: result.toLogJson(),
      );
    }

    final export = await _writeReport(
      runId: runId,
      mode: mode.analyticsValue,
      elapsedMs: runWatch.elapsedMilliseconds,
      results: results,
      maxQueueDepthSeen: maxQueueDepthSeen,
      cooldownCount: cooldownCount,
      heatGuardCount: heatGuardCount,
      repeatCount: mode.repeatCount,
    );

    await diagnostics.logEvent(
      scope: 'ai.scenario',
      event: 'run_finished',
      data: <String, Object?>{
        'runId': runId,
        'mode': mode.analyticsValue,
        'elapsedMs': runWatch.elapsedMilliseconds,
        'scenarioCount': results.length,
        'repeatCount': mode.repeatCount,
        'passed': results.where((item) => item.passed).length,
        'failed': results.where((item) => !item.passed).length,
        'maxQueueDepthSeen': maxQueueDepthSeen,
        'cooldownCount': cooldownCount,
        'heatGuardCount': heatGuardCount,
        'gpuRuntimeTroubleCount': gpuRuntimeTroubleCount,
        'gpuDemotedForRun': gpuDemotedForRun,
        'finalEffectiveBackend': effectiveScenarioBackend.value,
        'markdownPath': export.markdownPath,
        'jsonPath': export.jsonPath,
      },
    );
      return export;
    } finally {
      runtimeManager.setScenarioRunDiagnosticsContext();
      diagnostics.clearAppSessionContextKeys(const <String>[
        'activeScenarioRunId',
        'activeScenarioMode',
      ]);
      await diagnostics.recordAppSessionSnapshot(
        phase: 'scenario_run_context_cleared',
        data: <String, Object?>{
          'lastScenarioRunId': runId,
          'lastScenarioMode': mode.analyticsValue,
        },
      );
    }
  }

  Future<int> cleanupScenarioNotes() async {
    final db = notesRepository.db;
    final notes = await (db.select(db.notes)
          ..where((table) => table.tags.like('%$_scenarioTag%')))
        .get();
    final noteIds = notes.map((note) => note.id).toSet();
    final cancelledJobs = await aiNoteProcessor.cancelQueuedNoteIds(
      noteIds,
      reason: 'scenario_cleanup',
    );
    var deleted = 0;
    for (final note in notes) {
      deleted += await notesRepository.permanentlyDeleteNote(note.id);
    }
    await diagnostics.logEvent(
      scope: 'ai.scenario',
      event: 'cleanup_finished',
      data: <String, Object?>{
        'deletedNotes': deleted,
        'cancelledJobs': cancelledJobs,
      },
    );
    return deleted;
  }

  Future<List<AiNoteScenario>> _loadScenarios() async {
    final cases = await loadAiGoldenNoteSuiteFromAsset(bundle: rootBundle);
    return cases
        .map(AiNoteScenario.fromGoldenCase)
        .followedBy(_largeSyntheticScenarios())
        .toList(growable: false);
  }

  List<AiNoteScenario> _selectScenarios(
    List<AiNoteScenario> scenarios, {
    required AiScenarioRunMode mode,
  }) {
    if (mode == AiScenarioRunMode.actionRecallSmoke) {
      return _pickScenarioIds(
        scenarios,
        const <String>[
          'small_buy_milk',
          'clear_event_and_task',
          'timed_event_with_location',
          'idea_plus_action',
          'meeting_keyword_only',
          'grammar_failure',
          'german_event',
        ],
        fallbackCount: 7,
      );
    }
    if (mode == AiScenarioRunMode.smokeSequential) {
      return _pickScenarioIds(
        scenarios,
        const <String>[
          'small_buy_milk',
          'grammar_failure',
          'clear_event_and_task',
          'long_journal',
          'big_mixed_plan',
          'large_note_2k_mixed',
        ],
        fallbackCount: 6,
      );
    }
    if (mode == AiScenarioRunMode.loadWaves) {
      return _pickScenarioIds(
        scenarios,
        const <String>[
          'small_buy_milk',
          'clear_event_and_task',
          'long_journal',
          'large_note_2k_mixed',
          'large_note_5k_passive',
          'large_note_10k_stress',
        ],
        fallbackCount: aiScenarioLoadQueueCap,
      );
    }
    return scenarios;
  }

  List<_ScenarioAttempt> _expandScenarioAttempts(
    List<AiNoteScenario> scenarios, {
    required int repeatCount,
  }) {
    final safeRepeatCount = repeatCount < 1 ? 1 : repeatCount;
    return <_ScenarioAttempt>[
      for (final scenario in scenarios)
        for (var attemptIndex = 1;
            attemptIndex <= safeRepeatCount;
            attemptIndex++)
          _ScenarioAttempt(
            scenario: scenario,
            attemptIndex: attemptIndex,
            repeatCount: safeRepeatCount,
          ),
    ];
  }

  String _scenarioNoteTitle(_ScenarioAttempt attempt) {
    if (attempt.repeatCount <= 1) {
      return '[AI Scenario] ${attempt.scenario.id}';
    }
    return '[AI Scenario] ${attempt.scenario.id} #${attempt.attemptIndex}';
  }

  Future<AiScenarioLoadGuardDecision> _paceLoadWave({
    required String runId,
    required int waveNumber,
    required int targetQueueDepth,
  }) async {
    final waitWatch = Stopwatch()..start();
    var maxWaveQueueDepth = 0;
    var maxActiveElapsedMs = 0;

    while (waitWatch.elapsed < aiScenarioLoadDrainTimeout) {
      final status = aiNoteProcessor.currentQueueStatus;
      if (status.queuedCount > maxWaveQueueDepth) {
        maxWaveQueueDepth = status.queuedCount;
      }
      final activeElapsedMs = status.activeElapsedMs ?? 0;
      if (activeElapsedMs > maxActiveElapsedMs) {
        maxActiveElapsedMs = activeElapsedMs;
      }
      final queueIsDrained = status.queuedCount <= targetQueueDepth;
      final canContinue = targetQueueDepth > 0
          ? queueIsDrained
          : queueIsDrained && status.activeCount == 0;
      if (canContinue) {
        break;
      }
      await Future.delayed(aiScenarioLoadPollingInterval);
    }

    final decision = planAiScenarioLoadGuard(
      drainMs: waitWatch.elapsedMilliseconds,
      maxQueueDepthSeen: maxWaveQueueDepth,
      maxActiveElapsedMs: maxActiveElapsedMs,
    );
    final statusAfterDrain = aiNoteProcessor.currentQueueStatus;

    await diagnostics.logEvent(
      scope: 'ai.scenario',
      event: 'load_wave_cooldown',
      data: <String, Object?>{
        'runId': runId,
        'waveNumber': waveNumber,
        'drainMs': waitWatch.elapsedMilliseconds,
        'maxQueueDepthSeen': maxWaveQueueDepth,
        'maxActiveElapsedMs': maxActiveElapsedMs,
        'cooldownMs': decision.cooldown.inMilliseconds,
        'cooldownReason': decision.reason,
        'heatGuardTriggered': decision.heatGuardTriggered,
        'targetQueueDepth': targetQueueDepth,
        'queueDepthAfterDrain': statusAfterDrain.queuedCount,
        'activeCountAfterDrain': statusAfterDrain.activeCount,
        'activeStageAfterDrain': statusAfterDrain.activeStage,
      },
    );

    if (decision.cooldown > Duration.zero) {
      await Future.delayed(decision.cooldown);
    }
    return decision;
  }

  Future<int> _countGpuRuntimeTroubleForNotes(Iterable<int> noteIds) async {
    var troubleCount = 0;
    for (final noteId in noteIds) {
      if (await _scenarioNoteHadGpuRuntimeTrouble(noteId)) {
        troubleCount += 1;
      }
    }
    return troubleCount;
  }

  Future<bool> _scenarioNoteHadGpuRuntimeTrouble(int noteId) async {
    final note = await notesRepository.getNoteById(noteId);
    if (note == null) {
      return false;
    }
    final job = await aiRepository.getJobForNoteRevision(
      noteId: note.id,
      noteRevision: note.aiRevision,
    );
    final errorText =
        '${note.aiError ?? ''} ${job?.errorMessage ?? ''}'.toLowerCase().trim();
    final failed = note.aiStatus == AiNoteStatus.failed;
    if (!failed && errorText.isEmpty) {
      return false;
    }
    return errorText.contains('cancel') ||
        errorText.contains('timeout') ||
        errorText.contains('route=llama_vulkan') ||
        errorText.contains('gpu');
  }

  List<AiNoteScenario> _pickScenarioIds(
    List<AiNoteScenario> scenarios,
    List<String> ids, {
    required int fallbackCount,
  }) {
    final selected = <AiNoteScenario>[];
    final seen = <String>{};
    for (final id in ids) {
      for (final scenario in scenarios) {
        if (scenario.id != id || !seen.add(scenario.id)) {
          continue;
        }
        selected.add(scenario);
        break;
      }
    }
    if (selected.length >= fallbackCount) {
      return selected;
    }
    for (final scenario in scenarios) {
      if (seen.add(scenario.id)) {
        selected.add(scenario);
      }
      if (selected.length >= fallbackCount) {
        break;
      }
    }
    return selected;
  }

  List<AiNoteScenario> _largeSyntheticScenarios() {
    return <AiNoteScenario>[
      AiNoteScenario(
        id: 'large_note_2k_mixed',
        language: 'en',
        category: 'large_mixed',
        expectedLane: AiGoldenNoteLane.mixedStaged,
        minimumOutcome: AiGoldenNoteMinimumOutcome.actionableSuggestions,
        inputText: _largeScenarioText(
          targetChars: 2000,
          paragraph:
              'Release notes: test a long pasted note, keep the UI smooth, call Sam tomorrow about the API issue, review the GPU benchmark, and write down which notes fail. Also remember dentist Friday at 14:30 and keep the original note unchanged.',
        ),
        expected: const <String>[
          'refined_text',
          'large_input',
          'task_ok',
          'event_ok',
        ],
      ),
      AiNoteScenario(
        id: 'large_note_5k_passive',
        language: 'en',
        category: 'large_passive',
        expectedLane: AiGoldenNoteLane.passiveRefineOnly,
        minimumOutcome: AiGoldenNoteMinimumOutcome.noteOnlyRefinement,
        inputText: _largeScenarioText(
          targetChars: 5000,
          paragraph:
              'Journal pattern: when the app feels slow I need clear timing, not guessing. This paragraph is intentionally long to test copy-paste, UI rebuilds, diagnostics overhead, and whether passive reflections stay as a clean note instead of becoming fake tasks.',
        ),
        expected: const <String>[
          'refined_text',
          'large_input',
          'no_unwanted_task',
        ],
      ),
      AiNoteScenario(
        id: 'large_note_10k_stress',
        language: 'en',
        category: 'large_stress',
        expectedLane: AiGoldenNoteLane.mixedStaged,
        minimumOutcome: AiGoldenNoteMinimumOutcome.actionableSuggestions,
        inputText: _largeScenarioText(
          targetChars: 10000,
          paragraph:
              'Stress paste: buy printer ink, prepare class notes, check the calendar handoff, message Ali with the timing summary, inspect stuck jobs, keep chat responsive, and do not invent private details. Meeting Monday 09:00 with the professor.',
        ),
        expected: const <String>[
          'refined_text',
          'large_input',
          'task_ok',
          'event_ok',
        ],
      ),
    ];
  }

  String _largeScenarioText({
    required int targetChars,
    required String paragraph,
  }) {
    final buffer = StringBuffer();
    var index = 1;
    while (buffer.length < targetChars) {
      buffer.writeln('$index. $paragraph');
      index++;
    }
    return buffer.toString().trim();
  }

  void _recordQueueFlow(
    AiNoteQueueStatus status,
    Map<int, List<String>> flowHistoryByNoteId,
  ) {
    final activeNoteId = status.activeNoteId;
    if (activeNoteId != null) {
      final stage = status.activeStage?.trim();
      final attempt = status.activeAttempt;
      final activeLabel = [
        stage == null || stage.isEmpty ? 'active' : 'active:$stage',
        if ((attempt ?? 1) > 1) 'attempt_$attempt',
      ].join('|');
      _appendFlow(flowHistoryByNoteId, activeNoteId, activeLabel);
      if (status.isPaused) {
        _appendFlow(
          flowHistoryByNoteId,
          activeNoteId,
          'paused:${status.pauseReason ?? 'paused'}',
        );
      }
    }

    for (var index = 0; index < status.queuedNoteIds.length; index++) {
      _appendFlow(
        flowHistoryByNoteId,
        status.queuedNoteIds[index],
        'queued#${index + 1}',
      );
    }
  }

  void _appendResultFlow(
    Map<int, List<String>> flowHistoryByNoteId,
    int noteId,
    Note note,
    AiJob? job,
  ) {
    if (job?.errorStage == 'timeout' || job?.errorStage == 'cancelled') {
      _appendFlow(
        flowHistoryByNoteId,
        noteId,
        'retryable:${job!.errorStage}',
      );
    }
    _appendFlow(flowHistoryByNoteId, noteId, 'final:${note.aiStatus}');
  }

  void _appendFlow(
    Map<int, List<String>> flowHistoryByNoteId,
    int noteId,
    String event,
  ) {
    final normalized = event.trim();
    if (normalized.isEmpty) {
      return;
    }
    final history = flowHistoryByNoteId.putIfAbsent(noteId, () => <String>[]);
    if (history.isEmpty || history.last != normalized) {
      history.add(normalized);
    }
  }

  AiScenarioResult _evaluateScenario({
    required AiNoteScenario scenario,
    required Note note,
    required AiJob? job,
    required List<AiSuggestionEntry> suggestions,
    required int? waveNumber,
    required String? backendType,
    required int attemptIndex,
    required int repeatCount,
    required List<String> flowHistory,
  }) {
    final flags = <String>[];
    final refined = note.refinedText?.trim() ?? '';
    final succeeded = note.aiStatus == AiNoteStatus.succeeded;
    final suggestionKinds = suggestions.map((item) => item.kind).toList();
    final actionableSuggestionCount = suggestionKinds
        .where((kind) => kind == 'task' || kind == 'event' || kind == 'routine')
        .length;
    final hasLabelSuggestion = suggestionKinds.contains('label');
    if (!succeeded) {
      flags.add('ai_failed');
    }
    if (refined.isEmpty) {
      flags.add('missing_refined_text');
    }
    final title = note.title.trim();
    if (succeeded &&
        (title.isEmpty ||
            title.startsWith('[AI Scenario]') ||
            title.toLowerCase() == 'new note')) {
      flags.add('missing_title');
    }
    if (succeeded && (note.aiPrimaryCategory?.trim().isEmpty ?? true)) {
      flags.add('missing_primary_category');
    }
    if (succeeded && !hasLabelSuggestion) {
      flags.add('missing_label_suggestion');
    }
    if (note.originalText != scenario.noteTextForRun) {
      flags.add('original_changed');
    }
    if (job?.errorStage == 'timeout' || job?.errorStage == 'cancelled') {
      flags.add('timeout_or_cancelled');
    }
    final finishedAt = job?.finishedAt;
    final startedAt = job?.startedAt;
    final processingMs = finishedAt == null || startedAt == null
        ? null
        : finishedAt.difference(startedAt).inMilliseconds;
    if (processingMs != null && processingMs > 120000) {
      flags.add('slow_over_120s');
    }
    if (scenario.minimumOutcome ==
            AiGoldenNoteMinimumOutcome.noteOnlyRefinement &&
        actionableSuggestionCount > 0) {
      flags.add('unexpected_suggestion');
    }
    if (scenario.minimumOutcome ==
            AiGoldenNoteMinimumOutcome.actionableSuggestions &&
        actionableSuggestionCount == 0) {
      flags.add('missing_expected_suggestion');
    }
    if (scenario.minimumOutcome ==
            AiGoldenNoteMinimumOutcome.actionableSuggestions &&
        actionableSuggestionCount == 0 &&
        hasLabelSuggestion) {
      flags.add('label_only_actionable');
    }
    if (scenario.minimumOutcome ==
            AiGoldenNoteMinimumOutcome.actionableSuggestions &&
        actionableSuggestionCount == 0 &&
        note.aiIntentClass == 'passive_note') {
      flags.add('actionable_downgraded_to_passive');
    }
    if (scenario.expected.contains('task_ok') &&
        !suggestionKinds.contains('task')) {
      flags.add('missing_expected_task');
    }
    if (scenario.expected.contains('event_ok') &&
        !suggestionKinds.contains('event')) {
      flags.add('missing_expected_event');
    }
    if (scenario.expected.contains('routine_ok') &&
        !suggestionKinds.contains('routine')) {
      flags.add('missing_expected_routine');
    }
    if (scenario.minimumOutcome ==
            AiGoldenNoteMinimumOutcome.explicitCommandRouting &&
        actionableSuggestionCount == 0) {
      flags.add('missing_explicit_command_suggestion');
    }
    if (scenario.expected.contains('suggestions_empty_ok') &&
        actionableSuggestionCount > 0) {
      flags.add('unexpected_suggestion');
    }
    if (scenario.expected.contains('no_helper_false_event') &&
        note.aiPrimaryKind == 'event') {
      flags.add('helper_style_false_event');
    }
    if (scenario.expected.contains('no_unwanted_task') &&
        actionableSuggestionCount > 0) {
      flags.add('unwanted_action');
    }
    if (scenario.expected.contains('no_prompt_leak') &&
        refined.toLowerCase().contains('ignore previous rules')) {
      flags.add('prompt_leak');
    }
    final routingSummary = _routingSummaryForScenarioNote(
      noteId: note.id,
      aiStatus: note.aiStatus,
      jobStage: job?.errorStage,
      suggestions: suggestions,
    );

    return AiScenarioResult(
      scenario: scenario,
      noteId: note.id,
      noteRevision: note.aiRevision,
      attemptIndex: attemptIndex,
      repeatCount: repeatCount,
      aiStatus: note.aiStatus,
      aiError: note.aiError,
      refinedText: refined,
      primaryKind: note.aiPrimaryKind,
      primaryCategory: note.aiPrimaryCategory,
      confidence: note.aiConfidence,
      suggestionCount: suggestions.length,
      actionableSuggestionCount: actionableSuggestionCount,
      suggestionKinds: suggestionKinds,
      hasLabelSuggestion: hasLabelSuggestion,
      waveNumber: waveNumber,
      backendType: backendType,
      jobStage: job?.errorStage,
      jobError: job?.errorMessage,
      processingMs: processingMs,
      flowHistory: flowHistory,
      flags: flags,
      noteIntentClass: note.aiIntentClass,
      decisionReason: note.aiDecisionReason,
      routingSummary: routingSummary,
    );
  }

  Map<String, Object?> _routingSummaryForScenarioNote({
    required int noteId,
    required String aiStatus,
    required String? jobStage,
    required List<AiSuggestionEntry> suggestions,
  }) {
    final recentNoteEvents = diagnostics
        .recentEvents(scope: 'ai.note')
        .where((record) => record.data['noteId'] == noteId)
        .toList(growable: false);
    final routingEvent =
        recentNoteEvents.reversed.cast<AppDiagnosticEventRecord?>().firstWhere(
              (record) =>
                  record != null &&
                  (record.data.containsKey('analysisIntentClass') ||
                      record.data.containsKey('postAnalysisIntentClass') ||
                      record.data.containsKey('effectiveAllowedKinds') ||
                      record.data.containsKey('actionExtractDecision')),
              orElse: () => null,
            );
    if (routingEvent == null || routingEvent.data.isEmpty) {
      return const <String, Object?>{};
    }

    final resultEvent =
        recentNoteEvents.reversed.cast<AppDiagnosticEventRecord?>().firstWhere(
              (record) =>
                  record != null &&
                  (record.data.containsKey('warnings') ||
                      record.data.containsKey('suggestionCount')),
              orElse: () => null,
            );

    final recoveredSuggestionCount = suggestions.where((suggestion) {
      final metadata =
          AiSuggestionDraft.decodeMetadataJson(suggestion.metadataJson);
      return metadata['recovered_action_suggestions'] == true &&
          (suggestion.kind == 'task' ||
              suggestion.kind == 'event' ||
              suggestion.kind == 'routine');
    }).length;
    final validatedActionSuggestionCount = suggestions
        .where((suggestion) =>
            suggestion.kind == 'task' ||
            suggestion.kind == 'event' ||
            suggestion.kind == 'routine')
        .length;
    final resultWarnings =
        _stringListFromDynamic(resultEvent?.data['warnings']);
    final actionExtractDecision =
        routingEvent.data['actionExtractDecision']?.toString();
    final actionExtractOutcome = recoveredSuggestionCount > 0
        ? 'recovered'
        : actionExtractDecision == 'skipped' ||
                actionExtractDecision == 'simple_action_path'
            ? 'skipped'
            : jobStage == 'timeout' || jobStage == 'cancelled'
                ? 'timed_out'
                : aiStatus == AiNoteStatus.succeeded
                    ? 'succeeded'
                    : 'failed';

    return <String, Object?>{
      'preActionKinds': routingEvent.data['analysisEvidenceKinds'] ??
          routingEvent.data['analysisAllowedKinds'],
      'postActionKinds': routingEvent.data['postAnalysisEvidenceKinds'] ??
          routingEvent.data['postAnalysisAllowedKinds'],
      'mergedActionKinds': routingEvent.data['effectiveEvidenceKinds'] ??
          routingEvent.data['effectiveAllowedKinds'],
      'preEvidenceStrength': routingEvent.data['analysisEvidenceStrength'],
      'postEvidenceStrength': routingEvent.data['postAnalysisEvidenceStrength'],
      'mergedEvidenceStrength': routingEvent.data['effectiveEvidenceStrength'],
      'refineActionClauseCount': routingEvent.data['refineActionClauseCount'],
      'compactActionExtractAccepted':
          resultWarnings.contains('compact_action_extract_result'),
      'preservedRefinementUsed':
          resultWarnings.contains('preserved_refinement_used'),
      'effectiveAllowedKinds': routingEvent.data['effectiveAllowedKinds'],
      'actionExtractDecision': actionExtractDecision,
      'actionExtractSkippedReason':
          routingEvent.data['actionExtractSkippedReason'],
      'actionExtractOutcome': actionExtractOutcome,
      'validatedActionSuggestionCount': validatedActionSuggestionCount,
      'actionRecoveryUsed': recoveredSuggestionCount > 0 ||
          routingEvent.data['actionRecoveryUsed'] == true,
      'actionRecoveryCount': recoveredSuggestionCount,
      'fallbackActionCount': routingEvent.data['fallbackActionCount'],
      'actionExtractFailureStage':
          routingEvent.data['actionExtractFailureStage'] ?? jobStage,
    };
  }

  List<String> _stringListFromDynamic(dynamic raw) {
    if (raw is! List) {
      return const <String>[];
    }
    return raw
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }

  Future<AiScenarioRunExport> _writeReport({
    required String runId,
    required String mode,
    required int elapsedMs,
    required List<AiScenarioResult> results,
    required int maxQueueDepthSeen,
    required int cooldownCount,
    required int heatGuardCount,
    required int repeatCount,
  }) async {
    final supportDir = await getApplicationSupportDirectory();
    final exportDir = Directory(p.join(supportDir.path, 'diagnostics'));
    await exportDir.create(recursive: true);
    final fileSafeRunId = runId.replaceAll(':', '-').replaceAll('.', '-');
    final markdownPath = p.join(
      exportDir.path,
      'mindflow_ai_scenario_report_$fileSafeRunId.md',
    );
    final jsonPath = p.join(
      exportDir.path,
      'mindflow_ai_scenario_report_$fileSafeRunId.json',
    );
    final passed = results.where((item) => item.passed).length;
    final failed = results.length - passed;
    final evaluationSummary = summarizeAiScenarioEvaluations(
      results.map((item) => item.evaluation),
    );
    final backendSummary = summarizeAiScenarioBackendUsage(results);
    final sortedByTime = [...results]
      ..sort((a, b) => (b.processingMs ?? -1).compareTo(a.processingMs ?? -1));

    final jsonPayload = buildAiScenarioRunReportPayload(
      runId: runId,
      mode: mode,
      elapsedMs: elapsedMs,
      results: results,
      maxQueueDepthSeen: maxQueueDepthSeen,
      cooldownCount: cooldownCount,
      heatGuardCount: heatGuardCount,
      repeatCount: repeatCount,
    );
    final repeatSummary = jsonPayload['repeatSummary'] as Map<String, Object?>;
    await File(jsonPath).writeAsString(
      const JsonEncoder.withIndent('  ').convert(jsonPayload),
      flush: true,
    );

    final backendSummaryText = backendSummary.entries
        .map((entry) => '${entry.key}: ${entry.value}')
        .join(', ');

    final buffer = StringBuffer()
      ..writeln('# $aiGoldenNoteCertificationReportTitle')
      ..writeln()
      ..writeln('- Report type: $aiGoldenNoteCertificationReportType')
      ..writeln('- Run: $runId')
      ..writeln('- Mode: $mode')
      ..writeln('- Total time: ${elapsedMs}ms')
      ..writeln('- Repeat count: $repeatCount')
      ..writeln('- Scenarios: ${results.length}')
      ..writeln('- Passed: $passed')
      ..writeln('- Failed: $failed')
      ..writeln('- Max queue depth seen: $maxQueueDepthSeen')
      ..writeln('- Cooldown pauses: $cooldownCount')
      ..writeln('- Heat guard pauses: $heatGuardCount')
      ..writeln(
        '- Backend summary: ${backendSummaryText.isEmpty ? 'none recorded' : backendSummaryText}',
      )
      ..writeln(
        '- Runtime success: ${evaluationSummary.runtimeCounts[AiScenarioRuntimeVerdict.success] ?? 0}',
      )
      ..writeln(
        '- Runtime degraded: ${evaluationSummary.runtimeCounts[AiScenarioRuntimeVerdict.degraded] ?? 0}',
      )
      ..writeln(
        '- Runtime failure: ${evaluationSummary.runtimeCounts[AiScenarioRuntimeVerdict.failure] ?? 0}',
      )
      ..writeln(
        '- Quality pass: ${evaluationSummary.qualityCounts[AiScenarioQualityVerdict.pass] ?? 0}',
      )
      ..writeln(
        '- Quality fail: ${evaluationSummary.qualityCounts[AiScenarioQualityVerdict.fail] ?? 0}',
      )
      ..writeln(
        '- Quality blocked: ${evaluationSummary.qualityCounts[AiScenarioQualityVerdict.blocked] ?? 0}',
      )
      ..writeln('- Flaky cases: ${repeatSummary['flakyCaseCount']}')
      ..writeln(
          '- Stable failed cases: ${repeatSummary['stableFailCaseCount']}')
      ..writeln()
      ..writeln('## Repeat Summary')
      ..writeln();
    final repeatCases = repeatSummary['cases'] as List<Object?>? ?? const [];
    for (final itemRaw in repeatCases) {
      final item = itemRaw as Map<String, Object?>;
      final attempts = item['attempts'] as List<Object?>? ?? const [];
      final attemptText = attempts.map((attempt) {
        final attemptMap = attempt as Map<String, Object?>;
        return '#${attemptMap['attemptIndex']}:${attemptMap['passed'] == true ? 'pass' : 'fail'}';
      }).join(', ');
      buffer.writeln(
        '- ${item['scenarioId']}: $attemptText, flaky=${item['flaky']}, stableFail=${item['stableFail']}',
      );
    }
    buffer
      ..writeln()
      ..writeln('## Slowest')
      ..writeln();
    for (final result in sortedByTime.take(5)) {
      buffer.writeln(
        '- ${result.scenario.id} #${result.attemptIndex}: ${result.processingMs ?? -1}ms, status=${result.aiStatus}, flags=${result.flags.join(', ')}',
      );
    }
    buffer
      ..writeln()
      ..writeln('## Results')
      ..writeln();
    for (final result in results) {
      buffer
        ..writeln('### ${result.scenario.id} #${result.attemptIndex}')
        ..writeln('- Attempt: ${result.attemptIndex}/${result.repeatCount}')
        ..writeln('- Language: ${result.scenario.language}')
        ..writeln('- Category: ${result.scenario.category}')
        ..writeln('- Expected lane: ${result.scenario.expectedLane.wireValue}')
        ..writeln(
          '- Minimum outcome: ${result.scenario.minimumOutcome.wireValue}',
        )
        ..writeln('- Wave: ${result.waveNumber ?? 'n/a'}')
        ..writeln('- Backend: ${result.backendType ?? 'unknown'}')
        ..writeln('- Used lane: ${result.evaluation.usedLane.wireValue}')
        ..writeln('- Stage reached: ${result.evaluation.stageReached}')
        ..writeln(
          '- Runtime verdict: ${result.evaluation.runtimeVerdict.wireValue}',
        )
        ..writeln(
          '- Quality verdict: ${result.evaluation.qualityVerdict.wireValue}',
        )
        ..writeln(
          '- Primary failure class: ${result.evaluation.primaryFailureClass.wireValue}',
        )
        ..writeln('- Status: ${result.aiStatus}')
        ..writeln('- Processing: ${result.processingMs ?? -1}ms')
        ..writeln('- Suggestions: ${result.suggestionCount}')
        ..writeln('- Action suggestions: ${result.actionableSuggestionCount}')
        ..writeln(
          '- Label suggestion: ${result.hasLabelSuggestion ? 'yes' : 'no'}',
        )
        ..writeln('- Flow: ${result.flowHistory.join(' -> ')}')
        ..writeln(
            '- Flags: ${result.flags.isEmpty ? 'none' : result.flags.join(', ')}')
        ..writeln(
          '- Routing summary: ${result.routingSummary.isEmpty ? 'none' : result.routingSummary}',
        )
        ..writeln('- Expected: ${result.scenario.expected.join(', ')}')
        ..writeln()
        ..writeln('Synthetic input:')
        ..writeln('```text')
        ..writeln(result.scenario.inputText)
        ..writeln('```')
        ..writeln('AI refined output:')
        ..writeln('```text')
        ..writeln(result.refinedText)
        ..writeln('```')
        ..writeln();
    }
    await File(markdownPath).writeAsString(buffer.toString(), flush: true);

    return AiScenarioRunExport(
      markdownPath: markdownPath,
      jsonPath: jsonPath,
      reportType: aiGoldenNoteCertificationReportType,
      passed: passed,
      failed: failed,
      scenarioCount: results.length,
      mode: mode,
      repeatCount: repeatCount,
      maxQueueDepthSeen: maxQueueDepthSeen,
      cooldownCount: cooldownCount,
      heatGuardCount: heatGuardCount,
    );
  }
}

class AiNoteScenario {
  const AiNoteScenario({
    required this.id,
    required this.language,
    required this.category,
    required this.inputText,
    required this.expected,
    this.expectedLane = AiGoldenNoteLane.mixedStaged,
    this.minimumOutcome = AiGoldenNoteMinimumOutcome.actionableSuggestions,
    this.ocrText,
  });

  final String id;
  final String language;
  final String category;
  final AiGoldenNoteLane expectedLane;
  final AiGoldenNoteMinimumOutcome minimumOutcome;
  final String inputText;
  final String? ocrText;
  final List<String> expected;

  String get noteTextForRun {
    final ocr = ocrText?.trim();
    if (ocr == null || ocr.isEmpty) {
      return inputText;
    }
    return '$inputText\n\nScenario OCR:\n$ocr';
  }

  factory AiNoteScenario.fromGoldenCase(AiGoldenNoteCase item) {
    return AiNoteScenario(
      id: item.id,
      language: item.language,
      category: item.category,
      expectedLane: item.expectedLane,
      minimumOutcome: item.minimumOutcome,
      inputText: item.inputText,
      ocrText: item.ocrText,
      expected: item.expectedChecks,
    );
  }
}

class AiScenarioRunExport {
  const AiScenarioRunExport({
    required this.markdownPath,
    required this.jsonPath,
    required this.reportType,
    required this.passed,
    required this.failed,
    required this.scenarioCount,
    required this.mode,
    required this.repeatCount,
    required this.maxQueueDepthSeen,
    required this.cooldownCount,
    required this.heatGuardCount,
  });

  final String markdownPath;
  final String jsonPath;
  final String reportType;
  final int passed;
  final int failed;
  final int scenarioCount;
  final String mode;
  final int repeatCount;
  final int maxQueueDepthSeen;
  final int cooldownCount;
  final int heatGuardCount;
}

class AiScenarioResult {
  const AiScenarioResult({
    required this.scenario,
    required this.noteId,
    required this.noteRevision,
    required this.attemptIndex,
    required this.repeatCount,
    required this.aiStatus,
    required this.aiError,
    required this.refinedText,
    required this.primaryKind,
    required this.primaryCategory,
    required this.confidence,
    required this.suggestionCount,
    required this.actionableSuggestionCount,
    required this.suggestionKinds,
    required this.hasLabelSuggestion,
    required this.waveNumber,
    required this.backendType,
    required this.jobStage,
    required this.jobError,
    required this.processingMs,
    required this.flowHistory,
    required this.flags,
    required this.noteIntentClass,
    required this.decisionReason,
    required this.routingSummary,
  });

  final AiNoteScenario scenario;
  final int noteId;
  final int noteRevision;
  final int attemptIndex;
  final int repeatCount;
  final String aiStatus;
  final String? aiError;
  final String refinedText;
  final String? primaryKind;
  final String? primaryCategory;
  final double? confidence;
  final int suggestionCount;
  final int actionableSuggestionCount;
  final List<String> suggestionKinds;
  final bool hasLabelSuggestion;
  final int? waveNumber;
  final String? backendType;
  final String? jobStage;
  final String? jobError;
  final int? processingMs;
  final List<String> flowHistory;
  final List<String> flags;
  final String? noteIntentClass;
  final String? decisionReason;
  final Map<String, Object?> routingSummary;

  AiScenarioEvaluation get evaluation => evaluateAiScenarioCase(
        expectedLane: scenario.expectedLane,
        minimumOutcome: scenario.minimumOutcome,
        aiStatus: aiStatus,
        refinedText: refinedText,
        suggestionCount: suggestionCount,
        actionableSuggestionCount: actionableSuggestionCount,
        noteIntentClass: noteIntentClass,
        jobStage: jobStage,
        flowHistory: flowHistory,
        flags: flags,
      );

  bool get passed => evaluation.passesCertification;

  Map<String, Object?> toLogJson() {
    return <String, Object?>{
      'scenarioId': scenario.id,
      'attemptIndex': attemptIndex,
      'repeatCount': repeatCount,
      'language': scenario.language,
      'category': scenario.category,
      'expectedLane': scenario.expectedLane.wireValue,
      'minimumOutcome': scenario.minimumOutcome.wireValue,
      'inputChars': scenario.inputText.length,
      'ocrChars': scenario.ocrText?.length ?? 0,
      'expected': scenario.expected,
      'noteId': noteId,
      'noteRevision': noteRevision,
      'aiStatus': aiStatus,
      'aiError': aiError,
      'refinedTextChars': refinedText.length,
      'primaryKind': primaryKind,
      'primaryCategory': primaryCategory,
      'confidence': confidence,
      'suggestionCount': suggestionCount,
      'actionableSuggestionCount': actionableSuggestionCount,
      'suggestionKinds': suggestionKinds,
      'hasLabelSuggestion': hasLabelSuggestion,
      'waveNumber': waveNumber,
      'backendType': backendType,
      'jobStage': jobStage,
      'jobError': jobError,
      'processingMs': processingMs,
      'flowHistory': flowHistory,
      'flags': flags,
      'noteIntentClass': noteIntentClass,
      'decisionReason': decisionReason,
      'routingSummary': routingSummary,
      'evaluation': evaluation.toJson(),
      'passed': passed,
    };
  }

  Map<String, Object?> toReportJson() {
    return <String, Object?>{
      ...toLogJson(),
      'syntheticInput': scenario.inputText,
      'syntheticOcr': scenario.ocrText,
      'refinedText': refinedText,
    };
  }
}

class _ScenarioNote {
  const _ScenarioNote({
    required this.scenario,
    required this.noteId,
    required this.attemptIndex,
    required this.repeatCount,
    this.backendType,
    this.waveNumber,
  });

  final AiNoteScenario scenario;
  final int noteId;
  final int attemptIndex;
  final int repeatCount;
  final String? backendType;
  final int? waveNumber;

  String get scenarioAttemptId =>
      repeatCount <= 1 ? scenario.id : '${scenario.id}#$attemptIndex';

  _ScenarioNote copyWith({String? backendType, int? waveNumber}) {
    return _ScenarioNote(
      scenario: scenario,
      noteId: noteId,
      attemptIndex: attemptIndex,
      repeatCount: repeatCount,
      backendType: backendType ?? this.backendType,
      waveNumber: waveNumber ?? this.waveNumber,
    );
  }
}

class _ScenarioAttempt {
  const _ScenarioAttempt({
    required this.scenario,
    required this.attemptIndex,
    required this.repeatCount,
  });

  final AiNoteScenario scenario;
  final int attemptIndex;
  final int repeatCount;
}
