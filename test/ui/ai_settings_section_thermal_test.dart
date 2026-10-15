import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_state.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_litert_executor_preference.dart';
import 'package:mind_flow/ai/domain/entities/ai_performance_mode.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/state/ai_thermal_guard_preferences.dart';
import 'package:mind_flow/ui/widgets/ai_settings_section.dart';
import 'package:mind_flow/ui/widgets/thermal_safety_settings_section.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'AI settings requires typed confirmation before enabling risky thermal override',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(db),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
    );
    var persistedValue = false;
    final now = DateTime(2026, 5, 6, 12, 0);
    final activeModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-q4_k_m',
      displayName: 'Gemma 4 E2B LiteRT-LM',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'int4',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'bundled_asset',
      artifactManifestJson: '{}',
      expectedSizeBytes: 100,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: true,
      downloadRetryCount: 0,
      createdAt: now,
      updatedAt: now,
    );
    final selection = AiRuntimeSelectionRecord(
      id: 1,
      deviceKey: runtimeManager.deviceKey,
      modelId: activeModel.modelId,
      selectedBackend: AiBackendType.androidLiteRtLm.value,
      selectedRuntimeExecutor: AiLiteRtExecutorPreference.gpu.value,
      rankedBackendsJson: '["android_litert_lm"]',
      selectionReason: 'test',
      calibrationState: AiCalibrationState.ready.value,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: AiPerformanceMode.balanced.value,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialAiThermalOverrideEnabledProvider.overrideWithValue(false),
          persistAiThermalOverrideEnabledProvider
              .overrideWithValue((value) async {
            persistedValue = value;
          }),
          initialAiThermalMessagesEnabledProvider.overrideWithValue(true),
          persistAiThermalMessagesEnabledProvider
              .overrideWithValue((_) async {}),
          aiThermalGuardStateProvider.overrideWith(
            (ref) => Stream.value(
              AiThermalGuardState(
                snapshot: const DeviceThermalSnapshot(
                  level: DeviceThermalLevel.hot,
                  batteryTempC: 43.6,
                  batteryLevel: 61,
                  charging: false,
                  source: 'android',
                  supportsNativeThermal: true,
                  thermalStatusName: 'severe',
                ),
                cooldownLevel: DeviceThermalLevel.hot,
                blockedUntil: DateTime(2026, 5, 6, 12, 2),
              ),
            ),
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
            body: SingleChildScrollView(
              child: ThermalSafetySettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Thermal & Safety'), findsOneWidget);
    expect(find.textContaining('43.6'), findsOneWidget);
    expect(
      find.textContaining(
        'QtO is taking a short cooling break to protect performance and battery health.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Cooling active until'), findsOneWidget);
    expect(find.text('Allow risky thermal override'), findsOneWidget);
    expect(find.text('Show thermal messages'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Allow risky thermal override'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Allow risky thermal override'));
    await tester.pumpAndSettle();

    expect(find.text('Allow risky thermal override?'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Final Confirmation'), findsOneWidget);
    expect(find.text('What is 2 + 2?'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '4');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Allow risky override'));
    await tester.pumpAndSettle();

    expect(persistedValue, isTrue);
  });

  testWidgets('AI settings persists the thermal message preference',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(db),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
    );
    var persistedValue = true;
    final now = DateTime(2026, 5, 6, 12, 0);
    final activeModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-q4_k_m',
      displayName: 'Gemma 4 E2B LiteRT-LM',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'int4',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'bundled_asset',
      artifactManifestJson: '{}',
      expectedSizeBytes: 100,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: true,
      downloadRetryCount: 0,
      createdAt: now,
      updatedAt: now,
    );
    final selection = AiRuntimeSelectionRecord(
      id: 1,
      deviceKey: runtimeManager.deviceKey,
      modelId: activeModel.modelId,
      selectedBackend: AiBackendType.androidLiteRtLm.value,
      selectedRuntimeExecutor: AiLiteRtExecutorPreference.cpu.value,
      rankedBackendsJson: '["android_litert_lm"]',
      selectionReason: 'test',
      calibrationState: AiCalibrationState.ready.value,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: AiPerformanceMode.balanced.value,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialAiThermalOverrideEnabledProvider.overrideWithValue(false),
          persistAiThermalOverrideEnabledProvider
              .overrideWithValue((_) async {}),
          initialAiThermalMessagesEnabledProvider.overrideWithValue(true),
          persistAiThermalMessagesEnabledProvider
              .overrideWithValue((value) async {
            persistedValue = value;
          }),
          aiThermalGuardStateProvider.overrideWith(
            (ref) => Stream.value(
              const AiThermalGuardState(
                snapshot: DeviceThermalSnapshot(
                  level: DeviceThermalLevel.warm,
                  batteryTempC: 39.6,
                  batteryLevel: 63,
                  charging: false,
                  source: 'android',
                  supportsNativeThermal: true,
                  thermalStatusName: 'moderate',
                ),
              ),
            ),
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
            body: SingleChildScrollView(
              child: ThermalSafetySettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Show thermal messages'));
    await tester.pumpAndSettle();

    expect(persistedValue, isFalse);
  });

  testWidgets('AI settings localizes thermal safety copy in German',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final runtimeManager = AiRuntimeManager(
      repository: AiRuntimeRepository(db),
      orchestrator: _FakeRuntimeEngine(),
      managedModelDownloader: const _FakeManagedModelDownloader(),
    );
    final now = DateTime(2026, 5, 6, 12, 0);
    final activeModel = AiManagedModel(
      modelId: 'gemma-4-e2b-it-q4_k_m',
      displayName: 'Gemma 4 E2B LiteRT-LM',
      modelFileName: 'gemma-4-E2B-it.litertlm',
      quantization: 'int4',
      runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
      installSource: 'bundled_asset',
      artifactManifestJson: '{}',
      expectedSizeBytes: 100,
      installState: 'ready',
      isActive: true,
      isUserPreferred: false,
      isPreinstalled: true,
      downloadRetryCount: 0,
      createdAt: now,
      updatedAt: now,
    );
    final selection = AiRuntimeSelectionRecord(
      id: 1,
      deviceKey: runtimeManager.deviceKey,
      modelId: activeModel.modelId,
      selectedBackend: AiBackendType.androidLiteRtLm.value,
      selectedRuntimeExecutor: AiLiteRtExecutorPreference.cpu.value,
      rankedBackendsJson: '["android_litert_lm"]',
      selectionReason: 'test',
      calibrationState: AiCalibrationState.ready.value,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: AiPerformanceMode.balanced.value,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialAiThermalOverrideEnabledProvider.overrideWithValue(false),
          persistAiThermalOverrideEnabledProvider
              .overrideWithValue((_) async {}),
          initialAiThermalMessagesEnabledProvider.overrideWithValue(true),
          persistAiThermalMessagesEnabledProvider
              .overrideWithValue((_) async {}),
          aiThermalGuardStateProvider.overrideWith(
            (ref) => Stream.value(
              const AiThermalGuardState(
                snapshot: DeviceThermalSnapshot(
                  level: DeviceThermalLevel.warm,
                  batteryTempC: 39.6,
                  batteryLevel: 63,
                  charging: false,
                  source: 'android',
                  supportsNativeThermal: true,
                  thermalStatusName: 'moderate',
                ),
              ),
            ),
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
          locale: const Locale('de'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: ThermalSafetySettingsSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Thermal & Sicherheit'), findsOneWidget);
    expect(find.textContaining('Riskante'), findsOneWidget);
    expect(find.textContaining('erlauben'), findsOneWidget);
    expect(find.text('Thermomeldungen anzeigen'), findsOneWidget);
    expect(find.text('Thermal Safety'), findsNothing);
    expect(find.text('Show thermal messages'), findsNothing);
  });

  for (final verifying in [false, true]) {
    testWidgets(
        verifying
            ? 'AI settings describes completed model verification truthfully'
            : 'AI settings can load the AI runtime from the Actions section',
        (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final runtimeManager = AiRuntimeManager(
        repository: AiRuntimeRepository(db),
        orchestrator: _FakeRuntimeEngine(),
        managedModelDownloader: const _FakeManagedModelDownloader(),
        nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
      );
      var loadRequested = false;
      final now = DateTime(2026, 5, 6, 12, 0);
      final activeModel = AiManagedModel(
        modelId:
            verifying ? 'gemma-4-e2b-it-litert-lm' : 'gemma-4-e2b-it-q4_k_m',
        displayName: 'Gemma 4 E2B LiteRT-LM',
        modelFileName: 'gemma-4-E2B-it.litertlm',
        quantization: 'int4',
        runtimeCompatibilityVersion: aiRuntimeCalibrationVersion,
        installSource: verifying ? 'app_managed_download' : 'bundled_asset',
        artifactManifestJson: '{}',
        expectedSizeBytes: 100,
        installState: verifying ? 'verifying' : 'ready',
        isActive: true,
        isUserPreferred: false,
        isPreinstalled: true,
        downloadRetryCount: 0,
        createdAt: now,
        updatedAt: now,
      );
      final selection = AiRuntimeSelectionRecord(
        id: 1,
        deviceKey: runtimeManager.deviceKey,
        modelId: activeModel.modelId,
        selectedBackend: AiBackendType.androidLiteRtLm.value,
        selectedRuntimeExecutor: AiLiteRtExecutorPreference.cpu.value,
        rankedBackendsJson: '["android_litert_lm"]',
        selectionReason: 'test',
        calibrationState: AiCalibrationState.ready.value,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced.value,
        updatedAt: now,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            initialAiThermalOverrideEnabledProvider.overrideWithValue(false),
            persistAiThermalOverrideEnabledProvider
                .overrideWithValue((_) async {}),
            initialAiThermalMessagesEnabledProvider.overrideWithValue(true),
            persistAiThermalMessagesEnabledProvider
                .overrideWithValue((_) async {}),
            aiThermalGuardStateProvider.overrideWith(
              (ref) => Stream.value(
                const AiThermalGuardState(
                  snapshot: DeviceThermalSnapshot(
                    level: DeviceThermalLevel.normal,
                    batteryTempC: 30.1,
                    batteryLevel: 68,
                    charging: false,
                    source: 'android',
                    supportsNativeThermal: true,
                    thermalStatusName: 'none',
                  ),
                ),
              ),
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
            aiRuntimeControlStatusProvider.overrideWith(
              (ref) => Stream.value(
                const AiRuntimeControlStatus(
                  residency: AiRuntimeResidency.unloaded,
                  backgroundQueuePaused: false,
                ),
              ),
            ),
            aiNoteProcessorProvider.overrideWithValue(
              AiNoteProcessor(
                aiRepository: AiRepository(db),
                orchestrator: _FakeRuntimeEngine(),
                commandDetector: CommandDetector(),
                hybridSafePolicy: const HybridSafePolicy(),
                activeModelFileNameResolver: () async => 'test-model.gguf',
              ),
            ),
            loadAiRuntimeControlProvider.overrideWithValue(() async {
              loadRequested = true;
            }),
            aiRuntimeAndroidBackendPlanProvider
                .overrideWith((ref) async => null),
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
      await tester.pump();
      if (verifying) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(
            find.textContaining('Gemma is not downloaded yet'), findsNothing);
        expect(find.textContaining('The model download is complete.'),
            findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        return;
      }
      await tester.pumpAndSettle();

      final loadButton = find.text('Load AI runtime');
      expect(loadButton, findsOneWidget);
      await tester.ensureVisible(loadButton);
      await tester.pumpAndSettle();

      await tester.tap(loadButton);
      await tester.pumpAndSettle();

      expect(find.text('Load AI?'), findsOneWidget);
      expect(
        find.textContaining('This may take a few seconds and use memory.'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Load AI'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(loadRequested, isTrue);
    });
  }
}

class _FakeRuntimeEngine implements AiRuntimeEngine {
  @override
  Future<String> ensureModelIsLocal(String modelFileName) async {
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
  Future<Map<String, dynamic>> probeBackend({
    String modelFileName = '',
    required AiBackendType backendType,
    String? runtimeProfileOverride,
  }) async {
    throw UnimplementedError();
  }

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
  Stream<String> processMultimodalChatStream(
    AiMultimodalRequest request, {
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

  @override
  Future<bool> removeLocalModelCopy(String modelFileName) async => true;

  @override
  Future<bool> setRuntimeProfile(String runtimeProfile) async => true;

  @override
  Future<void> unloadCurrentModel() async {}

  @override
  Future<bool> warmModel({
    String modelFileName = '',
    AiBackendType backendType = AiBackendType.llamaCpu,
    String? runtimeProfileOverride,
  }) async {
    return true;
  }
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
