import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_mode_transition_service.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';
import 'package:mind_flow/ai/application/ai_quality_review_report_service.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_state.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_performance_mode.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/platform/android_managed_model_download_bridge.dart';
import 'package:mind_flow/platform/platform_file_picker_service.dart';
import 'package:mind_flow/platform/platform_share_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/screens/settings_screen.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';
import 'package:mind_flow/ui/widgets/ai_settings_section.dart';

import '../helpers/overflow_test_guard.dart';

class _FakeDiagnosticsService implements AppDiagnosticsService {
  var clearCalls = 0;

  @override
  Map<String, Object?>? get lastRecoveredDangerousOperation => null;

  @override
  Map<String, Object?>? get lastRecoveredAppSessionSnapshot => null;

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

class _FakePlatformFilePickerService extends PlatformFilePickerService {
  const _FakePlatformFilePickerService();

  @override
  Future<PickedImportFile?> pickAiModelImportFile() async => null;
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

class _FakeManagedModelDownloader implements AiManagedModelDownloader {
  const _FakeManagedModelDownloader();

  @override
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
    AiManagedModelDownloadProgressCallback? onProgress,
  }) async {
    throw UnimplementedError();
  }
}

class _FakeRuntimeEngine implements AiRuntimeEngine {
  @override
  Future<String> ensureModelIsLocal(String modelFileName) async {
    throw UnimplementedError();
  }

  @override
  Future<bool> removeLocalModelCopy(String modelFileName) async {
    throw UnimplementedError();
  }

