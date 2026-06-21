import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mind_flow/ai/application/ai_mode_transition_service.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/router/app_router.dart';
import 'package:mind_flow/ui/screens/settings_screen.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mind_flow/main.dart' as app;

const String _suiteEnv = String.fromEnvironment(
  'MIND_FLOW_WINDOWS_AI_SUITE',
);
const String _modelPathEnv = String.fromEnvironment(
  'MIND_FLOW_WINDOWS_AI_MODEL_PATH',
);
const String _testRootEnv = String.fromEnvironment(
  'MIND_FLOW_WINDOWS_AI_TEST_ROOT',
);
const String _liteRtModelId = 'gemma-4-e2b-it-litert-lm';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'runs the Windows AI golden suite inside an isolated test root',
    (tester) async {
      expect(Platform.isWindows, isTrue);

      final suiteConfig = _resolveSuiteConfig(_suiteEnv);
      final testRoot = _requireAbsoluteDirectoryPath(
        _testRootEnv,
        label: 'MIND_FLOW_WINDOWS_AI_TEST_ROOT',
      );
      final modelPath = _requireAbsoluteExistingFile(
        _modelPathEnv,
        label: 'MIND_FLOW_WINDOWS_AI_MODEL_PATH',
        expectedExtension: '.litertlm',
      );

      final supportDir = Directory(p.join(testRoot.path, 'app_support'));
      final documentsDir = Directory(p.join(testRoot.path, 'documents'));
      final tempDir = Directory(p.join(testRoot.path, 'temp'));
      final downloadsDir = Directory(p.join(testRoot.path, 'downloads'));
      final cacheDir = Directory(p.join(testRoot.path, 'cache'));
      final libraryDir = Directory(p.join(testRoot.path, 'library'));
      for (final directory in <Directory>[
        supportDir,
        documentsDir,
        tempDir,
        downloadsDir,
        cacheDir,
        libraryDir,
      ]) {
        await directory.create(recursive: true);
        _expectPathWithinRoot(testRoot.path, directory.path);
      }

      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _TestPathProviderPlatform(
        temporaryPath: tempDir.path,
        applicationSupportPath: supportDir.path,
        applicationDocumentsPath: documentsDir.path,
        applicationCachePath: cacheDir.path,
        downloadsPath: downloadsDir.path,
        libraryPath: libraryDir.path,
      );
      addTearDown(() {
        PathProviderPlatform.instance = originalPathProvider;
      });

      SharedPreferences.setMockInitialValues(const <String, Object>{
        'ai_enabled': false,
      });

      app.main();
      await _pumpUntilFound(
        tester,
        find.byType(app.MindFlowApp),
        timeout: const Duration(seconds: 30),
      );

      final appElement = find.byType(app.MindFlowApp);
      expect(appElement, findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(appElement),
        listen: false,
      );

      final repository = container.read(aiRuntimeRepositoryProvider);
      await repository.ensureBundledModelsSeeded();
      await container.read(aiModeTransitionServiceProvider).enableAi();

      final runtimeManager = container.read(aiRuntimeManagerProvider);
      await runtimeManager.initialize();
      await runtimeManager.importManagedModelFromLocalFile(
        modelId: _liteRtModelId,
        sourcePath: modelPath.path,
      );
      await runtimeManager.switchActiveModel(_liteRtModelId);
      await runtimeManager.refreshInstalledModelStates();

      final installedModel = await repository.getModelById(_liteRtModelId);
      expect(installedModel, isNotNull);
      expect(installedModel!.installedPath, isNotNull);
      _expectPathWithinRoot(testRoot.path, installedModel.installedPath!);
      expect(File(installedModel.installedPath!).existsSync(), isTrue);

      final backendUsage = await runtimeManager.currentBackendUsageSnapshot();
      expect(backendUsage.effectiveNoteBackend, AiBackendType.androidLiteRtLm);

      final diagnosticsDir = Directory(p.join(supportDir.path, 'diagnostics'));
      await diagnosticsDir.create(recursive: true);
      final existingJsonReports = diagnosticsDir
          .listSync()
          .whereType<File>()
          .where((file) => p.basename(file.path).endsWith('.json'))
          .map((file) => p.normalize(file.path))
          .toSet();

      appRouter.go('/settings');
      await _pumpUntilFound(
        tester,
        find.byType(SettingsScreen),
        timeout: const Duration(seconds: 20),
      );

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
      await tester.tap(find.byKey(ValueKey<String>(suiteConfig.actionKey)));

      await _pumpUntilFound(
        tester,
        find.text('Scenario export details'),
        timeout: suiteConfig.timeout,
      );

      final latestJsonReport = _findLatestScenarioJsonReport(
        diagnosticsDir: diagnosticsDir,
        existingJsonReports: existingJsonReports,
      );
      final latestMarkdownReport = File(
        p.setExtension(latestJsonReport.path, '.md'),
      );
      expect(latestMarkdownReport.existsSync(), isTrue);
      _expectPathWithinRoot(testRoot.path, latestJsonReport.path);
      _expectPathWithinRoot(testRoot.path, latestMarkdownReport.path);

      final dbPath = p.join(documentsDir.path, 'db.sqlite');
      expect(File(dbPath).existsSync(), isTrue);
      _expectPathWithinRoot(testRoot.path, dbPath);

      final reportPayload = jsonDecode(
        await latestJsonReport.readAsString(),
      ) as Map<String, Object?>;
      expect(reportPayload['reportType'], aiGoldenNoteCertificationReportType);
      expect(reportPayload['mode'], suiteConfig.analyticsValue);
      expect(reportPayload['scenarioCount'], suiteConfig.expectedScenarioCount);

      final backendSummary =
          reportPayload['backendSummary'] as Map<String, Object?>? ?? const {};
      expect(backendSummary.containsKey('android_litert_lm'), isTrue);

      final results =
          reportPayload['results'] as List<Object?>? ?? const <Object?>[];
      expect(results.length, suiteConfig.expectedScenarioCount);

      final runtimeFailures = results.where((item) {
        final result = item as Map<String, Object?>;
        final evaluation =
            result['evaluation'] as Map<String, Object?>? ?? const {};
        return evaluation['runtimeVerdict'] == 'failure';
      }).length;
      expect(runtimeFailures, 0);

      final evaluationSummary =
          reportPayload['evaluationSummary'] as Map<String, Object?>? ?? const {};
      final runtimeSummary =
          evaluationSummary['runtime'] as Map<String, Object?>? ?? const {};
      expect((runtimeSummary['failure'] as num?)?.toInt() ?? 0, 0);

      final deletedCount =
          await container.read(aiNoteScenarioRunnerProvider).cleanupScenarioNotes();
      expect(deletedCount, greaterThanOrEqualTo(0));
    },
    timeout: const Timeout(Duration(minutes: 30)),
  );
}

