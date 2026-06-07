import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_mode_transition_service.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';

class _RecordingDiagnosticsService implements AppDiagnosticsService {
  final List<String> events = <String>[];

  @override
  Map<String, Object?>? get lastRecoveredDangerousOperation => null;

  @override
  Map<String, Object?>? get lastRecoveredAppSessionSnapshot => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> getCurrentLogPath() async => 'memory://diagnostics.md';

  @override
  Future<void> logEvent({
    required String scope,
    required String event,
    String? message,
    Map<String, Object?>? data,
  }) async {
    events.add('$scope/$event');
  }

  @override
  Future<void> logError({
    required String scope,
    required String event,
    required Object error,
    StackTrace? stackTrace,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<String> exportCombinedLog() async => 'memory://export.md';

  @override
  Future<void> clearTemporaryDiagnostics() async {}

  @override
  Future<void> beginDangerousOperation({
    required String operation,
    required String scope,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> endDangerousOperation() async {}

  @override
  Future<Map<String, Object?>?> recoverUnfinishedDangerousOperation() async =>
      null;

  @override
  Future<void> recordAppSessionSnapshot({
    required String phase,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<Map<String, Object?>?> recoverPreviousAppSessionSnapshot() async =>
      null;

  @override
  List<AppDiagnosticEventRecord> recentEvents({
    String? scope,
    String? event,
  }) {
    return const <AppDiagnosticEventRecord>[];
  }
}

void main() {
  test('disableAi persists first, fences work, and unloads only after settle',
      () async {
    final calls = <String>[];
    final phases = <AiModePhase>[];
    final diagnostics = _RecordingDiagnosticsService();
    var enabled = true;

    final service = AiModeTransitionService(
      enterDisabledAiMode: ({String reason = 'ai_disabled_by_user'}) {
        calls.add('enterDisabledAiMode:$reason');
        return DisabledAiModeEntry(
          immediateOwnedNoteIds: const <int>{7, 9},
          settledOwnedNoteIds: Future<Set<int>>.value(const <int>{7, 9, 11}),
        );
      },
      exitDisabledAiMode: () => calls.add('exitDisabledAiMode'),
      dismissPendingNoteWorkForDisabledAi: ({
        Set<int> forcedNoteIds = const <int>{},
        String reason = 'ai_disabled_by_user',
      }) async {
        calls.add('dismiss:${forcedNoteIds.toList()}:$reason');
        return (noteCount: forcedNoteIds.length, jobCount: forcedNoteIds.length);
      },
      failPendingAssistantMessagesForDisabledAi: ({
        String error = 'Local AI was disabled before the reply completed.',
      }) async {
        calls.add('failChat');
        return 1;
      },
      invalidateAiStartupWorkForDisabledMode: () async {
        calls.add('invalidateRuntime');
        return true;
      },
      unloadRuntimeNow: () async {
        calls.add('unloadRuntime');
      },
      initializeBackgroundBridge: () async {
        calls.add('initializeBridge');
      },
      stopBackgroundDrainNotification: ({String? stopReason}) async {
        calls.add('stopNotification:$stopReason');
      },
      clearDisabledStartupNotification: () async {
        calls.add('clearDisabledStartupNotification');
      },
      setEnabled: (value) async {
        calls.add('setEnabled:$value');
        enabled = value;
      },
      setPhase: phases.add,
      diagnostics: diagnostics,
    );

    await service.disableAi();

    expect(enabled, isFalse);
    expect(
      phases,
      <AiModePhase>[AiModePhase.disabling, AiModePhase.disabled],
    );
    expect(
      calls,
      <String>[
        'setEnabled:false',
        'enterDisabledAiMode:ai_disabled_by_user',
        'dismiss:[7, 9]:ai_disabled_by_user',
        'failChat',
        'invalidateRuntime',
        'dismiss:[7, 9, 11]:ai_disabled_by_user',
        'failChat',
        'stopNotification:ai_disabled_by_user',
        'unloadRuntime',
      ],
    );
    expect(diagnostics.events.last, 'ai.mode/disabled');
  });

  test('disableAi restores enabled phase when persistence fails', () async {
    final phases = <AiModePhase>[];
    final calls = <String>[];
    final service = AiModeTransitionService(
      enterDisabledAiMode: ({String reason = 'ai_disabled_by_user'}) {
        calls.add('enterDisabledAiMode');
        return DisabledAiModeEntry(
          immediateOwnedNoteIds: const <int>{},
          settledOwnedNoteIds: Future<Set<int>>.value(const <int>{}),
        );
      },
      exitDisabledAiMode: () {},
      dismissPendingNoteWorkForDisabledAi: ({
        Set<int> forcedNoteIds = const <int>{},
        String reason = 'ai_disabled_by_user',
      }) async {
        calls.add('dismiss');
        return (noteCount: 0, jobCount: 0);
      },
      failPendingAssistantMessagesForDisabledAi: ({
        String error = 'Local AI was disabled before the reply completed.',
      }) async {
        calls.add('failChat');
        return 0;
      },
      invalidateAiStartupWorkForDisabledMode: () async {
        calls.add('invalidateRuntime');
        return true;
      },
      unloadRuntimeNow: () async {
        calls.add('unloadRuntime');
      },
      initializeBackgroundBridge: () async {},
      stopBackgroundDrainNotification: ({String? stopReason}) async {},
      clearDisabledStartupNotification: () async {},
      setEnabled: (_) async => throw StateError('persist failed'),
      setPhase: phases.add,
      diagnostics: _RecordingDiagnosticsService(),
    );

    await expectLater(service.disableAi(), throwsStateError);

    expect(
      phases,
      <AiModePhase>[AiModePhase.disabling, AiModePhase.enabled],
    );
    expect(calls, isEmpty);
  });

  test(
      'reconcileDisabledStartup repairs work and clears notification without unload',
      () async {
    final calls = <String>[];
    final phases = <AiModePhase>[];
    final diagnostics = _RecordingDiagnosticsService();
    final service = AiModeTransitionService(
      enterDisabledAiMode: ({String reason = 'ai_disabled_by_user'}) {
        calls.add('enterDisabledAiMode:$reason');
        return DisabledAiModeEntry(
          immediateOwnedNoteIds: const <int>{3},
          settledOwnedNoteIds: Future<Set<int>>.value(const <int>{3, 4}),
        );
      },
      exitDisabledAiMode: () => calls.add('exitDisabledAiMode'),
      dismissPendingNoteWorkForDisabledAi: ({
        Set<int> forcedNoteIds = const <int>{},
        String reason = 'ai_disabled_by_user',
      }) async {
        calls.add('dismiss:${forcedNoteIds.toList()}:$reason');
        return (noteCount: forcedNoteIds.length, jobCount: forcedNoteIds.length);
      },
      failPendingAssistantMessagesForDisabledAi: ({
        String error = 'Local AI was disabled before the reply completed.',
      }) async {
        calls.add('failChat');
        return 1;
      },
      invalidateAiStartupWorkForDisabledMode: () async {
        calls.add('invalidateRuntime');
        return false;
      },
      unloadRuntimeNow: () async {
        calls.add('unloadRuntime');
      },
      initializeBackgroundBridge: () async {
        calls.add('initializeBridge');
      },
      stopBackgroundDrainNotification: ({String? stopReason}) async {
        calls.add('stopNotification:$stopReason');
      },
      clearDisabledStartupNotification: () async {
        calls.add('clearDisabledStartupNotification');
      },
      setEnabled: (_) async {
        calls.add('setEnabled');
      },
      setPhase: phases.add,
      diagnostics: diagnostics,
    );

    await service.reconcileDisabledStartup();

    expect(phases, <AiModePhase>[AiModePhase.disabled]);
    expect(calls, <String>[
      'enterDisabledAiMode:ai_disabled_startup',
      'dismiss:[3]:ai_disabled_startup',
      'failChat',
      'invalidateRuntime',
      'dismiss:[3, 4]:ai_disabled_startup',
      'failChat',
      'clearDisabledStartupNotification',
    ]);
    expect(calls, isNot(contains('unloadRuntime')));
    expect(diagnostics.events.last, 'ai.mode/disabled_startup_reconciled');
  });

  test('enableAi persists, reopens processor, and initializes bridge',
      () async {
    final phases = <AiModePhase>[];
    final calls = <String>[];
    var enabled = false;
    final service = AiModeTransitionService(
      enterDisabledAiMode: ({String reason = 'ai_disabled_by_user'}) {
        calls.add('enterDisabledAiMode');
        return DisabledAiModeEntry(
          immediateOwnedNoteIds: const <int>{},
          settledOwnedNoteIds: Future<Set<int>>.value(const <int>{}),
        );
      },
      exitDisabledAiMode: () => calls.add('exitDisabledAiMode'),
      dismissPendingNoteWorkForDisabledAi: ({
        Set<int> forcedNoteIds = const <int>{},
        String reason = 'ai_disabled_by_user',
      }) async {
        calls.add('dismiss');
        return (noteCount: 0, jobCount: 0);
      },
      failPendingAssistantMessagesForDisabledAi: ({
        String error = 'Local AI was disabled before the reply completed.',
      }) async {
        calls.add('failChat');
        return 0;
      },
      invalidateAiStartupWorkForDisabledMode: () async {
        calls.add('invalidateRuntime');
        return true;
      },
      unloadRuntimeNow: () async {
        calls.add('unloadRuntime');
      },
      initializeBackgroundBridge: () async {
        calls.add('initializeBridge');
      },
      stopBackgroundDrainNotification: ({String? stopReason}) async {},
      clearDisabledStartupNotification: () async {},
      setEnabled: (value) async {
        calls.add('setEnabled:$value');
        enabled = value;
      },
      setPhase: phases.add,
      diagnostics: _RecordingDiagnosticsService(),
    );

    await service.enableAi();

    expect(enabled, isTrue);
    expect(
      phases,
      <AiModePhase>[AiModePhase.enabling, AiModePhase.enabled],
    );
    expect(
      calls,
      <String>['setEnabled:true', 'exitDisabledAiMode', 'initializeBridge'],
    );
  });
}