  @override
  Future<bool> warmModel({
    String modelFileName = '',
    AiBackendType backendType = AiBackendType.llamaCpu,
    String? runtimeProfileOverride,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<Map<String, dynamic>> probeBackend({
    String modelFileName = '',
    required AiBackendType backendType,
    String? runtimeProfileOverride,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<Map<String, dynamic>> benchmarkBackend({
    String modelFileName = '',
    required AiBackendType backendType,
    String operationMode = 'chat',
    required String prompt,
    required int maxGenTokens,
    String? runtimeProfileOverride,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<bool> setRuntimeProfile(String runtimeProfile) async {
    throw UnimplementedError();
  }

  @override
  Future<void> unloadCurrentModel() async {}

  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async {
    throw UnimplementedError();
  }

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    throw UnimplementedError();
  }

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
    throw UnimplementedError();
  }

  @override
  Stream<String> processMultimodalChatStream(
    AiMultimodalRequest request, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    throw UnimplementedError();
  }

  @override
  Future<AiProcessResult> processMultimodalNote(
    AiMultimodalRequest request, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    throw UnimplementedError();
  }
}

class _FakeAndroidManagedModelDownloadBridge
    extends AndroidManagedModelDownloadBridge {
  _FakeAndroidManagedModelDownloadBridge({
    this.queryResult,
  }) : super(supportsPlatformOverride: true);

  final AndroidManagedModelDownloadStatus? queryResult;

  @override
  Future<AndroidManagedModelDownloadStatus?> queryDownload(
      int downloadId) async {
    return queryResult;
  }
}

void main() {
  Future<void> pumpSettingsScreen(
    WidgetTester tester, {
    required List<Override> overrides,
    Locale? locale,
    double textScale = 1,
    Size size = const Size(800, 1280),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            );
          },
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('settings screen exposes clear diagnostics control', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();

    await pumpSettingsScreen(
      tester,
      overrides: [
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );

    await tester.scrollUntilVisible(
      find.text('AI Settings'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('AI Settings'), findsOneWidget);
    expect(find.textContaining('Gemma 4 E2B'), findsOneWidget);
    expect(find.text('Thermal & Safety'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Maintenance Tools'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Maintenance Tools'), findsOneWidget);
    await tester.tap(find.text('Maintenance Tools'));
    await tester.pumpAndSettle();
    expect(find.text('Clear Diagnostics Log'), findsOneWidget);

    await tester.tap(find.text('Clear Diagnostics Log'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(diagnostics.clearCalls, 1);
    expect(find.text('Temporary diagnostics were cleared.'), findsOneWidget);
  });

  testWidgets('Local AI toggle confirms and runs the disable transition',
      (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    var disableCalls = 0;
    final transitionService = AiModeTransitionService(
      enterDisabledAiMode: ({String reason = 'ai_disabled_by_user'}) =>
          DisabledAiModeEntry(
            immediateOwnedNoteIds: const <int>{},
            settledOwnedNoteIds: Future<Set<int>>.value(const <int>{}),
          ),
      exitDisabledAiMode: () {},
      dismissPendingNoteWorkForDisabledAi: ({
        Set<int> forcedNoteIds = const <int>{},
        String reason = 'ai_disabled_by_user',
      }) async =>
          (noteCount: 0, jobCount: 0),
      failPendingAssistantMessagesForDisabledAi: ({
        String error = 'Local AI was disabled before the reply completed.',
      }) async =>
          0,
      invalidateAiStartupWorkForDisabledMode: () async => true,
      unloadRuntimeNow: () async {},
      initializeBackgroundBridge: () async {},
      stopBackgroundDrainNotification: ({String? stopReason}) async {},
      clearDisabledStartupNotification: () async {},
      setEnabled: (value) async {
        if (!value) {
          disableCalls += 1;
        }
      },
      setPhase: (_) {},
      diagnostics: diagnostics,
    );

    await pumpSettingsScreen(
      tester,
      overrides: [
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        initialAiEnabledProvider.overrideWithValue(true),
        initialAiModePhaseProvider.overrideWithValue(AiModePhase.enabled),
        persistAiEnabledProvider.overrideWithValue((_) async {}),
        aiModeTransitionServiceProvider.overrideWithValue(transitionService),
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );

    await tester.scrollUntilVisible(
      find.text('Local AI'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();

    expect(find.text('Turn off Local AI?'), findsOneWidget);

    await tester.ensureVisible(find.text('Turn Off'));
    await tester.tap(find.text('Turn Off'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(disableCalls, 1);
  });

  testWidgets('settings screen exposes inline theme mode controls', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();

    await pumpSettingsScreen(
      tester,
      overrides: [
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );

    expect(find.byKey(const ValueKey('theme-mode-dark')), findsOneWidget);
    expect(find.byKey(const ValueKey('theme-mode-light')), findsOneWidget);
    expect(find.byKey(const ValueKey('theme-mode-system')), findsOneWidget);

    await tester.tap(find.text('Light Mode'));
    await tester.pumpAndSettle();

    expect(find.text('Choose Theme'), findsNothing);
    expect(find.text('Light Mode'), findsWidgets);
  });

  testWidgets('ai runtime shows selected and effective backend separately', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 2, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(runtimeDb),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': false,
        'liteRtLmRuntimeUnavailableReason':
            'LiteRT-LM runtime failed to load: unresolved native dependency.',
      },
      isAndroidRuntimeOverride: true,
    );
    final activeModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-q4_k_m',
      displayName: 'Gemma 4 E2B',
      modelFileName: 'gemma-4-E2B-it-Q4_K_M.gguf',
      quantization: 'Q4_K_M',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 3427873312,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final selection = AiRuntimeSelectionRecord(
      id: 1,
      deviceKey: 'device',
      modelId: activeModel.modelId,
      selectedBackend: AiBackendType.llamaVulkan.value,
      rankedBackendsJson: '["llama_vulkan","llama_cpu"]',
      selectionReason: 'Stale benchmark selection.',
      calibrationState: AiCalibrationState.ready.value,
      calibrationVersion: 'old-runtime-version',
      performanceMode: AiPerformanceMode.balanced.value,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[activeModel]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(activeModel),
          ),
          aiRuntimeSelectionProvider.overrideWith(
            (ref) => Stream.value(selection),
          ),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: selection,
                profiles: const <AiRuntimeProfileRecord>[],
                allProfiles: const <AiRuntimeProfileRecord>[],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Selected backend: GPU (Vulkan)'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Effective chat backend: CPU (llama.cpp)'),
      findsOneWidget,
    );

    await tester.tap(find.text('Runtime details'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Effective note backend: CPU (llama.cpp)'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Model file: gemma-4-E2B-it-Q4_K_M.gguf'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Model source: App-managed download'),
      findsOneWidget,
    );
    expect(
      find.textContaining('App runtime contract: phase8-gemma-v4'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Model runtime contract: phase8-gemma-v4'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Native runtime contract:'),
      findsOneWidget,
    );
  });

  testWidgets('settings screen marks LiteRT-LM model as unsupported', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 3, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(runtimeDb),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': false,
      },
    );
    final activeModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-q4_k_m',
      displayName: 'Gemma 4 E2B',
      modelFileName: 'gemma-4-E2B-it-Q4_K_M.gguf',
      quantization: 'Q4_K_M',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'manual_local_file',
      artifactManifestJson: '{}',
      expectedSizeBytes: 3427873312,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final liteRtModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-litert-lm',
      displayName: 'QtO Pro AI',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 2588147712,
      installState: 'not_downloaded',
      isActive: false,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: null,
      downloadRetryCount: 0,
      installedAt: null,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[activeModel, liteRtModel]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(activeModel),
          ),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => const AsyncValue.data(
              AiBenchmarkSummary(
                selectedBackend: null,
                selectedProfile: null,
                benchmarkWinner: null,
                benchmarkWinnerBackend: null,
                benchmarkedBackends: <AiBackendType>[],
                compatibleWithoutBenchmarkBackends: <AiBackendType>[],
                selectedTimingStatus: 'No current row',
                selectedCompatibleWithoutBenchmark: false,
                visibleProfileRows: 0,
                totalProfileRows: 0,
                staleProfileRows: 0,
                missingRowReason: null,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('QtO Pro AI'), findsOneWidget);
    expect(
        find.textContaining('Unsupported in current engine'), findsOneWidget);
  });

  testWidgets(
      'settings screen shows only LiteRT backend choices for LiteRT models', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 4, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(runtimeDb),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
    );
    final liteRtModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-litert-lm',
      displayName: 'QtO Pro AI',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 2583085056,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it.litertlm',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final selection = AiRuntimeSelectionRecord(
      id: 1,
      deviceKey: 'device',
      modelId: liteRtModel.modelId,
      selectedBackend: AiBackendType.androidLiteRtLm.value,
      selectedRuntimeExecutor: 'gpu',
      rankedBackendsJson: '["android_litert_lm"]',
      selectionReason: 'LiteRT benchmark won.',
      calibrationState: AiCalibrationState.ready.value,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: AiPerformanceMode.balanced.value,
      updatedAt: now,
    );
    final liteRtProfile = AiRuntimeProfileRecord(
      id: 1,
      deviceKey: 'device',
      modelId: liteRtModel.modelId,
      appRuntimeVersion: aiRuntimeCalibrationVersion,
      osVersion: runtimeManager.osVersion,
      backendType: AiBackendType.androidLiteRtLm.value,
      available: true,
      compatible: true,
      successful: true,
      loadMs: 200,
      promptMs: 300,
      firstTokenMs: 120,
      decodeMsPerToken: 18,
      realisticCaseMs: 450,
      memoryMb: 1200,
      stabilityPenalty: 0,
      thermalPenalty: 0,
      score: 1,
      failureReason: null,
      lastBenchAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith(
            (ref) => 'QtO Pro AI',
          ),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[liteRtModel]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(liteRtModel),
          ),
          aiRuntimeSelectionProvider.overrideWith(
            (ref) => Stream.value(selection),
          ),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(<AiRuntimeProfileRecord>[liteRtProfile]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(<AiRuntimeProfileRecord>[liteRtProfile]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: selection,
                profiles: <AiRuntimeProfileRecord>[liteRtProfile],
                allProfiles: <AiRuntimeProfileRecord>[liteRtProfile],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Choose backend'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose backend'));
    await tester.pumpAndSettle();

    expect(find.text('LiteRT-LM (Android C++)'), findsOneWidget);
    expect(find.text('CPU (llama.cpp)'), findsNothing);
    expect(find.text('GPU (Vulkan)'), findsNothing);
    expect(find.text('NPU (QNN)'), findsNothing);
    expect(find.text('LiteRT Executor'), findsOneWidget);
    expect(find.text('Auto'), findsAtLeastNWidgets(1));
    expect(find.text('CPU'), findsAtLeastNWidgets(1));
    expect(find.text('GPU'), findsAtLeastNWidgets(1));
  });

  testWidgets('settings screen shows LiteRT CPU and GPU benchmark rows', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 5, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(runtimeDb),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
    );
    final liteRtModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-litert-lm',
      displayName: 'QtO Pro AI',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 2583085056,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it.litertlm',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final selection = AiRuntimeSelectionRecord(
      id: 1,
      deviceKey: 'device',
      modelId: liteRtModel.modelId,
      selectedBackend: AiBackendType.androidLiteRtLm.value,
      selectedRuntimeExecutor: 'gpu',
      rankedBackendsJson: '["android_litert_lm"]',
      selectionReason: 'LiteRT quick benchmark complete.',
      calibrationState: AiCalibrationState.ready.value,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: AiPerformanceMode.balanced.value,
      updatedAt: now,
    );
    final cpuProfile = AiRuntimeProfileRecord(
      id: 11,
      deviceKey: 'device',
      modelId: liteRtModel.modelId,
      appRuntimeVersion: aiRuntimeCalibrationVersion,
      osVersion: runtimeManager.osVersion,
      backendType: AiBackendType.androidLiteRtLm.value,
      runtimeExecutor: 'cpu',
      runtimeProfile: 'standard;litert_executor=cpu',
      requestedRuntimeExecutor: 'cpu',
      actualRuntimeExecutor: 'cpu',
      available: true,
      compatible: true,
      successful: true,
      loadMs: 120,
      promptMs: 21,
      firstTokenMs: 11,
      decodeMsPerToken: 2,
      realisticCaseMs: 21,
      memoryMb: 1200,
      stabilityPenalty: 0,
      thermalPenalty: 0,
      score: 9,
      failureReason: null,
      lastBenchAt: now,
    );
    final gpuProfile = AiRuntimeProfileRecord(
      id: 12,
      deviceKey: 'device',
      modelId: liteRtModel.modelId,
      appRuntimeVersion: aiRuntimeCalibrationVersion,
      osVersion: runtimeManager.osVersion,
      backendType: AiBackendType.androidLiteRtLm.value,
      runtimeExecutor: 'gpu',
      runtimeProfile: 'standard;litert_executor=gpu',
      requestedRuntimeExecutor: 'gpu',
      actualRuntimeExecutor: 'gpu',
      available: true,
      compatible: true,
      successful: true,
      loadMs: 95,
      promptMs: 12,
      firstTokenMs: 6,
      decodeMsPerToken: 1,
      realisticCaseMs: 12,
      memoryMb: 1200,
      stabilityPenalty: 0,
      thermalPenalty: 0,
      score: 4,
      failureReason: null,
      lastBenchAt: now,
    );
    final profiles = <AiRuntimeProfileRecord>[cpuProfile, gpuProfile];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith(
            (ref) => 'QtO Pro AI',
          ),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[liteRtModel]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(liteRtModel),
          ),
          aiRuntimeSelectionProvider.overrideWith(
            (ref) => Stream.value(selection),
          ),
          aiRuntimeProfilesProvider
              .overrideWith((ref) => Stream.value(profiles)),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(profiles),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: selection,
                profiles: profiles,
                allProfiles: profiles,
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(child: AiSettingsSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('LiteRT benchmark:'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('View backend details'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('View backend details'));
    await tester.pumpAndSettle();

    expect(find.text('LiteRT CPU'), findsOneWidget);
    expect(find.text('LiteRT GPU'), findsOneWidget);
    expect(find.textContaining('short chat ~31 ms'), findsOneWidget);
    expect(find.textContaining('short chat ~16 ms'), findsOneWidget);
  });

