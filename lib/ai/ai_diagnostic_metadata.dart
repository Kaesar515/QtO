// Model failure stages are untrusted strings and may echo private inputs.
// Keep their original values in application results, never in ordinary logs.
String diagnosticAiStage(String stage) {
  const knownStages = <String>{
    'completed',
    'parse',
    'timeout',
    'cancelled',
    'runtime_resting',
    'process_note',
    'orchestrator',
    'isolate',
    'library_load',
    'bridge_init',
    'model_load',
    'prompt_decode',
    'refine_only',
    'action_extract',
    'inference',
    'inference_exception',
    'extract_actions',
  };
  return knownStages.contains(stage) ? stage : 'unknown';
}
