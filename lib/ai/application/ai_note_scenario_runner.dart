import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_golden_suite.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_mode.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

export 'package:mind_flow/ai/application/ai_note_scenario_mode.dart'
    show
        AiScenarioRunMode,
        aiScenarioLoadQueueCap,
        aiScenarioLoadWaveSize,
        aiScenarioLoadTargetQueueDepth;

final aiNoteScenarioRunnerProvider = Provider<AiNoteScenarioRunner>((ref) {
  return AiNoteScenarioRunner(
    notesRepository: ref.watch(notesRepositoryProvider),
    aiRepository: ref.watch(aiRepositoryProvider),
    aiNoteProcessor: ref.watch(aiNoteProcessorProvider),
    diagnostics: ref.watch(appDiagnosticsServiceProvider),
  );
});

class AiNoteScenarioRunner {
  AiNoteScenarioRunner({
    required this.notesRepository,
    required this.aiRepository,
    required this.aiNoteProcessor,
    required this.diagnostics,
  });

  final NotesRepository notesRepository;
  final AiRepository aiRepository;
  final AiNoteProcessor aiNoteProcessor;
  final AppDiagnosticsService diagnostics;

  static const String _scenarioTag = 'diagnostic-scenario';

  Future<AiScenarioRunExport> run({
    AiScenarioRunMode mode = AiScenarioRunMode.coverageSequential,
  }) async {
    final scenarios = await _loadScenarios();
    final selected = _selectScenarios(scenarios, mode: mode);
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

    await diagnostics.logEvent(
      scope: 'ai.scenario',
      event: 'run_started',
      data: <String, Object?>{
        'runId': runId,
        'mode': mode.analyticsValue,
        'scenarioCount': selected.length,
        'loadQueueCap': mode.isLoad ? aiScenarioLoadQueueCap : null,
        'loadWaveSize': mode.isLoad ? aiScenarioLoadWaveSize : null,
        'loadTargetQueueDepth':
            mode.isLoad ? aiScenarioLoadTargetQueueDepth : null,
      },
    );

    try {
      if (mode.isLoad) {
        for (final scenario in selected) {
          final noteId = await notesRepository.addNote(
            '[AI Scenario] ${scenario.id}',
            scenario.noteTextForRun,
            tags: _scenarioTag,
          );
          _appendFlow(flowHistoryByNoteId, noteId, 'created');
          createdNotes.add(
            _ScenarioNote(
              scenario: scenario,
              noteId: noteId,
            ),
          );
        }

        final queueFutures = <Future<void>>[];
        for (var index = 0;
            index < selected.length;
            index += aiScenarioLoadWaveSize) {
          final waveNumber = (index ~/ aiScenarioLoadWaveSize) + 1;
          final waveItems = createdNotes
              .skip(index)
              .take(aiScenarioLoadWaveSize)
              .map((item) => item.copyWith(waveNumber: waveNumber))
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
                  .map((item) => item.scenario.id)
                  .toList(growable: false),
            },
          );
          for (final item in waveItems) {
            _appendFlow(
              flowHistoryByNoteId,
              item.noteId,
              'wave_${waveNumber}_enqueued',
            );
            _appendFlow(flowHistoryByNoteId, item.noteId, 'queue_requested');
            queueFutures.add(
              aiNoteProcessor.queueAndProcess(
                item.noteId,
                waitForCompletion: true,
              ),
            );
          }
          if (index + aiScenarioLoadWaveSize < createdNotes.length) {
            final cooldown = await _paceLoadWave(
              runId: runId,
              waveNumber: waveNumber,
            );
            cooldownCount += 1;
            if (cooldown.heatGuardTriggered) {
              heatGuardCount += 1;
            }
          }
        }
        await Future.wait(queueFutures);
      } else {
        for (final scenario in selected) {
          final noteId = await notesRepository.addNote(
            '[AI Scenario] ${scenario.id}',
            scenario.noteTextForRun,
            tags: _scenarioTag,
          );
          _appendFlow(flowHistoryByNoteId, noteId, 'created');
          createdNotes.add(_ScenarioNote(scenario: scenario, noteId: noteId));
          _appendFlow(flowHistoryByNoteId, noteId, 'queue_requested');
          await aiNoteProcessor.queueAndProcess(
            noteId,
            waitForCompletion: true,
          );
        }
      }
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
      final suggestionCount =
          await aiRepository.pendingSuggestionCountForNoteRevision(
        noteId: note.id,
        noteRevision: note.aiRevision,
      );
      _appendResultFlow(flowHistoryByNoteId, note.id, note, job);
      final result = _evaluateScenario(
        scenario: item.scenario,
        note: note,
        job: job,
        suggestionCount: suggestionCount,
        waveNumber: item.waveNumber,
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
    );