  testWidgets(
      'settings screen keeps LiteRT quick benchmark enabled while deep benchmark stays disabled',
      (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 5, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeRepository = AiRuntimeRepository(runtimeDb);
    final runtimeManager = AiRuntimeManager(
      repository: runtimeRepository,
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
    );
    final activeModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-litert-lm',
      displayName: 'QtO Pro AI',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 2583085056,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it.litertlm',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final selection = AiRuntimeSelectionRecord(
      id: 1,
      deviceKey: 'device',
      modelId: activeModel.modelId,
      selectedBackend: AiBackendType.androidLiteRtLm.value,
      selectedRuntimeExecutor: 'auto',
      rankedBackendsJson: '["android_litert_lm"]',
      selectionReason: 'LiteRT active.',
      calibrationState: AiCalibrationState.ready.value,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: AiPerformanceMode.balanced.value,
      manualOverrideBackend: null,
      lastFallbackReason: null,
      lastBenchAt: null,
      lastWarmAt: null,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith(
            (ref) => 'QtO Pro AI',
          ),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[activeModel]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(activeModel),
          ),
          aiRuntimeSelectionProvider.overrideWith(
            (ref) => Stream.value(selection),
          ),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: selection,
                profiles: const <AiRuntimeProfileRecord>[],
                allProfiles: const <AiRuntimeProfileRecord>[],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(child: AiSettingsSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
        'Use speed benchmark for practical LiteRT timing.',
      ),
      findsOneWidget,
    );

