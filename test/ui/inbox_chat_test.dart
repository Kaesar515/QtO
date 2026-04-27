import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/widgets/ai_chat_sheet.dart';

import '../helpers/widget_test_harness.dart';

class _NoopChatInference implements ChatInference {
  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
  }) async {
    return 'ok';
  }

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
  }) async* {
    yield 'ok';
  }
}

class _NoopDiagnosticsService implements AppDiagnosticsService {
  @override
  Future<void> initialize() async {}

  @override
  Future<String> getCurrentLogPath() async {
    return 'memory://test-diagnostics.md';
  }

  @override
  Future<void> logEvent({
    required String scope,
    required String event,
    String? message,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> logError({
    required String scope,
    required String event,
    required Object error,
    StackTrace? stackTrace,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<String> exportCombinedLog() async {
    return 'memory://test-diagnostics-export.md';
  }

  @override
  Future<void> clearTemporaryDiagnostics() async {}

  @override
  List<AppDiagnosticEventRecord> recentEvents({
    String? scope,
    String? event,
  }) {
    return const <AppDiagnosticEventRecord>[];
  }
}

const _idleQueueStatus = AiNoteQueueStatus(
  queuedCount: 0,
  activeCount: 0,
  maxQueuedCount: 32,
);

const _idleWorkStatus = AiWorkSchedulerStatus(
  parallelSupported: false,
  activeWorkTypes: <AiWorkType>[],
  pendingInteractive: 0,
  pendingBackground: 0,
  pendingMaintenance: 0,
  backgroundPausedForInteractive: false,
  backgroundManuallyPaused: false,
);

List<Override> _aiStatusOverrides() {
  return [
    aiNoteQueueStatusProvider.overrideWith(
      (ref) => Stream.value(_idleQueueStatus),
    ),
    aiRuntimeWorkStatusProvider.overrideWith(
      (ref) => Stream.value(_idleWorkStatus),
    ),
  ];
}

List<Override> _inboxContentOverrides({
  List<Note> notes = const <Note>[],
  List<AiSuggestionEntry> suggestions = const <AiSuggestionEntry>[],
}) {
  return [
    pendingSuggestionsProvider.overrideWith(
      (ref) => Stream.value(suggestions),
    ),
    inboxNotesProvider.overrideWith(
      (ref) => Stream.value(notes),
    ),
  ];
}

Future<void> Function() _registerWidgetCleanup(
  WidgetTester tester,
  ProviderContainer container, {
  AppDatabase? db,
}) {
  var cleanedUp = false;

  Future<void> cleanup() async {
    if (cleanedUp) {
      return;
    }
    cleanedUp = true;
    await unmountWidgetTree(tester);
    container.dispose();
    await tester.pump();
    await db?.close();
    await tester.pump();
  }

  addTearDown(cleanup);
  return cleanup;
}

Note _testNote({
  required int id,
  required String title,
  required String originalText,
  String aiStatus = AiNoteStatus.processing,
  String? aiError,
  int aiRevision = 1,
}) {
  final now = DateTime(2026, 4, 15, 12);
  return Note(
    id: id,
    title: title,
    originalText: originalText,
    aiStatus: aiStatus,
    aiError: aiError,
    aiRevision: aiRevision,
    createdAt: now,
    updatedAt: now,
    manualOrder: id,
    isPinned: false,
    isArchived: false,
    isChecklist: false,
  );
}

AiChatConversation _testConversation({
  required int id,
  required String title,
}) {
  final now = DateTime(2026, 4, 15, 12);
  return AiChatConversation(
    id: id,
    title: title,
    createdAt: now,
    updatedAt: now,
  );
}

AiChatMessage _testChatMessage({
  required int id,
  required int conversationId,
  required AiChatMessageRole role,
  required String text,
  AiChatMessageStatus status = AiChatMessageStatus.sent,
}) {
  return AiChatMessage(
    id: id,
    conversationId: conversationId,
    role: role.value,
    content: text,
    status: status.value,
    createdAt: DateTime(2026, 4, 15, 12, id),
  );
}

class _FakeChatSheetForInboxTest extends StatelessWidget {
  const _FakeChatSheetForInboxTest();

  @override
  Widget build(BuildContext context) {
    return const SafeArea(
      child: Column(
        children: [
          Text('Start a new AI chat'),
          Icon(Icons.history_rounded),
          Icon(Icons.mic_none_rounded),
          Icon(Icons.photo_library_outlined),
          Icon(Icons.photo_camera_outlined),
        ],
      ),
    );
  }
}

void main() {
  testWidgets('inbox shows active AI notes before suggestions exist',
      (tester) async {
    final note = _testNote(
      id: 1,
      title: 'Processing note',
      originalText: 'Draft note body for AI processing.',
      aiStatus: AiNoteStatus.processing,
      aiRevision: 1,
    );

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(notes: [note]),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('AI Activity'), findsOneWidget);
    expect(find.text('Processing note'), findsOneWidget);
    expect(find.text('AI is working on this note'), findsOneWidget);
    expect(find.text('All clear!'), findsNothing);

    await cleanup();
  });

  testWidgets('inbox can retry failed AI notes directly', (tester) async {
    final queuedNoteIds = <int>[];
    final note = _testNote(
      id: 2,
      title: 'Failed note',
      originalText: 'Body text',
      aiStatus: AiNoteStatus.failed,
      aiError: 'Model timed out',
      aiRevision: 1,
    );

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        queueNoteAiProvider.overrideWithValue((noteId) async {
          queuedNoteIds.add(noteId);
        }),
        appDiagnosticsServiceProvider.overrideWithValue(
          _NoopDiagnosticsService(),
        ),
        ..._inboxContentOverrides(notes: [note]),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Failed note'), findsOneWidget);
    expect(find.text('Retry AI'), findsOneWidget);

    await tester.tap(find.text('Retry AI'));
    await tester.pump();

    expect(queuedNoteIds, [note.id]);
    expect(find.textContaining('AI retry queued for "Failed note"'),
        findsOneWidget);

    await cleanup();
  });

  testWidgets('inbox can dismiss failed AI notes directly', (tester) async {
    final dismissedRequests = <({int noteId, int expectedRevision})>[];
    final note = _testNote(
      id: 3,
      title: 'Dismiss me',
      originalText: 'Body text',
      aiStatus: AiNoteStatus.failed,
      aiError: 'Model timed out',
      aiRevision: 1,
    );

    Future<bool> dismissNoteActivity({
      required int noteId,
      required int expectedRevision,
    }) async {
      dismissedRequests.add((
        noteId: noteId,
        expectedRevision: expectedRevision,
      ));
      return true;
    }

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        dismissNoteActivityProvider.overrideWithValue(dismissNoteActivity),
        appDiagnosticsServiceProvider.overrideWithValue(
          _NoopDiagnosticsService(),
        ),
        ..._inboxContentOverrides(notes: [note]),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Dismiss'), findsOneWidget);

    await tester.tap(find.text('Dismiss').first);
    await tester.pump();

    expect(find.textContaining('Dismissed AI activity for "Dismiss me"'),
        findsOneWidget);
    expect(dismissedRequests, [
      (noteId: note.id, expectedRevision: note.aiRevision),
    ]);

    await cleanup();
  });

  testWidgets('inbox shows chat FAB and opens chat sheet with history button',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        createAiChatConversationProvider.overrideWithValue(() async => 42),
        aiChatSheetBuilderProvider.overrideWithValue(
          (conversationId) => const _FakeChatSheetForInboxTest(),
        ),
        appDiagnosticsServiceProvider.overrideWithValue(
          _NoopDiagnosticsService(),
        ),
        ..._inboxContentOverrides(),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container);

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

    await cleanup();
  });

  testWidgets('chat reply can save as a new note without showing thinking',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 7;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Reasoning chat',
    );
    final messages = <AiChatMessage>[
      _testChatMessage(
        id: 1,
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: 'Why?',
      ),
      _testChatMessage(
        id: 2,
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: 'Because it is the fastest option.',
      ),
    ];

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value([conversation]),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => Stream.value(messages),
        ),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container, db: db);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: AiChatSheet(initialConversationId: conversationId),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final saveNoteFinder =
        find.byKey(const ValueKey('ai-chat-action-save-note')).last;

    expect(find.text('Show thinking'), findsNothing);
    expect(find.text('Hide thinking'), findsNothing);
    expect(find.byKey(const ValueKey('ai-chat-action-copy')), findsWidgets);
    expect(saveNoteFinder, findsOneWidget);
    expect(
      find.byKey(const ValueKey('ai-chat-action-add-to-note')),
      findsWidgets,
    );
    expect(find.text('Save note'), findsNothing);
    expect(find.text('Add to note'), findsNothing);
    expect(find.text('Copy'), findsNothing);

    await tester.tap(saveNoteFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final notes = await db.select(db.notes).get();

    expect(notes, hasLength(1));
    expect(notes.single.originalText, 'Because it is the fastest option.');
    expect(notes.single.refinedText, 'Because it is the fastest option.');
    expect(notes.single.aiStatus, 'succeeded');

    await cleanup();
  });

  testWidgets('pending assistant message shows streamed text immediately',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 8;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Streaming chat',
    );
    final messages = <AiChatMessage>[
      _testChatMessage(
        id: 1,
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: 'Hello there',
        status: AiChatMessageStatus.pending,
      ),
    ];

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value([conversation]),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => Stream.value(messages),
        ),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container, db: db);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: AiChatSheet(initialConversationId: conversationId),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Hello there'), findsOneWidget);
    expect(find.text('AI is replying...'), findsNothing);

    await cleanup();
  });
}
