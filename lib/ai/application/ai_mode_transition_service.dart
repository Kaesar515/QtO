import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/background_ai_service_bridge.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';

typedef SetAiEnabled = Future<void> Function(bool value);
typedef SetAiModePhase = void Function(AiModePhase phase);
typedef InvalidateAiStartupWork = Future<bool> Function();
typedef RuntimeCleanupAction = Future<void> Function();
typedef StopBackgroundNotification = Future<void> Function({String? stopReason});
typedef ClearDisabledStartupNotification = Future<void> Function();

final aiModeTransitionServiceProvider = Provider<AiModeTransitionService>((ref) {
  return AiModeTransitionService(
    enterDisabledAiMode: ({String reason = 'ai_disabled_by_user'}) =>
        ref.read(aiNoteProcessorProvider).enterDisabledAiMode(reason: reason),
    exitDisabledAiMode: ref.read(aiNoteProcessorProvider).exitDisabledAiMode,
    dismissPendingNoteWorkForDisabledAi: ({
      Set<int> forcedNoteIds = const <int>{},
      String reason = 'ai_disabled_by_user',
    }) {
      return ref.read(aiRepositoryProvider).dismissPendingNoteWorkForDisabledAi(
            forcedNoteIds: forcedNoteIds,
            reason: reason,
          );
    },
    failPendingAssistantMessagesForDisabledAi: ({
      String error = 'Local AI was disabled before the reply completed.',
    }) {
      return ref
          .read(aiChatRepositoryProvider)
          .failPendingAssistantMessagesForDisabledAi(error: error);
    },
    invalidateAiStartupWorkForDisabledMode:
        ref.read(aiRuntimeManagerProvider).invalidateAiStartupWorkForDisabledMode,
    unloadRuntimeNow: ref.read(aiRuntimeManagerProvider).unloadRuntimeNow,
    initializeBackgroundBridge:
        ref.read(backgroundAiServiceBridgeProvider).initialize,
    stopBackgroundDrainNotification:
        ref.read(backgroundAiServiceBridgeProvider).stopBackgroundDrainNotification,
    clearDisabledStartupNotification:
        ref.read(backgroundAiServiceBridgeProvider).clearDisabledStartupNotification,
    setEnabled: ref.read(aiEnabledProvider.notifier).setValue,
    setPhase: (phase) => ref.read(aiModePhaseProvider.notifier).state = phase,
    diagnostics: ref.read(appDiagnosticsServiceProvider),
  );
});

class AiModeTransitionService {
  AiModeTransitionService({
    required DisabledAiModeEntry Function({String reason}) enterDisabledAiMode,
    required void Function() exitDisabledAiMode,
    required Future<DisabledAiNoteCleanupResult> Function({
      Set<int> forcedNoteIds,
      String reason,
    })
        dismissPendingNoteWorkForDisabledAi,
    required Future<int> Function({String error})
        failPendingAssistantMessagesForDisabledAi,
    required InvalidateAiStartupWork invalidateAiStartupWorkForDisabledMode,
    required RuntimeCleanupAction unloadRuntimeNow,
    required RuntimeCleanupAction initializeBackgroundBridge,
    required StopBackgroundNotification stopBackgroundDrainNotification,
    required ClearDisabledStartupNotification clearDisabledStartupNotification,
    required SetAiEnabled setEnabled,
    required SetAiModePhase setPhase,
    required AppDiagnosticsService diagnostics,
  })  : _enterDisabledAiMode = enterDisabledAiMode,
        _exitDisabledAiMode = exitDisabledAiMode,
        _dismissPendingNoteWorkForDisabledAi =
            dismissPendingNoteWorkForDisabledAi,
        _failPendingAssistantMessagesForDisabledAi =
            failPendingAssistantMessagesForDisabledAi,
        _invalidateAiStartupWorkForDisabledMode =
            invalidateAiStartupWorkForDisabledMode,
        _unloadRuntimeNow = unloadRuntimeNow,
        _initializeBackgroundBridge = initializeBackgroundBridge,
        _stopBackgroundDrainNotification = stopBackgroundDrainNotification,
        _clearDisabledStartupNotification = clearDisabledStartupNotification,
        _setEnabled = setEnabled,
        _setPhase = setPhase,
        _diagnostics = diagnostics;

