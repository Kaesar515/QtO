import 'package:mind_flow/ai/ai_process_result.dart';

class AiFailurePolicy {
  static const Set<String> _retryableStages = {
    'library_load',
    'bridge_init',
    'model_load',
    'inference_exception',
    'orchestrator',
  };

  static bool shouldRetryOnce(
    AiProcessResult result, {
    required int attempt,
  }) {
    if (attempt > 0 || result.isSuccess) return false;

    if (_retryableStages.contains(result.stage)) {
      return true;
    }

    final error = (result.error ?? '').toLowerCase();
    if (result.stage == 'parse') {
      return error.contains('empty response') ||
          error.contains('invalid json') ||
          error.contains('did not include refined text');
    }

    return false;
  }

  static String friendlyFailureMessage(
    AiProcessResult result, {
    required bool hasExplicitCommand,
  }) {
    final error = result.error?.trim() ?? 'AI refinement failed.';
    final lowerError = error.toLowerCase();

    if (lowerError.contains('timeout')) {
      return 'AI took too long to answer. Try again.';
    }

    switch (result.stage) {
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