class _SuiteConfig {
  const _SuiteConfig({
    required this.analyticsValue,
    required this.actionKey,
    required this.expectedScenarioCount,
    required this.timeout,
  });

  final String analyticsValue;
  final String actionKey;
  final int expectedScenarioCount;
  final Duration timeout;
}

_SuiteConfig _resolveSuiteConfig(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'smoke':
      return const _SuiteConfig(
        analyticsValue: 'smoke_sequential',
        actionKey: 'ai-scenario-smoke_sequential',
        expectedScenarioCount: 6,
        timeout: Duration(minutes: 10),
      );
    case 'coverage':
      return const _SuiteConfig(
        analyticsValue: 'coverage_sequential',
        actionKey: 'ai-scenario-coverage_sequential',
        expectedScenarioCount: 42,
        timeout: Duration(minutes: 25),
      );
    default:
      throw StateError(
        'MIND_FLOW_WINDOWS_AI_SUITE must be "smoke" or "coverage".',
      );
  }
}

Directory _requireAbsoluteDirectoryPath(
  String raw, {
  required String label,
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || !p.isAbsolute(trimmed)) {
    throw StateError('$label must be an absolute path.');
  }
  return Directory(p.normalize(trimmed));
}

File _requireAbsoluteExistingFile(
  String raw, {
  required String label,
  String? expectedExtension,
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || !p.isAbsolute(trimmed)) {
    throw StateError('$label must be an absolute file path.');
  }
  final file = File(p.normalize(trimmed));
  if (!file.existsSync()) {
    throw StateError('$label does not exist: ${file.path}');
  }
  if (expectedExtension != null &&
      p.extension(file.path).toLowerCase() != expectedExtension) {
    throw StateError(
      '$label must point to a $expectedExtension file: ${file.path}',
    );
  }
  return file;
}

void _expectPathWithinRoot(String rootPath, String candidatePath) {
  final normalizedRoot = p.normalize(rootPath);
  final normalizedCandidate = p.normalize(candidatePath);
  final withSeparator = normalizedRoot.endsWith(r'\')
      ? normalizedRoot
      : '$normalizedRoot\\';
  expect(
    normalizedCandidate == normalizedRoot ||
        normalizedCandidate.startsWith(withSeparator),
    isTrue,
    reason: 'Expected path within test root.\nRoot: $normalizedRoot\nPath: $normalizedCandidate',
  );
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  required Duration timeout,
}) async {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsed < timeout) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  throw TestFailure('Timed out waiting for finder: $finder');
}

File _findLatestScenarioJsonReport({
  required Directory diagnosticsDir,
  required Set<String> existingJsonReports,
}) {
  final candidates = diagnosticsDir
      .listSync()
      .whereType<File>()
      .where(
        (file) =>
            p.basename(file.path).startsWith('mindflow_ai_scenario_report_') &&
            p.extension(file.path).toLowerCase() == '.json' &&
            !existingJsonReports.contains(p.normalize(file.path)),
      )
      .toList(growable: false)
    ..sort(
      (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
    );
  if (candidates.isEmpty) {
    throw StateError('No new scenario JSON report was created.');
  }
  return candidates.first;
}

class _TestPathProviderPlatform extends PathProviderPlatform {
  _TestPathProviderPlatform({
    required this.temporaryPath,
    required this.applicationSupportPath,
    required this.libraryPath,
    required this.applicationDocumentsPath,
    required this.applicationCachePath,
    required this.downloadsPath,
  });

  final String temporaryPath;
  final String applicationSupportPath;
  final String libraryPath;
  final String applicationDocumentsPath;
  final String applicationCachePath;
  final String downloadsPath;

  @override
  Future<String?> getApplicationCachePath() async => applicationCachePath;

  @override
  Future<String?> getApplicationDocumentsPath() async =>
      applicationDocumentsPath;

  @override
  Future<String?> getApplicationSupportPath() async => applicationSupportPath;

  @override
  Future<String?> getDownloadsPath() async => downloadsPath;

  @override
  Future<List<String>?> getExternalCachePaths() async => const <String>[];

  @override
  Future<String?> getExternalStoragePath() async => null;

  @override
  Future<List<String>?> getExternalStoragePaths({type}) async =>
      const <String>[];

  @override
  Future<String?> getLibraryPath() async => libraryPath;

  @override
  Future<String?> getTemporaryPath() async => temporaryPath;
}