  final DisabledAiModeEntry Function({String reason}) _enterDisabledAiMode;
  final void Function() _exitDisabledAiMode;
  final Future<DisabledAiNoteCleanupResult> Function({
    Set<int> forcedNoteIds,
    String reason,
  }) _dismissPendingNoteWorkForDisabledAi;
  final Future<int> Function({String error})
      _failPendingAssistantMessagesForDisabledAi;
  final InvalidateAiStartupWork _invalidateAiStartupWorkForDisabledMode;
  final RuntimeCleanupAction _unloadRuntimeNow;
  final RuntimeCleanupAction _initializeBackgroundBridge;
  final StopBackgroundNotification _stopBackgroundDrainNotification;
  final ClearDisabledStartupNotification _clearDisabledStartupNotification;
  final SetAiEnabled _setEnabled;
  final SetAiModePhase _setPhase;
  final AppDiagnosticsService _diagnostics;

  Future<void> _serializedTail = Future<void>.value();
  Future<void>? _inFlightTransition;
  bool? _inFlightTargetEnabled;

  Future<void> disableAi() => _enqueueTransition(
        targetEnabled: false,
        action: _disableAiInternal,
      );

  Future<void> enableAi() => _enqueueTransition(
        targetEnabled: true,
        action: _enableAiInternal,
      );

  Future<void> reconcileDisabledStartup() => _enqueueTransition(
        action: _reconcileDisabledStartupInternal,
      );

  Future<void> _enqueueTransition({
    bool? targetEnabled,
    required Future<void> Function() action,
  }) {
    final current = _inFlightTransition;
    if (current != null &&
        targetEnabled != null &&
        _inFlightTargetEnabled == targetEnabled) {
      return current;
    }

    final previous = _serializedTail;
    final completer = Completer<void>();
    final transitionFuture = completer.future;
    _serializedTail = transitionFuture.catchError((_) {});
    _inFlightTransition = transitionFuture;
    _inFlightTargetEnabled = targetEnabled;

    unawaited(() async {
      await previous.catchError((_) {});
      try {
        await action();
        completer.complete();
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      } finally {
        if (identical(_inFlightTransition, transitionFuture)) {
          _inFlightTransition = null;
          _inFlightTargetEnabled = null;
        }
      }
    }());

    return transitionFuture;
  }

  Future<void> _disableAiInternal() async {
    _setPhase(AiModePhase.disabling);
    try {
      await _setEnabled(false);
    } catch (_) {
      _setPhase(AiModePhase.enabled);
      rethrow;
    }

    final failures = <String>[];
    DisabledAiModeEntry? processorEntry;
    var settledOwnedNoteIds = <int>{};
    var runtimeSettled = false;

    await _runCleanupStep(
      failures,
      'close_processor_admission',
      () async {
        processorEntry = _enterDisabledAiMode(reason: 'ai_disabled_by_user');
      },
    );
    await _runCleanupStep(
      failures,
      'first_dismiss_note_work',
      () => _dismissPendingNoteWorkForDisabledAi(
        forcedNoteIds: processorEntry?.immediateOwnedNoteIds ?? const <int>{},
        reason: 'ai_disabled_by_user',
      ),
    );
    await _runCleanupStep(
      failures,
      'first_fail_pending_chat',
      _failPendingAssistantMessagesForDisabledAi,
    );
    await _runCleanupStep(
      failures,
      'invalidate_runtime_work',
      () async {
        runtimeSettled = await _invalidateAiStartupWorkForDisabledMode();
      },
    );
    await _runCleanupStep(
      failures,
      'settle_processor_disabled_mode',
      () async {
        settledOwnedNoteIds = await (processorEntry?.settledOwnedNoteIds ??
            Future<Set<int>>.value(const <int>{}));
      },
    );
    await _runCleanupStep(
      failures,
      'second_dismiss_note_work',
      () => _dismissPendingNoteWorkForDisabledAi(
        forcedNoteIds: settledOwnedNoteIds,
        reason: 'ai_disabled_by_user',
      ),
    );
    await _runCleanupStep(
      failures,
      'second_fail_pending_chat',
      _failPendingAssistantMessagesForDisabledAi,
    );
    await _runCleanupStep(
      failures,
      'stop_background_notification',
      () => _stopBackgroundDrainNotification(
        stopReason: 'ai_disabled_by_user',
      ),
    );
    if (runtimeSettled) {
      await _runCleanupStep(
        failures,
        'unload_runtime',
        _unloadRuntimeNow,
      );
    } else {
      failures.add('unload_deferred_until_runtime_settles');
    }

    _setPhase(AiModePhase.disabled);
    await _diagnostics.logEvent(
      scope: 'ai.mode',
      event: failures.isEmpty ? 'disabled' : 'disabled_with_cleanup_errors',
      data: <String, Object?>{'failedSteps': failures},
    );
  }

