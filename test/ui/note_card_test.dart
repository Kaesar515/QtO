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
              width: 320,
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

  testWidgets(
      'NoteCard keeps the top-right suggestion badge visible on compact grid cards when suggestions are pending',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 148,
              child: NoteCard(
                title: 'Quick note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.grid,
                aiStatus: AiNoteStatus.succeeded,
                pendingSuggestionCount: 2,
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

    expect(find.text('2'), findsOneWidget);
    expect(find.byTooltip('Review AI suggestions'), findsNothing);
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
                aiIndicatorMode: NoteCardAiIndicatorMode.active,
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

  testWidgets(
      'NoteCard keeps the top-right suggestion badge while processing and preserves the bottom processing indicator',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 148,
              child: NoteCard(
                title: 'Quick note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.grid,
                aiStatus: AiNoteStatus.processing,
                aiIndicatorMode: NoteCardAiIndicatorMode.active,
                pendingSuggestionCount: 2,
                onCopy: () {},
                onDelete: () {},
                onSend: () {},
                onPin: () {},
                onReviewAi: () {},
                onAiStatusTap: () {},
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.text('2'), findsOneWidget);
    expect(find.byTooltip('Review AI suggestions'), findsNothing);
    expect(find.byType(SlowPulseIndicator), findsOneWidget);
  });

  testWidgets('NoteCard keeps refining state visible while in scrolling mode',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Photo note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.grid,
                aiStatus: AiNoteStatus.processing,
                aiIndicatorMode: NoteCardAiIndicatorMode.active,
                aiFlowLabel: 'Running model | CPU',
                pendingSuggestionCount: 2,
                performanceMode: NoteCardPerformanceMode.scrolling,
                onCopy: () {},
                onDelete: () {},
                onSend: () {},
                onPin: () {},
                onReviewAi: () {},
                onAiStatusTap: () {},
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.text('2'), findsOneWidget);
    expect(find.byTooltip('Review AI suggestions'), findsNothing);
    expect(find.byType(SlowPulseIndicator), findsOneWidget);
    expect(find.text('Running model | CPU'), findsOneWidget);
    expect(find.text('Refined summary'), findsOneWidget);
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

  testWidgets('NoteCard uses a softer retry icon for failed AI notes',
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
                aiStatus: AiNoteStatus.failed,
                onAiStatusTap: () {},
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

    expect(find.byIcon(Icons.replay_rounded), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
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

  testWidgets('NoteCard opens attached photo thumbnails in a local viewer',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Photo note',
                content: '',
                originalContent: '',
                attachmentPaths: const ['C:/missing/photo.jpg'],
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

    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(
      find.byKey(
          const ValueKey<String>('note-attachment-thumb-C:/missing/photo.jpg')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Photo unavailable'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
  });

  testWidgets('NoteCard list mode uses a simpler static header and action row',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: NoteCard(
                title: 'List note',
                content: 'Refined summary for list mode',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.list,
                aiStatus: AiNoteStatus.processing,
                aiIndicatorMode: NoteCardAiIndicatorMode.active,
                aiFlowLabel: 'Running model | CPU',
                pendingSuggestionCount: 2,
                onCopy: () {},
                onDelete: () {},
                onSend: () {},
                onPin: () {},
                onReviewAi: () {},
                onAiStatusTap: () {},
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.text('2'), findsOneWidget);
    expect(find.byTooltip('Review AI suggestions'), findsNothing);
    expect(find.byType(SlowPulseIndicator), findsOneWidget);
    expect(find.text('Running model | CPU'), findsOneWidget);
    expect(find.byType(FittedBox), findsNothing);
    expect(find.byType(LayoutBuilder), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('NoteCard grid mode drops card shadow under active queue pressure',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Queued grid note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.grid,
                performanceMode: NoteCardPerformanceMode.queueActive,
                aiStatus: AiNoteStatus.processing,
                aiIndicatorMode: NoteCardAiIndicatorMode.active,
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

    final decoratedBox = tester.widget<DecoratedBox>(
      find.byType(DecoratedBox).first,
    );
    final decoration = decoratedBox.decoration as BoxDecoration;

    expect(decoration.boxShadow, isEmpty);
  });

  testWidgets('NoteCard normal grid mode uses no card shadow',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Normal grid note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.grid,
                performanceMode: NoteCardPerformanceMode.normal,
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

    final decoratedBox = tester.widget<DecoratedBox>(
      find.byType(DecoratedBox).first,
    );
    final decoration = decoratedBox.decoration as BoxDecoration;

    expect(decoration.boxShadow, isEmpty);
  });

  testWidgets('NoteCard grid mode shows only one attachment preview',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Grid attachments',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                attachmentPaths: const [
                  'C:/missing/one.jpg',
                  'C:/missing/two.jpg',
                  'C:/missing/three.jpg',
                ],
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

    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.byKey(const ValueKey<String>('note-attachment-thumb-C:/missing/one.jpg')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('note-attachment-thumb-C:/missing/two.jpg')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('note-attachment-thumb-C:/missing/three.jpg')),
      findsNothing,
    );
  });

  testWidgets('NoteCard grid mode shows the bottom action row',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 176,
              child: NoteCard(
                title: 'Grid note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.grid,
                aiStatus: AiNoteStatus.processing,
                aiIndicatorMode: NoteCardAiIndicatorMode.active,
                onCopy: () {},
                onDelete: () {},
                onSend: () {},
                onPin: () {},
                onReviewAi: () {},
                onAiStatusTap: () {},
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.byIcon(Icons.content_copy_outlined), findsOneWidget);
    expect(find.byIcon(Icons.send_outlined), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('NoteCard list mode still shows the bottom action row',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: NoteCard(
                title: 'List note',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                viewMode: NoteCardViewMode.list,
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

    expect(find.byIcon(Icons.content_copy_outlined), findsOneWidget);
    expect(find.byIcon(Icons.send_outlined), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
  });

  testWidgets(
      'NoteCard busy grid mode replaces image thumbnails with an attachment count indicator',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Busy grid attachments',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                attachmentPaths: const [
                  'C:/missing/one.jpg',
                  'C:/missing/two.jpg',
                ],
                viewMode: NoteCardViewMode.grid,
                performanceMode: NoteCardPerformanceMode.queueActive,
                aiStatus: AiNoteStatus.processing,
                aiIndicatorMode: NoteCardAiIndicatorMode.active,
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

    expect(
      find.byKey(const ValueKey<String>('note-attachment-count-indicator')),
      findsOneWidget,
    );
    expect(find.text('2 photos'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('note-attachment-thumb-C:/missing/one.jpg')),
      findsNothing,
    );
  });

  testWidgets('NoteCard normal grid mode renders a compact tag indicator',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Grid tags',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                tagPreview: const ['work', 'urgent', 'today'],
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

    expect(
      find.byKey(const ValueKey<String>('note-grid-compact-tag-indicator')),
      findsOneWidget,
    );
    expect(find.text('#work +2'), findsOneWidget);
  });

  testWidgets('NoteCard busy grid mode hides tags', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: NoteCard(
                title: 'Busy grid tags',
                content: 'Refined summary',
                originalContent: 'messy raw text',
                tagPreview: const ['work', 'urgent'],
                viewMode: NoteCardViewMode.grid,
                performanceMode: NoteCardPerformanceMode.queueActive,
                aiStatus: AiNoteStatus.processing,
                aiIndicatorMode: NoteCardAiIndicatorMode.active,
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

    expect(
      find.byKey(const ValueKey<String>('note-grid-compact-tag-indicator')),
      findsNothing,
    );
    expect(find.text('#work'), findsNothing);
  });
}
