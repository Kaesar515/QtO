import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/ai/application/ai_chat_action_service.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/ai/model_presentation.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_status.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/diagnostics/ui_performance_diagnostics_flag.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/screens/inbox_screen_performance_probe.dart';
import 'package:mind_flow/ui/screens/notes_screen_performance_probe.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';
import 'package:mind_flow/ui/widgets/ai_chat_sheet.dart';

import '../helpers/widget_test_harness.dart';

class _NoopChatInference implements ChatInference {
  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async {
    return 'ok';
  }

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    yield 'ok';
  }
}

class _BusyChatService extends AiChatService {
  _BusyChatService({
    required AiChatRepository repository,
  }) : super(
          repository: repository,
          orchestrator: _NoopChatInference(),
          actionHandler: _NoopChatActionHandlerForInboxTest(),
          promptLoader: () async => 'You are a chat assistant.',
          diagnostics: _NoopDiagnosticsService(),
        );

  @override
  Future<void> sendMessage({
    required int conversationId,
    required String text,
    String? attachmentPath,
  }) async {
    throw const AiChatBusyException();
  }
}

class _ControllableChatService extends AiChatService {
  _ControllableChatService({
    required AiChatRepository repository,
    required this.completer,
  }) : super(
          repository: repository,
          orchestrator: _NoopChatInference(),
          actionHandler: _NoopChatActionHandlerForInboxTest(),
          promptLoader: () async => 'You are a chat assistant.',
          diagnostics: _NoopDiagnosticsService(),
        );

  final Completer<void> completer;
  int sendCalls = 0;
  String? lastText;
  String? lastAttachmentPath;

  @override
  Future<void> sendMessage({
    required int conversationId,
    required String text,
    String? attachmentPath,
  }) async {
    sendCalls += 1;
    lastText = text;
    lastAttachmentPath = attachmentPath;
    await completer.future;
  }
}

class _NoopChatActionHandlerForInboxTest implements ChatActionHandler {
  @override
  Future<AiChatActionResult?> tryHandleActionRequest(String userMessage) async {
    return null;
  }
}

class _NoopNoteInference implements NoteInference {
  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    return AiProcessResult.success(refinedText: text);
  }
}

class _ControllableSuggestionExecutor extends AiSuggestionExecutor {
  _ControllableSuggestionExecutor(
    AppDatabase db, {
    required this.completer,
  }) : super(
          aiRepository: AiRepository(db),
          tasksRepository: TasksRepository(db),
          routinesRepository: RoutinesRepository(db),
          notesRepository: NotesRepository(db),
          calendarHandoffService: const CalendarHandoffService(),
        );

  final Completer<void> completer;
  int applyCalls = 0;

  @override
  Future<SuggestionExecutionResult> applySuggestion(
    AiSuggestionEntry suggestion,
  ) async {
    applyCalls += 1;
    await completer.future;
    return const SuggestionExecutionResult(
      applied: true,
      message: 'Applied.',
    );
  }
}

class _NoopDiagnosticsService implements AppDiagnosticsService {
  @override
  Map<String, Object?>? get lastRecoveredDangerousOperation => null;