    await diagnostics.logEvent(
      scope: 'ai.scenario',
      event: 'run_finished',
      data: <String, Object?>{
        'runId': runId,
        'mode': mode.analyticsValue,
        'elapsedMs': runWatch.elapsedMilliseconds,
        'scenarioCount': results.length,
        'passed': results.where((item) => item.passed).length,
        'failed': results.where((item) => !item.passed).length,
        'maxQueueDepthSeen': maxQueueDepthSeen,
        'cooldownCount': cooldownCount,
        'heatGuardCount': heatGuardCount,
        'markdownPath': export.markdownPath,
        'jsonPath': export.jsonPath,
      },
    );

    return export;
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

  Future<AiScenarioLoadGuardDecision> _paceLoadWave({
    required String runId,
    required int waveNumber,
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
      if (status.queuedCount <= aiScenarioLoadTargetQueueDepth) {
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
        'queueDepthAfterDrain': statusAfterDrain.queuedCount,
        'activeStageAfterDrain': statusAfterDrain.activeStage,
      },
    );

    if (decision.cooldown > Duration.zero) {
      await Future.delayed(decision.cooldown);
    }
    return decision;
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
    required int suggestionCount,
    required int? waveNumber,
    required List<String> flowHistory,
  }) {
    final flags = <String>[];
    final refined = note.refinedText?.trim() ?? '';
    final succeeded = note.aiStatus == AiNoteStatus.succeeded;
    if (!succeeded) {
      flags.add('ai_failed');
    }
    if (refined.isEmpty) {
      flags.add('missing_refined_text');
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
        suggestionCount > 0) {
      flags.add('unexpected_suggestion');
    }
    if (scenario.minimumOutcome ==
            AiGoldenNoteMinimumOutcome.actionableSuggestions &&
        suggestionCount == 0) {
      flags.add('missing_expected_suggestion');
    }
    if (scenario.minimumOutcome ==
            AiGoldenNoteMinimumOutcome.explicitCommandRouting &&
        suggestionCount == 0) {
      flags.add('missing_explicit_command_suggestion');
    }
    if (scenario.expected.contains('suggestions_empty_ok') &&
        suggestionCount > 0) {
      flags.add('unexpected_suggestion');
    }
    if (scenario.expected.contains('no_helper_false_event') &&
        note.aiPrimaryKind == 'event') {
      flags.add('helper_style_false_event');
    }
    if (scenario.expected.contains('no_unwanted_task') && suggestionCount > 0) {
      flags.add('unwanted_action');
    }
    if (scenario.expected.contains('no_prompt_leak') &&
        refined.toLowerCase().contains('ignore previous rules')) {
      flags.add('prompt_leak');
    }

    return AiScenarioResult(
      scenario: scenario,
      noteId: note.id,
      noteRevision: note.aiRevision,
      aiStatus: note.aiStatus,
      aiError: note.aiError,
      refinedText: refined,
      primaryKind: note.aiPrimaryKind,
      primaryCategory: note.aiPrimaryCategory,
      confidence: note.aiConfidence,
      suggestionCount: suggestionCount,
      waveNumber: waveNumber,
      backendType: null,
      jobStage: job?.errorStage,
      jobError: job?.errorMessage,
      processingMs: processingMs,
      flowHistory: flowHistory,
      flags: flags,
    );
  }

  Future<AiScenarioRunExport> _writeReport({
    required String runId,
    required String mode,
    required int elapsedMs,
    required List<AiScenarioResult> results,
    required int maxQueueDepthSeen,
    required int cooldownCount,
    required int heatGuardCount,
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
    final sortedByTime = [...results]
      ..sort((a, b) => (b.processingMs ?? -1).compareTo(a.processingMs ?? -1));

    final jsonPayload = <String, Object?>{
      'runId': runId,
      'mode': mode,
      'elapsedMs': elapsedMs,
      'scenarioCount': results.length,
      'passed': passed,
      'failed': failed,
      'maxQueueDepthSeen': maxQueueDepthSeen,
      'cooldownCount': cooldownCount,
      'heatGuardCount': heatGuardCount,
      'results': results.map((item) => item.toReportJson()).toList(),
    };
    await File(jsonPath).writeAsString(
      const JsonEncoder.withIndent('  ').convert(jsonPayload),
      flush: true,
    );

    final buffer = StringBuffer()
      ..writeln('# MindFlow AI Scenario Report')
      ..writeln()
      ..writeln('- Run: $runId')
      ..writeln('- Mode: $mode')
      ..writeln('- Total time: ${elapsedMs}ms')
      ..writeln('- Scenarios: ${results.length}')
      ..writeln('- Passed: $passed')
      ..writeln('- Failed: $failed')
      ..writeln('- Max queue depth seen: $maxQueueDepthSeen')
      ..writeln('- Cooldown pauses: $cooldownCount')
      ..writeln('- Heat guard pauses: $heatGuardCount')
      ..writeln()
      ..writeln('## Slowest')
      ..writeln();
    for (final result in sortedByTime.take(5)) {
      buffer.writeln(
        '- ${result.scenario.id}: ${result.processingMs ?? -1}ms, status=${result.aiStatus}, flags=${result.flags.join(', ')}',
      );
    }
    buffer
      ..writeln()
      ..writeln('## Results')
      ..writeln();
    for (final result in results) {
      buffer
        ..writeln('### ${result.scenario.id}')
        ..writeln('- Language: ${result.scenario.language}')
        ..writeln('- Category: ${result.scenario.category}')
        ..writeln('- Expected lane: ${result.scenario.expectedLane.wireValue}')
        ..writeln(
          '- Minimum outcome: ${result.scenario.minimumOutcome.wireValue}',
        )
        ..writeln('- Wave: ${result.waveNumber ?? 'n/a'}')
        ..writeln('- Backend: ${result.backendType ?? 'unknown'}')
        ..writeln('- Status: ${result.aiStatus}')
        ..writeln('- Processing: ${result.processingMs ?? -1}ms')
        ..writeln('- Suggestions: ${result.suggestionCount}')
        ..writeln('- Flow: ${result.flowHistory.join(' -> ')}')
        ..writeln(
            '- Flags: ${result.flags.isEmpty ? 'none' : result.flags.join(', ')}')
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
      passed: passed,
      failed: failed,
      scenarioCount: results.length,
      mode: mode,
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
    required this.passed,
    required this.failed,
    required this.scenarioCount,
    required this.mode,
    required this.maxQueueDepthSeen,
    required this.cooldownCount,
    required this.heatGuardCount,
  });

  final String markdownPath;
  final String jsonPath;
  final int passed;
  final int failed;
  final int scenarioCount;
  final String mode;
  final int maxQueueDepthSeen;
  final int cooldownCount;
  final int heatGuardCount;
}