  Future<void> _reconcileDisabledStartupInternal() async {
    _setPhase(AiModePhase.disabled);
    final failures = <String>[];
    DisabledAiModeEntry? processorEntry;
    var settledOwnedNoteIds = <int>{};

    await _runCleanupStep(
      failures,
      'close_processor_admission',
      () async {
        processorEntry = _enterDisabledAiMode(reason: 'ai_disabled_startup');
      },
    );
    await _runCleanupStep(
      failures,
      'first_dismiss_note_work',
      () => _dismissPendingNoteWorkForDisabledAi(
        forcedNoteIds: processorEntry?.immediateOwnedNoteIds ?? const <int>{},
        reason: 'ai_disabled_startup',
      ),
    );
    await _runCleanupStep(
      failures,
      'first_fail_pending_chat',
      _failPendingAssistantMessagesForDisabledAi,
    );
    await _runCleanupStep(
      failures,
      'invalidate_runtime_work',
      _invalidateAiStartupWorkForDisabledMode,
    );
    await _runCleanupStep(
      failures,
      'settle_processor_disabled_mode',
      () async {
        settledOwnedNoteIds = await (processorEntry?.settledOwnedNoteIds ??
            Future<Set<int>>.value(const <int>{}));
      },
    );
    await _runCleanupStep(
      failures,
      'second_dismiss_note_work',
      () => _dismissPendingNoteWorkForDisabledAi(
        forcedNoteIds: settledOwnedNoteIds,
        reason: 'ai_disabled_startup',
      ),
    );
    await _runCleanupStep(
      failures,
      'second_fail_pending_chat',
      _failPendingAssistantMessagesForDisabledAi,
    );
    await _runCleanupStep(
      failures,
      'clear_disabled_startup_notification',
      _clearDisabledStartupNotification,
    );

    await _diagnostics.logEvent(
      scope: 'ai.mode',
      event: 'disabled_startup_reconciled',
      data: <String, Object?>{'failedSteps': failures},
    );
  }

  Future<void> _enableAiInternal() async {
    _setPhase(AiModePhase.enabling);
    try {
      await _setEnabled(true);
    } catch (_) {
      _setPhase(AiModePhase.disabled);
      rethrow;
    }
    _exitDisabledAiMode();
    await _initializeBackgroundBridge();
    _setPhase(AiModePhase.enabled);
    await _diagnostics.logEvent(
      scope: 'ai.mode',
      event: 'enabled',
    );
  }

  Future<void> _runCleanupStep(
    List<String> failures,
    String step,
    FutureOr<void> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      failures.add(step);
      await _diagnostics.logEvent(
        scope: 'ai.mode',
        event: 'disable_cleanup_step_failed',
        data: <String, Object?>{
          'step': step,
          'errorCode': 'cleanup_step_failed',
        },
      );
    }
  }
}
