import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ui/widgets/note_card.dart';

void main() {
  testWidgets('NoteCard does not overflow on narrow grid cards', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 148,
              child: NoteCard(
                title: 'Meeting Today Morning',
                content: 'Meeting today morning at 10 am',
                originalContent: 'Meeting today morning at 10 am',
                attachmentPaths: const ['C:/temp/preview.png'],
                viewMode: NoteCardViewMode.grid,
                aiStatus: AiNoteStatus.succeeded,
                pendingSuggestionCount: 1,
                onCopy: () {},
                onDelete: () {},
                onSend: () {},
                onPin: () {},
                onReviewAi: () {},
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
  });
}