  @override
  Map<String, Object?>? get lastRecoveredAppSessionSnapshot => null;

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
  Future<void> beginDangerousOperation({
    required String operation,
    required String scope,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> endDangerousOperation() async {}

  @override
  Future<Map<String, Object?>?> recoverUnfinishedDangerousOperation() async {
    return null;
  }

  @override
  Future<void> recordAppSessionSnapshot({
    required String phase,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<Map<String, Object?>?> recoverPreviousAppSessionSnapshot() async {
    return null;
  }

  @override
  List<AppDiagnosticEventRecord> recentEvents({
    String? scope,
    String? event,
  }) {
    return const <AppDiagnosticEventRecord>[];
  }
}

class _RecordingDiagnosticsService implements AppDiagnosticsService {
  final List<AppDiagnosticEventRecord> events = <AppDiagnosticEventRecord>[];

  @override
  Map<String, Object?>? get lastRecoveredDangerousOperation => null;

  @override
  Map<String, Object?>? get lastRecoveredAppSessionSnapshot => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> getCurrentLogPath() async => 'memory://test-diagnostics.md';

  @override
  Future<void> logEvent({
    required String scope,
    required String event,
    String? message,
    Map<String, Object?>? data,
  }) async {
    events.add(
      AppDiagnosticEventRecord(
        timestamp: DateTime(2026, 5, 10, 22),
        scope: scope,
        event: event,
        data: data ?? const <String, Object?>{},
      ),
    );
  }

  @override
  Future<void> logError({
    required String scope,
    required String event,
    required Object error,
    StackTrace? stackTrace,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<String> exportCombinedLog() async =>
      'memory://test-diagnostics-export.md';

  @override
  Future<void> clearTemporaryDiagnostics() async {}

  @override
  Future<void> beginDangerousOperation({
    required String operation,
    required String scope,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> endDangerousOperation() async {}

  @override
  Future<Map<String, Object?>?> recoverUnfinishedDangerousOperation() async =>
      null;

  @override
  Future<void> recordAppSessionSnapshot({
    required String phase,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<Map<String, Object?>?> recoverPreviousAppSessionSnapshot() async =>
      null;

  @override
  List<AppDiagnosticEventRecord> recentEvents({
    String? scope,
    String? event,
  }) {
    return events.where((record) {
      if (scope != null && record.scope != scope) {
        return false;
      }
      if (event != null && record.event != event) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }
}

class _FakeInboxFrameSampler implements NotesFrameSampler {
  final List<NotesFrameSamplesListener> _listeners =
      <NotesFrameSamplesListener>[];

  @override
  void addListener(NotesFrameSamplesListener listener) {
    _listeners.add(listener);
  }

  @override
  void removeListener(NotesFrameSamplesListener listener) {
    _listeners.remove(listener);
  }

  void emit(List<NotesFrameSample> samples) {
    for (final listener in List<NotesFrameSamplesListener>.from(_listeners)) {
      listener(samples);
    }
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

const _activeNoteWorkStatus = AiWorkSchedulerStatus(
  parallelSupported: false,
  activeWorkTypes: <AiWorkType>[AiWorkType.noteRefine],
  pendingInteractive: 0,
  pendingBackground: 0,
  pendingMaintenance: 0,
  backgroundPausedForInteractive: false,
  backgroundManuallyPaused: false,
);

const _loadedRuntimeControlStatus = AiRuntimeControlStatus(
  residency: AiRuntimeResidency.loaded,
  backgroundQueuePaused: false,
);

const _unloadedRuntimeControlStatus = AiRuntimeControlStatus(
  residency: AiRuntimeResidency.unloaded,
  backgroundQueuePaused: false,
);

const _loadingRuntimeControlStatus = AiRuntimeControlStatus(
  residency: AiRuntimeResidency.loading,
  backgroundQueuePaused: false,
);

List<Override> _aiStatusOverrides() {
  return [
    aiNoteQueueStatusProvider.overrideWith(
      (ref) => Stream.value(_idleQueueStatus),
    ),
    aiRuntimeWorkStatusProvider.overrideWith(
      (ref) => Stream.value(_idleWorkStatus),
    ),
    aiRuntimeControlStatusProvider.overrideWith(
      (ref) => Stream.value(_loadedRuntimeControlStatus),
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
    pendingSuggestionCountProvider.overrideWith(
      (ref) => Stream.value(suggestions.length),
    ),
    inboxPendingNotesByIdProvider.overrideWith(
      (ref) => Stream.value({for (final note in notes) note.id: note}),
    ),
    inboxActivitySourceNotesProvider.overrideWith(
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

AiSuggestionEntry _testSuggestion({
  required int id,
  required int sourceNoteId,
  required String title,
  String kind = 'task',
  String? category,
  DateTime? dueAt,
  DateTime? startAt,
}) {
  final now = DateTime(2026, 4, 15, 12);
  return AiSuggestionEntry(
    id: id,
    sourceNoteId: sourceNoteId,
    noteRevision: 1,
    kind: kind,
    status: 'pending',
    title: title,
    category: category,
    dueAt: dueAt,
    startAt: startAt,
    strength: 'soft',
    surfaceState: 'note_only',
    createdAt: now,
    updatedAt: now,
    trashedAt: null,
    trashedWithSourceNote: false,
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
  String? attachmentPath,
}) {
  return AiChatMessage(
    id: id,
    conversationId: conversationId,
    role: role.value,
    content: text,
    status: status.value,
    attachmentPath: attachmentPath,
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
  testWidgets('chat sheet localizes empty state in German', (tester) async {
    const conversationId = 404;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value(const <AiChatConversation>[]),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => Stream.value(const <AiChatMessage>[]),
        ),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container, db: db);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('de'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: AiChatSheet(initialConversationId: conversationId),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('KI-Chat'), findsOneWidget);
    expect(find.text('Neue KI-Unterhaltung starten'), findsOneWidget);
    expect(find.text('AI Chat'), findsNothing);
    expect(find.text('Start a new AI chat'), findsNothing);

    await cleanup();
  });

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
    expect(
      find.byKey(const ValueKey('inbox-activity-review-1')),
      findsOneWidget,
    );
    expect(find.text('All clear!'), findsNothing);

    await cleanup();
  });

  testWidgets('inbox shows cooling status instead of working on the note',
      (tester) async {
    final note = _testNote(
      id: 41,
      title: 'Cooling note',
      originalText: 'Draft note body for AI processing.',
      aiStatus: AiNoteStatus.processing,
      aiRevision: 1,
    );

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        aiThermalGuardStateProvider.overrideWith(
          (ref) => Stream.value(
            AiThermalGuardState(
              snapshot: const DeviceThermalSnapshot(
                level: DeviceThermalLevel.hot,
                batteryTempC: 43.0,
                source: 'android',
                supportsNativeThermal: true,
                thermalStatus: 3,
                thermalStatusName: 'severe',
              ),
              cooldownLevel: DeviceThermalLevel.hot,
              blockedUntil: DateTime(2026, 5, 9, 12, 2),
            ),
          ),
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

    expect(find.text('Cooling down'), findsWidgets);
    expect(find.text('AI is working on this note'), findsNothing);

    await cleanup();
  });

  testWidgets('inbox shows unloaded status instead of queued note wording',
      (tester) async {
    final note = _testNote(
      id: 42,
      title: 'Waiting note',
      originalText: 'Draft note body for AI processing.',
      aiStatus: AiNoteStatus.queued,
      aiRevision: 1,
    );

    final queueStatus = AiNoteQueueStatus(
      queuedCount: 1,
      activeCount: 0,
      maxQueuedCount: 32,
      queuedNoteIds: const [42],
    );

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(queueStatus),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(_idleWorkStatus),
        ),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_unloadedRuntimeControlStatus),
        ),
        ..._inboxContentOverrides(notes: [note]),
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

    expect(find.text('AI unloaded'), findsOneWidget);
    expect(find.text('AI is queued'), findsNothing);

    await cleanup();
  });

  testWidgets(
      'inbox does not show unloaded status while note work is actively running',
      (tester) async {
    final note = _testNote(
      id: 142,
      title: 'Active note',
      originalText: 'Draft note body for AI processing.',
      aiStatus: AiNoteStatus.processing,
      aiRevision: 1,
    );

    const queueStatus = AiNoteQueueStatus(
      queuedCount: 0,
      activeCount: 1,
      maxQueuedCount: 32,
      activeNoteId: 142,
      activeStage: 'extract_actions',
    );

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(queueStatus),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(_activeNoteWorkStatus),
        ),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_unloadedRuntimeControlStatus),
        ),
        ..._inboxContentOverrides(notes: [note]),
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

    expect(find.text('AI unloaded'), findsNothing);
    expect(find.text('AI is working on this note'), findsOneWidget);
    expect(find.text('AI Active'), findsOneWidget);
    expect(find.text('Load AI to continue pending work.'), findsNothing);
    expect(find.byKey(const ValueKey('inbox-runtime-control')), findsNothing);

    await cleanup();
  });

  testWidgets('inbox hides runtime control while AI is loading without actions',
      (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(),
        ..._aiStatusOverrides(),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_loadingRuntimeControlStatus),
        ),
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

    expect(find.byKey(const ValueKey('inbox-runtime-control')), findsNothing);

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
    expect(
        find.byKey(const ValueKey('inbox-activity-retry-2')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('inbox-activity-retry-2')));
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

    expect(
      find.byKey(const ValueKey('inbox-activity-dismiss-3')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('inbox-activity-dismiss-3')));
    await tester.pump();

    expect(find.textContaining('Dismissed AI activity for "Dismiss me"'),
        findsOneWidget);
    expect(dismissedRequests, [
      (noteId: note.id, expectedRevision: note.aiRevision),
    ]);

    await cleanup();
  });

  testWidgets('inbox header confirms before unloading AI runtime', (
    tester,
  ) async {
    var unloadRequested = false;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final activeNote = _testNote(
      id: 30,
      title: 'Queue is active',
      originalText: 'Body text',
      aiStatus: AiNoteStatus.processing,
      aiRevision: 1,
    );
    final queueStatus = AiNoteQueueStatus(
      queuedCount: 2,
      activeCount: 1,
      maxQueuedCount: 32,
      activeNoteId: activeNote.id,
      queuedNoteIds: const <int>[31, 32],
    );

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        unloadAiRuntimeControlProvider.overrideWithValue(() async {
          unloadRequested = true;
        }),
        aiNoteProcessorProvider.overrideWithValue(
          AiNoteProcessor(
            aiRepository: AiRepository(db),
            orchestrator: _NoopNoteInference(),
            commandDetector: CommandDetector(),
            hybridSafePolicy: const HybridSafePolicy(),
            activeModelFileNameResolver: () async => 'test-model.gguf',
          ),
        ),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(queueStatus),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(
            const AiWorkSchedulerStatus(
              parallelSupported: false,
              activeWorkTypes: <AiWorkType>[AiWorkType.noteRefine],
              pendingInteractive: 0,
              pendingBackground: 0,
              pendingMaintenance: 0,
              backgroundPausedForInteractive: false,
              backgroundManuallyPaused: false,
            ),
          ),
        ),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_loadedRuntimeControlStatus),
        ),
        ..._inboxContentOverrides(notes: [activeNote]),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container, db: db);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byTooltip('Unload AI'), findsOneWidget);

    await tester.tap(find.byTooltip('Unload AI'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Unload AI?'), findsOneWidget);
    expect(
      find.textContaining('Current AI work will stop'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Unload AI'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(unloadRequested, isTrue);

    await cleanup();
  });

  testWidgets('pending suggestions use confirm action instead of add', (
    tester,
  ) async {
    final note = _testNote(
      id: 4,
      title: 'Meeting reminder',
      originalText: 'Call Diana tomorrow.',
      aiStatus: AiNoteStatus.succeeded,
    );
    final suggestion = _testSuggestion(
      id: 11,
      sourceNoteId: note.id,
      title: 'Call Diana tomorrow',
    );

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(notes: [note], suggestions: [suggestion]),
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

    expect(
      find.byKey(const ValueKey('inbox-suggestion-confirm-11')),
      findsOneWidget,
    );
    expect(find.text('Confirm'), findsOneWidget);
    expect(find.text('Add'), findsNothing);
    expect(
      find.byKey(const ValueKey('inbox-suggestion-reject-11')),
      findsOneWidget,
    );

    await cleanup();
  });

  testWidgets('pending suggestion disables both actions while applying', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final completer = Completer<void>();
    final executor = _ControllableSuggestionExecutor(
      db,
      completer: completer,
    );
    final note = _testNote(
      id: 44,
      title: 'Meeting reminder',
      originalText: 'Call Diana tomorrow.',
      aiStatus: AiNoteStatus.succeeded,
    );
    final suggestion = _testSuggestion(
      id: 441,
      sourceNoteId: note.id,
      title: 'Call Diana tomorrow',
    );
    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        aiSuggestionExecutorProvider.overrideWithValue(executor),
        ..._inboxContentOverrides(notes: [note], suggestions: [suggestion]),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container, db: db);
    final confirmFinder = find.byKey(
      const ValueKey('inbox-suggestion-confirm-441'),
    );
    final rejectFinder = find.byKey(
      const ValueKey('inbox-suggestion-reject-441'),
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: InboxScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(confirmFinder);
    await tester.pump();

    expect(executor.applyCalls, 1);
    expect(tester.widget<FilledButton>(confirmFinder).onPressed, isNull);
    expect(tester.widget<IconButton>(rejectFinder).onPressed, isNull);

    await tester.tap(confirmFinder);
    await tester.pump();
    expect(executor.applyCalls, 1);

    completer.complete();
    await tester.pump();
    await tester.pump();
    expect(executor.applyCalls, 1);

    await cleanup();
  });

  testWidgets('pending suggestions render separate headers and row cards', (
    tester,
  ) async {
    final note = _testNote(
      id: 42,
      title: 'Shopping note',
      originalText: 'Buy milk and bread.',
      aiStatus: AiNoteStatus.succeeded,
    );
    final firstSuggestion = _testSuggestion(
      id: 421,
      sourceNoteId: note.id,
      title: 'Buy milk',
      category: 'shopping',
    );
    final secondSuggestion = _testSuggestion(
      id: 422,
      sourceNoteId: note.id,
      title: 'Buy bread',
      category: 'shopping',
    );

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(
          notes: [note],
          suggestions: [firstSuggestion, secondSuggestion],
        ),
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

    expect(
      find.byKey(ValueKey('inbox-pending-header-${note.id}')),
      findsOneWidget,
    );
    expect(
      find.byKey(ValueKey('inbox-pending-card-${firstSuggestion.id}')),
      findsOneWidget,
    );
    expect(
      find.byKey(ValueKey('inbox-pending-card-${secondSuggestion.id}')),
      findsOneWidget,
    );

    await cleanup();
  });

  testWidgets(
      'pending suggestions localize chips and keep delete left of confirm',
      (tester) async {
    final note = _testNote(
      id: 5,
      title: 'Meeting reminder',
      originalText: 'Call Diana tomorrow.',
      aiStatus: AiNoteStatus.succeeded,
    );
    final suggestion = _testSuggestion(
      id: 12,
      sourceNoteId: note.id,
      title: 'Call Diana tomorrow',
      kind: 'event',
      category: 'work',
      dueAt: DateTime(2026, 4, 16, 9),
    );

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(notes: [note], suggestions: [suggestion]),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('1 предложений в ожидании'), findsOneWidget);
    expect(find.text('Событие'), findsOneWidget);
    expect(find.text('Работа'), findsOneWidget);
    expect(find.text('Срок'), findsOneWidget);
    expect(find.text('Подтвердить'), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);

    final rejectRect = tester.getRect(
      find.byKey(const ValueKey('inbox-suggestion-reject-12')),
    );
    final confirmRect = tester.getRect(
      find.byKey(const ValueKey('inbox-suggestion-confirm-12')),
    );
    expect(rejectRect.left, lessThan(confirmRect.left));
    expect(
      (rejectRect.center.dy - confirmRect.center.dy).abs(),
      lessThan(12),
    );

    await cleanup();
  });

  testWidgets(
    'pending suggestions stay horizontal on compact German width with larger text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final note = _testNote(
        id: 6,
        title: 'Meeting reminder',
        originalText: 'Call Diana tomorrow.',
        aiStatus: AiNoteStatus.succeeded,
      );
      final suggestion = _testSuggestion(
        id: 13,
        sourceNoteId: note.id,
        title: 'Call Diana tomorrow',
        kind: 'event',
        category: 'work',
        dueAt: DateTime(2026, 4, 16, 9),
      );

      final container = ProviderContainer(
        overrides: [
          chatInferenceProvider.overrideWithValue(_NoopChatInference()),
          ..._inboxContentOverrides(notes: [note], suggestions: [suggestion]),
          ..._aiStatusOverrides(),
        ],
      );
      final cleanup = _registerWidgetCleanup(tester, container);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('de'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) {
              final mediaQuery = MediaQuery.of(context);
              return MediaQuery(
                data: mediaQuery.copyWith(
                  textScaler: const TextScaler.linear(1.6),
                ),
                child: child!,
              );
            },
            home: const InboxScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('inbox-suggestion-confirm-13')),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();

      final rejectRect = tester.getRect(
        find.byKey(const ValueKey('inbox-suggestion-reject-13')),
      );
      final confirmRect = tester.getRect(
        find.byKey(const ValueKey('inbox-suggestion-confirm-13')),
      );
      expect(rejectRect.left, lessThan(confirmRect.left));
      expect(
        (rejectRect.center.dy - confirmRect.center.dy).abs(),
        lessThan(12),
      );
      expect(tester.takeException(), isNull);

      await cleanup();
    },
  );

  testWidgets('inbox shows chat FAB and opens chat sheet with history button',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final runtimeRepository = AiRuntimeRepository(db);
    await runtimeRepository.ensureBundledModelsSeeded();
    await runtimeRepository.setModelInstalled(
      modelId: qtoBaseModelId,
      installState: AiModelInstallState.ready,
      installedAt: DateTime(2026, 6, 1, 15),
    );
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        createAiChatConversationProvider.overrideWithValue(() async => 42),
        aiChatSheetBuilderProvider.overrideWithValue(
          (
            conversationId, {
            bool readOnly = false,
            String? readOnlyMessage,
          }) =>
              const _FakeChatSheetForInboxTest(),
        ),
        appDiagnosticsServiceProvider.overrideWithValue(
          _NoopDiagnosticsService(),
        ),
        ..._inboxContentOverrides(),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container, db: db);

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

  testWidgets('disabled AI opens existing chat history in read-only mode',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialAiEnabledProvider.overrideWithValue(false),
        initialAiModePhaseProvider.overrideWithValue(AiModePhase.disabled),
        persistAiEnabledProvider.overrideWithValue((_) async {}),
        lastActiveChatConversationIdProvider.overrideWith((ref) => 9),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value(<AiChatConversation>[
            _testConversation(id: 9, title: 'Saved history'),
          ]),
        ),
        createAiChatConversationProvider.overrideWithValue(() async {
          throw StateError('should not create conversation');
        }),
        aiChatSheetBuilderProvider.overrideWithValue(
          (
            conversationId, {
            bool readOnly = false,
            String? readOnlyMessage,
          }) =>
              Text(
            readOnly ? 'read-only:$conversationId' : 'normal:$conversationId',
          ),
        ),
        appDiagnosticsServiceProvider.overrideWithValue(
          _NoopDiagnosticsService(),
        ),
        ..._inboxContentOverrides(),
        ..._aiStatusOverrides(),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container, db: db);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.chat_bubble_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('read-only:9'), findsOneWidget);
    expect(find.text('Install local AI'), findsNothing);

