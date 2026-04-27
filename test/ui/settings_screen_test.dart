import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';
import 'package:mind_flow/ai/application/ai_quality_review_report_service.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/platform_share_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/screens/settings_screen.dart';

class _FakeDiagnosticsService implements AppDiagnosticsService {
  var clearCalls = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> getCurrentLogPath() async => 'memory://diagnostics.md';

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
  Future<String> exportCombinedLog() async => 'memory://export.md';

  @override
  Future<void> clearTemporaryDiagnostics() async {
    clearCalls += 1;
  }

  @override
  List<AppDiagnosticEventRecord> recentEvents({
    String? scope,
    String? event,
  }) {
    return const <AppDiagnosticEventRecord>[];
  }
}

class _FakeQualityReviewService extends AiQualityReviewReportService {
  _FakeQualityReviewService({
    this.eligibility = const AiQualityReviewEligibility(
      eligibleRealNoteCount: 2,
      excludedScenarioNoteCount: 0,
    ),
  }) : super(
          notesRepository: NotesRepository(_db),
          aiRepository: AiRepository(_db),
        );

  final AiQualityReviewEligibility eligibility;
  var exportCalls = 0;
  static final AppDatabase _db =
      AppDatabase.forTesting(NativeDatabase.memory());

  @override
  Future<AiQualityReviewEligibility> getEligibility({int limit = 100}) async {
    return eligibility;
  }

  @override
  Future<AiQualityReviewExport> exportReport({int limit = 100}) async {
    exportCalls += 1;
    return const AiQualityReviewExport(
      markdownPath: 'memory://quality-review.md',
      jsonPath: 'memory://quality-review.json',
      noteCount: 2,
    );
  }
}

class _FakePlatformShareService extends PlatformShareService {
  const _FakePlatformShareService();
  static int callCount = 0;

  @override
  Future<bool> shareFile({
    required String filePath,
    String mimeType = 'application/octet-stream',
    String? subject,
    String? text,
    String chooserTitle = 'Share',
  }) async {
    callCount += 1;
    return false;
  }
}

class _FakeScenarioRunner implements AiNoteScenarioRunner {
  var runCalls = 0;

  @override
  AiRepository get aiRepository => throw UnimplementedError();

  @override
  AiNoteProcessor get aiNoteProcessor => throw UnimplementedError();

  @override
  AppDiagnosticsService get diagnostics => throw UnimplementedError();

  @override
  NotesRepository get notesRepository => throw UnimplementedError();

  @override
  AiRuntimeManager get runtimeManager => throw UnimplementedError();

  @override
  Future<AiScenarioRunExport> run({
    AiScenarioRunMode mode = AiScenarioRunMode.coverageSequential,
  }) async {
    runCalls += 1;
    return AiScenarioRunExport(
      markdownPath: 'memory://scenario.md',
      jsonPath: 'memory://scenario.json',
      reportType: 'golden_note_certification',
      passed: 1,
      failed: 0,
      scenarioCount: 1,
      mode: mode.analyticsValue,
      repeatCount: mode.repeatCount,
      maxQueueDepthSeen: 1,
      cooldownCount: 0,
      heatGuardCount: 0,
    );
  }

  @override
  Future<int> cleanupScenarioNotes() async => 0;
}

void main() {
  testWidgets('settings screen exposes clear diagnostics control', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AI Settings'), findsOneWidget);
    expect(find.textContaining('Gemma 4 E2B'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Clear Diagnostics Log'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Clear Diagnostics Log'), findsOneWidget);

    await tester.tap(find.text('Clear Diagnostics Log'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(diagnostics.clearCalls, 1);
    expect(find.text('Temporary diagnostics were cleared.'), findsOneWidget);
  });

  testWidgets('settings screen exposes explicit AI quality review export', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final qualityReview = _FakeQualityReviewService();
    _FakePlatformShareService.callCount = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          aiQualityReviewReportServiceProvider.overrideWithValue(qualityReview),
          platformShareServiceProvider.overrideWithValue(
            const _FakePlatformShareService(),
          ),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Export AI Quality Review'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Run AI Action Recall Smoke Test'), findsOneWidget);

    await tester.tap(find.text('Export AI Quality Review'));
    await tester.pumpAndSettle();

    expect(find.text('Export AI Quality Review?'), findsOneWidget);

    await tester.tap(find.text('Export'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(qualityReview.exportCalls, 1);
    expect(_FakePlatformShareService.callCount, 1);
  });

  testWidgets(
      'quality review export allows scenario-only reviewed notes during test flows',
      (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    final qualityReview = _FakeQualityReviewService(
      eligibility: const AiQualityReviewEligibility(
        eligibleRealNoteCount: 0,
        excludedScenarioNoteCount: 3,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          aiQualityReviewReportServiceProvider.overrideWithValue(qualityReview),
          platformShareServiceProvider.overrideWithValue(
            const _FakePlatformShareService(),
          ),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Export AI Quality Review'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Export AI Quality Review'));
    await tester.pumpAndSettle();

    expect(find.text('Export AI Quality Review?'), findsOneWidget);
    expect(find.textContaining('Scenario-reviewed notes: 3'), findsOneWidget);

    await tester.tap(find.text('Export'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(qualityReview.exportCalls, 1);
  });

  testWidgets(
      'quality review export shows empty-state dialog only when nothing reviewed is available',
      (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    final qualityReview = _FakeQualityReviewService(
      eligibility: const AiQualityReviewEligibility(
        eligibleRealNoteCount: 0,
        excludedScenarioNoteCount: 0,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          aiQualityReviewReportServiceProvider.overrideWithValue(qualityReview),
          platformShareServiceProvider.overrideWithValue(
            const _FakePlatformShareService(),
          ),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Export AI Quality Review'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(
        find.textContaining('No reviewed notes available yet'), findsOneWidget);

    await tester.tap(find.text('Export AI Quality Review'));
    await tester.pumpAndSettle();

    expect(find.text('AI quality review unavailable'), findsOneWidget);
    expect(find.textContaining('Scenario-reviewed notes: 0'), findsOneWidget);
    expect(qualityReview.exportCalls, 0);
  });

  testWidgets('coverage test asks before running on GPU', (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    final scenarioRunner = _FakeScenarioRunner();
    const backendUsage = AiRuntimeBackendUsageSnapshot(
      modelId: 'gemma4-e2b',
      modelDisplayName: 'Gemma 4 E2B',
      selectedBackend: AiBackendType.llamaVulkan,
      manualOverrideBackend: AiBackendType.llamaVulkan,
      effectiveNoteBackend: AiBackendType.llamaVulkan,
      rankedBackends: <AiBackendType>[AiBackendType.llamaVulkan],
      selectionReason: 'manual',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          aiNoteScenarioRunnerProvider.overrideWithValue(scenarioRunner),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeBackendUsageSnapshotProvider.overrideWith(
            (ref) async => backendUsage,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Run AI Scenario Coverage Test'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Run AI Scenario Coverage Test'));
    await tester.pumpAndSettle();

    expect(find.text('Run Coverage On GPU?'), findsOneWidget);
    expect(find.text('Switch To CPU'), findsOneWidget);
    expect(find.textContaining('Effective note backend: GPU (Vulkan)'),
        findsOneWidget);
    expect(scenarioRunner.runCalls, 0);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(scenarioRunner.runCalls, 1);
  });
}