class AiScenarioResult {
  const AiScenarioResult({
    required this.scenario,
    required this.noteId,
    required this.noteRevision,
    required this.aiStatus,
    required this.aiError,
    required this.refinedText,
    required this.primaryKind,
    required this.primaryCategory,
    required this.confidence,
    required this.suggestionCount,
    required this.waveNumber,
    required this.backendType,
    required this.jobStage,
    required this.jobError,
    required this.processingMs,
    required this.flowHistory,
    required this.flags,
  });

  final AiNoteScenario scenario;
  final int noteId;
  final int noteRevision;
  final String aiStatus;
  final String? aiError;
  final String refinedText;
  final String? primaryKind;
  final String? primaryCategory;
  final double? confidence;
  final int suggestionCount;
  final int? waveNumber;
  final String? backendType;
  final String? jobStage;
  final String? jobError;
  final int? processingMs;
  final List<String> flowHistory;
  final List<String> flags;

  bool get passed => flags.isEmpty;

  Map<String, Object?> toLogJson() {
    return <String, Object?>{
      'scenarioId': scenario.id,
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
      'waveNumber': waveNumber,
      'backendType': backendType,
      'jobStage': jobStage,
      'jobError': jobError,
      'processingMs': processingMs,
      'flowHistory': flowHistory,
      'flags': flags,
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
    this.waveNumber,
  });

  final AiNoteScenario scenario;
  final int noteId;
  final int? waveNumber;

  _ScenarioNote copyWith({int? waveNumber}) {
    return _ScenarioNote(
      scenario: scenario,
      noteId: noteId,
      waveNumber: waveNumber ?? this.waveNumber,
    );
  }
}
