import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_chat_service.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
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

const _idleWorkStatus = AiWorkSchedulerStatus(
  parallelSupported: false,
  activeWorkTypes: <AiWorkType>[],
  pendingInteractive: 0,
  pendingBackground: 0,
  pendingMaintenance: 0,
  backgroundPausedForInteractive: false,
  backgroundManuallyPaused: false,
);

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
    if (db != null) {
      await db.close();
    }
  }

  return cleanup;
}

void main() {
  testWidgets('Inbox shows quick cool-down break for non-thermal pacing',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        pendingSuggestionsProvider.overrideWith(
          (ref) => Stream.value(const <AiSuggestionEntry>[]),
        ),
        inboxPendingNotesByIdProvider.overrideWith(
          (ref) => Stream.value(const <int, Note>{}),
        ),
        inboxActivitySourceNotesProvider.overrideWith(
          (ref) => Stream.value(const <Note>[]),
        ),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(
            const AiNoteQueueStatus(
              queuedCount: 2,
              activeCount: 0,
              maxQueuedCount: 6,
              isPaused: true,
              pauseReason: 'AI is cooling down briefly after heavy work.',
              runtimePressureLevel: 1,
              runtimeCooldownRemainingMs: 3200,
            ),
          ),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(_idleWorkStatus),
        ),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: InboxScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Quick cool-down break'), findsOneWidget);

    await cleanup();
  });

  testWidgets('chat status shows thermal cooling copy while hot break is active',
      (tester) async {
    const conversationId = 991;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        chatInferenceProvider.overrideWithValue(_NoopChatInference()),
        chatConversationsProvider.overrideWith(
          (ref) => Stream.value(
            <AiChatConversation>[
              AiChatConversation(
                id: conversationId,
                title: 'QtO Chat',
                createdAt: DateTime(2026, 5, 6, 12, 0),
                updatedAt: DateTime(2026, 5, 6, 12, 0),
              ),
            ],
          ),
        ),
        chatMessagesProvider(conversationId).overrideWith(
          (ref) => Stream.value(const <AiChatMessage>[]),
        ),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(
            const AiNoteQueueStatus(
              queuedCount: 1,
              activeCount: 0,
              maxQueuedCount: 6,
            ),
          ),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(_idleWorkStatus),
        ),
        aiRuntimeControlStatusProvider.overrideWith(
          (ref) => Stream.value(
            const AiRuntimeControlStatus(
              residency: AiRuntimeResidency.loaded,
              backgroundQueuePaused: false,
            ),
          ),
        ),
        aiThermalGuardStateProvider.overrideWith(
          (ref) => Stream.value(
            AiThermalGuardState(
              snapshot: const DeviceThermalSnapshot(
                level: DeviceThermalLevel.hot,
                batteryTempC: 42.8,
                source: 'android',
                supportsNativeThermal: true,
                thermalStatus: 3,
                thermalStatusName: 'severe',
              ),
              cooldownLevel: DeviceThermalLevel.hot,
              blockedUntil: DateTime(2026, 5, 6, 12, 2),
            ),
          ),
        ),
      ],
    );
    final cleanup = _registerWidgetCleanup(tester, container, db: db);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: AiChatSheet(initialConversationId: conversationId),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Cooling down'), findsOneWidget);
    expect(
      find.textContaining(
        'Your device is hotter than usual.',
      ),
      findsOneWidget,
    );

    await cleanup();
  });
}
