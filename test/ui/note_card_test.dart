import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ui/widgets/note_card.dart';
import 'package:mind_flow/ui/widgets/slow_pulse_indicator.dart';

void main() {
  testWidgets('NoteCard shows refined content by default when available',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Quick note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.grid,
                aiStatus: AiNoteStatus.succeeded,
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

    await tester.pump();

    expect(find.text('Refined summary'), findsOneWidget);
    expect(find.text('messy raw text'), findsNothing);

    await tester.tap(find.byIcon(Icons.history_toggle_off_rounded));
    await tester.pump();

    expect(find.text('messy raw text'), findsOneWidget);
  });

  testWidgets('NoteCard does not overflow on narrow grid cards',
      (tester) async {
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

  testWidgets('NoteCard uses a calm pulse indicator while AI is processing',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Quick note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.grid,
                aiStatus: AiNoteStatus.processing,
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

    await tester.pump();

    expect(find.byType(SlowPulseIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('NoteCard shows the live AI flow label when provided',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Quick note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.grid,
                aiStatus: AiNoteStatus.processing,
                aiFlowLabel: 'Running model | CPU (llama.cpp)',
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

    await tester.pump();

    expect(find.text('Running model | CPU (llama.cpp)'), findsOneWidget);
  });

  testWidgets('NoteCard respects an explicit original-version override',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Quick note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                showOriginal: true,
                viewMode: NoteCardViewMode.grid,
                aiStatus: AiNoteStatus.succeeded,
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

    await tester.pump();

    expect(find.text('messy raw text'), findsOneWidget);
    expect(find.text('Refined summary'), findsNothing);
  });
}
