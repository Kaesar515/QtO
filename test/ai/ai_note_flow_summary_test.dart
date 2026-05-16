import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_flow_summary.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';

void main() {
  group('aiNoteBackendLabel', () {
    test('returns null for unknown backend values', () {
      final label = aiNoteBackendLabel(
        activeModelId: 'gemma-4-e2b-it-q4_k_m',
        selectedBackendValue: 'llama_vulcan',
      );

      expect(label, isNull);
    });
  });

  group('aiNoteFlowLabel', () {
  test('active note label stays short and omits backend noise', () {
      final label = aiNoteFlowLabel(
        noteId: 1,
        aiStatus: AiNoteStatus.processing,
        queueStatus: const AiNoteQueueStatus(
          queuedCount: 1,
          activeCount: 1,
          maxQueuedCount: 6,
          activeNoteId: 1,
          activeStage: 'refine_only_note',
          activeElapsedMs: 4000,
          activeAttempt: 2,
          queuedNoteIds: <int>[2],
        ),
        thermalState: null,
        noteBackendLabel: 'CPU (llama.cpp)',
      );

    expect(label, 'Refining');
  });

    test('queued label stays simple and omits backend noise', () {
      final label = aiNoteFlowLabel(
        noteId: 2,
        aiStatus: AiNoteStatus.queued,
        queueStatus: const AiNoteQueueStatus(
          queuedCount: 2,
          activeCount: 1,
          maxQueuedCount: 6,
          activeNoteId: 1,
          queuedNoteIds: <int>[2, 3],
        ),
        thermalState: null,
        noteBackendLabel: 'CPU (llama.cpp)',
      );

      expect(label, 'Queued');
    });
  });
}
