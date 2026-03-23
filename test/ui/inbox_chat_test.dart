import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/widgets/ai_chat_sheet.dart';

class _NoopChatInference implements ChatInference {
  @override
  Future<String> processChat(String prompt, {String modelFileName = ''}) async {
    return 'ok';
  }
}

class _NoopAiNoteProcessor extends AiNoteProcessor {
  _NoopAiNoteProcessor(AppDatabase db)
      : super(
          aiRepository: AiRepository(db),
          orchestrator: AiOrchestrator(),
          commandDetector: CommandDetector(),
          hybridSafePolicy: const HybridSafePolicy(),
        );

  final List<int> queuedNoteIds = <int>[];

  @override
  Future<void> queueAndProcess(int noteId) async {
    queuedNoteIds.add(noteId);
  }
}

void main() {
  testWidgets('inbox shows chat FAB and opens chat sheet with history button',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
      ],
    );

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byIcon(Icons.chat_bubble_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chat_bubble_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Start a new AI chat'), findsOneWidget);
    expect(find.byIcon(Icons.history_rounded), findsOneWidget);
    expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
    expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);
    expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
  });

  testWidgets('chat reply shows thinking and can save as a new note', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final repository = AiChatRepository(db);
    final fakeProcessor = _NoopAiNoteProcessor(db);
    final conversationId = await repository.createConversation(title: 'Reasoning chat');
    await repository.addMessage(
      conversationId: conversationId,
      role: AiChatMessageRole.user,
      text: 'Why?',
    );
    await repository.addMessage(
      conversationId: conversationId,
      role: AiChatMessageRole.assistant,
      text: 'Because it is the fastest option.',
      thinking: 'I compared the available choices first.',
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        aiNoteProcessorProvider.overrideWithValue(fakeProcessor),
      ],
    );

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: AiChatSheet(initialConversationId: conversationId),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final showThinkingFinder = find.text('Show thinking');
    final saveNoteFinder = find.text('Save note').last;

    expect(showThinkingFinder, findsOneWidget);
    expect(find.text('Save note'), findsWidgets);

    await tester.tap(showThinkingFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('I compared the available choices first.'), findsOneWidget);

    await tester.tap(saveNoteFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final notes = await db.select(db.notes).get();

    expect(notes, hasLength(1));
    expect(notes.single.originalText, 'Because it is the fastest option.');
    expect(fakeProcessor.queuedNoteIds, [notes.single.id]);
  });
}
