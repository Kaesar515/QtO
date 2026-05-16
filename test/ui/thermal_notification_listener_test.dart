import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/main.dart' show buildFixedAppShellDirection;
import 'package:mind_flow/router/app_router.dart';
import 'package:mind_flow/ui/state/ai_thermal_guard_preferences.dart';

final _testCoolingStatusProvider = StateProvider<AiCoolingStatus>(
  (ref) => AiCoolingStatus.none,
);

final _testQueueStatusProvider = StateProvider<AiNoteQueueStatus>(
  (ref) => const AiNoteQueueStatus(
    queuedCount: 0,
    activeCount: 0,
    maxQueuedCount: 0,
  ),
);

final _testWorkStatusProvider = StateProvider<AiWorkSchedulerStatus>(
  (ref) => const AiWorkSchedulerStatus(
    parallelSupported: false,
    activeWorkTypes: <AiWorkType>[],
    pendingInteractive: 0,
    pendingBackground: 0,
    pendingMaintenance: 0,
    backgroundPausedForInteractive: false,
    backgroundManuallyPaused: false,
  ),
);

class _RecordingDiagnosticsService implements AppDiagnosticsService {
  final List<AppDiagnosticEventRecord> events = <AppDiagnosticEventRecord>[];

  @override
  Map<String, Object?>? get lastRecoveredDangerousOperation => null;

  @override
  Map<String, Object?>? get lastRecoveredAppSessionSnapshot => null;

  @override
  Future<void> clearTemporaryDiagnostics() async {}

  @override
  Future<String> exportCombinedLog() async => 'memory://export.md';

  @override
  Future<String> getCurrentLogPath() async => 'memory://diagnostics.md';

  @override
  Future<void> initialize() async {}

  @override
  Future<void> recordAppSessionSnapshot({
    required String phase,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> beginDangerousOperation({
    required String operation,
    required String scope,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> endDangerousOperation() async {}

  @override
  Future<void> logError({
    required String scope,
    required String event,
    required Object error,
    StackTrace? stackTrace,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> logEvent({
    required String scope,
    required String event,
    String? message,
    Map<String, Object?>? data,
  }) async {
    events.add(
      AppDiagnosticEventRecord(
        timestamp: DateTime(2026, 5, 7, 18, 0),
        scope: scope,
        event: event,
        data: data ?? const <String, Object?>{},
      ),
    );
  }

  @override
  List<AppDiagnosticEventRecord> recentEvents({String? scope, String? event}) {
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

  @override
  Future<Map<String, Object?>?> recoverUnfinishedDangerousOperation() async {
    return null;
  }

  @override
  Future<Map<String, Object?>?> recoverPreviousAppSessionSnapshot() async {
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('thermal listener shows warm popup from the root overlay and logs the attempt',
      (tester) async {
    final diagnostics = _RecordingDiagnosticsService();
    final container = ProviderContainer(
      overrides: [
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        initialAiThermalMessagesEnabledProvider.overrideWithValue(true),
        persistAiThermalMessagesEnabledProvider.overrideWithValue((_) async {}),
        aiCoolingStatusProvider.overrideWith(
          (ref) => ref.watch(_testCoolingStatusProvider),
        ),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(ref.watch(_testQueueStatusProvider)),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(ref.watch(_testWorkStatusProvider)),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(_testQueueStatusProvider.notifier).state = const AiNoteQueueStatus(
      queuedCount: 1,
      activeCount: 0,
      maxQueuedCount: 0,
      queuedNoteIds: <int>[1],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: rootNavigatorKey,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: buildFixedAppShellDirection,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pump();

    container.read(_testCoolingStatusProvider.notifier).state = const AiCoolingStatus(
      kind: AiCoolingStatusKind.warm,
    );
    await tester.pump();
    await tester.pump();

    expect(
      find.textContaining(
        'Your device is a bit warm, which is normal during local AI work.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.device_thermostat_rounded), findsOneWidget);
    expect(
      diagnostics.recentEvents(scope: 'ui', event: 'thermal_top_message'),
      isNotEmpty,
    );
  });

  testWidgets(
      'thermal listener localizes warm popup text in German and uses the thermometer icon',
      (tester) async {
    final diagnostics = _RecordingDiagnosticsService();
    final container = ProviderContainer(
      overrides: [
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        initialAiThermalMessagesEnabledProvider.overrideWithValue(true),
        persistAiThermalMessagesEnabledProvider.overrideWithValue((_) async {}),
        aiCoolingStatusProvider.overrideWith(
          (ref) => ref.watch(_testCoolingStatusProvider),
        ),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(ref.watch(_testQueueStatusProvider)),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(ref.watch(_testWorkStatusProvider)),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(_testQueueStatusProvider.notifier).state = const AiNoteQueueStatus(
      queuedCount: 1,
      activeCount: 0,
      maxQueuedCount: 0,
      queuedNoteIds: <int>[1],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('de'),
          navigatorKey: rootNavigatorKey,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: buildFixedAppShellDirection,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pump();

    container.read(_testCoolingStatusProvider.notifier).state = const AiCoolingStatus(
      kind: AiCoolingStatusKind.warm,
    );
    await tester.pump();
    await tester.pump();

    expect(
      find.textContaining(
        'Dein Gerät ist leicht warm, was bei lokaler KI normal ist.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.device_thermostat_rounded), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
  });

  testWidgets(
      'thermal listener suppresses warm popup during benchmark-only measurement',
      (tester) async {
    final diagnostics = _RecordingDiagnosticsService();
    final container = ProviderContainer(
      overrides: [
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        initialAiThermalMessagesEnabledProvider.overrideWithValue(true),
        persistAiThermalMessagesEnabledProvider.overrideWithValue((_) async {}),
        aiCoolingStatusProvider.overrideWith(
          (ref) => ref.watch(_testCoolingStatusProvider),
        ),
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(ref.watch(_testQueueStatusProvider)),
        ),
        aiRuntimeWorkStatusProvider.overrideWith(
          (ref) => Stream.value(ref.watch(_testWorkStatusProvider)),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(_testWorkStatusProvider.notifier).state =
        const AiWorkSchedulerStatus(
      parallelSupported: false,
      activeWorkTypes: <AiWorkType>[AiWorkType.benchmark],
      pendingInteractive: 0,
      pendingBackground: 0,
      pendingMaintenance: 0,
      backgroundPausedForInteractive: false,
      backgroundManuallyPaused: false,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: rootNavigatorKey,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: buildFixedAppShellDirection,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pump();

    container.read(_testCoolingStatusProvider.notifier).state = const AiCoolingStatus(
      kind: AiCoolingStatusKind.warm,
      message: 'Warm benchmark message',
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Warm benchmark message'), findsNothing);
    final events =
        diagnostics.recentEvents(scope: 'ui', event: 'thermal_top_message');
    expect(events, isNotEmpty);
    expect(events.last.data['attempt'], 'skippedNoAffectedWork');
  });
}