    await cleanup();
  });

  testWidgets('inbox captures scroll performance diagnostics during scroll',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final diagnostics = _RecordingDiagnosticsService();
    final frameSampler = _FakeInboxFrameSampler();

    final activeNotes = List<Note>.generate(
      4,
      (index) => _testNote(
        id: index + 1,
        title: 'Active note ${index + 1}',
        originalText: 'Body ${index + 1}',
        aiStatus: AiNoteStatus.processing,
      ),
    );
    final suggestionNotes = List<Note>.generate(
      4,
      (index) => _testNote(
        id: index + 101,
        title: 'Suggestion note ${index + 1}',
        originalText: 'Suggestion body ${index + 1}',
        aiStatus: AiNoteStatus.succeeded,
      ),
    );
    final suggestions = <AiSuggestionEntry>[
      for (var index = 0; index < suggestionNotes.length; index++)
        _testSuggestion(
          id: 500 + index,
          sourceNoteId: suggestionNotes[index].id,
          title: 'Task ${index + 1}',
        ),
      for (var index = 0; index < suggestionNotes.length; index++)
        _testSuggestion(
          id: 600 + index,
          sourceNoteId: suggestionNotes[index].id,
          title: 'Follow-up ${index + 1}',
        ),
    ];

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        inboxFrameSamplerProvider.overrideWithValue(frameSampler),
        uiPerformanceDiagnosticsEnabledProvider.overrideWithValue(true),
        ..._inboxContentOverrides(
          notes: [...activeNotes, ...suggestionNotes],
          suggestions: suggestions,
        ),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(
            const AiNoteQueueStatus(
              queuedCount: 3,
              activeCount: 1,
              maxQueuedCount: 32,
              activeNoteId: 1,
              activeStage: 'refine_only',
              activeElapsedMs: 4200,
              queuedNoteIds: <int>[2, 3, 4],
            ),
          ),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(
            const AiWorkSchedulerStatus(
              parallelSupported: false,
              activeWorkTypes: <AiWorkType>[AiWorkType.noteRefine],
              pendingInteractive: 0,
              pendingBackground: 0,
              pendingMaintenance: 0,
              backgroundPausedForInteractive: false,
              backgroundManuallyPaused: false,
            ),
          ),
        ),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_loadedRuntimeControlStatus),
        ),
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

    final scrollable = find.byType(CustomScrollView);
    expect(scrollable, findsOneWidget);

    final gesture = await tester.startGesture(tester.getCenter(scrollable));
    await gesture.moveBy(const Offset(0, -260));
    frameSampler.emit(const <NotesFrameSample>[
      NotesFrameSample(
        buildDuration: Duration(milliseconds: 7),
        rasterDuration: Duration(milliseconds: 5),
        totalSpan: Duration(milliseconds: 14),
      ),
      NotesFrameSample(
        buildDuration: Duration(milliseconds: 11),
        rasterDuration: Duration(milliseconds: 9),
        totalSpan: Duration(milliseconds: 24),
      ),
      NotesFrameSample(
        buildDuration: Duration(milliseconds: 19),
        rasterDuration: Duration(milliseconds: 18),
        totalSpan: Duration(milliseconds: 41),
      ),
    ]);
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    final events = diagnostics.recentEvents(
      scope: 'ui.inbox',
      event: 'scroll_performance_window',
    );
    expect(events, isNotEmpty);

    final data = events.last.data;
    expect(data['pendingSuggestions'], suggestions.length);
    expect(data['pendingSuggestionGroups'], suggestionNotes.length);
    expect(data['visibleActivityNotes'], activeNotes.length);
    expect(data['queueDepth'], 4);
    expect(data['frameSampleCount'], 3);
    expect(data['framesOver16ms'], 2);
    expect(data['framesOver33ms'], 1);
    expect(data['maxFrameMs'], 41);
    expect(data['screenBuilds'], greaterThanOrEqualTo(0));
    expect(data['suggestionRowBuilds'], greaterThanOrEqualTo(0));
    expect(data['activityCardBuilds'], greaterThanOrEqualTo(0));

    await cleanup();
  });

  testWidgets('inbox localizes the unload and load runtime controls in German',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(),
        ..._aiStatusOverrides(),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_unloadedRuntimeControlStatus),
        ),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('de'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byTooltip('KI laden'), findsOneWidget);
    expect(find.text('Load AI'), findsNothing);

    await tester.tap(find.byTooltip('KI laden'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('KI laden?'), findsOneWidget);
    expect(
      find.textContaining('QtO lädt jetzt das lokale KI-Modell'),
      findsOneWidget,
    );
    expect(find.text('Load AI?'), findsNothing);

    await cleanup();
  });

  testWidgets('inbox runtime control shows working feedback and success banner',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final loadCompleter = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(),
        ..._aiStatusOverrides(),
        aiNoteProcessorProvider.overrideWithValue(
          AiNoteProcessor(
            aiRepository: AiRepository(db),
            orchestrator: _NoopNoteInference(),
            commandDetector: CommandDetector(),
            hybridSafePolicy: const HybridSafePolicy(),
            activeModelFileNameResolver: () async => 'test-model.gguf',
          ),
        ),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_unloadedRuntimeControlStatus),
        ),
        loadAiRuntimeControlProvider.overrideWithValue(() async {
          await loadCompleter.future;
        }),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container, db: db);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byTooltip('Load AI'));
    await tester.pumpAndSettle();

    expect(find.text('Load AI?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Load AI').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Working'), findsOneWidget);
    expect(find.text('Loading the current AI runtime...'), findsOneWidget);

    loadCompleter.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('AI runtime loaded.'), findsOneWidget);

    await cleanup();
  });

  testWidgets(
      'inbox shows AI inactive and a load reminder when runtime is unloaded with queued work',
      (tester) async {
    const queuedStatus = AiNoteQueueStatus(
      queuedCount: 2,
      activeCount: 0,
      maxQueuedCount: 32,
      queuedNoteIds: <int>[41, 42],
    );

    final notes = [
      _testNote(
        id: 41,
        title: 'Queued note one',
        originalText: 'Body one',
        aiStatus: AiNoteStatus.queued,
      ),
      _testNote(
        id: 42,
        title: 'Queued note two',
        originalText: 'Body two',
        aiStatus: AiNoteStatus.queued,
      ),
    ];

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(notes: notes),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(queuedStatus),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(_idleWorkStatus),
        ),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_unloadedRuntimeControlStatus),
        ),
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

    expect(find.text('AI Inactive'), findsOneWidget);
    expect(find.text('AI Active'), findsNothing);
    expect(find.text('Load AI to continue pending work.'), findsWidgets);
    expect(find.text('AI unloaded'), findsWidgets);

    await cleanup();
  });

  testWidgets(
      'inbox keeps unload action visible during hot cooling when AI is loaded',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(),
        ..._aiStatusOverrides(),
        aiCoolingStatusProvider.overrideWith(
          (ref) => const AiCoolingStatus(
            kind: AiCoolingStatusKind.hot,
            label: 'Cooling down',
            message: 'Device is hot.',
          ),
        ),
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

    expect(find.byTooltip('Unload AI'), findsOneWidget);
    expect(find.byTooltip('Load AI'), findsNothing);

    await cleanup();
  });

  testWidgets('inbox runtime control sits in the title row before the menu',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final container = ProviderContainer(
      overrides: [
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        ..._inboxContentOverrides(),
        ..._aiStatusOverrides(),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_unloadedRuntimeControlStatus),
        ),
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

    final menuRect = tester.getRect(
      find.byKey(const ValueKey('inbox-settings-menu')),
    );
    final runtimeButtonRect = tester.getRect(find.byTooltip('Load AI'));
    final titleRect = tester.getRect(find.text('AI Inbox'));
    final runtimeControlFinder =
        find.byKey(const ValueKey('inbox-runtime-control'));

    expect(
      (runtimeButtonRect.center.dy - titleRect.center.dy).abs(),
      lessThan(18),
    );
    expect(runtimeButtonRect.left, greaterThan(titleRect.right - 8));
    expect(runtimeButtonRect.right, lessThan(menuRect.left));
    expect(
      (menuRect.center.dy - runtimeButtonRect.center.dy).abs(),
      lessThan(24),
    );
    expect(runtimeButtonRect.left - titleRect.right, lessThan(24));
    expect(menuRect.left - runtimeButtonRect.right, greaterThan(6));
    expect(
      runtimeButtonRect.left - titleRect.right,
      lessThanOrEqualTo(menuRect.left - runtimeButtonRect.right),
    );
    expect(runtimeControlFinder, findsOneWidget);
    expect(
      find.descendant(
        of: runtimeControlFinder,
        matching: find.byType(AppIconActionButton),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: runtimeControlFinder,
        matching: find.byKey(
          const ValueKey('inbox-runtime-control-affordance'),
        ),
      ),
      findsOneWidget,
    );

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
        child: MaterialApp(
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
    expect(find.byKey(const ValueKey('ai-chat-action-report')), findsOneWidget);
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

  testWidgets('chat reply can save as a task and routine', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 10;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Action chat',
    );
    final messages = <AiChatMessage>[
      _testChatMessage(
        id: 1,
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text:
            'Call Diana about the project timeline.\nBring the revised notes.',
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
        child: MaterialApp(
          home: Scaffold(
            body: AiChatSheet(initialConversationId: conversationId),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester
        .tap(find.byKey(const ValueKey('ai-chat-action-add-task')).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(
      find.byKey(const ValueKey('ai-chat-action-add-routine')).last,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final tasks = await db.select(db.tasks).get();
    final routines = await db.select(db.routineItems).get();

    expect(tasks, hasLength(1));
    expect(tasks.single.title, 'Call Diana about the project timeline.');
    expect(tasks.single.details, contains('Bring the revised notes.'));

    expect(routines, hasLength(1));
    expect(routines.single.title, 'Call Diana about the project timeline.');
    expect(routines.single.details, contains('Bring the revised notes.'));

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
        child: MaterialApp(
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

  testWidgets('empty pending text reply shows Thinking status', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 91;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Thinking status',
    );
    final messages = <AiChatMessage>[
      _testChatMessage(
        id: 1,
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: 'Write a short story',
      ),
      _testChatMessage(
        id: 2,
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: '',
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
    await tester.pump();

    final semantics = tester.ensureSemantics();

    expect(find.text('Thinking...'), findsOneWidget);
    expect(find.bySemanticsLabel('Thinking...'), findsOneWidget);
    expect(find.bySemanticsLabel('Waiting for first words'), findsNothing);

    semantics.dispose();
    await cleanup();
  });

  testWidgets('empty pending image reply shows Analyzing image status',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 92;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Image status',
    );
    final messages = <AiChatMessage>[
      _testChatMessage(
        id: 1,
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: '',
        attachmentPath: '/tmp/photo.jpg',
      ),
      _testChatMessage(
        id: 2,
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: '',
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
    await tester.pump();

    final semantics = tester.ensureSemantics();

    expect(find.text('Analyzing image...'), findsOneWidget);
    expect(find.bySemanticsLabel('Analyzing image...'), findsOneWidget);
    expect(find.bySemanticsLabel('Waiting for first words'), findsNothing);
    expect(find.text('Thinking...'), findsNothing);

    semantics.dispose();
    await cleanup();
  });

  testWidgets('chat follows pending assistant growth while streaming',
      (tester) async {
    tester.view.physicalSize = const Size(390, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 83;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Streaming autoscroll',
    );
    final messagesController = StreamController<List<AiChatMessage>>();
    addTearDown(messagesController.close);

    final history = List<AiChatMessage>.generate(10, (index) {
      return _testChatMessage(
        id: index + 1,
        conversationId: conversationId,
        role:
            index.isEven ? AiChatMessageRole.user : AiChatMessageRole.assistant,
        text: 'Previous chat item ${index + 1}\nSecond line for height.',
      );
    });
    final pendingShort = _testChatMessage(
      id: 50,
      conversationId: conversationId,
      role: AiChatMessageRole.assistant,
      text: 'Line 1',
      status: AiChatMessageStatus.pending,
    );
    final pendingLong = _testChatMessage(
      id: 50,
      conversationId: conversationId,
      role: AiChatMessageRole.assistant,
      text: List<String>.generate(18, (index) => 'Live line ${index + 1}')
          .join('\n'),
      status: AiChatMessageStatus.pending,
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value([conversation]),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => messagesController.stream,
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

    messagesController.add([...history, pendingShort]);
    await tester.pump();

    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pump();

    messagesController.add([...history, pendingLong]);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.textContaining('Live line 18'), findsOneWidget);
    expect(
      scrollable.position.pixels,
      closeTo(scrollable.position.maxScrollExtent, 1),
    );

    await cleanup();
  });

  // This test intentionally bypasses AiChatService. The chat UI must render
  // streamed progress from watched message rows, not from direct runtime callbacks.
  testWidgets(
      'assistant bubble uses watched pending content instead of fake final reveal',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 82;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Streaming transition',
    );
    final pendingEmpty = _testChatMessage(
      id: 1,
      conversationId: conversationId,
      role: AiChatMessageRole.assistant,
      text: '',
      status: AiChatMessageStatus.pending,
    );
    final sentFinal = _testChatMessage(
      id: 1,
      conversationId: conversationId,
      role: AiChatMessageRole.assistant,
      text: 'Hello there',
      status: AiChatMessageStatus.sent,
    );
    Stream<List<AiChatMessage>> messageStream() async* {
      yield [pendingEmpty];
      await Future<void>.delayed(const Duration(milliseconds: 1));
      yield [sentFinal];
    }

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value([conversation]),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => messageStream(),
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

    await tester.pump();
    expect(find.textContaining('Hello'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1));
    expect(find.textContaining('Hello there'), findsOneWidget);
    expect(find.text('Hello |'), findsNothing);

    await cleanup();
  });

  testWidgets('chat keeps typed text when send is blocked by a pending reply',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 81;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Busy chat',
    );
    final messages = <AiChatMessage>[
      _testChatMessage(
        id: 1,
        conversationId: conversationId,
        role: AiChatMessageRole.user,
        text: 'first',
      ),
      _testChatMessage(
        id: 2,
        conversationId: conversationId,
        role: AiChatMessageRole.assistant,
        text: 'Old reply',
        status: AiChatMessageStatus.pending,
      ),
    ];

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        aiChatServiceProvider.overrideWithValue(
          _BusyChatService(
            repository: AiChatRepository(db),
          ),
        ),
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

    await tester.enterText(find.byType(TextField).last, 'second');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('second'), findsOneWidget);
    expect(
      find.text('AI is still replying. Wait for it to finish first.'),
      findsOneWidget,
    );

    await cleanup();
  });

  testWidgets(
      'chat clears an accepted draft immediately and ignores a second send while in flight',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 82;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Sending chat',
    );
    final sendCompleter = Completer<void>();
    final chatService = _ControllableChatService(
      repository: AiChatRepository(db),
      completer: sendCompleter,
    );
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        aiChatServiceProvider.overrideWithValue(chatService),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value([conversation]),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => Stream.value(const <AiChatMessage>[]),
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

    await tester.enterText(find.byType(TextField).last, 'send me once');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();

    expect(chatService.sendCalls, 1);
    expect(chatService.lastText, 'send me once');
    expect(find.text('send me once'), findsNothing);

    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(chatService.sendCalls, 1);

    sendCompleter.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await cleanup();
  });

  testWidgets('chat sheet uses the shorter keyboard inset animation',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 83;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Keyboard animation chat',
    );
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value([conversation]),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => Stream.value(const <AiChatMessage>[]),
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

    final padding =
        tester.widget<AnimatedPadding>(find.byType(AnimatedPadding));
    expect(padding.duration, const Duration(milliseconds: 70));

    await cleanup();
  });

  testWidgets('chat status strip is compact and does not show view flow',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 9;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Active chat',
    );
    const activeQueue = AiNoteQueueStatus(
      queuedCount: 2,
      activeCount: 1,
      maxQueuedCount: 32,
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value([conversation]),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => Stream.value(const <AiChatMessage>[]),
        ),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(activeQueue),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(_idleWorkStatus),
        ),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_loadedRuntimeControlStatus),
        ),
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

    expect(find.textContaining('queued 2'), findsOneWidget);
    expect(find.text('View flow'), findsNothing);

    await cleanup();
  });

  testWidgets(
      'chat shows chat-specific unload guidance when note work is queued',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const conversationId = 84;
    final conversation = _testConversation(
      id: conversationId,
      title: 'Queued chat',
    );
    const queuedStatus = AiNoteQueueStatus(
      queuedCount: 2,
      activeCount: 0,
      maxQueuedCount: 32,
    );
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value([conversation]),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => Stream.value(const <AiChatMessage>[]),
        ),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(queuedStatus),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(_idleWorkStatus),
        ),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(_unloadedRuntimeControlStatus),
        ),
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

    expect(
      find.text(
          'Background AI notes are waiting. Chat can still load AI when you send.'),
      findsOneWidget,
    );
    expect(find.text('Load AI to continue pending work.'), findsNothing);

    await cleanup();
  });
}
