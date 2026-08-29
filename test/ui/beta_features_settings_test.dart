import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_quality_review_report_service.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/screens/settings_screen.dart';
import 'package:mind_flow/ui/state/beta_features_preferences.dart';

class _FakeDiagnosticsService implements AppDiagnosticsService {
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

void main() {
  testWidgets(
      'settings screen toggles beta features through the preference seam',
      (tester) async {
    bool? persistedValue;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(
            _FakeDiagnosticsService(),
          ),
          currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
          aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
          aiQualityReviewEligibilityProvider.overrideWith(
            (ref) async => const AiQualityReviewEligibility(
              eligibleRealNoteCount: 0,
              excludedScenarioNoteCount: 0,
            ),
          ),
          initialBetaFeaturesEnabledProvider.overrideWithValue(false),
          persistBetaFeaturesEnabledProvider.overrideWithValue((value) async {
            persistedValue = value;
          }),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Beta features'), findsOneWidget);

    final betaFeaturesRow = find
        .ancestor(
          of: find.text('Beta features'),
          matching: find.byType(Row),
        )
        .first;
    final betaFeaturesSwitch = find.descendant(
      of: betaFeaturesRow,
      matching: find.byType(Switch),
    );
    expect(betaFeaturesSwitch, findsOneWidget);

    await tester.ensureVisible(betaFeaturesSwitch);
    await tester.tap(betaFeaturesSwitch);
    await tester.pumpAndSettle();

    expect(persistedValue, isTrue);
  });
}