    final speedButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Run speed benchmark'),
    );
    final deepButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Run deep benchmark'),
    );

    expect(speedButton.onPressed, isNotNull);
    expect(deepButton.onPressed, isNull);
  });

  testWidgets(
      'settings screen hides the GGUF fallback model from the normal list',
      (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 6, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(runtimeDb),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
    );
    final liteRtModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-litert-lm',
      displayName: 'QtO Pro AI',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 2583085056,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it.litertlm',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final ggufModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-q4_k_m',
      displayName: 'Gemma 4 E2B GGUF',
      modelFileName: 'gemma-4-E2B-it-Q4_K_M.gguf',
      quantization: 'Q4_K_M',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'manual_local_file',
      artifactManifestJson: '{}',
      expectedSizeBytes: 3427873312,
      installState: 'ready',
      isActive: false,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final gemma3Model = AiManagedModel(
      modelId: 'gemma-3-1b-it-litert-lm',
      displayName: 'QtO Base AI',
      modelFileName: 'gemma3-1b-it-int4.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 584417280,
      installState: 'ready',
      isActive: false,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma3-1b-it-int4.litertlm',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith(
            (ref) => 'QtO Pro AI',
          ),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[
              liteRtModel,
              ggufModel,
              gemma3Model,
            ]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(liteRtModel),
          ),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: null,
                profiles: const <AiRuntimeProfileRecord>[],
                allProfiles: const <AiRuntimeProfileRecord>[],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(child: AiSettingsSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('QtO Pro AI'), findsOneWidget);
    expect(find.text('QtO Base AI'), findsOneWidget);
    expect(find.text('Gemma 4 E2B GGUF'), findsNothing);
  });

  testWidgets(
      'settings screen shows Base AI as downloadable when a hosted url is configured',
      (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 4, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeRepository = AiRuntimeRepository(runtimeDb);
    final runtimeManager = AiRuntimeManager(
      repository: runtimeRepository,
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
    );
    final activeModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-q4_k_m',
      displayName: 'Gemma 4 E2B GGUF',
      modelFileName: 'gemma-4-E2B-it-Q4_K_M.gguf',
      quantization: 'Q4_K_M',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 3414163456,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final gemma3Model = AiManagedModel(
      modelId: 'gemma-3-1b-it-litert-lm',
      displayName: 'QtO Base AI',
      modelFileName: 'gemma3-1b-it-int4.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 584417280,
      installState: 'not_downloaded',
      isActive: false,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: null,
      downloadRetryCount: 0,
      installedAt: null,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B GGUF'),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[activeModel, gemma3Model]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(activeModel),
          ),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: null,
                profiles: const <AiRuntimeProfileRecord>[],
                allProfiles: const <AiRuntimeProfileRecord>[],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('QtO Base AI'), findsOneWidget);
    expect(find.textContaining('Ready to download'), findsOneWidget);
    expect(find.textContaining('0.58 GB'), findsOneWidget);
    expect(
      find.textContaining(
        'Gemma is not downloaded yet. Tap Download to place it in app storage.',
      ),
      findsOneWidget,
    );
    expect(find.text('Use'), findsNothing);
    expect(find.text('Download'), findsOneWidget);
  });

  testWidgets(
      'settings screen offers local import for Windows LiteRT downloadable models',
      (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 23, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeRepository = AiRuntimeRepository(runtimeDb);
    final runtimeManager = AiRuntimeManager(
      repository: runtimeRepository,
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: false,
    );
    final activeModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-q4_k_m',
      displayName: 'Gemma 4 E2B GGUF',
      modelFileName: 'gemma-4-E2B-it-Q4_K_M.gguf',
      quantization: 'Q4_K_M',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'manual_local_file',
      artifactManifestJson: '{}',
      expectedSizeBytes: 3414163456,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final liteRtModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-litert-lm',
      displayName: 'QtO Pro AI',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      checksum:
          'sha256:ab7838cdfc8f77e54d8ca45eadceb20452d9f01e4bfade03e5dce27911b27e42',
      expectedSizeBytes: 2588147712,
      installState: 'not_downloaded',
      isActive: false,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: null,
      downloadRetryCount: 0,
      installedAt: null,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B GGUF'),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[activeModel, liteRtModel]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(activeModel),
          ),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: null,
                profiles: const <AiRuntimeProfileRecord>[],
                allProfiles: const <AiRuntimeProfileRecord>[],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          platformFilePickerServiceProvider.overrideWith(
            (ref) => const _FakePlatformFilePickerService(),
          ),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('QtO Pro AI'), findsOneWidget);
    expect(find.text('Import local file'), findsOneWidget);
    expect(find.text('Download'), findsNothing);
  });

  testWidgets(
      'settings screen marks a selected downloading model as selected, not in use',
      (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 23, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeRepository = AiRuntimeRepository(runtimeDb);
    final runtimeManager = AiRuntimeManager(
      repository: runtimeRepository,
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
    );
    final proModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-litert-lm',
      displayName: 'QtO Pro AI',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 2588147712,
      installState: 'downloading',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: null,
      downloadedBytes: 1294073856,
      downloadRetryCount: 0,
      installedAt: null,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'QtO Pro AI'),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[proModel]),
          ),
          aiRuntimeActiveModelProvider
              .overrideWith((ref) => Stream.value(proModel)),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: null,
                profiles: const <AiRuntimeProfileRecord>[],
                allProfiles: const <AiRuntimeProfileRecord>[],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('QtO Pro AI'), findsOneWidget);
    expect(find.textContaining('Downloading'), findsWidgets);
    expect(find.text('Selected'), findsOneWidget);
    expect(find.text('In use'), findsNothing);
    expect(find.textContaining('50%'), findsWidgets);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsWidgets);
    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator).first,
    );
    expect(indicator.value, closeTo(0.5, 0.001));
  });

  testWidgets('settings screen asks for confirmation before removing a model',
      (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 25, 12, 0);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeRepository = AiRuntimeRepository(runtimeDb);
    final runtimeManager = AiRuntimeManager(
      repository: runtimeRepository,
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
      autoScheduleStartupMaintenanceOverride: false,
    );
    final activeModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-q4_k_m',
      displayName: 'Gemma 4 E2B GGUF',
      modelFileName: 'gemma-4-E2B-it-Q4_K_M.gguf',
      quantization: 'Q4_K_M',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'asset_bundle',
      artifactManifestJson: '{}',
      expectedSizeBytes: 3414163456,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final removableModel = AiManagedModel(
      modelId: 'gemma-3-1b-it-litert-lm',
      displayName: 'QtO Base AI',
      modelFileName: 'gemma3-1b-it-int4.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 584417280,
      installState: 'ready',
      isActive: false,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma3-1b-it-int4.litertlm',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B GGUF'),
          aiRuntimeModelsProvider.overrideWith(
            (ref) =>
                Stream.value(<AiManagedModel>[activeModel, removableModel]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(activeModel),
          ),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: null,
                profiles: const <AiRuntimeProfileRecord>[],
                allProfiles: const <AiRuntimeProfileRecord>[],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    expect(find.text('Remove QtO Base AI?'), findsOneWidget);
    expect(
      find.textContaining(
        'This removes the downloaded model from app storage.',
      ),
      findsOneWidget,
    );
    expect(find.text('Remove model'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets(
      'settings screen refreshes Android managed download status when reopened',
      (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeRepository = AiRuntimeRepository(runtimeDb);
    await runtimeRepository.ensureBundledModelsSeeded();
    await runtimeRepository.setModelInstalled(
      modelId: 'gemma-4-e2b-it-litert-lm',
      installState: AiModelInstallState.downloading,
      installedPath: null,
      downloadRetryCount: const Value(0),
      installedAt: null,
      downloadedBytes: const Value(64),
      downloadTotalBytes: const Value(2588147712),
      downloadTaskId: const Value(41),
      downloadStagingPath: const Value('/tmp/gemma-4-E2B-it.litertlm.download'),
      downloadStatusDetail: const Value('queued'),
    );
    final runtimeManager = AiRuntimeManager(
      repository: runtimeRepository,
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      androidManagedModelDownloadBridge: _FakeAndroidManagedModelDownloadBridge(
        queryResult: const AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.paused,
          downloadedBytes: 64,
          totalBytes: 2588147712,
          localPath: '/tmp/gemma-4-E2B-it.litertlm.download',
          statusDetail: 'waiting_for_network',
        ),
      ),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
    );
    addTearDown(runtimeManager.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'QtO Pro AI'),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await runtimeManager.refreshInstalledModelStates();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('Waiting for network'), findsWidgets);

    runtimeManager.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, skip: true);

  testWidgets(
      'settings screen renders clean German model-card copy without mojibake',
      (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 25, 13, 45);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(runtimeDb),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
    );
    final downloadingModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-litert-lm',
      displayName: 'QtO Pro AI',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 2588147712,
      installState: 'downloading',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: null,
      downloadedBytes: 64,
      downloadTotalBytes: 2588147712,
      downloadStatusDetail: 'waiting_for_network',
      downloadRetryCount: 0,
      installedAt: null,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'QtO Pro AI'),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[downloadingModel]),
          ),
          aiRuntimeActiveModelProvider
              .overrideWith((ref) => Stream.value(downloadingModel)),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: null,
                profiles: const <AiRuntimeProfileRecord>[],
                allProfiles: const <AiRuntimeProfileRecord>[],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          locale: const Locale('de'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Warten auf Netzwerk'), findsWidgets);
    expect(find.textContaining('Heruntergeladen'), findsNothing);
    expect(find.textContaining('Ã¢â‚¬Â¢'), findsNothing);
  });

  testWidgets('settings screen renders clean Arabic AI settings copy', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final now = DateTime(2026, 5, 25, 13, 45);
    final runtimeDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(runtimeDb.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(runtimeDb),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
      },
      isAndroidRuntimeOverride: true,
    );
    final readyModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-litert-lm',
      displayName: 'QtO Pro AI',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'LiteRT-LM',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'app_managed_download',
      artifactManifestJson: '{}',
      expectedSizeBytes: 2588147712,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: false,
      installedPath: '/tmp/gemma-4-E2B-it.litertlm',
      downloadRetryCount: 0,
      installedAt: now,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          currentAiModelLabelProvider.overrideWith((ref) => 'QtO Pro AI'),
          aiRuntimeModelsProvider.overrideWith(
            (ref) => Stream.value(<AiManagedModel>[readyModel]),
          ),
          aiRuntimeActiveModelProvider.overrideWith(
            (ref) => Stream.value(readyModel),
          ),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
          aiRuntimeProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeAllProfilesProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeProfileRecord>[]),
          ),
          aiRuntimeBenchmarkSummaryProvider.overrideWith(
            (ref) => AsyncValue.data(
              buildAiBenchmarkSummary(
                selection: null,
                profiles: const <AiRuntimeProfileRecord>[],
                allProfiles: const <AiRuntimeProfileRecord>[],
                osVersion: runtimeManager.osVersion,
              ),
            ),
          ),
          aiRuntimeEventsProvider.overrideWith(
            (ref) => Stream.value(const <AiRuntimeEventRecord>[]),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeAndroidBackendPlanProvider.overrideWith((ref) async => null),
          aiRuntimeManagerProvider.overrideWithValue(runtimeManager),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AiSettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('النماذج'), findsOneWidget);
    expect(find.text('وضع الأداء'), findsOneWidget);
    expect(find.text('منفذ LiteRT'), findsOneWidget);
    expect(find.text('الواجهة'), findsOneWidget);
    expect(find.text('الإجراءات'), findsOneWidget);
    expect(find.textContaining('Ã'), findsNothing);
    expect(find.textContaining('Ø'), findsNothing);
  });

  testWidgets('settings screen uses three responsive columns on wide tablets', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();

    await pumpSettingsScreen(
      tester,
      size: const Size(1366, 1024),
      overrides: [
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );

    final appearance = tester.getTopLeft(find.text('APPEARANCE'));
    final behavior = tester.getTopLeft(find.text('APP BEHAVIOR'));
    final experimental = tester.getTopLeft(find.text('Experimental'));
    final ai = tester.getTopLeft(find.text('AI'));
    final safety = tester.getTopLeft(find.text('Safety'));
    final dataManagement = tester.getTopLeft(find.text('DATA MANAGEMENT'));
    final about = tester.getTopLeft(find.text('ABOUT'));

    expect((appearance.dy - behavior.dy).abs(), lessThan(24));
    expect((behavior.dy - experimental.dy).abs(), lessThan(24));
    expect(behavior.dx, greaterThan(appearance.dx + 220));
    expect(experimental.dx, greaterThan(behavior.dx + 220));
    expect((ai.dy - safety.dy).abs(), lessThan(24));
    expect((safety.dy - dataManagement.dy).abs(), lessThan(24));
    expect(safety.dx, greaterThan(ai.dx + 220));
    expect(dataManagement.dx, greaterThan(safety.dx + 220));
    expect(about.dy, greaterThan(ai.dy + 220));
  });

  testWidgets('arabic locale localizes about dialog and maintenance banner', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();

    await pumpSettingsScreen(
      tester,
      locale: const Locale('ar'),
      overrides: [
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );

    await tester.scrollUntilVisible(
      find.text('QtO'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('QtO'));
    await tester.pumpAndSettle();

    expect(find.textContaining('يحفظ QtO'), findsOneWidget);
    expect(find.textContaining('الإصدار:'), findsOneWidget);
    expect(find.textContaining('الذكاء المحلي:'), findsOneWidget);
    expect(find.textContaining('Version:'), findsNothing);

    await tester.tap(find.text('حسنًا'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('أدوات الصيانة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('أدوات الصيانة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مسح سجل التشخيص'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('تم مسح سجلات التشخيص المؤقتة.'), findsOneWidget);
  });

  testWidgets('clear all data requires a second typed confirmation', (
    tester,
  ) async {
    final diagnostics = _FakeDiagnosticsService();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await pumpSettingsScreen(
      tester,
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );

    await tester.scrollUntilVisible(
      find.text('Maintenance Tools'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Maintenance Tools'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Clear All Data'));
    await tester.pumpAndSettle();

    expect(find.text('Clear All Data?'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Final Confirmation'), findsOneWidget);
    expect(find.text('What is 2 + 2?'), findsOneWidget);

    final deleteButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Delete everything'),
    );
    expect(deleteButton.onPressed, isNull);

    await tester.enterText(find.byType(TextField).last, '4');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete everything'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(diagnostics.clearCalls, 1);
    expect(find.text('All data cleared.'), findsOneWidget);
  });

  testWidgets(
      'clear all data dialogs survive compact German width with larger text',
      (tester) async {
    final collector = FlutterErrorCollector()..start();
    final diagnostics = _FakeDiagnosticsService();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await pumpSettingsScreen(
      tester,
      size: const Size(320, 640),
      locale: const Locale('de'),
      textScale: 1.6,
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );

    await tester.scrollUntilVisible(
      find.text('Wartungswerkzeuge'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Wartungswerkzeuge'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Alle Daten löschen'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Alle Daten löschen'));
    await tester.pumpAndSettle();
    expect(find.text('Alle Daten löschen?'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Weiter'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Letzte Bestätigung'), findsOneWidget);
    expect(tester.takeException(), isNull);
    collector.expectNoOverflow();
    collector.stop();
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
      find.text('Maintenance Tools'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Maintenance Tools'));
    await tester.pumpAndSettle();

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
      find.text('Maintenance Tools'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Maintenance Tools'));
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
      find.text('Maintenance Tools'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Maintenance Tools'));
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
      find.text('Maintenance Tools'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Maintenance Tools'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('AI Scenario Tools'));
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

  testWidgets('scenario tools expose stable keys for smoke and coverage actions',
      (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    final scenarioRunner = _FakeScenarioRunner();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          aiNoteScenarioRunnerProvider.overrideWithValue(scenarioRunner),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeBackendUsageSnapshotProvider.overrideWith(
            (ref) async => const AiRuntimeBackendUsageSnapshot(
              modelId: 'gemma4-e2b',
              modelDisplayName: 'Gemma 4 E2B',
              selectedBackend: AiBackendType.llamaCpu,
              manualOverrideBackend: null,
              effectiveNoteBackend: AiBackendType.llamaCpu,
              rankedBackends: <AiBackendType>[AiBackendType.llamaCpu],
              selectionReason: 'auto',
            ),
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
      find.text('Maintenance Tools'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Maintenance Tools'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('AI Scenario Tools'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('ai-scenario-smoke_sequential')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('ai-scenario-coverage_sequential')),
      findsOneWidget,
    );
  });

  testWidgets(
      'scenario run uses a short top popup and keeps export paths in a details dialog',
      (tester) async {
    final diagnostics = _FakeDiagnosticsService();
    final scenarioRunner = _FakeScenarioRunner();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          aiNoteScenarioRunnerProvider.overrideWithValue(scenarioRunner),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeBackendUsageSnapshotProvider.overrideWith(
            (ref) async => const AiRuntimeBackendUsageSnapshot(
              modelId: 'gemma4-e2b',
              modelDisplayName: 'Gemma 4 E2B',
              selectedBackend: AiBackendType.llamaCpu,
              manualOverrideBackend: null,
              effectiveNoteBackend: AiBackendType.llamaCpu,
              rankedBackends: <AiBackendType>[AiBackendType.llamaCpu],
              selectionReason: 'auto',
            ),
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
      find.text('Maintenance Tools'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Maintenance Tools'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('AI Scenario Tools'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Run AI Scenario Smoke Test'));
    await tester.pumpAndSettle();

    expect(
      find.text('Scenario report exported. Open details for saved file paths.'),
      findsOneWidget,
    );
    expect(find.textContaining('Scenario report ready:'), findsNothing);
    expect(find.text('Scenario export details'), findsOneWidget);
    expect(find.textContaining('memory://scenario.md'), findsOneWidget);
    expect(find.textContaining('memory://export.md'), findsOneWidget);
    expect(scenarioRunner.runCalls, 1);
  });
}
