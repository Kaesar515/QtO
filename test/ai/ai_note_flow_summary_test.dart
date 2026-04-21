import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_flow_summary.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/database/app_database.dart';

void main() {
  test('aiNoteFlowLabelForNote shows active stage, elapsed time, and backend',
      () {
    final label = aiNoteFlowLabelForNote(
      note: _note(id: 7, status: AiNoteStatus.processing),
      queueStatus: const AiNoteQueueStatus(
        queuedCount: 0,
        activeCount: 1,
        maxQueuedCount: 6,
        activeNoteId: 7,
        activeStage: 'inference',
        activeAttempt: 2,
        activeElapsedMs: 12300,
      ),
      noteBackendLabel: 'CPU (llama.cpp)',
    );

    expect(label, 'Running model | attempt 2 | 12s | CPU (llama.cpp)');
  });

  test('aiNoteFlowLabelForNote shows queued position without raw note text',
      () {
    final label = aiNoteFlowLabelForNote(
      note: _note(id: 9, status: AiNoteStatus.queued),
      queueStatus: const AiNoteQueueStatus(
        queuedCount: 2,
        activeCount: 1,
        maxQueuedCount: 6,
        queuedNoteIds: <int>[8, 9],
      ),
      noteBackendLabel: 'CPU (llama.cpp)',
    );

    expect(label, 'Queued #2 | CPU (llama.cpp)');
  });
}

Note _note({
  required int id,
  required String status,
}) {
  final now = DateTime(2026, 4, 18, 13);
  return Note(
    id: id,
    title: 'Redacted test title',
    originalText: 'Redacted test body',
    aiStatus: status,
    aiRevision: 1,
    createdAt: now,
    updatedAt: now,
    manualOrder: 0,
    isPinned: false,
    isArchived: false,
    isChecklist: false,
  );
}
