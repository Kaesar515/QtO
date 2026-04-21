import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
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
}
