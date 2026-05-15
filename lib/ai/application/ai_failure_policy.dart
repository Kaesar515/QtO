import 'package:mind_flow/ai/ai_process_result.dart';

class AiFailurePolicy {
  static const Set<String> _retryableStages = {
    'library_load',
    'bridge_init',
    'model_load',
    'inference_exception',
    'orchestrator',
    'timeout',
    'cancelled',
  };

  static bool shouldRetryOnce(
    AiProcessResult result, {
    required int attempt,
  }) {
    if (attempt > 0 || result.isSuccess) return false;

    final error = (result.error ?? '').toLowerCase();

    if (_retryableStages.contains(result.stage)) {
      if ((result.stage == 'timeout' || result.stage == 'cancelled') &&
          error.contains('[route=')) {
        return false;
      }
      if ((result.stage == 'timeout' || result.stage == 'cancelled') &&
          (error.contains('cancellation did not finish') ||
              error.contains('did not stop cleanly'))) {
        return false;
      }
      return true;
    }

    if (result.stage == 'parse') {
      return error.contains('empty response');
    }

    return false;
  }

  static bool _isDegradedNoteRuntimeFailure(AiProcessResult result) {
    if (result.stage == 'timeout' || result.stage == 'cancelled') {
      return true;
    }
    final lowerError = (result.error ?? '').toLowerCase();
    return result.stage == 'process_note' &&
        (lowerError.contains('failed to decode prompt') ||
            lowerError.contains('cancelled') ||
            lowerError.contains('canceled') ||
            lowerError.contains('abort'));
  }

  static String friendlyFailureMessage(
    AiProcessResult result, {
    required bool hasExplicitCommand,
  }) {
    final error = result.error?.trim() ?? 'AI refinement failed.';
    final lowerError = error.toLowerCase();
    final keptRefinement =
        !hasExplicitCommand &&
        result.refinedText?.trim().isNotEmpty == true;

    if (_isDegradedNoteRuntimeFailure(result)) {
      if (hasExplicitCommand) {
        return 'AI note runtime is struggling on this device right now and could not finish this command. Try again.';
      }
      if (keptRefinement) {
        return 'AI note runtime is struggling on this device right now, so the action step did not finish. The refined note was kept.';
      }
      return 'AI note runtime is struggling on this device right now and could not finish this note. Try again.';
    }

    switch (result.stage) {
      case 'runtime_resting':
        return 'AI runtime is resetting after the last note problem. Try again in a moment.';
      case 'timeout':
        if (lowerError.contains('timeout')) {
          return 'AI took too long to answer. Try again.';
        }
        return 'AI took too long to refine this note. The original note was kept.';
      case 'cancelled':
        return 'AI stopped before it could finish this note. Try again.';
      case 'library_load':
      case 'bridge_init':
      case 'model_load':
        return 'AI is not ready on this device yet. Try again in a moment.';
      case 'inference_exception':
      case 'orchestrator':
        return 'AI hit a temporary runtime problem. Try again.';
      case 'parse':
        if (lowerError.contains('empty response') ||
            lowerError.contains('invalid json')) {
          return 'AI returned an incomplete answer. Try again.';
        }
        if (lowerError.contains('incomplete action suggestions') ||
            lowerError.contains('incomplete command result')) {
          return hasExplicitCommand
              ? 'AI returned an incomplete command result. Try again.'
              : 'AI returned incomplete suggestions. The refined note was kept.';
        }
        if (lowerError.contains('did not include refined text')) {
          return hasExplicitCommand
              ? 'AI could not turn this note into a safe action. Try clearer wording.'
              : 'AI could not safely clean this note. The original note was kept.';
        }
        return hasExplicitCommand
            ? 'AI could not understand this command clearly. Try simpler wording.'
            : 'AI could not safely refine this note. The original note was kept.';
      default:
        return hasExplicitCommand
            ? 'AI could not understand this command clearly. Try simpler wording.'
            : 'AI could not safely refine this note. The original note was kept.';
    }
  }
}
