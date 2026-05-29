import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/main.dart';
import 'package:mind_flow/ui/state/locale_preferences.dart';

void main() {
  test('localeFromPreference decodes saved values', () {
    expect(localeFromPreference(null), isNull);
    expect(localeFromPreference('system'), isNull);
    expect(localeFromPreference('en'), const Locale('en'));
    expect(localeFromPreference('ar'), const Locale('ar'));
    expect(localeFromPreference('de_DE'), const Locale('de', 'DE'));
  });

  test('app locale provider persists user changes', () async {
    final persisted = <Locale?>[];
    final container = ProviderContainer(
      overrides: [
        initialAppLocaleProvider.overrideWithValue(const Locale('en')),
        persistAppLocaleProvider.overrideWithValue((locale) async {
          persisted.add(locale);
        }),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(appLocaleProvider), const Locale('en'));

    await container.read(appLocaleProvider.notifier).setLocale(
          const Locale('de'),
        );
    await container.read(appLocaleProvider.notifier).setLocale(null);

    expect(container.read(appLocaleProvider), isNull);
    expect(
      persisted,
      <Locale?>[
        const Locale('de'),
        null,
      ],
    );
  });

  testWidgets('app locale labels always use language autonyms', (
    tester,
  ) async {
    late BuildContext capturedContext;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) {
            capturedContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(appLocaleLabel(capturedContext, const Locale('en')), 'English');
    expect(appLocaleLabel(capturedContext, const Locale('ar')), 'العربية');
    expect(appLocaleLabel(capturedContext, const Locale('de')), 'Deutsch');
    expect(appLocaleLabel(capturedContext, const Locale('ru')), 'Русский');
  });

  testWidgets('app shell direction stays fixed while arabic locale is active', (
    tester,
  ) async {
    TextDirection? direction;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDiagnosticsServiceProvider.overrideWithValue(
            _NoopDiagnosticsService(),
          ),
          aiCoolingStatusProvider.overrideWith((ref) => AiCoolingStatus.none),
          aiNoteQueueStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiNoteQueueStatus(
                queuedCount: 0,
                activeCount: 0,
                maxQueuedCount: 0,
              ),
            ),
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
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: buildFixedAppShellDirection,
          home: Builder(
            builder: (context) {
              direction = Directionality.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(direction, TextDirection.ltr);
  });
}

class _NoopDiagnosticsService implements AppDiagnosticsService {
  @override
  Future<void> beginDangerousOperation({
    required String operation,
    required String scope,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> clearTemporaryDiagnostics() async {}

  @override
  Future<void> endDangerousOperation() async {}

  @override
  Future<String> exportCombinedLog() async => 'memory://export.md';

  @override
  Future<String> getCurrentLogPath() async => 'memory://diagnostics.md';

  @override
  Future<void> initialize() async {}

  @override
  Map<String, Object?>? get lastRecoveredAppSessionSnapshot => null;

  @override
  Map<String, Object?>? get lastRecoveredDangerousOperation => null;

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
  }) async {}

  @override
  List<AppDiagnosticEventRecord> recentEvents({String? scope, String? event}) =>
      const <AppDiagnosticEventRecord>[];

  @override
  Future<void> recordAppSessionSnapshot({
    required String phase,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<Map<String, Object?>?> recoverPreviousAppSessionSnapshot() async =>
      null;

  @override
  Future<Map<String, Object?>?> recoverUnfinishedDangerousOperation() async =>
      null;
}
